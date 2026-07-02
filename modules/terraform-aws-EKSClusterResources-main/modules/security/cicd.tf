data "aws_iam_openid_connect_provider" "GitHub" {
  count = length(var.app_repositories) != 0 ? 1 : 0
  url   = "https://token.actions.githubusercontent.com"
}

resource "aws_iam_role" "GitHub-CD" {
  count = length(var.app_repositories) != 0 ? 1 : 0
  name  = join("-", [var.cluster_name, "GitHub-CD"])
  path  = "/"
  assume_role_policy = templatefile("${path.module}/templates/trust-policy.json.tpl", {
    principal_arn = data.aws_iam_openid_connect_provider.GitHub[0].arn
    app_repositories = try(
      [tostring(var.app_repositories)],
      tolist(var.app_repositories),
    )
  })
  tags = var.shared_tags
}

resource "aws_iam_role_policy" "GitHub-CD" {
  count = length(var.app_repositories) != 0 ? 1 : 0
  name  = join("-", [var.cluster_name, "GitHub-CD"])
  policy = templatefile("${path.module}/templates/iam-policy.json.tpl", {
    cluster_arn = var.eks_cluster_arn
  })
  role = aws_iam_role.GitHub-CD[0].id
}
