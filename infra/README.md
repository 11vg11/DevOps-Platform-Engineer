# infra: layer 0 (bootstrap) and layer 1 (AWS foundation)

Network, EKS cluster on 2 Spot nodes, TLS certificate. Covers assignment task **1** and the AWS side
of task **5**. Deploy steps: [main README, section 5](../README.md#5-deploy).

```text
infra/
+-- bootstrap/          Layer 0, run once: S3 state bucket, Route 53 hosted zone, $20 budget
+-- modules/
|   +-- network/        terraform-aws-modules/vpc: 2 AZs, private /19 + public /24 subnets, 1 NAT
|   +-- eks/            terraform-aws-modules/eks v21: cluster, add-ons, Spot node group (2 nodes)
|   +-- dns/            ACM certificate (apex + wildcard) and its DNS validation records
+-- envs/
    +-- dev/            Layer 1 root: calls network -> eks, and dns. State key: infra/dev.tfstate
```

| Component | Details |
|---|---|
| State bucket | Versioned, encrypted, public access blocked, TLS-only policy, native S3 locking |
| Hosted zone | `projectomega.shop`, kept in bootstrap so its nameservers never change |
| VPC | `10.0.0.0/16`: private `10.0.0.0/19` and `10.0.32.0/19` (nodes, pods), public `10.0.64.0/24` and `10.0.65.0/24` (ALB, NAT) |
| EKS | Kubernetes 1.37, API public only from `admin_cidrs` plus private access, creator gets admin through an access entry |
| Add-ons | `vpc-cni` and `eks-pod-identity-agent` before nodes, then `kube-proxy` and `coredns` |
| Nodes | Managed node group `spot`: 2 × `t3.medium` / `t3a.medium`, `SPOT`, Amazon Linux 2023 |
| Certificate | ACM, DNS-validated, used by the ALB |

Outputs (`cluster_name`, `vpc_id`, `certificate_arn`, `zone_arn`, …) are read by layers 2 and 3
through `terraform_remote_state`.
