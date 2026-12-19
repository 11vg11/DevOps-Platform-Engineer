# ------------------------------------------------------------------
# budget.tf: monthly cost alarm for the whole AWS account.
# It only WARNS by email; it never stops or deletes anything.
# The real protection is: terraform destroy when you stop working.
# ------------------------------------------------------------------
resource "aws_budgets_budget" "monthly" {
  name         = "eks-platform-monthly"
  budget_type  = "COST"                         # track money (not usage or Savings Plans)
  limit_amount = tostring(var.budget_limit_usd) # the API expects text, e.g. "20"
  limit_unit   = "USD"
  time_unit    = "MONTHLY" # resets on the 1st of every month

  # Email when ACTUAL spending passes 80% of the limit ($16 of $20)
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }
}
