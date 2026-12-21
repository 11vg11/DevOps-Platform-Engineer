# ------------------------------------------------------------------
# variables.tf: the inputs of this stack.
# Real values go in terraform.tfvars (git-ignored); see terraform.tfvars.example.
# ------------------------------------------------------------------
variable "domain" {
  description = "Apex domain whose DNS is served by Route 53 (registered at GoDaddy)."
  type        = string
  default     = "projectomega.shop"
}

variable "budget_limit_usd" {
  description = "Monthly cost budget for the AWS account, in USD."
  type        = number
  default     = 20
}

variable "budget_email" {
  description = "Email address that receives the budget alert. Set it in terraform.tfvars (git-ignored)."
  type        = string
  sensitive   = true # hidden in plan/apply output

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.budget_email))
    error_message = "budget_email must be a valid email address."
  }
}

variable "github_repo" {
  description = "GitHub repository (owner/name) allowed to assume the read-only plan role."
  type        = string
  default     = "11vg11/DevOps-Platform-Engineer"
}

variable "github_oidc_subject_prefix" {
  description = "Start of the OIDC 'sub' claim GitHub issues for this repo (immutable form, with owner and repo IDs). Shown by: curl https://api.github.com/repos/OWNER/REPO/actions/oidc/customization/sub"
  type        = string
  default     = "repo:11vg11@90216282/DevOps-Platform-Engineer@1500833827"
}
