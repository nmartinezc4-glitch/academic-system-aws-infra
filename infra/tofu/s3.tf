data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "deploy" {
  bucket        = "${local.name}-deploy-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "deploy" {
  bucket                  = aws_s3_bucket.deploy.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Excepcion documentada: el bucket solo guarda copias de archivos que ya estan en Git
# (sin secretos ni datos personales), bloquea todo acceso publico y exige TLS.
# Una llave CMK costaria ~1 USD/mes sin reducir ningun riesgo real aqui.
#trivy:ignore:AVD-AWS-0132:exp:2027-06-06
resource "aws_s3_bucket_server_side_encryption_configuration" "deploy" {
  bucket = aws_s3_bucket.deploy.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

data "aws_iam_policy_document" "solo_tls" {
  statement {
    sid       = "SoloTLS"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.deploy.arn, "${aws_s3_bucket.deploy.arn}/*"]
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "deploy" {
  bucket     = aws_s3_bucket.deploy.id
  policy     = data.aws_iam_policy_document.solo_tls.json
  depends_on = [aws_s3_bucket_public_access_block.deploy]
}

output "deploy_bucket" {
  value = aws_s3_bucket.deploy.id
}
