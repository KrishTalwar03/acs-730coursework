terraform {
  required_version = "~> 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
  }
  backend "s3" {}
}

variable "region" {
  type    = string
  default = "us-east-1"
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Course     = "ACS730"
      Assignment = "assignment2"
    }
  }
}

data "aws_vpc" "default" {
  default = true
}

data "aws_ssm_parameter" "base_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_security_group" "web" {
  name        = "acs730-assignment2-web"
  description = "Assignment 2 web traffic and outbound Session Manager"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web" {
  count                       = 2
  ami                         = data.aws_ssm_parameter.base_ami.value
  instance_type               = "t3.micro"
  associate_public_ip_address = true
  iam_instance_profile        = "LabInstanceProfile"
  vpc_security_group_ids      = [aws_security_group.web.id]

  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "acs730-assignment2-web-${count.index + 1}"
    Role = "assignment2-converge"
  }
}

output "security_group_id" {
  value = aws_security_group.web.id
}

output "source_ami" {
  value     = data.aws_ssm_parameter.base_ami.value
  sensitive = true
}

output "subnet_id" {
  value = aws_instance.web[0].subnet_id
}
