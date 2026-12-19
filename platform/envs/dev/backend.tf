# ------------------------------------------------------------------
# backend.tf: state of layer 2, in its own key.
# Init with: terraform init -backend-config=../../../backend.hcl
# ------------------------------------------------------------------
terraform {
  backend "s3" {
    key          = "platform/dev.tfstate"
    region       = "eu-central-1"
    encrypt      = true
    use_lockfile = true
  }
}
