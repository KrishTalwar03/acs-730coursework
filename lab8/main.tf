terraform {
  required_version = ">= 1.10.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.70" }
  }
}

provider "aws" {
  region = var.region
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "admin_cidr" {
  type        = string
  description = "One IPv4 address authorized to reach SSH. The default is reserved for documentation."
  default     = "192.0.2.10/32"

  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "admin_cidr must be one IPv4 host written as a.b.c.d/32."
  }
}

data "aws_vpc" "default" {
  default = true
}

resource "aws_kms_key" "artifacts" {
  description         = "ACS730 Lab 8 artifact and scratch volume key"
  enable_key_rotation = true
}

# This bucket is reserved for reproducible scanner reports. Versioning would
# retain extra copies of reports that can be regenerated from the same commit.
# Author: Krish Talwar. Date: 2026-12-16.
# tfsec:ignore:aws-s3-enable-versioning
resource "aws_s3_bucket" "artifacts" {
  bucket = "acs730-lab8-ktalwar3-artifacts"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.artifacts.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket                  = aws_s3_bucket.artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_ebs_volume" "scratch" {
  availability_zone = "${var.region}a"
  size              = 1
  encrypted         = true
  kms_key_id        = aws_kms_key.artifacts.arn

  tags = {
    Name = "acs730-lab8-scratch"
  }
}

resource "aws_security_group" "admin" {
  name        = "acs730-lab8-admin"
  description = "ACS730 Lab 8 administrative access"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH from one address"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_cidr]
  }

  egress {
    description = "HTTPS inside the VPC"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [data.aws_vpc.default.cidr_block]
  }
}
