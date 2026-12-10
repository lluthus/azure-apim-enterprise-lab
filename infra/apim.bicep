@minLength(1)
param name string
param location string
param publisherEmail string

resource apim 'Microsoft.ApiManagement/service@2024-05-01' = {
  name: name
  location: location
  sku: {
    name: 'Developer'
    capacity: 1
  }
  properties: {
    publisherName: 'Lluthus Lab'
    publisherEmail: publisherEmail
  }
}
