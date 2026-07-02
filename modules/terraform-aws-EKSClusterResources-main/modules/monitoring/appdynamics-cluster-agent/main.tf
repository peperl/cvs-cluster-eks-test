resource "kubernetes_namespace" "appdynamics" {
  metadata {
    name = "appdynamics"
  }

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "helm_release" "appdynamics-cluster-agent" {
  name       = "appdynamics-cluster-agent"
  repository = "https://appdynamics.jfrog.io/artifactory/appdynamics-cloud-helmcharts/"
  chart      = "cluster-agent"
  namespace  = "appdynamics"
  version    = "1.36.1638"
  # https://artifacthub.io/packages/helm/appdynamics-cloud-helmcharts/cluster-agent
  # Container Repository: https://hub.docker.com/u/appdynamics
  # https://docs.appdynamics.com/appd/23.x/23.11/en/infrastructure-visibility/monitor-kubernetes-with-the-cluster-agent/install-the-cluster-agent/install-the-cluster-agent-with-helm-charts
  # https://docs.appdynamics.com/appd/23.x/23.11/en/infrastructure-visibility/monitor-kubernetes-with-the-cluster-agent/install-the-cluster-agent/install-infrastructure-visibility-with-helm-charts
  # Ensure imageTags are updated in values.yml

  values = [
    templatefile("${path.module}/values.yml", {
      cluster_name               = lower(var.cluster_name)
      appdynamics_token          = var.appdynamics_token
      appdynamics_account        = contains(["dev", "tst"], var.shared_tags["environment-id"]) ? "cvs-dev-test" : "cvs"
      appdynamics_global_account = contains(["dev", "tst"], var.shared_tags["environment-id"]) ? "cvs-dev-test_1dea26a8-e922-45df-a094-ca3251869a8f" : "takeda_d7bfb0c7-c846-4623-9572-d9468db2d0d5"
      },
    )
  ]

  depends_on = [
    kubernetes_namespace.appdynamics
  ]
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_metrics_server)}"
  }
}
