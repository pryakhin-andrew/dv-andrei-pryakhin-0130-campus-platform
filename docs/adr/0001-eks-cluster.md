# 0001. Amazon EKS as the Kubernetes cluster

Status: accepted

## Context

The variant says `managed-k8s-if-credits`. The AWS account has about $120 of credits. The platform must run on at
least two nodes so a node failure drill is possible, and it has to be cheap enough to keep inside the credits.

## Decision

Use Amazon EKS with one managed node group of two `t3.large` nodes in two availability zones, private subnets only.
Add-ons are EKS managed (VPC CNI, CoreDNS, kube-proxy, Pod Identity agent, EBS CSI, metrics-server).
The app is exposed through the AWS Load Balancer Controller and an ALB.

The platform stack is split from a cheap base stack, so the cluster, nodes and NAT gateway exist only during work
sessions (`make cloud-up` / `make cloud-down`). One NAT gateway serves both zones.

## Alternatives

- k3s on 1 or 2 EC2 VMs: cheaper, but the variant asks for managed Kubernetes when credits exist, and
  the control plane would be ours to operate.
- `t3.medium` nodes: 17 pods per node is too few for the monitoring stack plus the app during a node drain.
- One NAT gateway per zone: survives a zone failure, but doubles the NAT cost.

## Consequences

- About $0.34 per hour while the platform is up, nothing for the cluster while it is down.
- If zone `us-east-1a` fails, nodes in `us-east-1b` lose outbound internet (the NAT is in 1a). Inbound traffic
  still works.
- GitHub-hosted runners reach the public EKS endpoint, protected by IAM and a namespace-scoped access entry.
