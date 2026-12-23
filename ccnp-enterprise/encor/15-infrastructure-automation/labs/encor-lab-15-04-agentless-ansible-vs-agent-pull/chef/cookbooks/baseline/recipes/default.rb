# The same intent as a Chef Infra recipe (Ruby DSL). Read-only comparison material;
# optional run from chef/: cinc-client --local-mode --override-runlist 'recipe[baseline]' (see README Task 6).
ntp_server    = '10.0.99.50'
syslog_server = '10.0.99.50'
owner         = 'netops@lab.example.com'
banner        = "Authorized access only. Baseline owner: #{owner}"

file '/etc/motd' do
  content "#{banner}\n"
  owner 'root'
  group 'root'
  mode '0644'
end

file '/etc/lab-baseline.conf' do
  content "# Managed by Chef - manual changes are reverted on the next chef-client run.\n" \
          "owner=#{owner}\nntp_server=#{ntp_server}\nsyslog_server=#{syslog_server}\n"
  owner 'root'
  group 'root'
  mode '0644'
end
