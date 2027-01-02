# 14. PoC separato — APIOps Toolkit legacy v6.0.1.1 → nuova APIOps CLI

[← Capitolo 14](14-migrazione-toolkit-cli.md) · [Indice generale](../guida-apim.md)

> Appendice storica del PoC (23–29 dicembre 2026), copiata dal commit `89d24a29bc778f7420db1637fb9e6b9c34fedba4`. I comandi e workflow qui citati descrivono l'esperimento sul branch originale. La ricostruzione ordinaria da main usa la CLI 1.0.5 e gli artifact consolidati; non occorre scaricare Toolkit v6 né creare i workflow sperimentali. Segui il [capitolo 17](17-ricostruzione-lab-da-main.md) per ripartire dopo una cancellazione. Non eseguire le operazioni storiche a scatola chiusa.

> **Attenzione:** in questa sezione parliamo esclusivamente del **vecchio APIOps Toolkit** (repository Azure/apiops archiviato, release v6.0.1.1), non della nuova CLI Node.js `@azure-tools/apiops-cli` usata nelle sezioni precedenti. Il Toolkit contiene due eseguibili distinti, Extractor e Publisher, invocabili localmente e dalle pipeline. Il PoC non modifica main né l'APIM del lab Partner Catalog.

### 14.1 Obiettivo e perimetro

Vogliamo riprodurre il flusso storico del corso: portale DEV → Extractor legacy → artefatti Git → Publisher legacy → smoke test. Poi trasferire la responsabilità di pubblicazione alla nuova CLI, sullo **stesso target** e sulla **stessa API**, confrontando artefatti e comportamento. I due strumenti possono coesistere nelle directory e nel branch del PoC, ma non devono essere due Publisher concorrenti. Nessun PROD richiesto in questa fase.

