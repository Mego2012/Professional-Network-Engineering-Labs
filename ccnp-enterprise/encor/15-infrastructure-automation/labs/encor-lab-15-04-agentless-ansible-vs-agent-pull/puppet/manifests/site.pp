# The same intent as playbooks/02_push_baseline.yml (server part), written for Puppet.
# Puppet describes resources and their desired state; the agent on the node enforces them on every run.
$ntp_server     = '10.0.99.50'
$syslog_server  = '10.0.99.50'
$owner          = 'netops@lab.example.com'
$banner         = "Authorized access only. Baseline owner: ${owner}"

node default {
  file { '/etc/motd':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "${banner}\n",
  }

  file { '/etc/lab-baseline.conf':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => "# Managed by Puppet - manual changes are reverted on the next agent run.\nowner=${owner}\nntp_server=${ntp_server}\nsyslog_server=${syslog_server}\n",
  }
}
