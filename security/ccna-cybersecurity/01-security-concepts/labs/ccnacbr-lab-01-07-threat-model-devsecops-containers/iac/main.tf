# Lab 01-07: cloud deployment of invoice-api exports (deliberately misconfigured, never applied).
# The IaC scan (trivy config / checkov) must flag these before anything reaches a cloud account.
terraform {
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
  }
}

resource "aws_s3_bucket" "exports" {
  bucket = "lab-invoice-exports-example"
}

# Public read: anyone on the Internet can list and download exported invoices.
resource "aws_s3_bucket_acl" "exports" {
  bucket = aws_s3_bucket.exports.id
  acl    = "public-read"
}

# SSH open to the whole Internet on the build host.
resource "aws_security_group" "build" {
  name = "lab-build-host"
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