| Elemento | Valore |
|---|---|
| Branch | `poc/apiops-toolkit-to-cli` |
| Checkout nel Dev Container Linux | `/workspaces/azure-apim-enterprise-lab` |
| Ambiente locale azd | `toolkit-dev` |
| Resource group | `rg-apim-lab-toolkit-dev` |
| Istanza | `apim-lluthus-toolkit-dev` |
| Subscription / regione | Pagamento a consumo / Italy North |
| API del PoC | `toolkit-demo`, suffisso `toolkit-demo`, GET `/ping` |
| Artefatti versionati | `poc/toolkit-to-cli/artifacts/apis/toolkit-demo/` |
| Release | [Azure/apiops v6.0.1.1](https://github.com/Azure/apiops/releases/tag/v6.0.1.1) |

L'istanza parte dallo stesso Bicep del lab principale, con un ambiente azd diverso. Un branch Git isola i file, **non** le risorse Azure: per evitare interferenze usiamo un APIM e un resource group distinti. Le workflow CLI esistenti in `.github/workflows/run-apiops-extractor.yml` e `.github/workflows/run-apiops-publisher.yml` rimangono inalterate. I file sperimentali sono separati da `apim-artifacts/`.

### 14.2 Provisioning e controllo del target

Il 21 dicembre abbiamo creato l'ambiente azd dedicato e configurato localmente il nome dell'istanza e l'email publisher. Non inserire credenziali o valori sensibili in Git. I comandi del 22 dicembre, eseguiti nel terminale Bash del Dev Container, hanno verificato il resource group, l'assenza dell'istanza, il soft-delete e la disponibilità effettiva del nome.

```bash
# Verifica il branch e il working tree del checkout locale (sola lettura).
git status --short --branch

# Verifica l'esistenza del resource group nella sottoscrizione corretta (sola lettura).
az group exists --name rg-apim-lab-toolkit-dev --subscription 'Pagamento a consumo'

# Elenca le istanze nel resource group, soltanto nome e stato (sola lettura).
az apim list -g rg-apim-lab-toolkit-dev \
  --subscription 'Pagamento a consumo' \
  --query '[].{Nome:name,Stato:provisioningState}' -o table

# Controlla se il nome è ancora registrato tra i servizi eliminati (sola lettura).
az apim deletedservice list --subscription 'Pagamento a consumo' \
  --query "[?name=='apim-lluthus-toolkit-dev'].{Nome:name,Purge:properties.scheduledPurgeDate}" \
  -o table

# Verifica la disponibilità globale del nome; POST di controllo, non provisioning.
az rest --method post \
  --url "https://management.azure.com/subscriptions/$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)/providers/Microsoft.ApiManagement/checkNameAvailability?api-version=2024-05-01" \
  --body '{"name":"apim-lluthus-toolkit-dev"}' \
  --query nameAvailable -o tsv

# Anteprima del provisioning: non modifica Azure.
azd provision --preview -e toolkit-dev
```

**Risultati verificati 22/12:** RG esistente; elenco delle istanze vuoto; elenco soft-delete vuoto; disponibilità nome `true`. Il preview ha mostrato `Skip` per il RG e `Create` per il solo APIM Toolkit. Il provisioning standard ha però risposto `Skipped: Didn't find new changes`: lo stato salvato da azd non rifletteva necessariamente le risorse effettive dopo una rimozione avvenuta fuori da azd (infrastructure drift).
 
```bash
# Provisioning effettivo: modifica Azure e genera costi.
azd provision -e toolkit-dev

# Solo quando serve una nuova applicazione del Bicep nonostante lo stato salvato:
# forza provisioning ignorando lo stato azd (modifica Azure e genera costi).
azd provision --no-state -e toolkit-dev

# Controllo dello stato reale tramite Azure CLI (sola lettura).
az apim show -g rg-apim-lab-toolkit-dev -n apim-lluthus-toolkit-dev \
  --subscription 'Pagamento a consumo' --query provisioningState -o tsv
```

L'opzione `--no-state` è documentata nella [reference ufficiale azd](https://learn.microsoft.com/en-us/azure/developer/azure-developer-cli/reference#azd-provision). È stata suggerita dopo lo skip; non abbiamo ricevuto il log finale del comando effettivamente riuscito. Azure ha confermato l'istanza pronta il 22/12 alle 23:13 CET; il 23/12 l'utente ha confermato che era attiva e funzionante. Non fare un nuovo provisioning se l'istanza è già attiva. Non effettuare purge automaticamente.

### 14.3 Baseline portal-first: una API nostra, non l'Echo predefinita

```bash
# Elenca le API già presenti nell'APIM sperimentale (sola lettura).
az apim api list -g rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev --subscription 'Pagamento a consumo' \
  --query '[].{Nome:name,Path:path}' -o table

# Ispeziona le operation di Echo (sola lettura).
az apim api operation list -g rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev --api-id echo-api \
  --subscription 'Pagamento a consumo' \
  --query '[].{Metodo:method,Path:urlTemplate}' -o table
```

Il 23/12 era presente `echo-api` con suffisso `echo` e operation GET/POST/PUT/DELETE/HEAD su `/resource` e GET `/resource-cached`. Abbiamo scelto di lasciarla intatta: la migrazione deve dimostrare la gestione di una nostra configurazione, con una risposta deterministica senza backend esterno.

Nel [portale Azure](https://learn.microsoft.com/en-us/azure/api-management/add-api-manually) dell'istanza Toolkit: **APIs → Add API → HTTP**. Display name `Toolkit Demo`, Name e URL suffix `toolkit-demo`, Web service URL vuoto, subscription key obbligatoria. In Design aggiungere operation `Ping`, nome `ping`, metodo GET, URL `/ping`. Queste azioni scrivono direttamente nell'APIM dedicato.

Nell'editor XML dell'inbound della sola operation Ping, dopo `<base />`, aggiungere:

```xml
<return-response>
    <set-status code="200" reason="OK" />
    <set-header name="Content-Type" exists-action="override">
        <value>application/json</value>
    </set-header>
    <set-body>{"status":"ok","message":"pong"}</set-body>
</return-response>
```

`<base />` conserva l'ereditarietà delle policy. La [policy return-response](https://learn.microsoft.com/en-us/azure/api-management/return-response-policy) interrompe la pipeline prima del backend e restituisce il JSON dal gateway. Il portale ha mostrato un warning generico sulle graffe delle policy expression; il body è JSON letterale, non una expression. Abbiamo salvato e verificato tramite la tab Test di Ping: **200 OK con pong**, confermato dall'utente. Non modificare la sintassi solo per il warning se il test funziona.

### 14.4 Scaricare e leggere i materiali del Toolkit legacy

Eseguire i blocchi nel **medesimo terminale Bash del Dev Container**. `mktemp -d` crea una cartella temporanea nel filesystem Linux del container (normalmente sotto `/tmp`, salvo TMPDIR), non sul disco Temp di Windows né nel checkout di Git. La variabile `TOOLKIT_DIR` contiene il percorso; manterremo i binari e i log fuori dal repository.

```bash
# Crea la cartella temporanea isolata.
TOOLKIT_DIR=$(mktemp -d)
# Mostra il percorso fisico effettivo. Non contiene credenziali.
echo "$TOOLKIT_DIR"

# Scarica le definizioni delle pipeline dalla release ufficiale.
curl -fL https://github.com/Azure/apiops/releases/download/v6.0.1.1/Github.zip \
  -o "$TOOLKIT_DIR/Github.zip"

# Elenca il contenuto dello ZIP senza estrarlo.
unzip -l "$TOOLKIT_DIR/Github.zip"
unzip -Z1 "$TOOLKIT_DIR/Github.zip"

# Estrae i file YAML nella cartella temporanea, non nel repository.
unzip -q "$TOOLKIT_DIR/Github.zip" -d "$TOOLKIT_DIR"

# Apre l'Extractor originale in VS Code per esaminarlo.
code "$TOOLKIT_DIR/.github/workflows/run-extractor.yaml"

# Dalla root del repo: elenca le workflow della nostra copia locale.
ls .github/workflows
```

Verificato: ZIP contiene `.github/workflows/run-extractor.yaml`, `run-publisher.yaml` e `run-publisher-with-env.yaml`. Sono ricette GitHub Actions, non programmi compilati. Il [file legacy di riferimento](https://github.com/Azure/apiops/blob/v6.0.1.1/tools/github_workflows/run-extractor.yaml) scarica un eseguibile, usa variabili Azure e prevede upload degli artefatti seguito dalla creazione di una PR. La pipeline storica prevede anche un client secret. Noi non lo introdurremo: nel successivo adattamento GitHub Actions vogliamo mantenere OIDC, con identità e permessi specifici per Toolkit DEV. **Non abbiamo copiato queste tre workflow nel repo, né eseguito Actions legacy.**

### 14.5 Eseguire l'Extractor v6 in locale

Separare il binario dalla pipeline aiuta a isolare problemi del programma da quelli di GitHub Actions/OIDC. L'Extractor legge Azure tramite ARM e produce file; non modifica APIM.

```bash
# Scarica il binario Linux x64 corrispondente alla medesima release.
curl -fL https://github.com/Azure/apiops/releases/download/v6.0.1.1/extractor-linux-x64.zip \
  -o "$TOOLKIT_DIR/extractor.zip"

# Estrae il programma in una sottocartella temporanea e verifica i file.
unzip -q "$TOOLKIT_DIR/extractor.zip" -d "$TOOLKIT_DIR/extractor"
ls "$TOOLKIT_DIR/extractor"

# Crea un filtro V6 temporaneo, non quello del lab CLI.
cat > "$TOOLKIT_DIR/configuration.extractor.yaml" <<'EOF'
apiNames:
  - toolkit-demo
EOF
# Controlla il contenuto.
cat "$TOOLKIT_DIR/configuration.extractor.yaml"

# Abilita l'esecuzione del programma nel container Linux.
chmod +x "$TOOLKIT_DIR/extractor/extractor"

# Le variabili passate qui valgono per il solo processo.
# Determinano subscription, RG, APIM, output, filtro e formato della specifica.
# Il programma usa DefaultAzureCredential (compresa la sessione Azure CLI).
# Scrive stdout e stderr in un log temporaneo; non incollare il log in chat.
AZURE_SUBSCRIPTION_ID=$(az account show --subscription 'Pagamento a consumo' --query id -o tsv) \
AZURE_RESOURCE_GROUP_NAME=rg-apim-lab-toolkit-dev \
API_MANAGEMENT_SERVICE_NAME=apim-lluthus-toolkit-dev \
API_MANAGEMENT_SERVICE_OUTPUT_FOLDER_PATH="$TOOLKIT_DIR/artifacts" \
CONFIGURATION_YAML_PATH="$TOOLKIT_DIR/configuration.extractor.yaml" \
API_SPECIFICATION_FORMAT=OpenAPIV3Yaml \
  "$TOOLKIT_DIR/extractor/extractor" > "$TOOLKIT_DIR/extract.log" 2>&1

# Legge immediatamente il codice di uscita dell'ultimo comando.
echo "Exit code: $?"
```

La [configurazione ufficiale v6.0.1.1](https://github.com/Azure/apiops/blob/v6.0.1.1/configuration.extractor.yaml) usa `apiNames` (non `apis` della nuova CLI). Questo filtro non implica che vengano esclusi automaticamente tutti gli altri tipi di risorse. Verificato: il programma è riuscito con l'autenticazione locale.

```bash
# Elenca i tipi di artefatti e le API estratte, senza mostrare contenuti.
ls "$TOOLKIT_DIR/artifacts"
ls "$TOOLKIT_DIR/artifacts/apis"

# Stampa i nomi relativi dei file della nostra API.
find "$TOOLKIT_DIR/artifacts/apis/toolkit-demo" -type f -printf '%P\n'

# Controlla che l'operazione esportata contenga proprio il valore atteso.
if grep -Fq '"message":"pong"' "$TOOLKIT_DIR/artifacts/apis/toolkit-demo/operations/ping/policy.xml"; then
  echo 'OK: mock response estratta'
else
  echo 'STOP: mock response non trovata'
fi

# Alternativa visuale: apre la policy estratta in /tmp, non quella di Git.
code "$TOOLKIT_DIR/artifacts/apis/toolkit-demo/operations/ping/policy.xml"

# Controlla se apiInformation.json ha il campo id al livello radice,
# senza mostrare alcun identificativo.
jq 'has("id")' "$TOOLKIT_DIR/artifacts/apis/toolkit-demo/apiInformation.json"

# Cerca riferimenti ARM: stampa solo i nomi dei file corrispondenti.
# Un exit code 1 significa nessun match; 2 indica un errore, non un PASS.
grep -rilE '/subscriptions/[0-9a-f-]{36}/' "$TOOLKIT_DIR/artifacts/apis/toolkit-demo"
```

**Risultati osservati**: directory `apis`, `groups`, `products`, `subscriptions` e `policy.xml` globale; sotto `apis` solo `toolkit-demo`, niente Echo. La nostra API contiene quattro file: `apiInformation.json`, `specification.yaml`, `policy.xml` e `operations/ping/policy.xml`. Il controllo della risposta ha restituito OK, `jq` ha restituito `false` e la ricerca dei riferimenti ARM non ha stampato nulla. Questo non è una scansione completa dei segreti: il repo è pubblico, e per API reali servono controlli specifici aggiuntivi. Non versionare mai i gruppi, prodotti, subscription e policy globali estratti incidentalmente per questo PoC. L'Extractor aveva restituito successo, ma abbiamo verificato anche **contenuto e scope**, non soltanto l'exit code.

### 14.6 Versionare soltanto la baseline della nostra API

Dalla root del repo nel Dev Container, non da `/tmp`. Copiamo solo la directory API controllata; il resto rimane temporaneo. La copia `cp -Rn` non sovrascrive i file esistenti: se la directory esiste già, fermarsi e confrontarla prima di ripetere l'operazione.

```bash
# Crea il percorso sperimentale, separato da apim-artifacts.
mkdir -p poc/toolkit-to-cli/artifacts/apis
# Copia esclusivamente l'API del PoC.
cp -Rn "$TOOLKIT_DIR/artifacts/apis/toolkit-demo" poc/toolkit-to-cli/artifacts/apis/
# Verifica branch e file modificati (sola lettura).
git status --short --branch
# Stage solo dei quattro file, non git add .
git add -- poc/toolkit-to-cli/artifacts/apis/toolkit-demo
# Esamina i file in staging prima del commit.
git diff --cached --stat
# Salva il checkpoint locale.
git commit -m "chore(apiops): capture Toolkit v6.0.1.1 baseline"
# Pubblica sul branch dedicato; non su main.
git push origin poc/apiops-toolkit-to-cli
```

Verificato: dopo la copia `git status` mostrava solo `?? poc/`; il commit e push sono stati confermati. [Policy baseline su GitHub](https://github.com/lluthus/azure-apim-enterprise-lab/blob/poc/apiops-toolkit-to-cli/poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml). La workflow Publisher CLI preesistente ha trigger push automatico vincolato a main e a percorsi del lab Partner Catalog: quel push del PoC non lo attiva. Non lanciare manualmente le workflow CLI preesistenti verso gli ambienti del lab principale.

### 14.7 Publisher legacy: cambiare una sola policy, pubblicare il commit

Scarichiamo il secondo eseguibile; è distinto dall'Extractor e fa il percorso inverso (Git → Azure). Il binario resta in `/tmp` del container.

```bash
# Scarica e rende eseguibile il Publisher della stessa release.
curl -fL https://github.com/Azure/apiops/releases/download/v6.0.1.1/publisher-linux-x64.zip \
  -o "$TOOLKIT_DIR/publisher.zip"
unzip -q "$TOOLKIT_DIR/publisher.zip" -d "$TOOLKIT_DIR/publisher"
chmod +x "$TOOLKIT_DIR/publisher/publisher"

# Apre la policy nel checkout Git, non quella nella directory temporanea.
code poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml
```

Cambiare soltanto il messaggio JSON da `pong` a `pong-toolkit`. Questo rende osservabile il publish effettivo: un semplice exit code 0 non dimostra da solo che il gateway abbia recepito la modifica.

```bash
# Controlla che sia cambiata solo la riga del messaggio; non modifica Azure.
git diff -- poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml
# Stage, commit e push della sola policy.
git add -- poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml
git commit -m "feat(apiops): change ping response with Toolkit"
git push origin poc/apiops-toolkit-to-cli
```

**Verificato:** l'utente ha confermato il diff atteso e il push del commit. Il comando seguente è stato fornito, ma al momento della stesura non abbiamo ancora ricevuto l'esito del Publisher e lo smoke test.

```bash
# Seleziona il commit ESATTO che ha modificato la policy, anche se HEAD
# è avanzato successivamente per un commit di sola documentazione.
POLICY_COMMIT=$(git log -1 --format=%H -- poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml)
# Prima di pubblicare: verifica nome e file cambiati, nessuna cancellazione.
git show --stat --oneline "$POLICY_COMMIT"

# PUBLISH EFFETTIVO: modifica Azure. Ricontrollare il target e il commit.
# env -u rimuove un eventuale CONFIGURATION_YAML_PATH ereditato.
# Il path assoluto (PWD è la root del repo) è il solo albero artefatti del PoC.
# COMMIT_ID circoscrive la pubblicazione alle differenze del commit;
# nel Toolkit legacy anche cancellazioni/override possono influire sul target.
env -u CONFIGURATION_YAML_PATH \
  AZURE_SUBSCRIPTION_ID="$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  AZURE_RESOURCE_GROUP_NAME=rg-apim-lab-toolkit-dev \
  API_MANAGEMENT_SERVICE_NAME=apim-lluthus-toolkit-dev \
  API_MANAGEMENT_SERVICE_OUTPUT_FOLDER_PATH="$PWD/poc/toolkit-to-cli/artifacts" \
  COMMIT_ID="$POLICY_COMMIT" \
  "$TOOLKIT_DIR/publisher/publisher" > "$TOOLKIT_DIR/publish.log" 2>&1
# Stampa l'exit code del Publisher, senza condividere log grezzi.
echo "Exit code: $?"
```

Il comando discusso originariamente usava `COMMIT_ID="$(git rev-parse HEAD)"` immediatamente dopo il commit della policy; questo è corretto solo se HEAD è ancora quel commit. La versione documentata identifica il commit della policy per non confonderlo con un successivo aggiornamento della guida. Fare attenzione a non usare un commit con rimozioni o modifiche fuori scope. Per il [Publisher v6.0.1.1](https://github.com/Azure/apiops/blob/v6.0.1.1/docs/apiops/3-apimTools/apiops-2-2-tools-publisher.md), se COMMIT_ID non è impostato vengono applicati tutti gli artefatti presenti nella directory, mentre con COMMIT_ID si considerano i cambiamenti e gli eventuali override. Non presumere che abbia un dry-run equivalente a quello della nuova CLI.


**Risultati confermati il 23/12:** Publisher legacy incrementale terminato con exit code 0; nel portale Ping ha restituito HTTP 200 e `pong-toolkit`. Controllo dell'inventario sul solo Toolkit DEV confermato dall'utente. Non abbiamo usato un secondo APIM né il publisher CLI del lab principale.

```bash
# Verifica che le due API siano ancora presenti, senza modificare Azure.
az apim api list -g rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --subscription 'Pagamento a consumo' --query '[].name' -o tsv

# Individua il commit esatto della policy legacy; HEAD potrebbe includere altri commit.
POLICY_COMMIT=$(git log -1 --format=%H -- poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml)
# Fissa la baseline con un tag annotato e pubblicalo su GitHub.
git tag -a poc-toolkit-v6.0.1.1-baseline "$POLICY_COMMIT" -m "Toolkit legacy verified"
git push origin refs/tags/poc-toolkit-v6.0.1.1-baseline
```

[Tag legacy](https://github.com/lluthus/azure-apim-enterprise-lab/tree/poc-toolkit-v6.0.1.1-baseline) creato e push riuscito (il credential helper gh ha mostrato un warning per un eseguibile mancante, ma Git ha confermato la creazione remota del tag). Il tag fissa il commit degli artefatti, non lo stato live di Azure. Non pubblicare in automatico dal tag.

### 14.8 Migrazione locale — nuova APIOps CLI 1.0.5

**Da qui in poi cambiamo strumento**, non target: zona sperimentale sempre `poc/toolkit-to-cli/artifacts`, APIM sempre Toolkit DEV. La [guida ufficiale alla migrazione](https://github.com/Azure/apiops-cli/blob/main/docs/guides/migration-from-v1.md) suggerisce una prova di compatibilità sullo stesso albero di artefatti con `--dry-run`. Nota: quella guida afferma che la pubblicazione incrementale non è disponibile nel Toolkit; la documentazione della specifica release legacy v6.0.1.1 descrive invece `COMMIT_ID`, e noi l'abbiamo usato con successo. La differenza importante verificata nel nostro lab è l'interfaccia CLI e il dry-run, non l'invenzione della pubblicazione incrementale.

Dalla root del checkout nel Dev Container:

```bash
# Verifica la versione installata (inizialmente ha restituito empty).
npm ls @azure-tools/apiops-cli --depth=0
# Legge i metadati dal registry npm, senza installare nulla.
npm view @azure-tools/apiops-cli version
# Prima di recepire il commit della guida remota, verifica che il working tree sia pulito.
git status --short --branch
# Aggiorna il branch in fast-forward, senza merge né modifica ad Azure.
git pull --ff-only origin poc/apiops-toolkit-to-cli

# Rende persistente nel branch il filtro Toolkit creato in /tmp.
cp -n "$TOOLKIT_DIR/configuration.extractor.yaml" poc/toolkit-to-cli/configuration.extractor.toolkit.yaml
# Mostra il filtro storico con apiNames.
cat poc/toolkit-to-cli/configuration.extractor.toolkit.yaml
```

Il registry ha restituito 1.0.5. Inizialmente avevamo provato un secondo progetto npm nella directory del PoC; **l'abbiamo annullato** perché il branch Git è già dedicato ed è più semplice riutilizzare il package.json della root. Dopo aver verificato con `git status --short --untracked-files=all -- poc/toolkit-to-cli` e `ls -la poc/toolkit-to-cli` che erano tutti file nuovi dell'installazione separata, abbiamo rimosso solo `poc/toolkit-to-cli/node_modules`, `package.json`, `package-lock.json` e `.gitignore` di quella sottodirectory, preservando il filtro e gli artefatti. Non ripetere questa rimozione senza verificare prima il contenuto e lo stato Git.

```bash
# Nel checkout root, esclude node_modules da Git (aggiungere una sola volta).
printf '\n/node_modules/\n' >> .gitignore
# Installa esattamente la versione della CLI nel package.json esistente;
# genera o aggiorna il lockfile e installa le dipendenze in node_modules.
npm install --save-exact @azure-tools/apiops-cli@1.0.5
# Verifica la versione realmente installata.
npm ls @azure-tools/apiops-cli --depth=0
```

Versioniamo package.json e package-lock.json, non node_modules. La nuova CLI è locale; i comandi usano `npx --no-install` così non scaricano una nuova versione. Il package.json di main non viene modificato dal branch del PoC.

### 14.9 Compatibilità e cutover sullo stesso target

```bash
# La sorgente è ancora l'albero artefatti del Toolkit; nessuna rigenerazione.
# Anteprima in sola lettura (non modificare Azure); no --delete-unmatched.
npx --no-install apiops publish \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --source ./poc/toolkit-to-cli/artifacts \
  --dry-run
```

**Risultato verificato:** quattro PUT: Api/toolkit-demo, ApiPolicy/toolkit-demo, ApiOperation/toolkit-demo/ping, ApiOperationPolicy/toolkit-demo/ping. 0 patch, 0 delete, 0 skip, 3.1 secondi. Nessun piano su Echo. Questo dimostra che la CLI interpreta i quattro file originali Toolkit.

```bash
# Applicazione effettiva del piano: modifica Azure, stesso target e stessi artefatti.
npx --no-install apiops publish \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --source ./poc/toolkit-to-cli/artifacts
```

Pubblicazione effettuata e test nel portale eseguito dall'utente. Il risultato atteso era 200 e pong-toolkit; l'utente ha risposto fatto, senza incollare il corpo della risposta intermedia. Il test successivo con pong-cli è invece confermato esplicitamente.

**Passaggio di responsabilità:** da questo punto usiamo solo il Publisher CLI sul target. Il Toolkit resta disponibile come riferimento storico; non lanciamo due writer concorrenti.

```bash
# Apre la policy nel repo: modificare esclusivamente pong-toolkit in pong-cli.
code poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml
# Controlla il working tree.
git status --short

# Commit separato del tooling e del filtro storico.
git add -- .gitignore package.json package-lock.json \
  poc/toolkit-to-cli/configuration.extractor.toolkit.yaml
git commit -m "chore(apiops): pin CLI version and preserve Toolkit filter"

# Commit della sola policy, per rendere precisa l'operazione incrementale.
git add -- poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml
git commit -m "feat(apiops): manage ping response with CLI"

# Verifica che l'ultimo commit abbia solo la modifica alla policy.
git show --stat --oneline HEAD
```

Come per il Toolkit, scegliere il commit esatto della policy; all'epoca del test era HEAD. A distanza di tempo non usare HEAD se sono stati aggiunti altri commit, per esempio documentazione. La forma seguente seleziona il commit per path.

```bash
# Individua il commit della policy e controlla che sia quello voluto.
POLICY_COMMIT=$(git log -1 --format=%H -- poc/toolkit-to-cli/artifacts/apis/toolkit-demo/operations/ping/policy.xml)
git show --stat --oneline "$POLICY_COMMIT"

# Dry-run incrementale: sola lettura e nessuna cancellazione desiderata.
npx --no-install apiops publish \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --source ./poc/toolkit-to-cli/artifacts \
  --commit-id "$POLICY_COMMIT" --dry-run
```

**Piano incrementale verificato:** un solo PUT ApiOperationPolicy/toolkit-demo/ping (2.6 s). Nessuna altra azione riportata.

```bash
# Publish effettivo del commit della policy (modifica il solo Toolkit DEV).
npx --no-install apiops publish \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --source ./poc/toolkit-to-cli/artifacts \
  --commit-id "$POLICY_COMMIT"
# Dopo lo smoke test, pubblica i commit sul solo branch sperimentale.
git push origin poc/apiops-toolkit-to-cli
```

**Esito esplicito 23/12:** dal portale Test → Ping l'utente ha ottenuto `pong-cli`. Push confermato. Cutover locale riuscito: la CLI ha letto, ripubblicato e modificato una configurazione originariamente esportata dal Toolkit, senza cambiare istanza o formato di quelle quattro risorse.

### 14.10 Confronto locale degli Extractor sullo stesso stato live (28/12/2026)

Il 28 dicembre l'utente ha confermato che Toolkit DEV è ancora attivo. Dal terminale Bash del Dev Container, nella root `/workspaces/azure-apim-enterprise-lab`, abbiamo verificato il branch `poc/apiops-toolkit-to-cli` e lo stato `Succeeded`:

```bash
# Controlla branch e working tree, senza scrivere su Azure.
git status -sb
# Controlla il provisioning state del solo Toolkit DEV.
az apim show -g rg-apim-lab-toolkit-dev -n apim-lluthus-toolkit-dev \
  --subscription 'Pagamento a consumo' --query provisioningState -o tsv
# Se il working tree è pulito, recupera i commit della guida già pubblicati.
git pull --ff-only
# Controlla la versione locale della CLI fissata nel package.json.
npm ls @azure-tools/apiops-cli --depth=0
```

**Obiettivo:** confrontare Toolkit .NET v6.0.1.1 e CLI TypeScript/Node.js 1.0.5 senza ripubblicare o modificare la configurazione live. Entrambi leggono lo stesso stato attuale (`pong-cli`), non il tag storico `pong-toolkit`. Confrontare il tag storico con una nuova estrazione confonderebbe la modifica funzionale intenzionale con le differenze degli strumenti.

#### Filtro dedicato CLI

```bash
# Controlla i file già presenti; non sovrascrivere un filtro esistente.
ls -1 poc/toolkit-to-cli
# Se il filtro CLI non esiste, copia tutte le esclusioni del filtro root,
# cambiando soltanto il nome dell'API. Il Toolkit legacy usa apiNames.
sed 's/partner-catalog/toolkit-demo/' configuration.extractor.yaml \
  > poc/toolkit-to-cli/configuration.extractor.cli.yaml
# Verifica il contenuto della nuova configurazione, prima di usarla.
cat poc/toolkit-to-cli/configuration.extractor.cli.yaml
# Controlla che l'unica differenza sia il selettore dell'API.
diff -u configuration.extractor.yaml poc/toolkit-to-cli/configuration.extractor.cli.yaml
```

Con la CLI v1.0.5 un tipo omesso dal filtro significa includere tutto di quel tipo; `[]` significa non includere alcun elemento. `--no-transitive` disabilita separatamente l'inclusione delle dipendenze. Manteniamo quindi tutte le esclusioni esplicite. [Riferimento ufficiale della versione utilizzata](https://github.com/Azure/apiops-cli/blob/v1.0.5/docs/commands/extract.md#filter-configuration).

#### Estrarre con entrambi gli strumenti

Le due directory temporanee sono fisicamente sotto `/tmp` del container Linux, non nel repository, non nella cartella Temp di Windows. Le estrazioni sono in sola lettura rispetto ad Azure; i programmi scrivono soltanto i file locali nelle nuove directory. Non pubblicare né copiare gli export completi in Git.

```bash
# Crea una directory nuova per la CLI.
CLI_DIR=$(mktemp -d /tmp/apiops-cli.XXXXXX)
# Usa la CLI già installata, filtro esplicito, niente dipendenze transitive;
# scrive stdout e stderr in un log locale, fuori dal repository.
npx --no-install apiops extract \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --filter poc/toolkit-to-cli/configuration.extractor.cli.yaml \
  --output "$CLI_DIR/artifacts" --no-transitive > "$CLI_DIR/extract.log" 2>&1
# Verifica subito il codice di uscita del comando precedente.
printf 'Exit code: %s\n' "$?"
# Elenca i file senza mostrarne il contenuto.
find "$CLI_DIR/artifacts" -type f -printf '%P\n' | sort
# Verifica che la risposta attuale sia stata estratta.
grep -Fq 'pong-cli' "$CLI_DIR/artifacts/apis/toolkit-demo/operations/ping/policy.xml" \
  && echo 'OK: pong-cli estratto'
```

Risultato: exit code 0; controllo confermato dall'utente.

```bash
# Cerca l'eseguibile legacy già scaricato il 23/12, senza scaricarlo di nuovo.
find /tmp -maxdepth 3 -type f -path '*/extractor/extractor' -print 2>/dev/null
# Usa il percorso trovato (esempio della sessione; può cambiare).
LEGACY_EXTRACTOR=/tmp/tmp.clCXmE59Qe/extractor/extractor
# Crea una directory fresca e separata per il Toolkit.
LEGACY_DIR=$(mktemp -d /tmp/apiops-toolkit.XXXXXX)
# L'eseguibile .NET precompilato usa variabili d'ambiente per configurarsi.
# Il filtro Toolkit versionato sceglie toolkit-demo tramite apiNames.
env \
  AZURE_SUBSCRIPTION_ID="$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  AZURE_RESOURCE_GROUP_NAME=rg-apim-lab-toolkit-dev \
  API_MANAGEMENT_SERVICE_NAME=apim-lluthus-toolkit-dev \
  API_MANAGEMENT_SERVICE_OUTPUT_FOLDER_PATH="$LEGACY_DIR/artifacts" \
  CONFIGURATION_YAML_PATH="$PWD/poc/toolkit-to-cli/configuration.extractor.toolkit.yaml" \
  API_SPECIFICATION_FORMAT=OpenAPIV3Yaml \
  "$LEGACY_EXTRACTOR" > "$LEGACY_DIR/extract.log" 2>&1
# Controlla subito se l'estrazione è riuscita.
printf 'Exit code: %s\n' "$?"
```

Risultato legacy: exit code 0. Se l'eseguibile non esiste più, riutilizzare la procedura di download della release ufficiale §14.5, non un binario casuale. Non modificare la configurazione live tra le due estrazioni.

#### Confronto del perimetro e dei file

```bash
# Elenca solo le categorie di risorse estratte.
echo 'Legacy Toolkit:'
ls -1 "$LEGACY_DIR/artifacts"
echo 'New CLI:'
ls -1 "$CLI_DIR/artifacts"
# Elenca i file relativi della sola API, per confrontarne la struttura.
echo 'Legacy:'
find "$LEGACY_DIR/artifacts/apis/toolkit-demo" -type f -printf '%P\n' | sort
echo 'CLI:'
find "$CLI_DIR/artifacts/apis/toolkit-demo" -type f -printf '%P\n' | sort
```

| Risultato osservato | Toolkit v6.0.1.1 | CLI 1.0.5 |
|---|---|---|
| Categorie esportate | apis, groups, policy.xml, products, subscriptions | apis |
| File sotto toolkit-demo | 4 | 5 |
| File comuni | apiInformation.json, specification.yaml, policy.xml, operations/ping/policy.xml | gli stessi |
| File aggiuntivo | — | operations/ping/operationInformation.json |

Questo risultato riguarda i filtri che abbiamo usato: il filtro legacy seleziona l'API ma in questa prova esporta anche altre categorie; il filtro CLI consente di restringere esplicitamente il perimetro. Il file aggiuntivo della CLI rappresenta separatamente i metadata dell'operazione.

```bash
# Controlla metodo e route dai metadata della nuova CLI.
jq '.properties | {method, urlTemplate}' \
  "$CLI_DIR/artifacts/apis/toolkit-demo/operations/ping/operationInformation.json"
# Confronta la policy Ping, ignorando solo CR alla fine delle righe.
diff --strip-trailing-cr -u \
  "$LEGACY_DIR/artifacts/apis/toolkit-demo/operations/ping/policy.xml" \
  "$CLI_DIR/artifacts/apis/toolkit-demo/operations/ping/policy.xml"
# Exit code 0: identici dopo la normalizzazione delle terminazioni di riga.
printf 'Exit code: %s\n' "$?"
# Confronta la policy API-level.
diff --strip-trailing-cr -q "$LEGACY_DIR/artifacts/apis/toolkit-demo/policy.xml" "$CLI_DIR/artifacts/apis/toolkit-demo/policy.xml"
printf 'Exit code: %s\n' "$?"
# Confronta il contratto OpenAPI.
diff --strip-trailing-cr -q "$LEGACY_DIR/artifacts/apis/toolkit-demo/specification.yaml" "$CLI_DIR/artifacts/apis/toolkit-demo/specification.yaml"
printf 'Exit code: %s\n' "$?"
# Mostra solo le proprietà essenziali, non tutti i metadata ambientali.
echo 'Legacy:'
jq '.properties | {path, protocols, subscriptionRequired}' "$LEGACY_DIR/artifacts/apis/toolkit-demo/apiInformation.json"
echo 'CLI:'
jq '.properties | {path, protocols, subscriptionRequired}' "$CLI_DIR/artifacts/apis/toolkit-demo/apiInformation.json"
```

**Evidenze verificate:** GET /ping; differenza iniziale nella policy Ping limitata alle terminazioni di riga, exit code 0 con `--strip-trailing-cr`. Anche policy API-level e specification.yaml hanno restituito 0 con tale opzione. Metadata selezionati identici: path toolkit-demo, protocols [https], subscriptionRequired true. Abbiamo confrontato i contenuti comuni e i campi essenziali, non tutti i metadata né tutte le API possibili. Nessuna prova di parità universale, nessun nuovo Publisher eseguito. Il tag legacy e gli artefatti versionati rimangono il riferimento del cutover.

```bash
# Versiona solo il filtro CLI controllato, non gli export temporanei.
git add -- poc/toolkit-to-cli/configuration.extractor.cli.yaml
git commit -m "chore(apiops): add CLI extractor filter for Toolkit PoC" -- poc/toolkit-to-cli/configuration.extractor.cli.yaml
# Pubblica sul branch sperimentale, senza toccare main.
git push origin poc/apiops-toolkit-to-cli
```

Filtro CLI presente sul branch remoto e verificato. Nessun identificativo reale o log grezzo aggiunto. Entrambi i filtri sono ora versionati.

### 14.11 Integrazione GitHub Actions isolata — OIDC e CLI Extractor verificati (28/12/2026)

Il confronto Publisher ed Extractor locale è concluso. Le workflow ereditate dal lab principale puntano al DEV originale: selezionare un branch non cambia automaticamente il target. In questo PoC **non avviare i workflow ereditati** e non modificare main.

#### Identità e autorizzazione, configurate da portale

1. GitHub → Settings → Environments: creare `toolkit-dev`, con Deployment branches and tags → Selected branches and tags → solo `poc/apiops-toolkit-to-cli`. Per lo smoke test in sola lettura non sono stati richiesti reviewer e wait timer.
2. Azure Portal → Microsoft Entra ID → App registrations: registrare `apim-toolkit-dev-extractor-oidc`, single tenant, nessuna redirect URI e nessun client secret.
3. Dall'istanza APIM `apim-lluthus-toolkit-dev` → Access control (IAM): assegnare **API Management Service Reader Role** al service principal dell'app, con scope limitato a quella risorsa. Non assegnare il ruolo al gruppo di risorse né alla subscription per far funzionare un controllo più ampio.
4. App registration → Certificates & secrets → Federated credentials → Add credential, scenario GitHub Actions deploying Azure resources. Organization `lluthus`, repository `azure-apim-enterprise-lab`, Entity type Environment, GitHub environment name `toolkit-dev`, nome credenziale `github-toolkit-dev`. Usare issuer `https://token.actions.githubusercontent.com`, audience `api://AzureADTokenExchange` e subject esatto previsto dal repository e dall'environment (inclusi gli ID GitHub immutabili quando previsti).
5. Nell'environment GitHub `toolkit-dev` creare i tre secret `AZURE_CLIENT_ID` (Application client ID), `AZURE_TENANT_ID` (Directory tenant ID), `AZURE_SUBSCRIPTION_ID` (ID della subscription Pagamento a consumo). Valori tenuti fuori dal repository pubblico; sono identificatori, non password. Il token è ottenuto tramite federazione.
6. Nello stesso environment creare le variabili `APIM_RESOURCE_GROUP=rg-apim-lab-toolkit-dev` e `APIM_SERVICE_NAME=apim-lluthus-toolkit-dev`. Questi nomi sono configurazione del target, non credenziali.

Il client OAuth 2.0 qui è la workload identity della pipeline; l'app registration descrive l'identità, mentre il service principal riceve le autorizzazioni RBAC. GitHub rilascia un JWT per il job (issuer GitHub, audience per lo scambio, subject del repository/environment); Entra verifica la federazione e rilascia un token per Azure Resource Manager. ARM verifica RBAC e consente la lettura dell'istanza. L'environment limita quali job possono usare la configurazione; non sostituisce la federazione o RBAC. Il client Partner Catalog invece opera sul **data plane**, chiama il gateway e usa gli scope della API; l'Extractor opera sul **management plane**.

Fonti: [Microsoft OIDC per GitHub Actions](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect), [GitHub OIDC e subject](https://docs.github.com/en/actions/reference/security/oidc), [RBAC APIM](https://learn.microsoft.com/en-us/azure/api-management/api-management-role-based-access-control).

#### Primo smoke test: autenticazione e autorizzazione senza Extractor

Workflow versionato: [check-apim-toolkit-oidc.yml](https://github.com/lluthus/azure-apim-enterprise-lab/blob/21370f1c0515a5a6368ba5809accdee3cb7a2c8c/.github/workflows/check-apim-toolkit-oidc.yml).
- Trigger push limitato al branch del PoC e al path del workflow; non è necessario inserire il file su main. Un nuovo workflow manuale con `workflow_dispatch` richiede invece il file sul default branch.
- Runner GitHub-hosted Ubuntu; environment Toolkit; `id-token: write` permette di richiedere il token OIDC, non autorizza scritture Azure.
- Validazione esatta dei nomi RG e APIM prima del login, legati alle variabili d'environment.
- Azure Login v3.1.0 pin al commit SHA, federazione senza client secret. L'ultimo step esegue unicamente `az apim show` con subscription, gruppo e nome espliciti, restituendo il solo provisioning state. Non serve leggere il parent resource group: il ruolo è sulla risorsa APIM.
- [Run 52327304107](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52327304107): successo verificato, login e lettura APIM passati, output `Succeeded`. Nessuna scrittura.

#### Secondo test: CLI Extractor sul runner (senza upload e senza publish)

Workflow versionato: [run-toolkit-cli-extractor.yml](https://github.com/lluthus/azure-apim-enterprise-lab/blob/46e8f516e7e0b16be2880e1c0c9020c3be86d739/.github/workflows/run-toolkit-cli-extractor.yml), creato direttamente sul branch dal dot su richiesta dell'utente. Il push del solo workflow avvia il test.
- Stesso environment e guard del target; `contents: read` consente il checkout, senza persistere le credenziali Git.
- Checkout porta sul runner Linux la versione del repository che ha attivato il job. Setup Node.js 22, `npm ci` scarica e installa le dipendenze del package-lock.json alla root; CLI 1.0.5. Le action esterne sono pin a SHA.
- Azure Login usa la federazione già provata; la CLI sfrutta il login Azure CLI. `npx --no-install apiops extract` usa il pacchetto appena installato, non effettua una nuova installazione.
- L'output è `$RUNNER_TEMP/toolkit-artifacts`: directory temporanea fisicamente sul runner GitHub-hosted, diversa da `/tmp` del Dev Container e da Windows Temp. Il log resta sul runner, non viene caricato sul repository pubblico.
- Filtro dedicato `poc/toolkit-to-cli/configuration.extractor.cli.yaml` e `--no-transitive` restringono l'estrazione alla singola API. I test controllano che esista solo la categoria apis, solo toolkit-demo in essa e che la policy Ping contenga pong-cli. Non è una validazione generale di tutte le risorse APIM.

[Run 52389980716](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52389980716): **successo verificato**. Tutti gli step verdi, output `CLI extraction verified: toolkit-demo only.` Nessun export caricato, nessuna PR, nessuna modifica Azure.

Per riallineare il checkout locale nel terminale Bash del Dev Container, dalla root `/workspaces/azure-apim-enterprise-lab`:

```bash
# Verifica il branch e che il working tree sia pulito.
git status -sb
# Solo se sei sul branch del PoC e non hai modifiche locali in conflitto,
# recupera i commit GitHub, senza merge commit e senza azioni Azure.
git pull --ff-only
```

#### Terzo test: solo dry-run del Publisher con il Reader (28/12/2026)

[Workflow dedicato](https://github.com/lluthus/azure-apim-enterprise-lab/blob/a8d4308d367d4123c1f8dc938ebb992f4737a65d/.github/workflows/run-toolkit-cli-publisher-dry-run.yml), branch PoC e medesimo environment Reader; target verificato, nessun writer. La CLI utilizza gli artifact versionati in `poc/toolkit-to-cli/artifacts`, filtro CLI dedicato, `--no-transitive --dry-run`; il piano resta nel runner temp. Valida esattamente i quattro PUT attesi e l'assenza di patch e cancellazioni, senza stampare il contenuto delle risorse.

**Esito:** [run diagnostico 52396401496](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52396401496): login OIDC riuscito e stato dell'istanza verificato; il comando CLI è terminato con exit code 2, HTTP 403 `AuthorizationFailed`. I log diagnostici stampano solo categorie e il nome della operazione ARM negata: `Microsoft.Resources/subscriptions/resourceGroups/read`.

Non è un problema di credenziali federate né una prova che servano permessi di scrittura: il Publisher tenta di leggere il resource group padre, che non è accessibile con un ruolo assegnato soltanto all'istanza APIM. Le assegnazioni di RBAC si ereditano verso risorse figlie, non verso genitori. Il dry-run non ha completato il piano e nessuna modifica Azure è stata effettuata.

**Correzione verificata (28/12, 23:33 ora italiana):** l'utente ha confermato l'assegnazione del ruolo built-in `Reader` sul solo resource group `rg-apim-lab-toolkit-dev` alla medesima identità `apim-toolkit-dev-extractor-oidc`. Nessun Contributor, nessun accesso all'intera subscription. Il ruolo Reader conferisce sola lettura delle risorse nello scope; per un gruppo condiviso valutare una custom role ancora più granulare, limitata a resourceGroups/read.

Abbiamo rieseguito lo stesso job fallito, senza cambiare il workflow o gli artifact: [run 52396401496, tentativo 2](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52396401496/attempts/2) **verde**.
- Exit code 0.
- Quattro PUT pianificati: Api/toolkit-demo, ApiPolicy/toolkit-demo, ApiOperation/toolkit-demo/ping, ApiOperationPolicy/toolkit-demo/ping.
- 0 patch, 0 cancellazioni. Il controllo allowlist è riuscito.
- Nessun apply: il Reader può pianificare, non pubblicare. Questo test verifica il perimetro del piano, non le autorizzazioni per il Publisher reale.

#### Quarto test: identità Writer con scope API (28–29/12/2026)

Configurazioni riferite dall'utente:
- Environment separato `toolkit-dev-publisher` limitato al branch `poc/apiops-toolkit-to-cli`; richiesto reviewer umano (l'utente per questo lab singolo) con self-review consentita. Il comportamento del gate va verificato nel run.
- App Entra `apim-toolkit-dev-publisher-oidc`, single tenant, nessuna redirect URI/client secret, FIC `github-toolkit-dev-publisher` per l'environment Writer. Tre secret (Application client ID del Writer, tenant, subscription) e due variabili target nello stesso environment.
- Reader sul solo RG Toolkit anche per il Writer; custom role `APIM Toolkit API Publisher` con solo quattro azioni di scrittura: `Microsoft.ApiManagement/service/apis/write`, `Microsoft.ApiManagement/service/apis/policies/write`, `Microsoft.ApiManagement/service/apis/operations/write`, `Microsoft.ApiManagement/service/apis/operations/policies/write`. Nessun delete. AssignableScopes limitato al RG, assegnazione effettiva al solo `toolkit-demo` e figli, non a tutta l'istanza. [Riferimento Microsoft](https://learn.microsoft.com/en-us/azure/api-management/api-management-role-based-access-control#custom-roles).

La risoluzione del custom role per nome nella prima assegnazione ha dato 'Role ... doesn't exist'. Il controllo esplicito via `az role definition list --name 'APIM Toolkit API Publisher' --resource-group rg-apim-lab-toolkit-dev --subscription 'Pagamento a consumo' --query 'length(@)' -o tsv` ha restituito 1. Recuperato quindi l'ID del ruolo allo scope RG con `--query '[0].id' -o tsv`; usato nell'assegnazione via Azure CLI, verificando lo scope ARM restituito da `az apim api show` per toolkit-demo e l'Object ID del service principal (non l'Object ID dell'app registration). L'utente ha confermato il messaggio 'Publisher role assigned to toolkit-demo only.'.

#### Comandi RBAC riproducibili per il Writer

Da Bash nel Dev Container, root `/workspaces/azure-apim-enterprise-lab`, con account Azure autorizzato nel lab. Prima assegnare Reader sul RG via portale al service principal Writer. La creazione del ruolo custom e l'assegnazione cambiano Azure RBAC, non il contenuto dell'API. Nessun identificativo reale salvato nel repository.

```bash
# Recupera ID subscription senza stamparlo e costruisce lo scope del gruppo.
SUB_ID=$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)
RG_SCOPE="/subscriptions/$SUB_ID/resourceGroups/rg-apim-lab-toolkit-dev"

# Crea la definizione con sole quattro azioni write; non assegnarla ancora.
# jq produce il JSON in memoria, quindi non crea file con ID ambientali.
az role definition create --role-definition "$(jq -n --arg scope "$RG_SCOPE" '{
  Name: "APIM Toolkit API Publisher",
  Description: "Update an API, its operations and policies",
  Actions: [
    "Microsoft.ApiManagement/service/apis/write",
    "Microsoft.ApiManagement/service/apis/policies/write",
    "Microsoft.ApiManagement/service/apis/operations/write",
    "Microsoft.ApiManagement/service/apis/operations/policies/write"
  ],
  NotActions: [], DataActions: [], NotDataActions: [],
  AssignableScopes: [$scope]
}')" --subscription "$SUB_ID" --query roleName -o tsv

# Verifica esistenza del ruolo allo scope RG, senza stamparne l'ID.
az role definition list --name 'APIM Toolkit API Publisher' \
  -g rg-apim-lab-toolkit-dev --subscription 'Pagamento a consumo' \
  --query 'length(@)' -o tsv
# Atteso: 1.
```

```bash
# Subshell: esce al primo errore senza terminare il terminale.
(
  set -euo pipefail

  # Risolve il ruolo a scope RG. Usare l'ID anziché il nome nell'assegnazione.
  ROLE_ID=$(az role definition list --name 'APIM Toolkit API Publisher' \
    -g rg-apim-lab-toolkit-dev --subscription 'Pagamento a consumo' \
    --query '[0].id' -o tsv)

  # Legge il resource ID effettivo della singola API.
  API_SCOPE=$(az apim api show --subscription 'Pagamento a consumo' \
    -g rg-apim-lab-toolkit-dev --service-name apim-lluthus-toolkit-dev \
    --api-id toolkit-demo --query id -o tsv)

  # Ricava l'Object ID del service principal, non dell'app registration.
  SP_ID=$(az ad sp list \
    --filter "displayName eq 'apim-toolkit-dev-publisher-oidc'" \
    --query '[].id' -o tsv)

  # Si ferma se manca lo scope, il ruolo o una singola identità.
  [[ "$ROLE_ID" == */roleDefinitions/* ]]
  [[ "$API_SCOPE" == */apis/toolkit-demo ]]
  [[ "$SP_ID" =~ ^[0-9a-fA-F-]{36}$ ]]

  # Assegna la sola autorizzazione write al sotto-resource API.
  az role assignment create --assignee-object-id "$SP_ID" \
    --assignee-principal-type ServicePrincipal --role "$ROLE_ID" \
    --scope "$API_SCOPE" -o none

  echo 'Publisher role assigned to toolkit-demo only.'
)
```

L'output di successo è stato confermato dall'utente. Il ruolo non include delete; la definizione è assignable nel RG ma l'effettivo scope di assegnazione è la sola API.

#### Pipeline con piano e apply protetto (verificata)

Commit [68f725a](https://github.com/lluthus/azure-apim-enterprise-lab/commit/68f725aaf78c67f26c115a45fc5ae7a642291bfa): modifica unicamente il mock Git da pong-cli a pong-cli-actions, marker per provare una modifica osservabile. Non è stato applicato direttamente ad Azure.

Workflow [run-toolkit-cli-publisher.yml](https://github.com/lluthus/azure-apim-enterprise-lab/blob/b9d5f380276fa83e2456796e314df60f320e9428/.github/workflows/run-toolkit-cli-publisher.yml): due job sullo stesso commit. Prima preview con environment Reader e allowlist dei quattro PUT, poi apply separato con environment Writer, dopo approvazione prevista. Ricalcola il piano prima dell'apply, senza delete; verifica la policy live tramite Extractor senza upload. Concurrency limita i publisher di questo workflow.

[Run 52406339258](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52406339258): preview verde (4 PUT attesi, 0 patch/delete). Login Writer fallito con `AADSTS700016` (app non trovata nel tenant). Step apply saltato; **nessuna modifica Azure**. Da correggere/verificare Application (client) ID dell'app Writer e Directory (tenant) ID nei secret. Il job Writer è partito senza che si sia potuta osservare una fase di attesa del reviewer: prima del retry accertare che Required reviewers sia effettivamente attivo e che non sia stato bypassato. Non aumentare RBAC per risolvere un errore di autenticazione.

#### Correzione del gate e della federazione, pubblicazione effettiva verificata (29/12/2026)

- Dopo il primo run il client ID/tenant sono stati ricontrollati dall'utente. Il job Writer era partito senza attesa osservabile; aggiunto un controllo fail-closed in [workflow finale, commit a21f826](https://github.com/lluthus/azure-apim-enterprise-lab/blob/a21f8264d391a193727c20495fdf1ba1bbeac4ee/.github/workflows/run-toolkit-cli-publisher.yml). Il job Writer ha `actions: read`, `contents: read` e `id-token: write`. Prima del checkout e di Azure Login interroga l'API GitHub del run (/actions/runs/{run_id}/approvals) e verifica con jq che esista un'approvazione per l'environment toolkit-dev-publisher da parte del reviewer lluthus. Se assente, stop; nessun login né scrittura. [API approvazioni GitHub](https://docs.github.com/en/rest/actions/workflow-runs#get-the-review-history-for-a-workflow-run).
- [Run 52407519578](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52407519578), tentativo 1: reader verde, nessuna approvazione registrata; guard ha correttamente bloccato il Writer prima del login. L'utente ha configurato Required reviewers, selezionando se stesso e salvando; self-review consentita soltanto per il lab.
- Tentativo 2: stato Waiting, utente ha approvato. Guard verde; Azure Login ha restituito AADSTS700213, cioè nessuna federated credential corrispondente al subject emesso. Non è errore RBAC. Verificati issuer GitHub, audience api://AzureADTokenExchange, subject immutabile con numeri identificativi di owner e repository e suffisso `:environment:toolkit-dev-publisher`. L'utente ha corretto la federazione.
- Tentativo 3: stato Waiting, approvazione manuale e guard confermati. Login OIDC Writer riuscito. Dry-run ripetuto e verificato: quattro PUT allowlist, 0 patch, 0 delete. Applicazione effettiva exit code 0; successiva estrazione limitata alla sola toolkit-demo ha verificato la policy live contenente `pong-cli-actions`. Nessun upload, nessun'altra API inclusa nel piano.

**Evidenza:** [run 52407519578, tentativo riuscito](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52407519578), job 162114971907; log 'Human approval verified for toolkit-dev-publisher.', 'Publisher apply returned 0.', 'Live policy verified: pong-cli-actions.'. Il Reader continua a operare nel solo environment toolkit-dev, il Writer ha accesso mirato e non ci sono writer concorrenti.

#### Ultimo smoke test e conclusione del PoC (29/12/2026)

Dal portale APIM → toolkit-demo → GET /ping → Test, l'utente ha confermato il messaggio **pong-cli-actions**. La policy contiene status 200; il codice HTTP non è stato riportato separatamente dall'utente. Il test runtime conferma che la configurazione live verificata da ARM è attiva anche sul gateway.

| Strumento | Contesto di pubblicazione | Marker verificato |
|---|---|---|
| Toolkit legacy .NET v6.0.1.1 | Locale, Publisher incrementale | pong-toolkit |
| APIOps CLI 1.0.5 | Locale, Publisher incrementale | pong-cli |
| APIOps CLI 1.0.5 | GitHub Actions, Publisher approvato | pong-cli-actions |

È sempre la stessa API mock toolkit-demo nella stessa istanza Toolkit DEV. I marker diversi sono stati scelti intenzionalmente per attribuire il risultato al Publisher eseguito. Il PoC dimostra compatibilità nell'ambito della singola API: estrazione e pubblicazione locale su artefatti Toolkit tramite i due strumenti, confronto a parità di stato live, integrazione CI/CD della nuova CLI con Reader, Writer API-scoped, gate, dry-run e test runtime. Non dimostra che il Publisher legacy sia stato eseguito in GitHub Actions (è stato eseguito localmente), né equivalenza universale di tutte le risorse APIM. Non servono ulteriori publisher sulla stessa istanza per dichiarare conclusa questa migrazione, salva una futura prova separata CI/CD legacy.

Riallineare il checkout locale tramite `git pull --ff-only` sul solo branch PoC e con working tree pulito. Prossima esercitazione: PoC separato OData policy fragments e context variables. Non eseguire le Actions ereditate verso DEV originale.

Azure Pipelines può puntare allo stesso APIM utilizzando una service connection con workload identity federation; non serve un secondo APIM solo per confrontare i due sistemi CI/CD. Distinguere il motore APIOps dalla piattaforma di orchestrazione; usare identità separate e un solo writer autorizzato alla volta. Questo resta un PoC successivo. [Architettura APIOps Microsoft](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops) e [service connection Azure Pipelines](https://learn.microsoft.com/en-us/azure/devops/pipelines/library/connect-to-azure).

Al prossimo avvio verificare nuovamente lo stato reale del RG e APIM prima di decidere se ripristinarli. Nessuna cancellazione eseguita da questa guida.
