# Lab 17-04 - Terraform plan/apply/state workflow without any provider download.
# terraform_data is built into Terraform (1.4+), so `terraform init` needs no registry access.
# It models the desired configuration of each router as data; it does NOT log in to the routers.
# Pushing to devices is Ansible's job in this lab (ansible/standard.yml).

terraform {
  required_version = ">= 1.5.0"
}

variable "ntp_server" {
  description = "NTP server from OPS-STD-04"
  type        = string
  default     = "10.0.99.123"
}

variable "syslog_host" {
  description = "Syslog destination from OPS-STD-04"
  type        = string
  default     = "10.0.99.100"
}

locals {
  devices = {
    R1 = { mgmt_ip = "10.0.99.11", location = "HQ rack 1" }
    R2 = { mgmt_ip = "10.0.99.12", location = "HQ rack 2" }
    R3 = { mgmt_ip = "10.0.99.13", location = "HQ rack 3" }
  }
}

resource "terraform_data" "router_standard" {
  for_each = local.devices

  input = templatefile("${path.module}/router.tftpl", {
    hostname    = each.key
    location    = each.value.location
    ntp_server  = var.ntp_server
    syslog_host = var.syslog_host
  })
}

output "rendered" {
  description = "Desired configuration lines per router, as stored in the Terraform state"
  value       = { for name, r in terraform_data.router_standard : name => r.output }
}
