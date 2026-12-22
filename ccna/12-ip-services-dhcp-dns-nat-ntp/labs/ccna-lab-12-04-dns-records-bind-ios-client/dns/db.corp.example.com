; corp.example.com - forward zone for ccna-lab-12-04 (example.com is reserved by RFC 2606)
$TTL 300
@           IN  SOA   ns1.corp.example.com. hostmaster.corp.example.com. (
                      2026120401 ; serial YYYYMMDDnn - increment on every change
                      3600       ; refresh
                      600        ; retry
                      86400      ; expire
                      300 )      ; negative-caching TTL
            IN  NS    ns1.corp.example.com.
            IN  MX    10 mail.corp.example.com.

ns1         IN  A     10.0.100.53
ns1         IN  AAAA  2001:db8:0:100::53
srv1        IN  A     10.0.100.80
srv1        IN  AAAA  2001:db8:0:100::80
mail        IN  A     10.0.100.25
mail        IN  AAAA  2001:db8:0:100::25
r1          IN  A     10.0.10.1

www         IN  CNAME srv1.corp.example.com.
intranet    IN  CNAME www.corp.example.com.
