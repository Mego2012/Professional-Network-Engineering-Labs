// proxy.pac - served from http://10.0.100.80/proxy.pac. Internal names and RFC 1918 go DIRECT,
// everything else to the SWG. Same role as the PAC file Secure Access can host for a tenant.
function FindProxyForURL(url, host) {
  if (isPlainHostName(host) || dnsDomainIs(host, ".corp.example.com")) return "DIRECT";
  var ip = dnsResolve(host);
  if (ip && (isInNet(ip, "10.0.0.0", "255.0.0.0") || isInNet(ip, "172.16.0.0", "255.240.0.0") ||
             isInNet(ip, "192.168.0.0", "255.255.0.0"))) return "DIRECT";
  return "PROXY 10.0.10.3:3128";
}
