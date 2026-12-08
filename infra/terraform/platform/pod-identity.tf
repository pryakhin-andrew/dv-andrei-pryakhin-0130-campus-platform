data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "pod_identity_assume" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"]

    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

data "aws_iam_policy_document" "eso" {
  statement {
    actions   = ["ssm:GetParameter", "ssm:GetParameters"]
    resources = ["arn:aws:ssm:${local.base.region}:${data.aws_caller_identity.current.account_id}:parameter${local.base.ssm_prefix}/*"]
  }
}

data "aws_iam_policy_document" "app" {
  statement {
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${local.base.uploads_bucket}"]
  }

  statement {
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["arn:aws:s3:::${local.base.uploads_bucket}/*"]
  }
}

locals {
  pod_identities = merge(
    {
      lbc = {
        namespace       = "kube-system"
        service_account = "aws-load-balancer-controller"
        policy          = file("${path.module}/templates/lbc-iam-policy.json")
      }
      eso = {
        namespace       = "external-secrets"
        service_account = "external-secrets"
        policy          = data.aws_iam_policy_document.eso.json
      }
    },
    {
      for env, ns in local.app_namespaces : "app-${env}" => {
        namespace       = ns
        service_account = local.app_service_account
        policy          = data.aws_iam_policy_document.app.json
      }
    }
  )
}

resource "aws_iam_role" "pod" {
  for_each = local.pod_identities

  name               = "${local.prefix}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_assume.json
}

resource "aws_iam_role_policy" "pod" {
  for_each = local.pod_identities

  name   = "${local.prefix}-${each.key}"
  role   = aws_iam_role.pod[each.key].id
  policy = each.value.policy
}

resource "aws_eks_pod_identity_association" "pod" {
  for_each = local.pod_identities

  cluster_name    = aws_eks_cluster.this.name
  namespace       = each.value.namespace
  service_account = each.value.service_account
  role_arn        = aws_iam_role.pod[each.key].arn
}

resource "aws_iam_role" "ebs_csi" {
  name               = "${local.prefix}-ebs-csi"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_assume.json
}

resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.ebs_csi.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "aws-ebs-csi-driver"
  resolve_conflicts_on_create = "OVERWRITE"

  pod_identity_association {
    role_arn        = aws_iam_role.ebs_csi.arn
    service_account = "ebs-csi-controller-sa"
  }

  depends_on = [aws_eks_node_group.this, aws_eks_addon.before_nodes]
}
