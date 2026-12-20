import {
  to = aws_budgets_budget.alerta_gasto
  id = "${var.account_id}:Alerta-Gasto-Cero"
}

import {
  to = aws_budgets_budget.mensual_5usd
  id = "${var.account_id}:Presupuesto-Mensual-5USD"
}
