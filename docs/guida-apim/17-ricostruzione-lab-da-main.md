# 17. Ricostruire il lab APIM da main

[← Precedente](16-import-openapi-versioning.md) · [Indice generale](../guida-apim.md)

Il 2 gennaio 2027 abbiamo scelto di consolidare le configurazioni dei PoC già svolti senza unire i branch sperimentali. L'obiettivo è poter eliminare l'istanza Developer quando non serve, quindi provare a ricostruirla partendo da un singolo commit di `main`. Non serve mantenere in funzione un'istanza per ogni PoC. **Il consolidamento non è un deploy e non attesta un restore completo.**

## 1. Inventario e confini di ownership

| Configurazione | Directory sorgente da main | Stato verificato prima del consolidamento |
|---|---|---|
| Partner Catalog (Original, rev 2 JWT, rev 3 rate limit) | `apim-artifacts` | Mock e publish DEV verificati; ricostruzione completa di JWT/revisioni su nuova istanza da verificare. |
| Toolkit → CLI (`toolkit-demo`) | `poc/toolkit-to-cli/artifacts` | Publisher legacy locale, CLI locale e CLI Actions collaudati; ultima policy `pong-cli-actions`. |
| OData (`odata-customers`, `odata-invoices`, `odata-query-limits`) | `poc/odata-policy-fragments/artifacts` | 12/12 test gateway ed estrazione; round-trip Publisher da verificare. |
| OpenAPI Version Set (`catalog-versioning`, `catalog-versioning-v2`) | `poc/api-import-versioning/artifacts` | Versioni e mock collaudati, HTTPS corretto, dry-run; publish su nuova istanza da verificare. |

Le tre directory PoC sono copie esatte degli artifact e filtri dei commit storici elencati in [poc/README.md](../../poc/README.md). I branch rimangono come storia, non come prerequisito del checkout. Non abbiamo copiato i workflow Toolkit, modificato Bicep o `apim-artifacts/`, né cambiato gli environment/secrets. La pipeline main continua a pubblicare solo `./apim-artifacts`.

**Regola:** cambiare branch modifica i file Git, non il gateway in Azure. Con la CLI 1.0.5, il publish ordinario non elimina le risorse assenti dalla sorgente per impostazione predefinita. Non usare `--delete-unmatched` su un APIM condiviso: può eliminare anche gli altri PoC. Una risorsa con lo stesso ID può essere aggiornata anche senza quella flag; policy globali, fragment e Named Values condivisi possono influire su più API. Prima di ogni apply, revisionare il dry-run e il target.

## 2. Ripartire quando l'istanza non esiste più

**Dove:** Bash nel Dev Container Linux, root `/workspaces/azure-apim-enterprise-lab`. Se il checkout contiene modifiche, salvarle su un branch, non scartarle. Il lavoro sotto non va eseguito oggi sull'istanza attiva.

```bash
# Verifica il working tree; se non è pulito, fermati.
git status -sb
# Dopo aver verificato che il checkout sia pulito, passa a main.
git switch main
git pull --ff-only origin main
# Identifica il commit di partenza.
git rev-parse --short HEAD
# Controlla CLI e login Azure (sola lettura).
az account show --subscription 'Pagamento a consumo' --query name -o tsv
azd env list
# Controlla se l'istanza esiste e lo stato delle istanze nel gruppo, se il RG esiste.
az group exists -n rg-apim-lab-toolkit-dev --subscription 'Pagamento a consumo'
az apim list -g rg-apim-lab-toolkit-dev --subscription 'Pagamento a consumo' \
  --query '[].{Nome:name,Stato:provisioningState}' -o table
# Controlla se la precedente istanza è ancora recuperabile.
az apim deletedservice list --subscription 'Pagamento a consumo' \
  --query "[?name=='apim-lluthus-toolkit-dev'].{Nome:name,Purge:properties.scheduledPurgeDate}" -o table
```

