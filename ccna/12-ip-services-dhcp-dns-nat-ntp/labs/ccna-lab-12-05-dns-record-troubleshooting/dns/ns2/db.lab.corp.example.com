; lab.corp.example.com - child zone delegated from corp.example.com to NS2
$TTL 300
@       IN  SOA  ns2.corp.example.com. hostmaster.corp.example.com. (
                 2026121501 3600 600 86400 300 )
        IN  NS   ns2.corp.example.com.
app1    IN  A    10.0.100.80
