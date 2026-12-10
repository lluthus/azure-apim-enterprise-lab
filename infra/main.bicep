targetScope = 'subscription'

param environmentName string
param location string
param publisherEmail string

@description('Set to the existing APIM service name in dev. Other environments can leave it empty to generate a name.')
param apimServiceName string = ''

// Do not generate a second APIM name when targeting the existing dev environment.
var apimName = environmentName != 'dev' && empty(apimServiceName)
  ? 'apim-lab-${uniqueString(subscription().id, environmentName)}'
  : apimServiceName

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
