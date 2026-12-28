# 8. Prova il publish da un commit preciso

[← Precedente](07-prod-simulato.md) · [Indice generale](../guida-apim.md) · [Successivo →](09-github-actions.md)


Prima controlla che Azure CLI veda il gruppo di test. Il login di `azd` può funzionare anche quando quello di `az` usa il tenant sbagliato. Nel lab APIOps ha restituito `401 InvalidAuthenticationTokenTenant`; il dry-run è riuscito dopo l’accesso ad Azure CLI con il tenant della sottoscrizione.

```bash
# Accedi al tenant della sottoscrizione, usando il browser anche da WSL.
az login --tenant '<tenant-della-sottoscrizione>' --use-device-code
# Recupera la sottoscrizione del lab e impostala come attiva per az.
sub=$(azd env get-value AZURE_SUBSCRIPTION_ID -e prod-sim)
az account set --subscription "$sub"
# Verifica in sola lettura che il gruppo di prova esista nel posto giusto.
az group show --subscription "$sub" -n rg-apim-lab-prod-sim --query name -o tsv
```

Scegli lo SHA da collaudare e usalo sia nella preview sia nel publish. `git archive` prende solo i file tracciati in quel commit, senza includere i file extra dell’estrazione locale.

```bash
(
  set -euo pipefail
  # Fissa il commit e prepara una cartella temporanea per i suoi artefatti.
  commit='<SHA-da-collaudare>'
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  # Mostra il commit effettivo e copia solo i suoi file tracciati.
  git rev-parse --short "$commit"
  git archive "$commit" apim-artifacts | tar -xf - -C "$tmp"

  # Leggi target e sottoscrizione del PROD simulato, non quelli di DEV.
  apim=$(azd env get-value APIM_NAME -e prod-sim)
  sub=$(azd env get-value AZURE_SUBSCRIPTION_ID -e prod-sim)
  apiops publish --dry-run \
    --subscription-id "$sub" \
    --resource-group rg-apim-lab-prod-sim \
    --service-name "$apim" \
    --source "$tmp/apim-artifacts"
)
```

Se il piano contiene solo il catalogo, l’operazione e la policy prevista, senza cancellazioni, ripeti il comando **con lo stesso SHA**, togliendo solo `--dry-run`. Poi fai il test dal portale sull’istanza `prod-sim`. Il gate GitHub non è ancora stato collaudato: qui il passaggio è manuale.

## Se il dry-run passa ma Azure rifiuta l’import

