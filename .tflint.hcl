# tflint: finds problems terraform validate does not (unused declarations,
# missing descriptions/types, invalid AWS instance types, deprecated syntax, ...).
config {
  call_module_type = "local" # also inspect our own modules when a root calls them
}

plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
