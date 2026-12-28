# 7. Usa un PROD simulato solo per la prova

[← Precedente](06-preview-provisioning.md) · [Indice generale](../guida-apim.md) · [Successivo →](08-publish-da-commit.md)


Per fare una prova il più possibile simile al DEV, usiamo lo stesso template e il tier **Developer** anche per `prod-sim`. Teniamo l’istanza accesa solo per il collaudo. Un secondo APIM Developer è a pagamento anche senza traffico. Il tier Consumption può andare bene per provare il mock e l’approvazione a basso costo, ma non per convalidare tutte le funzionalità esercitate in DEV.

1. Prima chiudi il confronto del DEV. Dopo aver unito l’allineamento Bicep, rifai `azd provision --preview -e dev` e controlla ogni differenza. Per questa prova non serve applicare l’infrastruttura a DEV.
2. Crea un ambiente locale `prod-sim`. Imposta gli stessi valori di sottoscrizione, regione ed email mostrati sopra, sostituendo `-e dev` con `-e prod-sim`. Lascia non impostato `APIM_SERVICE_NAME`, così il template genera un nome diverso da DEV.

```bash
# Crea solo la configurazione locale dell’ambiente.
azd env new prod-sim

# Usa i valori del tuo lab, senza copiarli nel repo.
azd env set AZURE_SUBSCRIPTION_ID '<ID-sottoscrizione>' -e prod-sim
azd env set AZURE_LOCATION '<regione>' -e prod-sim
read -r -p 'Email amministratore APIM: ' APIM_EMAIL
azd env set APIM_PUBLISHER_EMAIL "$APIM_EMAIL" -e prod-sim

# Controlla che l’anteprima crei solo il gruppo e l’APIM di prod-sim.
azd provision --preview -e prod-sim
```

3. Solo dopo aver controllato la preview ed essere pronto a sostenere il costo, esegui `azd provision -e prod-sim`. Verifica che il gruppo sia `rg-apim-lab-prod-sim`. Per leggere il nome dell’APIM creato usa `azd env get-value APIM_NAME -e prod-sim`. Nel lab abbiamo verificato la creazione del gruppo e dell’istanza in Italy North, senza applicare modifiche a DEV.
4. Da un checkout pulito, usa APIOps per fare la preview del publish verso `prod-sim`. Il commit da pubblicare deve essere **lo stesso già verificato in DEV**; non fare una nuova estrazione. Controlla che i parametri del publisher puntino al gruppo `rg-apim-lab-prod-sim` e al suo APIM, non a DEV. Dopo l’approvazione pubblica e richiama `GET /partner-catalog/v1/products/SKU-001`: il risultato atteso è lo stesso `200 OK` con lo stesso JSON. [Guida APIOps](https://learn.microsoft.com/en-us/azure/api-management/how-to-manage-apiops-cli)
5. Quando hai finito, nel portale elimina **solo** `rg-apim-lab-prod-sim`, dopo aver verificato sottoscrizione, nome e contenuto del gruppo. Non eliminare `rg-apim-lab-dev`. Se vuoi rifare la prova subito, usa un nuovo nome di ambiente, per esempio `prod-sim-02`: il nome dell’istanza eliminata può restare riservato per 48 ore. [Soft-delete di APIM](https://learn.microsoft.com/en-us/azure/api-management/soft-delete)

Lo stesso tier evita differenze di funzionalità tra i due ambienti, ma non replica da solo tutta la configurazione. Il template crea l’istanza; APIOps pubblica gli artefatti tracciati. Backend, identità, segreti e valori specifici dell’ambiente vanno riprodotti o configurati separatamente quando entrano nel lab.

---

[← Precedente](06-preview-provisioning.md) · [Indice generale](../guida-apim.md) · [Successivo →](08-publish-da-commit.md)