Il dry-run ci ha mostrato le operazioni pianificate, ma il publish reale è fallito con `ValidationError`. Nell’export il tipo di `sku` era vuoto sia nell’OpenAPI sia nei metadati dell’operazione. La [PR #9](https://github.com/lluthus/azure-apim-enterprise-lab/pull/9) lo ha impostato a `string` in entrambi e ha rimosso l’URL del gateway DEV da `servers`: il mock non ha un backend. La specifica corretta passa la validazione OpenAPI. Abbiamo poi eseguito il dry-run e il publish di `b03a572` su `prod-sim`: APIOps ha riportato 3 creazioni/aggiornamenti, 1 patch, 0 cancellazioni e nessun errore. Abbiamo verificato anche la risposta del gateway dal portale: in **APIs → Partner Catalog → Get product → Test** abbiamo provato `sku=SKU-001`. L’operazione è riuscita; il risultato atteso era `200 OK` con il JSON del mock. Questo conclude la prova manuale di ricostruzione e publish, non quella di approvazione in GitHub.

**Controlla lo SHA prima di riprovare.** `git pull` aggiorna i file del checkout, ma non cambia ciò che estrae `git archive <vecchio-SHA>`. Se ripeti il comando con il commit precedente, pubblichi ancora l’artefatto difettoso. Riparti dal dry-run con lo SHA corretto.

## Cosa resta dopo un rebuild del Dev Container

Nel lab il repo è nel filesystem Ubuntu di WSL. `docker inspect` conferma che viene montato come bind mount. Perciò il codice e la cartella locale `.azure/` del repo, con le impostazioni azd degli ambienti, sopravvivono al rebuild. Non committare quella cartella.

La HOME del container non ha un mount per `~/.azure` (Azure CLI) o `~/.azd` (azd). Uno Stop/Start dello stesso container conserva quei file; un rebuild che sostituisce il container no. Dopo un rebuild, verifica separatamente l’accesso ad `az` e `azd`. Non serve montare tutta la HOME dell’host.

## Ripartenza del DEV tra sessioni

L’APIM Developer non si mette in pausa: se prevedi una pausa abbastanza lunga, valuta di rimuoverlo e ricrearlo quando serve. Prima controlla costi, nome e possibilità di ripristinare il lab. Il 16 dicembre abbiamo ricreato l’istanza DEV con `azd`. Prima di ogni ricreazione controlla il nome tra i servizi in soft-delete con `az apim deletedservice list` e usa `azd provision --preview -e dev` per verificare il target. L’anteprima non applica modifiche; `azd provision -e dev` crea risorse a pagamento.

Il provisioning non ripubblica le API. Il **full publish su DEV** è la scelta per caricare tutto ciò che è tracciato nel commit scelto, non per estrarre tutto da Azure. Il rebuild del mock è già stato collaudato; per il DEV con rev 2 JWT, prima di pubblicare predisponi i Named Values dell’ambiente e verifica i ruoli OIDC. Dopo il publish fai lo smoke test con una subscription key valida della nuova istanza. Non confondere il rebuild del mock con la ricostruzione completa della rev 2, ancora da provare.

## Recupera il DEV appena eliminato (soft delete)

Se vuoi recuperare l’istanza originale invece di ricrearla, controlla prima che Azure la elenchi ancora tra i servizi eliminati. Microsoft documenta una finestra di 48 ore: per il singolo recupero non aspettare e controlla la voce `scheduledPurgeDate` restituita da Azure. Non usare `purge`: è la cancellazione definitiva. [Procedura Microsoft](https://learn.microsoft.com/en-us/azure/api-management/soft-delete#recover-a-soft-deleted-instance)

Dal Dev Container o da Bash/WSL con Azure CLI autenticata nel tenant del lab:

```bash
# Sola lettura: verifica quale sottoscrizione stai usando.
az account show --query name -o tsv

# Sola lettura: controlla nome, resource group e scadenza effettiva del recupero.
az apim deletedservice show --service-name apim-lluthus-lab-dev --location italynorth -o json
```

Se il record è per il DEV originale, nella tua sottoscrizione del lab, puoi eseguire il ripristino. Il comando seguente **modifica Azure** e riattiva una risorsa a pagamento. Non lo eseguire per semplice verifica.

```bash
(
  # Interrompi il blocco se un comando fallisce.
  set -e
  # Leggi dalla sottoscrizione attiva l’ID restituito dal servizio eliminato.
  apim_id=$(az apim deletedservice show --service-name apim-lluthus-lab-dev --location italynorth --query serviceId -o tsv)
  # Continua soltanto se l’ID punta al DEV originale nel gruppo corretto.
  [[ "$apim_id" == /subscriptions/*/resourceGroups/rg-apim-lab-dev/providers/Microsoft.ApiManagement/service/apim-lluthus-lab-dev ]] || exit 1
  # Chiedi ad Azure di recuperare l’istanza; con restore=true gli altri campi sono ignorati.
  az rest --method put --uri "https://management.azure.com$apim_id?api-version=2024-05-01" \
    --body '{"location":"italynorth","sku":{"name":"Developer","capacity":1},"properties":{"publisherName":"Lab APIM","publisherEmail":"admin@example.com","restore":true}}' --output none
)
```

L’email nell’esempio è un segnaposto. Un comando senza output non prova che il gateway sia già pronto: aspetta che il portale mostri l’istanza **Online**, controlla le API/revisioni e fai uno smoke test. Verifica anche OIDC e le assegnazioni di ruolo prima di usare il Publisher. Non ripubblicare a scatola chiusa. Se la finestra è scaduta, torna al percorso di ricostruzione azd/Bicep + full publish. Questo recupero riguarda solo il DEV principale, non il DEV temporaneo del PoC Toolkit.

---

[← Precedente](07-prod-simulato.md) · [Indice generale](../guida-apim.md) · [Successivo →](09-github-actions.md)
