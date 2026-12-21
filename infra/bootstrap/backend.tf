# ------------------------------------------------------------------
# backend.tf: where Terraform keeps this stack's state.
#
# Bootstrap starts with LOCAL state (the bucket does not exist yet).
# After the first apply, the state is moved into the bucket it created:
#   terraform init -backend-config=../../backend.hcl -migrate-state
#
# Partial configuration: the bucket name contains the AWS account ID,
# so it lives in the git-ignored backend.hcl, not in this file.
# Backend blocks cannot use variables: every value here is a literal.
# ------------------------------------------------------------------
terraform {
  backend "s3" {
    key          = "bootstrap.tfstate" # path of the state file inside the bucket
    region       = "eu-central-1"
    encrypt      = true # encrypt the state object (on top of the bucket default)
    use_lockfile = true # native S3 locking: a second apply waits instead of corrupting state
  }
}
