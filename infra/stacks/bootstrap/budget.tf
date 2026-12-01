resource "aws_budgets_budget" "monthly" {
  account_id        = data.aws_caller_identity.current.account_id
  budget_type       = "COST"
  limit_amount      = "100.0"
  limit_unit        = "USD"
  name              = "fitjob-prod-budget"
  time_period_end   = "2087-06-15_00:00"
  time_period_start = "2026-12-01_00:00"
  time_unit         = "MONTHLY"
  metrics           = ["UnblendedCost"]
  billing_view_arn  = null
  filter_expression {
    not {
      dimensions {
        key    = "RECORD_TYPE"
        values = ["Credit", "Refund"]
      }
    }
  }
  notification {
    comparison_operator       = "GREATER_THAN"
    notification_type         = "ACTUAL"
    subscriber_sns_topic_arns = [aws_sns_topic.alerts.arn]
    threshold                 = 100
    threshold_type            = "PERCENTAGE"
  }
  notification {
    comparison_operator       = "GREATER_THAN"
    notification_type         = "ACTUAL"
    subscriber_sns_topic_arns = [aws_sns_topic.alerts.arn]
    threshold                 = 80
    threshold_type            = "PERCENTAGE"
  }
  notification {
    comparison_operator       = "GREATER_THAN"
    notification_type         = "ACTUAL"
    subscriber_sns_topic_arns = [aws_sns_topic.alerts.arn]
    threshold                 = 50
    threshold_type            = "PERCENTAGE"
  }
  notification {
    comparison_operator       = "GREATER_THAN"
    notification_type         = "FORECASTED"
    subscriber_sns_topic_arns = [aws_sns_topic.alerts.arn]
    threshold                 = 100
    threshold_type            = "PERCENTAGE"
  }
  depends_on = [aws_sns_topic_policy.alerts]

}
