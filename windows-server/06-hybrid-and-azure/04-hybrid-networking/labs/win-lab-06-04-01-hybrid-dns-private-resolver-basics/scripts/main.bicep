// Lab win-lab-06-04-01-hybrid-dns-private-resolver-basics - baseline.
// vnet-hub (Azure side) and vnet-onprem (simulated on-premises HQ, custom DNS = DC01) joined by VNet peering,
// DC01 (DNS server for corp.example.com) and vm-az01, private zone azure.corp.example.com with auto-registration
// for vnet-hub only. The DNS Private Resolver is built by the learner with New-LabPrivateResolver.ps1.
// Static review only - not deployed by the authors.

param location string = resourceGroup().location
param adminUsername string = 'labadmin'

@secure()
param adminPassword string

param vmSize string = 'Standard_B2s_v2'
param imageSku string = '2025-datacenter-smalldisk-g2'
param labTag string = 'win-lab-06-04-01'

var tags = {
  lab: labTag
  purpose: 'az-802-training'
}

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
        name: 'snet-dns-in'
        properties: {
          addressPrefix: '10.20.252.0/28'
          delegations: [
            {
              name: 'dnsResolvers'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
      {
        name: 'snet-dns-out'
        properties: {
          addressPrefix: '10.20.253.0/28'
          delegations: [
            {
              name: 'dnsResolvers'
              properties: {
                serviceName: 'Microsoft.Network/dnsResolvers'
              }
            }
          ]
        }
      }
    ]
  }
}

// Simulated on-premises network: its VMs use DC01 as DNS, it is NOT linked to any private zone or ruleset.
resource onprem 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-onprem'
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [
        '10.0.0.0/16'
      ]
    }
    dhcpOptions: {
      dnsServers: [
        '10.0.100.10'
      ]
    }
    subnets: [
      {
        name: 'snet-hq-servers'
        properties: {
          addressPrefix: '10.0.100.0/24'
          defaultOutboundAccess: true
        }
      }
    ]
  }
}

resource hubToOnprem 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = {
  parent: hub
  name: 'peer-hub-to-onprem'
  properties: {
    remoteVirtualNetwork: {
      id: onprem.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
  }
}

resource onpremToHub 'Microsoft.Network/virtualNetworks/virtualNetworkPeerings@2023-11-01' = {
  parent: onprem
  name: 'peer-onprem-to-hub'
  properties: {
    remoteVirtualNetwork: {
      id: hub.id
    }
    allowVirtualNetworkAccess: true
    allowForwardedTraffic: true
  }
}

resource zone 'Microsoft.Network/privateDnsZones@2020-06-01' = {
  name: 'azure.corp.example.com'
  location: 'global'
  tags: tags
}

resource zoneLinkHub 'Microsoft.Network/privateDnsZones/virtualNetworkLinks@2020-06-01' = {
  parent: zone
  name: 'link-hub'
  location: 'global'
  tags: tags
  properties: {
    registrationEnabled: true
    virtualNetwork: {
      id: hub.id
    }
  }
}

var vms = [
  {
    name: 'DC01'
    subnetId: onprem.properties.subnets[0].id
    ip: '10.0.100.10'
  }
  {
    name: 'vm-az01'
    subnetId: hub.properties.subnets[0].id
    ip: '10.20.1.10'
  }
]

resource nics 'Microsoft.Network/networkInterfaces@2023-11-01' = [for v in vms: {
  name: 'nic-${toLower(v.name)}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: v.subnetId
          }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: v.ip
        }
      }
    ]
  }
}]

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = [for (v, i) in vms: {
  name: v.name
  location: location
  tags: tags
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: v.name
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
        name: 'osdisk-${toLower(v.name)}'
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
          id: nics[i].id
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
}]
