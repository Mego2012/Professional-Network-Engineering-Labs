// Lab win-lab-06-03-03-azure-vmss-flex-disk-performance
// VNet with two private subnets behind a NAT gateway, a zone-spread VM Scale Set in Flexible orchestration (2 instances),
// and a data VM (vm-db01) with two Standard SSD data disks for the disk-performance tasks.
// Static review only - not deployed by the authors.

param location string = resourceGroup().location
param adminUsername string = 'labadmin'

@secure()
param adminPassword string

param vmSize string = 'Standard_B2s_v2'
param imageSku string = '2025-datacenter-smalldisk-g2'

@description('Zones used by the scale set; reduce to the zones that offer vmSize in your region')
param zones array = [
  '1'
  '2'
  '3'
]
param labTag string = 'win-lab-06-03-03'

var tags = {
  lab: labTag
  purpose: 'az-802-training'
}
var image = {
  publisher: 'MicrosoftWindowsServer'
  offer: 'WindowsServer'
  sku: imageSku
  version: 'latest'
}

resource natPip 'Microsoft.Network/publicIPAddresses@2023-11-01' = {
  name: 'pip-nat-lab'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    publicIPAllocationMethod: 'Static'
  }
}

resource nat 'Microsoft.Network/natGateways@2023-11-01' = {
  name: 'nat-lab'
  location: location
  tags: tags
  sku: {
    name: 'Standard'
  }
  properties: {
    idleTimeoutInMinutes: 4
    publicIpAddresses: [
      {
        id: natPip.id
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
          addressPrefix: '10.20.2.0/24'
          defaultOutboundAccess: false
          natGateway: {
            id: nat.id
          }
        }
      }
      {
        name: 'snet-data'
        properties: {
          addressPrefix: '10.20.3.0/24'
          defaultOutboundAccess: false
          natGateway: {
            id: nat.id
          }
        }
      }
    ]
  }
}

resource vmss 'Microsoft.Compute/virtualMachineScaleSets@2024-03-01' = {
  name: 'vmss-web'
  location: location
  tags: tags
  zones: zones
  sku: {
    name: vmSize
    tier: 'Standard'
    capacity: 2
  }
  properties: {
    orchestrationMode: 'Flexible'
    platformFaultDomainCount: 1
    virtualMachineProfile: {
      osProfile: {
        computerNamePrefix: 'web'
        adminUsername: adminUsername
        adminPassword: adminPassword
      }
      storageProfile: {
        imageReference: image
        osDisk: {
          createOption: 'FromImage'
          deleteOption: 'Delete'
          managedDisk: {
            storageAccountType: 'StandardSSD_LRS'
          }
        }
      }
      networkProfile: {
        networkApiVersion: '2020-11-01'
        networkInterfaceConfigurations: [
          {
            name: 'nic-web'
            properties: {
              primary: true
              deleteOption: 'Delete'
              ipConfigurations: [
                {
                  name: 'ipconfig1'
                  properties: {
                    subnet: {
                      id: vnet.properties.subnets[0].id
                    }
                  }
                }
              ]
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
}

resource nicDb 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: 'nic-vm-db01'
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          subnet: {
            id: vnet.properties.subnets[1].id
          }
          privateIPAllocationMethod: 'Static'
          privateIPAddress: '10.20.3.10'
        }
      }
    ]
  }
}

resource vmDb 'Microsoft.Compute/virtualMachines@2024-03-01' = {
  name: 'vm-db01'
  location: location
  tags: tags
  zones: [
    zones[0]
  ]
  properties: {
    hardwareProfile: {
      vmSize: vmSize
    }
    osProfile: {
      computerName: 'vm-db01'
      adminUsername: adminUsername
      adminPassword: adminPassword
    }
    storageProfile: {
      imageReference: image
      osDisk: {
        name: 'osdisk-vm-db01'
        createOption: 'FromImage'
        deleteOption: 'Delete'
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
      }
      dataDisks: [for lun in range(0, 2): {
        lun: lun
        name: 'datadisk-vm-db01-0${lun}'
        createOption: 'Empty'
        diskSizeGB: 32
        caching: 'ReadOnly'
        deleteOption: 'Delete'
        managedDisk: {
          storageAccountType: 'StandardSSD_LRS'
        }
      }]
    }
    networkProfile: {
      networkInterfaces: [
        {
          id: nicDb.id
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

output natPublicIp string = natPip.properties.ipAddress
