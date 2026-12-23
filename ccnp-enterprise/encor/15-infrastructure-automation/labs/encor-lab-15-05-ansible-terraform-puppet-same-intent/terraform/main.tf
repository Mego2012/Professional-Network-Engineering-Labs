# Same intent as ansible/render.yml, written in HCL. No device is contacted: the hashicorp/local provider
# manages files, which is enough to observe plan/apply, state, drift and deletion.
locals {
  intent  = yamldecode(file("${path.module}/../data/routers.yml"))
  routers = { for r in local.intent.routers : r.name => r }
}

resource "local_file" "router" {
  for_each = local.routers

  filename        = "${path.module}/../build/terraform/${each.key}.cfg"
  file_permission = "0644"
  content = templatefile("${path.module}/templates/router.cfg.tftpl", {
    site          = local.intent.site
    ntp_server    = local.intent.ntp_server
    syslog_server = local.intent.syslog_server
    r             = each.value
  })
}

output "rendered_files" {
  description = "SHA-256 of every rendered file, keyed by router name"
  value       = { for name, f in local_file.router : name => f.content_sha256 }
}
