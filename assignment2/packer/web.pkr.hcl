packer {
  required_plugins {
    amazon = {
      source  = "github.com/hashicorp/amazon"
      version = "1.3.9"
    }
    ansible = {
      source  = "github.com/hashicorp/ansible"
      version = "1.1.3"
    }
  }
}

variable "source_ami" {
  type = string
}

variable "security_group_id" {
  type = string
}

variable "subnet_id" {
  type = string
}

source "amazon-ebs" "web" {
  region                      = "us-east-1"
  subnet_id                   = var.subnet_id
  associate_public_ip_address = true
  ssh_clear_authorized_keys   = true
  instance_type               = "t3.micro"
  ssh_username                = "ec2-user"
  ssh_interface               = "session_manager"
  iam_instance_profile        = "LabInstanceProfile"
  security_group_id           = var.security_group_id
  ami_name                    = "acs730-assignment2-${formatdate("YYYYMMDD-hhmmss", timestamp())}"

  source_ami = var.source_ami

  tags = {
    Course     = "ACS730"
    Assignment = "assignment2"
    Role       = "assignment2-golden"
  }
}

build {
  sources = ["source.amazon-ebs.web"]

  provisioner "shell" {
    inline = [
      "sudo dnf install -y python3.11-pip",
      "python3.11 -m venv /tmp/assignment2-ansible",
      "/tmp/assignment2-ansible/bin/pip install 'ansible-core==2.16.*'"
    ]
  }

  provisioner "ansible-local" {
    clean_staging_directory = true
    playbook_file           = "${path.root}/../ansible/site.yml"
    role_paths              = ["${path.root}/../ansible/roles/webserver"]
    command                 = "/tmp/assignment2-ansible/bin/ansible-playbook"
    extra_arguments         = ["--connection=local"]
  }

  provisioner "shell" {
    inline = [
      "curl --fail --silent --show-error http://localhost/",
      "rm -rf /tmp/assignment2-ansible"
    ]
  }

  post-processor "manifest" {
    output = "packer-manifest.json"
  }
}
