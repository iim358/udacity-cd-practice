terraform {
  required_version = ">= 1.4"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "prefix" {
  type = string
}

resource "aws_s3_bucket" "blue" {
  bucket        = "${var.prefix}-blue"
  force_destroy = true
}

resource "aws_s3_bucket" "green" {
  bucket        = "${var.prefix}-green"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "blue" {
  bucket                  = aws_s3_bucket.blue.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_public_access_block" "green" {
  bucket                  = aws_s3_bucket.green.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "blue_bucket" {
  value = aws_s3_bucket.blue.id
}

output "green_bucket" {
  value = aws_s3_bucket.green.id
}
