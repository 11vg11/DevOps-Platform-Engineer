# ------------------------------------------------------------------
# state.tf: remote state storage used by every Terraform root in this repo.
# Never destroyed during the project: only when it is completely finished.
# ------------------------------------------------------------------

# A "data source" READS information from AWS (it creates nothing).
# Here: who am I? -> gives us the 12-digit AWS account ID.
data "aws_caller_identity" "current" {}

# The bucket itself.
# S3 bucket names are GLOBAL (unique across all AWS customers),
# so we add the account ID to make the name unique.
resource "aws_s3_bucket" "tfstate" {
  bucket = "tfstate-eks-platform-${data.aws_caller_identity.current.account_id}"
}

# Protection 1: versioning.
# Every write keeps the previous copy, so a broken or deleted state can be restored.
resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Protection 2: encryption at rest.
# State can contain secrets (passwords, webhook URLs), so every object is encrypted.
resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # SSE-S3: AWS-managed keys, no extra cost
    }
  }
}

# Protection 3: block all public access.
# Even a wrong policy or ACL later can never make this bucket public.
resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Protection 4: encryption in transit.
# A bucket policy that DENIES every request not made over HTTPS (TLS).
# The policy document is written in HCL and converted to JSON by Terraform.
data "aws_iam_policy_document" "tfstate_tls_only" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"   # Deny always wins over any Allow
    actions = ["s3:*"] # ... for every S3 action
    resources = [
      aws_s3_bucket.tfstate.arn,        # ... on the bucket itself
      "${aws_s3_bucket.tfstate.arn}/*", # ... and on every object in it
    ]

    principals { # ... for everyone
      type        = "*"
      identifiers = ["*"]
    }

    condition { # ... BUT only when the request is not over TLS
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id
  policy = data.aws_iam_policy_document.tfstate_tls_only.json

  # Apply the public-access block first, so the bucket is never briefly exposed
  depends_on = [aws_s3_bucket_public_access_block.tfstate]
}
