targetScope = 'subscription'

param environmentName string
param location string
param publisherEmail string

var apimName = 'apim-lab-${uniqueString(subscription().id, environmentName)}'

resource rg 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: 'rg-apim-lab-${environmentName}'
  location: location
}

module apim 'apim.bicep' = {
  name: 'apim'
  scope: rg
  params: {
    name: apimName
    location: location
    publisherEmail: publisherEmail
  }
}

output AZURE_RESOURCE_GROUP string = rg.name
output APIM_NAME string = apimName
