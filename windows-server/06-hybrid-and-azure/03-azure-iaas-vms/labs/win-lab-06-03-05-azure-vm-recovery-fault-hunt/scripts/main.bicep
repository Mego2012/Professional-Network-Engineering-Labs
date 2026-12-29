// Lab win-lab-06-03-05-azure-vm-recovery-fault-hunt - healthy baseline before fault injection.
// vm-fs01 (zone 1, data disk, Standard public IP with NIC NSG) and vm-mgmt01 (test client) in snet-servers.
// Static review only - not deployed by the authors.

param location string = resourceGroup().location
param adminUsername string = 'labadmin'

@secure()
param adminPassword string

param vmSize string = 'Standard_B2s_v2'
param imageSku string = '2025-datacenter-smalldisk-g2'
param zone string = '1'
param labTag string = 'win-lab-06-03-05'

var tags = {
  lab: labTag
  purpose: 'az-802-training'
}

resource nsgFs 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: 'nsg-vm-fs01'
  location: location
  tags: tags
  properties: {
    securityRules: [
      {
        name: 'Allow-SMB-From-VNet'
        properties: {
          priority: 200
          direction: 'Inbound'
          access: 'Allow'
          protocol: 'Tcp'
          sourceAddressPrefix: 'VirtualNetwork'
          sourcePortRange: '*'
          destinationAddressPrefix: '*'
          destinationPortRange: '445'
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
        name: 'snet-servers'
        properties: {
          addressPrefix: '10.20.1.0/24'
          defaultOutboundAccess: true
        }
      }
    ]
  }
}

resource pipFs 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-vm-fs01'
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

resource nicFs 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-fs01'
  location: location
  tags: tags
  properties: {
    networkSecurityGroup: {
      id: nsgFs.id
    }
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: vnet.properties.subnets[0].id
          }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: '10.20.1.30'
          publicIPAddress: {
            id: pipFs.id
          }
        }
      }
    ]
  }
}

resource nicMgmt 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-mgmt01'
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
          privateIPAddress: '10.20.1.40'
        }
      }
    ]
  }
}

var common = {
  imageReference: {
    publisher: 'MicrosoftWindowsServer'
    offer: 'WindowsServer'
    sku: imageSku
    version: 'latest'
  }
  securityProfile: {
    securityType: 'TrustedLaunch'
    uefiSettings: {
      secureBootEnabled: true
      vTpmEnabled: true
    }
  }
}

resource vmFs 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-fs01'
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
      computerName: 'vm-fs01'
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: common.imageReference
      osDisk: {
        name: 'osdisk-vm-fs01'
        createOption: 'FromImage'
        deleteOption: 'Delete'
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
      }
      dataDisks: [
        {
          lun: 0
          name: 'datadisk-vm-fs01-00'
          createOption: 'Empty'
          diskSizeGB: 32
          caching: 'ReadOnly'
          deleteOption: 'Delete'
          managedDisk: {
            storageAccountType: 'StandardSSD_LRS'
          }
        }
      ]
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nicFs.id
          properties: {
            deleteOption: 'Delete'
          }
        }
      ]
    }
    securityProfile: common.securityProfile
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
      }
    }
  }
}

resource vmMgmt 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-mgmt01'
  location: location
  tags: tags
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: 'vm-mgmt01'
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: common.imageReference
      osDisk: {
        name: 'osdisk-vm-mgmt01'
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
          id: nicMgmt.id
          properties: {
            deleteOption: 'Delete'
          }
        }
      ]
    }
    securityProfile: common.securityProfile
    diagnosticsProfile: {
      bootDiagnostics: {
        enabled: true
      }
    }
  }
}
