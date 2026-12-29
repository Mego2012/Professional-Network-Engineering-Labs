// Lab win-lab-06-03-04-azure-vm-network-secure-access
// Three subnets (web, mgmt, AzureBastionSubnet), NSG with application security groups, two VMs without public IPs,
// and Azure Bastion Standard with native-client tunneling, IP-based connection and file copy.
// Static review only - not deployed by the authors.

param location string = resourceGroup().location
param adminUsername string = 'labadmin'

@secure()
param adminPassword string

@description('Size for vm-web01: needs 2 NICs and accelerated networking support')
param webSize string = 'Standard_D2s_v5'
param appSize string = 'Standard_B2s_v2'
param imageSku string = '2025-datacenter-smalldisk-g2'
param labTag string = 'win-lab-06-03-04'

var tags = {
  lab: labTag
  purpose: 'az-802-training'
}

resource asgWeb 'Microsoft.Network/applicationSecurityGroups@2023-11-01' = {
  name: 'asg-web'
  location: location
  tags: tags
}

resource asgApp 'Microsoft.Network/applicationSecurityGroups@2023-11-01' = {
  name: 'asg-app'
  location: location
  tags: tags
}

resource nsgWeb 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-snet-web'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Allow-Web-To-App-8080'
        properties: {
          priority: 200
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceApplicationSecurityGroups: [
            {
              id: asgWeb.id
            }
          ]
          sourcePortRange: '*'
          destinationApplicationSecurityGroups: [
            {
              id: asgApp.id
            }
          ]
          destinationPortRange: '8080'
        }
      }
      {
        name: 'Allow-Bastion-RDP'
        properties: {
          priority: 300
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: '10.20.250.0/26'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '3389'
        }
      }
      {
        name: 'Deny-VNet-To-App'
        properties: {
          priority: 4000
          direction: 'Inbound'
          access: 'Deny'
          protocol: '*'
          sourceAddressPrefix: 'VirtualNetwork'
          sourcePortRange: '*'
          destinationApplicationSecurityGroups: [
            {
              id: asgApp.id
            }
          ]
          destinationPortRange: '*'
        }
      }
    ]
  }
}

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
        name: 'snet-web'
        properties: {
          addressPrefix: '10.20.1.0/24'
          networkSecurityGroup: {
            id: nsgWeb.id
          }
          defaultOutboundAccess: true
        }
      }
      {
        name: 'snet-mgmt'
        properties: {
          addressPrefix: '10.20.4.0/24'
          defaultOutboundAccess: true
        }
      }
      {
        name: 'AzureBastionSubnet'
        properties: {
          addressPrefix: '10.20.250.0/26'
        }
      }
    ]
  }
}

resource nicWeb 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-web01'
  location: location
  tags: tags
  properties: {
    enableAcceleratedNetworking: false
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          primary: true
          subnet: {
            id: vnet.properties.subnets[0].id
          }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: '10.20.1.10'
          applicationSecurityGroups: [
            {
              id: asgWeb.id
            }
          ]
        }
      }
    ]
  }
}

resource nicApp 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-app01'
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
          privateIPAddress: '10.20.1.20'
          applicationSecurityGroups: [
            {
              id: asgApp.id
            }
          ]
        }
      }
    ]
  }
}

var vms = [
  {
    name: 'vm-web01'
    size: webSize
    nicId: nicWeb.id
  }
  {
    name: 'vm-app01'
    size: appSize
    nicId: nicApp.id
  }
]

resource vm 'Microsoft.Compute/virtualMachines@2024-03-01' = [for v in vms: {
  name: v.name
  location: location
  tags: tags
  properties: {
    hardwareProfile: {
      vmSize: v.size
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
        name: 'osdisk-${v.name}'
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
          id: v.nicId
          properties: {
            primary: true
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

resource basPip 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-bas-lab'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource bastion 'Microsoft.Network/bastionHosts@2023-11-01' = {
  name: 'bas-lab'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    scaleUnits: 2
    enableTunneling: true
    enableIpConnect: true
    enableFileCopy: true
    ipConfigurations: [
      {
        name: 'bastion-ipconfig'
        properties: {
          subnet: {
            id: vnet.properties.subnets[2].id
          }
          publicIPAddress: {
            id: basPip.id
          }
        }
      }
    ]
  }
}
