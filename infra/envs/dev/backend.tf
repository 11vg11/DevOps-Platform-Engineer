# ------------------------------------------------------------------
# backend.tf: layer 1 state lives in the bootstrap bucket.
# Bucket name comes from the git-ignored backend.hcl at the repo root:
#   terraform init -backend-config=../../../backend.hcl
# ------------------------------------------------------------------
terraform {
  backend "s3" {
    key          = "infra/dev.tfstate" # one key per layer: layers never overwrite each other
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true
  }
}
