// Lab win-lab-06-04-02-rras-s2s-vpn-hybrid-dns - Azure side.
// vnet-hub with GatewaySubnet, resolver and private-endpoint subnets; route-based VPN gateway (VpnGw1AZ),
// local network gateway for HQ, IKEv2 connection with an explicit IPsec policy; DNS Private Resolver with ruleset;
// storage account reachable only through a blob private endpoint; vm-az01.
// Static review only - not deployed by the authors.

param location string = resourceGroup().location
param adminUsername string = 'labadmin'

@secure()
param adminPassword string

@description('Pre-shared key for the IKEv2 connection; the same value is entered on EDGE01')
@secure()
param sharedKey string

@description('Public IPv4 address that Azure sees for EDGE01 (your router or NAT address, UDP 500/4500 forwarded)')
param hqPublicIp string

param hqPrefixes array = [
  '10.0.0.0/16'
]
param hqDnsServer string = '10.0.100.10'
param vmSize string = 'Standard_B2s_v2'
param imageSku string = '2025-datacenter-smalldisk-g2'
param labTag string = 'win-lab-06-04-02'

var tags = {
  lab: labTag
  purpose: 'az-802-training'
}
var delegation = [
  {
    name: 'dnsResolvers'
    properties: {
      serviceName: 'Microsoft.Network/dnsResolvers'
    }
  }
]

resource hub 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-hub'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.20.0.0/16'
      ]
    }
    subnets: [
      {
        name: 'snet-servers'
        properties: {
          addressPrefix: '10.20.1.0/24'
          defaultOutboundAccess: true
        }
      }
      {
        name: 'snet-pe'
        properties: {
          addressPrefix: '10.20.2.0/24'
        }
      }
      {
        name: 'snet-dns-in'
        properties: {
          addressPrefix: '10.20.252.0/28'
          delegations: delegation
        }
      }
      {
        name: 'snet-dns-out'
        properties: {
          addressPrefix: '10.20.253.0/28'
          delegations: delegation
        }
      }
      {
        name: 'GatewaySubnet'
        properties: {
          addressPrefix: '10.20.255.0/27'
        }
      }
    ]
  }
}

resource gwPip 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-vgw-hub'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  zones: [
    '1'
    '2'
    '3'
  ]
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource vgw 'Microsoft.Network/virtualNetworkGateways@2023-11-01' = {
  name: 'vgw-hub'
  location: location
  tags: tags
  properties: {
    gatewayType: 'Vpn'
    vpnType: 'RouteBased'
    vpnGatewayGeneration: 'Generation1'
    sku: {
      name: 'VpnGw1AZ'
      tier: 'VpnGw1AZ'
    }
    enableBgp: false
    activeActive: false
    ipConfigurations: [
      {
        name: 'default'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: {
            id: hub.properties.subnets[4].id
          }
          publicIPAddress: {
            id: gwPip.id
          }
        }
      }
    ]
  }
}

resource lng 'Microsoft.Network/localNetworkGateways@2023-11-01' = {
  name: 'lng-hq'
  location: location
  tags: tags
  properties: {
    gatewayIpAddress: hqPublicIp
    localNetworkAddressSpace: {
      addressPrefixes: hqPrefixes
    }
  }
}

resource cn 'Microsoft.Network/connections@2023-11-01' = {
  name: 'cn-hq'
  location: location
  tags: tags
  properties: {
    connectionType: 'IPsec'
    connectionProtocol: 'IKEv2'
    virtualNetworkGateway1: {
      id: vgw.id
      properties: {}
    }
    localNetworkGateway2: {
      id: lng.id
      properties: {}
    }
    sharedKey: sharedKey
    usePolicyBasedTrafficSelectors: false
    ipsecPolicies: [
      {
        ikeEncryption: 'AES256'
        ikeIntegrity: 'SHA256'
        dhGroup: 'DHGroup14'
        ipsecEncryption: 'AES256'
        ipsecIntegrity: 'SHA256'
        pfsGroup: 'None'
        saLifeTimeSeconds: 27000
        saDataSizeKilobytes: 102400000
      }
    ]
  }
}

resource resolver 'Microsoft.Network/dnsResolvers@2022-07-01' = {
  name: 'dnspr-hub'
  location: location
  tags: tags
  properties: {
    virtualNetwork: {
      id: hub.id
    }
  }
}

