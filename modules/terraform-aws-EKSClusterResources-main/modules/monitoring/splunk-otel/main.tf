resource "helm_release" "splunk-otel" {
  name       = "splunk-otel-collector"
  repository = "https://signalfx.github.io/splunk-otel-collector-chart"
  chart      = "splunk-otel-collector"
  namespace  = "kube-system"
  version    = "0.136.0"
  # https://artifacthub.io/packages/helm/splunk-otel-collector-chart/splunk-otel-collector
  # https://github.com/signalfx/splunk-otel-collector-chart/releases

  values = [
    templatefile("${path.module}/values.yml", {
      cluster_name           = var.cluster_name
      environment            = var.environment
      splunk_hec_token       = var.splunk_hec_token
      splunk_hec_destination = var.splunk_hec_destination
      splunk_otel_resources  = var.splunk_otel_resources
    })
  ]

  depends_on = [
    null_resource.dependency_getter
  ]
}

resource "null_resource" "dependency_getter" {
  provisioner "local-exec" {
    command = "echo ${length(var.wait_for_node-group)}"
  }
}