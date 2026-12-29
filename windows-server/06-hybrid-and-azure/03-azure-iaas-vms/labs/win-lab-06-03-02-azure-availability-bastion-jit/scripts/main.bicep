// Lab win-lab-06-03-02-azure-availability-bastion-jit
// Two VMs in an availability set (FD 2 / UD 5), one zonal VM with a Standard public IP and NIC-level NSG (JIT target),
// and an Azure Bastion Developer host. Static review only - not deployed by the authors.

param location string = resourceGroup().location
param adminUsername string = 'labadmin'

@secure()
param adminPassword string

param vmSize string = 'Standard_B2s_v2'
param imageSku string = '2025-datacenter-smalldisk-g2'

@description('Zone for the zonal VM; must be offered for vmSize in the region')
@allowed([
  '1'
  '2'
  '3'
])
param zone string = '1'

param labTag string = 'win-lab-06-03-02'

var tags = {
  lab: labTag
  purpose: 'az-802-training'
}
var avsetVms = [
  'vm-app01'
  'vm-app02'
]

resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: 'vnet-lab'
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
    ]
  }
}

resource avset 'Microsoft.Compute/availabilitySets@2024-03-01' = {
  name: 'avset-app'
  location: location
  tags: tags
  sku: {
    name: 'Aligned'
  }
  properties: {
    platformFaultDomainCount: 2
    platformUpdateDomainCount: 5
  }
}

resource avsetNics 'Microsoft.Network/networkInterfaces@2023-11-01' = [for (name, i) in avsetVms: {
  name: 'nic-${name}'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: vnet.properties.subnets[0].id
          }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: '10.20.1.${11 + i}'
        }
      }
    ]
  }
}]

resource avsetVm 'Microsoft.Compute/virtualMachines@2024-03-01' = [for (name, i) in avsetVms: {
  name: name
  location: location
  tags: tags
  properties: {
    availabilitySet: {
      id: avset.id
    }
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: name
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
        name: 'osdisk-${name}'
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
          id: avsetNics[i].id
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

resource nsgWs03 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-vm-ws03'
  location: location
  tags: tags
  properties: {
    securityRules: []
  }
}

resource pipWs03 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-vm-ws03'
  location: location
  tags: tags
  zones: [
    zone
  ]
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource nicWs03 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-ws03'
  location: location
  tags: tags
  properties: {
    networkSecurityGroup: {
      id: nsgWs03.id
    }
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: vnet.properties.subnets[0].id
          }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: '10.20.1.13'
          publicIPAddress: {
            id: pipWs03.id
          }
        }
      }
    ]
  }
}

resource vmWs03 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-ws03'
  location: location
  tags: tags
  zones: [
    zone
  ]
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: 'vm-ws03'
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
        name: 'osdisk-vm-ws03'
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
          id: nicWs03.id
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

// Bastion Developer: free, shared infrastructure, no AzureBastionSubnet or public IP, one session at a time,
// only in the regions Microsoft lists. If your region is not supported, use the Basic SKU (see the lab README).
resource bastion 'Microsoft.Network/bastionHosts@2023-11-01' = {
  name: 'bas-lab-dev'
  location: location
  tags: tags
  sku: {
    name: 'Developer'
  }
  properties: {
    virtualNetwork: {
      id: vnet.id
    }
  }
}

output ws03PublicIp string = pipWs03.properties.ipAddress
