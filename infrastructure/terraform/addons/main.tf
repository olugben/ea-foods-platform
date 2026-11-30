
# Retrieve information about the existing EKS cluster
data "aws_eks_cluster" "this" {
  name = var.cluster_name
}

# Install AWS Load Balancer Controller into EKS
resource "helm_release" "aws_load_balancer_controller" {
  name       = "aws-load-balancer-controller"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.6.3"

  namespace        = "kube-system"
  create_namespace = false

  atomic          = true
  cleanup_on_fail = true
  wait            = true
  timeout         = 600

  values = [
    yamlencode({
      clusterName = var.cluster_name
      region      = var.aws_region

      vpcId = data.aws_eks_cluster.this.vpc_config[0].vpc_id

      serviceAccount = {
        create = true
        name   = "aws-load-balancer-controller"
      }
    })
  ]
}
