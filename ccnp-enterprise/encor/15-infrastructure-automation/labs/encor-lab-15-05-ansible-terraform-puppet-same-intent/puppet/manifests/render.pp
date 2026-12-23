# Same intent as ansible/render.yml, written in the Puppet language. Run from the lab directory:
#   FACTER_lab_dir="$PWD" puppet apply --hiera_config=puppet/hiera.yaml puppet/manifests/render.pp
$lab_dir = $facts['lab_dir']
if $lab_dir == undef {
  fail('Set FACTER_lab_dir to the lab directory before running puppet apply.')
}
$build = "${lab_dir}/build/puppet"

file { ["${lab_dir}/build", $build]:
  ensure => directory,
  mode   => '0755',
}

lookup('routers').each |Hash $r| {
  file { "${build}/${r['name']}.cfg":
    ensure  => file,
    mode    => '0644',
    content => epp("${lab_dir}/puppet/templates/router.cfg.epp", {
      'site'          => lookup('site'),
      'ntp_server'    => lookup('ntp_server'),
      'syslog_server' => lookup('syslog_server'),
      'r'             => $r,
    }),
  }
}
