# 1. Crea l’istanza e verifica che risponda

[← Precedente](00-orientamento-e-metodo.md) · [Indice generale](../guida-apim.md) · [Successivo →](02-partner-catalog-mock.md)


Usa una sottoscrizione Azure di test e un resource group dedicato. Nel portale cerca **API Management services → Create**. Nella scheda **Basics**:

- Scegli un gruppo, per esempio `rg-apim-lab-dev`, e una regione disponibile nella tua sottoscrizione.
- Scegli un nome APIM univoco. Negli esempi sotto lo indichiamo come `nome-della-tua-istanza`.
- Imposta il tier **Developer**. Per l’organizzazione va bene `Lluthus Lab`; come email amministrativa usa la tua.
- Lascia le altre impostazioni ai valori predefiniti. Non serve un dominio personalizzato.

Premi **Review + create → Create** e aspetta che il provisioning sia completato. Developer è pensato per sviluppo e test: costa anche quando non fai chiamate. Prima di lasciare il lab acceso, controlla il prezzo nella tua regione. [Creazione dell’istanza](https://learn.microsoft.com/en-us/azure/api-management/get-started-create-service-instance) · [Prezzi APIM](https://azure.microsoft.com/it-it/pricing/details/api-management/)

Apri l’istanza e vai su **APIs → Echo API → Test**. Seleziona un’operazione **GET** e premi **Send**. Se vedi `200 OK`, il gateway risponde. Lascia Echo com’è: ora creiamo la nostra API.

---

[← Precedente](00-orientamento-e-metodo.md) · [Indice generale](../guida-apim.md) · [Successivo →](02-partner-catalog-mock.md)
