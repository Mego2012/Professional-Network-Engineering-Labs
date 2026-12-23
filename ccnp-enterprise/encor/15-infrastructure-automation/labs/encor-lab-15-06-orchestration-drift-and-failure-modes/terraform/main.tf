# Optional Task 7: a second tool on the same router. Requires RESTCONF on R1 (see configs/initial/R1.cfg).
# Credentials and URL come from the environment - nothing secret is stored here:
#   export IOSXE_URL=https://10.0.99.11 IOSXE_USERNAME=netadmin
#   read -rsp "Router password: " IOSXE_PASSWORD && export IOSXE_PASSWORD
terraform {
  required_version = ">= 1.5.0"
  required_providers {
    iosxe = {
      source  = "CiscoDevNet/iosxe"
      version = "~> 0.5"
    }
  }
}

provider "iosxe" {}

resource "iosxe_interface_loopback" "service" {
  name              = 200
  description       = "Managed by Terraform - service address"
  ipv4_address      = "10.0.0.200"
  ipv4_address_mask = "255.255.255.255"
}