Se il gruppo è assente, salta `az apim list` per quel gruppo. Se l'istanza è disponibile e funzionante, non ricrearla. Se è in soft-delete, scegli consapevolmente fra recupero dell'istanza precedente ([capitolo 8](08-publish-da-commit.md#recupera-il-dev-appena-eliminato-soft-delete)) e nuova istanza con nome disponibile. Recupero non equivale a prova di ricostruzione. Non fare purge automaticamente.

Se vuoi ricreare l'ambiente già usato `toolkit-dev` e non esiste ancora in `azd env list`, esegui il comando seguente. Se esiste, riusalo e verifica i suoi valori locali. Nome APIM e publisher email sono parametri del Bicep, non artefatti API. Non pubblicare `.azure/` in Git.

```bash
# Solo se l'ambiente non esiste: crea la configurazione azd locale.
azd env new toolkit-dev
# Nome dichiarato dal lab, da usare solo se disponibile.
azd env set APIM_SERVICE_NAME apim-lluthus-toolkit-dev -e toolkit-dev
# Usa l'indirizzo publisher autorizzato nel tuo account, senza committarlo.
read -rp 'Publisher email: ' PUBLISHER_EMAIL
azd env set APIM_PUBLISHER_EMAIL "$PUBLISHER_EMAIL" -e toolkit-dev
unset PUBLISHER_EMAIL
# Regione usata nel lab; scegli la sottoscrizione corretta nei prompt di azd.
azd env set AZURE_LOCATION italynorth -e toolkit-dev
# Il preview mostra cosa verrebbe creato; nessun deploy.
azd provision --preview -e toolkit-dev
```

Verifica la subscription, regione, gruppo e nome nel preview; Bicep crea il service Developer, non copia le API. Soltanto se vuoi davvero creare l'istanza (a pagamento), esegui `azd provision -e toolkit-dev`. Se azd salta il deploy a causa di uno stato locale non aggiornato mentre Azure conferma l'assenza del service, vedi [appendice Toolkit, sezione 14.2](14-appendice-toolkit.md#142-provisioning-e-controllo-del-target). Non forzare alla cieca. Dopo la creazione verifica `provisioningState` con la lettura seguente:

```bash
# Legge lo stato reale, senza modifiche.
az apim show -g rg-apim-lab-toolkit-dev -n apim-lluthus-toolkit-dev \
  --subscription 'Pagamento a consumo' --query provisioningState -o tsv
```

Procedi soltanto con stato Succeeded e gateway pronto. Se scegli un altro nome o gruppo, sostituiscili in tutti i comandi e nei test; non cambiare un target già attivo.

## 3. Publish selettivo da un commit approvato

Prima esegui `npm ci` nella root del repository: installa le dipendenze fissate nel lockfile in `node_modules`, inclusa APIOps CLI 1.0.5. Non scaricare il Toolkit legacy, non creare un progetto npm per ogni PoC. Il pin del commit e l'archivio temporaneo impediscono al publish di leggere modifiche locali non revisionate.

**Dove:** stesso Bash nel Dev Container. Seleziona un solo percorso dalla tabella. Esempio: ripristinare il PoC delle versioni. Non è un comando che applica automaticamente tutti i PoC. Prima del Partner Catalog completa la preparazione descritta al punto 4.

```bash
# Verifica il CLI installato e la versione.
npm ci
npm ls @azure-tools/apiops-cli --depth=0
# Fissa il commit che hai deciso di pubblicare.
LAB_SHA=$(git rev-parse HEAD)
# Seleziona ESATTAMENTE una delle quattro directory dell'inventario.
SOURCE=poc/api-import-versioning/artifacts
# Crea una copia dei soli file tracciati in /tmp dentro il container.
STAGE=$(mktemp -d /tmp/apim-rebuild.XXXXXX)
git archive "$LAB_SHA" "$SOURCE" | tar -xf - -C "$STAGE"
# Risolve la subscription senza stamparne l'ID.
SUB_ID=$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)
# Definisce il target, verificato con az apim show.
RG=rg-apim-lab-toolkit-dev
APIM=apim-lluthus-toolkit-dev
# Solo anteprima: non scrive Azure.
npx --no-install apiops publish \
  --subscription-id "$SUB_ID" --resource-group "$RG" --service-name "$APIM" \
  --source "$STAGE/$SOURCE" --dry-run
```

Il piano deve contenere soltanto le risorse del PoC selezionato e **nessuna cancellazione**. Controlla anche le dipendenze e gli ID, non solo il totale. Non usare `--delete-unmatched` o un percorso generico che comprenda più PoC. Se il piano non è corretto, fermati. Il dry-run non garantisce l'esito del deploy.

**Soltanto dopo la review**, per un target autorizzato, ripeti lo stesso comando usando esattamente la stessa copia temporanea, senza `--dry-run`. Modifica Azure:

```bash
# APPLY: utilizza la medesima sorgente e il medesimo target del dry-run.
npx --no-install apiops publish \
  --subscription-id "$SUB_ID" --resource-group "$RG" --service-name "$APIM" \
  --source "$STAGE/$SOURCE"
# Controlla l'esito dell'ultimo comando prima di proseguire.
echo "Publisher exit code: $?"
# Elenca le API senza mostrare chiavi o token.
az apim api list -g "$RG" --service-name "$APIM" --subscription "$SUB_ID" \
  --query '[].{Id:name,Path:path,Version:apiVersion}' -o table
```

Per ripristinare tutti i PoC, ripeti il ciclo con ciascuna directory, una alla volta, verificando il gateway dopo ciascun publish. Non serve fare checkout di altri branch. Usa lo stesso SHA approvato; se cambia la sorgente, rifai il dry-run. Non dare per scontato che le operazioni con HTTP 200 dal portale prima del consolidamento dimostrino il round-trip del Publisher.

## 4. Prerequisiti che non sono nella directory artifact

- L'istanza Developer, la scelta della subscription, la regione, la disponibilità del nome e l'email publisher sono gestiti da azd/Bicep e configurazione locale. Un deploy non trasferisce il vecchio stato Azure.
- Per Partner Catalog rev 2 occorrono i Named Values `partner-catalog-tenant-id` e `partner-catalog-audience` con i valori autorizzati del target, le app Entra e gli scope corretti; segui il [capitolo 10](10-jwt-entra-id.md) prima del publish. Non committare valori di ambiente, segreti o chiavi. Le revisioni devono restare non correnti come nel lab (salvo decisione esplicita).
- Se ricrei APIM o il RG, controlla assegnazioni RBAC e OIDC; le identità Entra possono esistere ancora, le assegnazioni scoped al vecchio target potrebbero non esistere. I workflow main rimangono separati e puntano agli environment configurati, non al nuovo nome automaticamente.
- Le subscription key per i test devono appartenere al target nuovo; una chiave precedente non si presume valida. Non copiarla in Git o chat. Il Developer Portal e i Products/subscriptions non sono tutti ricostruiti da questi artefatti.
- Il backend .NET del capitolo 16 resta locale: gli export OpenAPI sono destinati ai consumer del gateway, non a essere re-importati direttamente nel portale come contratti backend. Per un nuovo import usa il contratto sorgente locale (rimuovi il server localhost quando si vuole un mock); riprova dopo il publish la configurazione HTTPS e l'assenza di forwarding reale. I quattro file sorgente originali non sono ancora in Git.

## 5. Smoke test di accettazione

Usa il portale **APIs → Test** per il target appena ricreato. Non inviare subscription key su HTTP. Confronta gli output con la tabella e con i capitoli di riferimento.

| PoC | Richiesta HTTPS | Risultato atteso |
|---|---|---|
| Toolkit | GET `/toolkit-demo/ping` | 200, `pong-cli-actions` |
| OData | GET `/customer/?$top=100`, `/invoices/?$top=10` | 200, `effectiveTop` 50 e 10, `rewrittenTop` stringa corrispondente; input non numerico 400 |
| Versioning | GET `/lab-catalog/customers`, GET `/lab-catalog/v2/customers` | 200 array, 200 object `items`; Original e v2 nello stesso Version Set |
| Partner Catalog | GET `/partner-catalog/v1/products/SKU-001` e revisioni | Mock atteso; verifica JWT e rate limit come nei capitoli 10 e 13, usando le route e le credenziali effettive del target |

Non eliminare l'istanza attuale soltanto per dimostrare la procedura: quando avrai davvero bisogno di ricrearla, controlla prima che il lab e i prerequisiti siano salvati. Registra eventuali errori di round-trip nel PoC relativo. Fino a quel momento lo stato è **artifact consolidati, rebuild completo non ancora verificato**.

## Riferimenti ufficiali

- [Microsoft: architettura APIOps](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops)
- [APIOps CLI 1.0.5: publish, dry-run e delete unmatched](https://github.com/Azure/apiops-cli/blob/v1.0.5/docs/commands/publish.md)
- [Azure APIM soft-delete](https://learn.microsoft.com/en-us/azure/api-management/soft-delete)
- [Azure Developer CLI: provision](https://learn.microsoft.com/en-us/azure/developer/azure-developer-cli/reference#azd-provision)
- [Microsoft: restrizioni import/export OpenAPI](https://learn.microsoft.com/en-us/azure/api-management/api-management-api-import-restrictions#openapi-import-update-and-export-mechanisms)

[← Precedente](16-import-openapi-versioning.md) · [Indice generale](../guida-apim.md)
