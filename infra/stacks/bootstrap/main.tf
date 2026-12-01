data "aws_caller_identity" "current" {}

locals {
  bucket_name = "fitjob-prod-tfstate-${data.aws_caller_identity.current.account_id}"
}