resource inEp 'Microsoft.Network/dnsResolvers/inboundEndpoints@2022-07-01' = {
  parent: resolver
  name: 'in-hub'
  location: location
  properties: {
    ipConfigurations: [
      {
        subnet: {
          id: hub.properties.subnets[2].id
        }
        privateIpAllocationMethod: 'Static'
        privateIpAddress: '10.20.252.4'
      }
    ]
  }
}

resource outEp 'Microsoft.Network/dnsResolvers/outboundEndpoints@2022-07-01' = {
  parent: resolver
  name: 'out-hub'
  location: location
  properties: {
    subnet: {
      id: hub.properties.subnets[3].id
    }
  }
}

resource ruleset 'Microsoft.Network/dnsForwardingRulesets@2022-07-01' = {
  name: 'rs-hub'
  location: location
  tags: tags
  properties: {
    dnsResolverOutboundEndpoints: [
      {
        id: outEp.id
      }
    ]
  }
}

resource ruleCorp 'Microsoft.Network/dnsForwardingRulesets/forwardingRules@2022-07-01' = {
  parent: ruleset
  name: 'corp'
  properties: {
    domainName: 'corp.example.com.'
    forwardingRuleState: 'Enabled'
    targetDnsServers: [
      {
        ipAddress: hqDnsServer
        port: 53
      }
    ]
  }
}

resource rulesetLink 'Microsoft.Network/dnsForwardingRulesets/virtualNetworkLinks@2022-07-01' = {
  parent: ruleset
  name: 'link-hub'
  properties: {
    virtualNetwork: {
      id: hub.id
    }
  }
}

resource pzAzure 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: 'azure.corp.example.com'
  location: 'global'
  tags: tags
}

resource pzAzureLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = {
  parent: pzAzure
  name: 'link-hub'
  location: 'global'
  properties: {
    registrationEnabled: true
    virtualNetwork: {
      id: hub.id
    }
  }
}

resource st 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'stlab${uniqueString(resourceGroup().id)}'
  location: location
  tags: tags
  kind: 'StorageV2'
  sku: {
    name: 'Standard_LRS'
  }
  properties: {
    publicNetworkAccess: 'Disabled'
    allowBlobPublicAccess: false
    minimumTlsVersion: 'TLS1_2'
  }
}

resource pe 'Microsoft.Network/privateEndpoints@2023-11-01' = {
  name: 'pe-${st.name}-blob'
  location: location
  tags: tags
  properties: {
    subnet: {
      id: hub.properties.subnets[1].id
    }
    privateLinkServiceConnections: [
      {
        name: 'blob'
        properties: {
          privateLinkServiceId: st.id
          groupIds: [
            'blob'
          ]
        }
      }
    ]
  }
}

resource pzBlob 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: 'privatelink.blob.${environment().suffixes.storage}'
  location: 'global'
  tags: tags
}

resource pzBlobLink 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = {
  parent: pzBlob
  name: 'link-hub'
  location: 'global'
  properties: {
    registrationEnabled: false
    virtualNetwork: {
      id: hub.id
    }
  }
}

resource peZoneGroup 'Microsoft.Network/privateEndpoints/privateDnsZoneGroups@2023-11-01' = {
  parent: pe
  name: 'default'
  properties: {
    privateDnsZoneConfigs: [
      {
        name: 'blob'
        properties: {
          privateDnsZoneId: pzBlob.id
        }
      }
    ]
  }
}

resource nicAz 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-az01'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: hub.properties.subnets[0].id
          }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: '10.20.1.10'
        }
      }
    ]
  }
}

resource vmAz 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-az01'
  location: location
  tags: tags
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: 'vm-az01'
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: {
        publisher: 'MicrosoftWindowsServer'
        offer: 'WindowsServer'
        sku: imageSku
        version: 'latest'
      }
      osDisk: {
        name: 'osdisk-vm-az01'
        createOption: 'FromImage'
        deleteOption: 'Delete'
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
      }
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nicAz.id
          properties: {
            deleteOption: 'Delete'
          }
        }
      ]
    }
    securityProfile: {
      securityType: 'TrustedLaunch'
      uefiSettings: {
        secureBootEnabled: true
        vTpmEnabled: true
      }
    }
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
      }
    }
  }
}

output vpnGatewayPublicIp string = gwPip.properties.ipAddress
output storageAccount string = st.name
