variable "region" {
  type    = string
  default = "us-east-1"
}

variable "state_passphrase" {
  description = "Passphrase that encrypts the local OpenTofu state (PBKDF2 + AES-GCM). Pass it as TF_VAR_state_passphrase; never store it in a file."
  type        = string
  sensitive   = true
}

variable "ami_id" {
  type        = string
  description = "Ubuntu 26.04 LTS amd64 de Canonical, fijada y con 14 dias o mas"
  default     = "ami-02fffd5f990bcc920"

  validation {
    condition     = can(regex("^ami-[0-9a-f]+$", var.ami_id))
    error_message = "Debe ser un ID de AMI valido."
  }
}
