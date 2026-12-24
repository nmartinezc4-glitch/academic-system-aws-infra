resource "aws_budgets_budget" "alerta_gasto" {
  name             = "Alerta-Gasto-Cero"
  budget_type      = "COST"
  time_unit        = "MONTHLY"
  limit_amount     = "1.0"
  limit_unit       = "USD"
  billing_view_arn = "arn:aws:billing::${var.account_id}:billingview/primary"

  cost_types {
    include_credit             = true
    include_discount           = true
    include_other_subscription = true
    include_recurring          = true
    include_refund             = true
    include_subscription       = true
    include_support            = true
    include_tax                = true
    include_upfront            = true
    use_amortized              = false
    use_blended                = false
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    notification_type          = "ACTUAL"
    threshold                  = 0.01
    threshold_type             = "ABSOLUTE_VALUE"
    subscriber_email_addresses = var.alert_emails
  }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_budgets_budget" "mensual_5usd" {
  name         = "Presupuesto-Mensual-5USD"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = "5.0"
  limit_unit   = "USD"

  dynamic "notification" {
    for_each = [50, 80, 100]
    content {
      comparison_operator        = "GREATER_THAN"
      notification_type          = "ACTUAL"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      subscriber_email_addresses = var.alert_emails
    }
  }

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [metrics]
  }
}

resource "aws_budgets_budget" "sin_creditos_3usd" {
  name             = "Presupuesto-Sin-Creditos-3USD"
  budget_type      = "COST"
  time_unit        = "MONTHLY"
  limit_amount     = "3.0"
  limit_unit       = "USD"
  billing_view_arn = "arn:aws:billing::${var.account_id}:billingview/primary"

  cost_types {
    include_credit             = false
    include_discount           = true
    include_other_subscription = true
    include_recurring          = true
    include_refund             = true
    include_subscription       = true
    include_support            = true
    include_tax                = true
    include_upfront            = true
    use_amortized              = false
    use_blended                = false
  }

  dynamic "notification" {
    for_each = [80, 100]
    content {
      comparison_operator        = "GREATER_THAN"
      notification_type          = "ACTUAL"
      threshold                  = notification.value
      threshold_type             = "PERCENTAGE"
      subscriber_email_addresses = var.alert_emails
    }
  }

  lifecycle {
    prevent_destroy = true
  }
}
