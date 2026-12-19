# infra: layer 1, AWS foundation

Network, EKS cluster on 2 Spot nodes, TLS certificate. Covers assignment task **1** and the AWS side of task **5**.

```text
infra/
+-- bootstrap/          Run once (local state first): S3 state bucket, Route 53 hosted zone, budget
+-- modules/            Thin wrappers around the public modules: only the inputs we use
|   +-- network/        terraform-aws-modules/vpc: 2 AZs, private + public subnets, 1 NAT
|   +-- eks/            terraform-aws-modules/eks: cluster, addons, Spot node group (2 nodes)
|   +-- dns/            ACM certificate + DNS validation records
+-- envs/
    +-- dev/            The root you apply: backend, providers, calls network -> eks -> dns
                        state key: infra/dev.tfstate
```

Each module folder holds `main.tf`, `variables.tf` and `outputs.tf`.

| Component | Status |
| --- | --- |
| Bootstrap: state bucket, hosted zone, budget | 🔨 in progress |
| Network | ✅ module written (not applied yet) |
| EKS + 2 × Spot | ⏳ |
| ACM certificate | ⏳ |
