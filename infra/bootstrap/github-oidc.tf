# ------------------------------------------------------------------
# github-oidc.tf: lets GitHub Actions run `terraform plan` WITHOUT any
# AWS key stored in GitHub.
#
# How it works: a workflow asks GitHub for a signed token ("I am repo X,
# event Y"), AWS checks the signature against the OIDC provider and the
# conditions in the role's trust policy below, then returns temporary
# credentials valid for one hour.
#
# The role is READ-ONLY: it can plan, never apply.
# ------------------------------------------------------------------

# The OIDC provider for GitHub already exists in this account: another
# project (devops-v2) created and manages it. AWS allows only ONE provider
# per URL, so we READ it instead of creating it. If this stack managed it,
# `terraform destroy` here would break the other project.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# ---------------- Trust policy: WHO may use the role ----------------
data "aws_iam_policy_document" "github_plan_trust" {
  statement {
    sid     = "GitHubActionsThisRepoOnly"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"] # the "exchange a token for credentials" call

    # Trust tokens signed by GitHub (verified through the provider above)
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    # "aud" (audience): the token must have been issued FOR AWS STS.
    # Stops a GitHub token meant for another service from being replayed here.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # "sub" (subject): WHICH repo and WHICH event the token comes from.
    # This repo uses GitHub's IMMUTABLE subject: owner and repo carry their
    # numeric IDs (repo:owner@ID/name@ID:...). IDs are never reused, so a repo
    # re-created under the same name after a rename or delete cannot match.
    # Exact match (StringEquals, no wildcards): only pull requests in this
    # repo, and pushes to main. Every other repo, branch or fork is refused.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "${var.github_oidc_subject_prefix}:pull_request",
        "${var.github_oidc_subject_prefix}:ref:refs/heads/main",
      ]
    }
  }
}

resource "aws_iam_role" "github_plan" {
  name                 = "eks-platform-github-plan"
  description          = "GitHub Actions: read-only terraform plan for ${var.github_repo}"
  assume_role_policy   = data.aws_iam_policy_document.github_plan_trust.json
  max_session_duration = 3600 # credentials expire after 1 hour (the minimum allowed)
}

# ---------------- Permissions: WHAT the role may do ----------------

# AWS-managed read-only policy: Describe/Get/List on all services.
# That is what `terraform plan` needs to compare code with reality.
# It contains no Create/Update/Delete/Put action, so the role cannot change
# anything, and also cannot write the state lock: plans run with -lock=false.
resource "aws_iam_role_policy_attachment" "github_plan_readonly" {
  role       = aws_iam_role.github_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ReadOnlyAccess can read EVERY object in EVERY bucket. The platform and app
# states contain secrets (Slack webhook, Grafana password), and the plan
# workflow only needs the bootstrap and infra states. An explicit Deny always
# wins over an Allow, so this blocks every other object in the state bucket.
data "aws_iam_policy_document" "github_plan_state_scope" {
  statement {
    sid     = "OnlyBootstrapAndInfraState"
    effect  = "Deny"
    actions = ["s3:GetObject", "s3:GetObjectVersion"]
    # NotResource = "every object EXCEPT these two"
    not_resources = [
      "${aws_s3_bucket.tfstate.arn}/bootstrap.tfstate",
      "${aws_s3_bucket.tfstate.arn}/infra/dev.tfstate",
    ]
  }

  # Belt and braces: never read secret stores or decrypt anything.
  statement {
    sid       = "NoSecretValues"
    effect    = "Deny"
    actions   = ["secretsmanager:GetSecretValue", "kms:Decrypt"]
    resources = ["*"]
  }

  # SSM parameters of THIS account only. Public AWS parameters stay readable:
  # the EKS node group looks up the latest AMI in
  # /aws/service/eks/optimized-ami/..., owned by AWS (no account in its ARN).
  statement {
    sid       = "NoOwnSsmParameters"
    effect    = "Deny"
    actions   = ["ssm:GetParameter*"]
    resources = ["arn:aws:ssm:*:${data.aws_caller_identity.current.account_id}:parameter/*"]
  }
}

resource "aws_iam_role_policy" "github_plan_state_scope" {
  name   = "state-scope"
  role   = aws_iam_role.github_plan.id
  policy = data.aws_iam_policy_document.github_plan_state_scope.json
}
