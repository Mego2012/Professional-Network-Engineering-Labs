# DNS configuration consumed by Set-AcademyDnsConfiguration.ps1
# Data only (loaded with Import-PowerShellDataFile). Addresses follow docs/conventions/ADDRESSING-STANDARD.md.
@{
    DnsServer           = 'DC01'

    # Server-level forwarders (RFC 5737 documentation addresses stand in for the ISP resolvers).
    Forwarders          = @('192.0.2.53', '198.51.100.53')

    PrimaryZones        = @(
        @{ Name = 'corp.example.com'; ReplicationScope = 'Forest'; DynamicUpdate = 'Secure' }
    )

    ReverseZones        = @(
        @{ NetworkId = '10.0.100.0/24'; ReplicationScope = 'Forest'; DynamicUpdate = 'Secure' }
        @{ NetworkId = '10.0.10.0/24'; ReplicationScope = 'Forest'; DynamicUpdate = 'Secure' }
    )

    ConditionalForwarders = @(
        @{ Name = 'partner.example.net'; MasterServers = @('10.9.100.10'); ReplicationScope = 'Forest' }
    )

    ARecords            = @(
        @{ Zone = 'corp.example.com'; Name = 'srv01'; IPv4Address = '10.0.100.20'; CreatePtr = $true }
        @{ Zone = 'corp.example.com'; Name = 'srv02'; IPv4Address = '10.0.100.21'; CreatePtr = $true }
        @{ Zone = 'corp.example.com'; Name = 'web'; IPv4Address = '10.0.100.20'; CreatePtr = $false }
        @{ Zone = 'corp.example.com'; Name = 'wec01'; IPv4Address = '10.0.100.40'; CreatePtr = $true }
    )

    CNameRecords        = @(
        @{ Zone = 'corp.example.com'; Name = 'intranet'; HostNameAlias = 'web.corp.example.com' }
        @{ Zone = 'corp.example.com'; Name = 'pki'; HostNameAlias = 'ca-iss01.corp.example.com' }
    )

    # Scavenging: no-refresh + refresh intervals in days.
    Scavenging          = @{ Enabled = $true; NoRefreshDays = 7; RefreshDays = 7; ScavengingIntervalDays = 7 }
}
