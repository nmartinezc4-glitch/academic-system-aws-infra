terraform {
  encryption {
    key_provider "pbkdf2" "estado" {
      passphrase = var.state_passphrase
    }
    method "aes_gcm" "estado" {
      keys = key_provider.pbkdf2.estado
    }
    state {
      method   = method.aes_gcm.estado
      enforced = true
    }
    plan {
      method   = method.aes_gcm.estado
      enforced = true
    }
  }
}
