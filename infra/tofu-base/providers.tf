provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "sistema-academico"
      ManagedBy = "opentofu"
      Layer     = "base"
    }
  }
}
