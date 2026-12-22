; corp.example.com - CHG-1205 as delivered by the change author (contains the faults behind the tickets)
$TTL 300
@           IN  SOA   ns1.corp.example.com. hostmaster.corp.example.com. (
                      2026121501 ; serial
                      3600       ; refresh
                      600        ; retry
                      86400      ; expire
                      300 )      ; negative-caching TTL
            IN  NS    ns1.corp.example.com.
            IN  NS    ns2.corp.example.com.
            IN  MX    10 mx1.corp.example.com.
            IN  MX    20 mail.corp.example.com.

ns1         IN  A     10.0.100.53
ns1         IN  AAAA  2001:db8:0:100::53
ns2         IN  A     10.0.100.45
srv1        IN  A     10.0.100.80
srv1        IN  AAAA  2001:db8:0:100::80
portal      IN  A     10.0.100.81
portal      IN  AAAA  2001:db8:0:100::18
mail        IN  A     10.0.100.25
mxl         IN  A     10.0.100.26
r1          IN  A     10.0.10.1

www         IN  CNAME srv1.corp.example.com.
intranet    IN  CNAME www.corp.example.com

; delegation of the lab subdomain to NS2
lab         IN  NS    ns2.corp.example.com.
