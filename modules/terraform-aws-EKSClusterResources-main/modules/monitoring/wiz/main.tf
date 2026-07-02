# https://docs.wiz.io/wiz-docs/docs/auto-connect-clusters
# The integration requires two service accounts in Wiz: 
# - 1x Custom Integration (GraphQL)
# - 1x Kubernetes Integration
# The first one is used by the wiz provider for terraform to create the connector in Wiz,
# while the second one is used for the wiz-broker deployment

resource "kubernetes_namespace" "wiz_namespace" {
  metadata {
    name = var.namespace
  }

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "kubernetes_cluster_role" "wiz_cluster_reader" {
  metadata {
    name = "wiz-cluster-reader"
  }

  rule {
    verbs      = ["get", "list", "watch"]
    api_groups = ["*"]
    resources  = ["*"]
  }

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "kubernetes_service_account" "wiz_cluster_reader" {
  metadata {
    name      = "wiz-cluster-reader"
    namespace = kubernetes_namespace.wiz_namespace.metadata[0].name
  }

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "kubernetes_secret" "wiz_cluster_reader_token" {
  metadata {
    name      = "wiz-cluster-reader-token"
    namespace = kubernetes_namespace.wiz_namespace.metadata[0].name

    annotations = {
      "kubernetes.io/service-account.name" = "wiz-cluster-reader"
    }
  }
  type = "kubernetes.io/service-account-token"

  depends_on = [kubernetes_service_account.wiz_cluster_reader]
}

resource "kubernetes_cluster_role_binding" "wiz_cluster_reader" {
  metadata {
    name = "wiz-cluster-reader"
  }

  subject {
    kind      = "ServiceAccount"
    name      = "wiz-cluster-reader"
    namespace = kubernetes_namespace.wiz_namespace.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "wiz-cluster-reader"
  }

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "time_sleep" "wait_5_seconds_for_token_generation" {
  depends_on = [kubernetes_secret.wiz_cluster_reader_token]

  create_duration = "5s"
}

data "kubernetes_secret" "service_account_token" {
  metadata {
    name      = kubernetes_secret.wiz_cluster_reader_token.metadata[0].name
    namespace = kubernetes_namespace.wiz_namespace.metadata[0].name
  }
  depends_on = [time_sleep.wait_5_seconds_for_token_generation]
}

resource "wiz_kubernetes_connector" "kubernetes_connector" {
  name                         = join("", ["Kubernetes Connector for ", var.cluster_name])
  service_account_token        = data.kubernetes_secret.service_account_token.data.token
  server_certificate_authority = base64encode(data.kubernetes_secret.service_account_token.data["ca.crt"])
  connector_type               = "eks"
  enabled                      = true
  is_private_cluster           = true
}

data "wiz_tunnel_server" "tunnel_domain" {}

resource "kubernetes_secret" "wiz_broker_config" {
  metadata {
    name      = format("wiz-broker-%s-config", wiz_kubernetes_connector.kubernetes_connector.id)
    namespace = kubernetes_namespace.wiz_namespace.metadata[0].name
  }
  type = "Opaque"

  data = {
    "WIZ_CLIENT_ID" : var.broker_client_id
    "WIZ_CLIENT_TOKEN" : var.broker_client_secret
    "CONNECTOR_ID" : wiz_kubernetes_connector.kubernetes_connector.id
    "CONNECTOR_TOKEN" : wiz_kubernetes_connector.kubernetes_connector.tunnel_token
    "TARGET_DOMAIN" : wiz_kubernetes_connector.kubernetes_connector.tunnel_domain
    "TARGET_IP" : wiz_kubernetes_connector.kubernetes_connector.broker_host
    "TARGET_PORT" : wiz_kubernetes_connector.kubernetes_connector.broker_port
    "TUNNEL_SERVER_ADDR" : data.wiz_tunnel_server.tunnel_domain.domain
    "TUNNEL_SERVER_PORT" : data.wiz_tunnel_server.tunnel_domain.port
    "DISABLE_CUSTOM_TLS_FIRST_BYTE" : "true"
  }
}

resource "kubernetes_service_account" "wiz_broker" {
  metadata {
    name      = "wiz-broker-sa"
    namespace = kubernetes_namespace.wiz_namespace.metadata[0].name
  }

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "kubernetes_deployment" "wiz_broker" {
  metadata {
    name      = "wiz-broker"
    namespace = kubernetes_namespace.wiz_namespace.metadata[0].name

    labels = {
      app = "wiz-broker"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "wiz-broker"
      }
    }

    template {
      metadata {
        labels = {
          app = "wiz-broker"
        }
      }

      spec {
        container {
          name  = "wiz-broker"
          image = "wiziopublic.azurecr.io/wiz-app/wiz-broker:2.4"

          env_from {
            secret_ref {
              name = kubernetes_secret.wiz_broker_config.metadata[0].name
            }
          }

          security_context {
            run_as_non_root            = true
            run_as_user                = 1000
            allow_privilege_escalation = false
          }
        }
        service_account_name = kubernetes_service_account.wiz_broker.metadata[0].name
      }
    }
  }
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_node-group)}"
  }
}
