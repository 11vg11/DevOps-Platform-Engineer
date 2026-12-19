# ------------------------------------------------------------------
# backend.tf: state of layer 3, in its own key.
# Init with: terraform init -backend-config=../../../backend.hcl
# ------------------------------------------------------------------
terraform {
  backend "s3" {
    key          = "apps/app-api/dev.tfstate"
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true
  }
}
