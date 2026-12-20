variable "region" {
  type    = string
  default = "us-east-1"
}

variable "state_passphrase" {
  description = "Passphrase that encrypts the local OpenTofu state (PBKDF2 + AES-GCM). Pass it as TF_VAR_state_passphrase; never store it in a file."
  type        = string
  sensitive   = true
}

variable "account_id" {
  description = "12-digit AWS account ID that owns the budgets."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.account_id))
    error_message = "Debe ser un numero de cuenta de 12 digitos."
  }
}

variable "alert_emails" {
  description = "Email addresses subscribed to the budget alerts."
  type        = list(string)
  sensitive   = true
}
