# 6. Esegui l’anteprima del provisioning

[← Precedente](05-bicep.md) · [Indice generale](../guida-apim.md) · [Successivo →](07-prod-simulato.md)


Apri il lab nel [Dev Container](../../.devcontainer/README.md). Dentro il container, inizializza il progetto con `azd init --minimal` solo se manca `azure.yaml`: nel repo è già presente. Accedi con `azd auth login --use-device-code` se non hai ancora una sessione azd.

Partiamo dall’istanza creata nel portale. Scegli la stessa sottoscrizione, lo stesso resource group, la stessa regione e il nome esatto dell’APIM. Se `azd env list` non mostra `dev`, crealo con `azd env new dev`. Imposta i valori nel tuo ambiente locale, senza metterli in Git:

```bash
# Usa la sottoscrizione del lab e la regione dell’istanza esistente.
azd env set AZURE_SUBSCRIPTION_ID '<ID-sottoscrizione>' -e dev
azd env set AZURE_LOCATION '<regione>' -e dev

# Passa il nome del servizio esistente; non lasciare che venga generato.
azd env set APIM_SERVICE_NAME '<nome-APIM-esistente>' -e dev

# Riusa l’email amministrativa dell’istanza, tenendola fuori dal repo.
read -r -p 'Email amministratore APIM: ' APIM_EMAIL
azd env set APIM_PUBLISHER_EMAIL "$APIM_EMAIL" -e dev

# Controlla cosa cambierebbe; non applica nessuna modifica.
azd provision --preview -e dev
```

Nel lab abbiamo visto **Skip** per il resource group e **Modify** per l’APIM esistente. Nessun **Create** per APIM: il template punta all’istanza giusta. Il diff segnala però variazioni ai portali, al NAT e a proprietà di rete o configurazione non dichiarate nel template. Fermati qui e confronta quei campi con la configurazione reale. Il simbolo `-` accanto a una proprietà non significa che l’istanza verrà cancellata; va comunque verificato. [Come leggere il what-if](https://learn.microsoft.com/en-us/azure/azure-resource-manager/bicep/deploy-what-if)

Abbiamo provato anche un ambiente separato, `dev-rebuild`. Crealo localmente con `azd env new dev-rebuild` e imposta sottoscrizione, regione ed email come sopra, usando `-e dev-rebuild`. Non impostare `APIM_SERVICE_NAME` su questo ambiente: Bicep genera un nome distinto. Nell’output di `azd provision --preview -e dev-rebuild` abbiamo visto **Create** per un nuovo resource group e una nuova istanza. Era solo un’anteprima: non abbiamo messo in funzione una seconda istanza.

---

[← Precedente](05-bicep.md) · [Indice generale](../guida-apim.md) · [Successivo →](07-prod-simulato.md)
