locals {
  monitoring_namespace = "monitoring"
  loki_url             = "http://loki.${local.monitoring_namespace}.svc:3100"
}

data "aws_ssm_parameter" "grafana_admin" {
  name = "${local.base.ssm_prefix}/grafana/admin_password"
}

data "aws_ssm_parameter" "app_ro" {
  name = "${local.base.ssm_prefix}/db/app_ro"
}

data "aws_ssm_parameter" "exporter" {
  name = "${local.base.ssm_prefix}/db/exporter"
}

resource "kubernetes_storage_class_v1" "gp3" {
  metadata {
    name = "gp3"
    annotations = {
      "storageclass.kubernetes.io/is-default-class" = "true"
    }
  }

  storage_provisioner    = "ebs.csi.aws.com"
  reclaim_policy         = "Delete"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true

  parameters = {
    type      = "gp3"
    encrypted = "true"
  }

  depends_on = [aws_eks_addon.ebs_csi]
}

resource "kubernetes_namespace_v1" "app" {
  for_each = local.app_namespaces

  metadata {
    name = each.value
    labels = {
      "elbv2.k8s.aws/pod-readiness-gate-inject" = "enabled"
    }
  }

  depends_on = [aws_eks_node_group.this]
}

resource "helm_release" "lbc" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.7.1"
  namespace  = "kube-system"

  values = [yamlencode({
    clusterName  = aws_eks_cluster.this.name
    region       = local.base.region
    vpcId        = local.base.vpc_id
    replicaCount = 1
    serviceAccount = {
      name = "aws-load-balancer-controller"
    }
  })]

  depends_on = [aws_eks_pod_identity_association.pod, aws_eks_addon.after_nodes]
}

resource "helm_release" "eso" {
  name             = "external-secrets"
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = "2.15.0"
  namespace        = "external-secrets"
  create_namespace = true

  depends_on = [aws_eks_pod_identity_association.pod, helm_release.lbc]
}

resource "helm_release" "kube_prometheus_stack" {
  name             = "kube-prometheus-stack"
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "94.5.0"
  namespace        = local.monitoring_namespace
  create_namespace = true
  timeout          = 900

  values = [templatefile("${path.module}/templates/kube-prometheus-stack.yaml.tftpl", {
    grafana_admin_password = data.aws_ssm_parameter.grafana_admin.value
    loki_url               = local.loki_url
    db_host                = local.db_private_ip
    db_ro_password         = data.aws_ssm_parameter.app_ro.value
  })]

  depends_on = [kubernetes_storage_class_v1.gp3, helm_release.lbc]
}

resource "helm_release" "loki" {
  name       = "loki"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "loki"
  version    = "7.7.0"
  namespace  = local.monitoring_namespace
  timeout    = 600

  values = [file("${path.module}/templates/loki.yaml")]

  depends_on = [helm_release.kube_prometheus_stack]
}

resource "helm_release" "alloy" {
  name       = "alloy"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "alloy"
  version    = "1.16.0"
  namespace  = local.monitoring_namespace

  values = [templatefile("${path.module}/templates/alloy.yaml.tftpl", {
    loki_url = local.loki_url
  })]

  depends_on = [helm_release.loki]
}

resource "helm_release" "mysql_exporter" {
  name       = "mysql-exporter"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "prometheus-mysql-exporter"
  version    = "2.17.1"
  namespace  = local.monitoring_namespace

  values = [yamlencode({
    serviceMonitor = { enabled = true }
    mysql = {
      host = local.db_private_ip
      port = 3306
      user = "exporter"
    }
  })]

  set_sensitive = [{
    name  = "mysql.pass"
    value = data.aws_ssm_parameter.exporter.value
  }]

  depends_on = [helm_release.kube_prometheus_stack, aws_instance.db]
}

resource "helm_release" "platform" {
  name      = "${local.prefix}-platform"
  chart     = "${path.module}/../../../k8s/platform"
  namespace = local.monitoring_namespace

  values = [yamlencode({
    prefix            = local.prefix
    region            = local.base.region
    ssmPrefix         = local.base.ssm_prefix
    appNamespaces     = values(local.app_namespaces)
    alertErrorRatePct = var.alert_error_rate_pct
    alertP95Ms        = var.alert_p95_ms
  })]

  depends_on = [helm_release.eso, helm_release.kube_prometheus_stack, kubernetes_namespace_v1.app]
}
