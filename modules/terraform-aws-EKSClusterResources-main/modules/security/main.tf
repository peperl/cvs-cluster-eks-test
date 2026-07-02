data "aws_iam_policy_document" "instance-assume-role-policy" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "node-role" {
  name               = "eks-node-role-${var.cluster_name}"
  assume_role_policy = data.aws_iam_policy_document.instance-assume-role-policy.json
  tags               = var.shared_tags
}

resource "aws_iam_role_policy_attachment" "workerNodeEKS" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
  role       = aws_iam_role.node-role.name
}

resource "aws_iam_role_policy_attachment" "workerNodeECR" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  role       = aws_iam_role.node-role.name
}

resource "aws_iam_role_policy_attachment" "workerNodeSSM" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  role       = aws_iam_role.node-role.name
}

resource "aws_iam_role_policy" "describeTags_policy" {
  policy = file("${path.module}/node-inline-policy.json")
  role   = aws_iam_role.node-role.name
}

resource "aws_iam_role_policy_attachment" "workerNodeCW" {
  count      = var.attach_cloudwatchagent_managedpolicy ? 1 : 0
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  role       = aws_iam_role.node-role.name
}
