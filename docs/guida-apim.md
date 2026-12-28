# Guida pratica ad Azure API Management

Partiamo da un’API vuota e le facciamo restituire un prodotto di esempio, senza deployare un backend. Poi usiamo APIOps per portare la configurazione dal portale a Git. Se non hai mai usato APIM, segui gli esercizi nell’ordine.

**Verificato nel lab:** Echo API risponde, il mock restituisce il JSON previsto e APIOps estrae sia la specifica sia la policy. Il template Bicep compila, DEV è stato ricreato con azd e il mock è stato ripubblicato. La rev 2 JWT è ora in Git; la sua ricostruzione completa su un’istanza nuova resta da collaudare.

Cerchi un comando già usato? Parti dall’[indice dei comandi del lab](#12-indice-dei-comandi-del-lab).


## Mappa del corso e dei PoC

Il programma della [Azure API Management Masterclass di Nitish Shete](https://www.udemy.com/course/azure-api-management-masterclass/) è l’indice del lab personale. Copriamo tutte le sezioni: un micro-PoC per ogni concetto pratico, un breve ripasso per le lezioni teoriche. Non serve creare risorse per intro, quiz o chiusura. Segniamo qui le prove riuscite e teniamo nella Learning Roadmap il focus della prossima sessione. I numeri si riferiscono all’indice del corso, non ai capitoli di questa guida; i quiz non sono inclusi nelle fasce delle lezioni.

| Sezione Udemy | Lezioni numerate | Copertura nel lab |
| --- | --- | --- |
| 1. Azure e costi | 1–8 | Parziale: sottoscrizione, resource group, regione e scelta del tier. |
| 2. Fondamenti API (opzionale) | 9–21 | Parziale: GET e percorso REST di Partner Catalog; usare il resto come ripasso mirato. |
| 3. Primi passi in APIM | 22–36 | Parziale: istanza, Echo API e chiamate con e senza subscription key. |
| 4. Backend, policy, debug, cache ed export | 37–53 | Parziale: mock ed export verificati; backend, tracing, cache e altri scope da approfondire. |
| 5. Sicurezza e Developer Portal | 54–71 | In corso: JWT e autorizzazione con `Catalog.Read` verificati su DEV rev 2 (lezione 57). Rate limiting verificato su DEV rev 3; Developer Portal ancora da provare. |
| 6. Bilanciamento, circuit breaker e credenziali | 72–77 | Da fare. |
| 7. Networking | 78–86 | Da fare. |
| 8. APIOps | 87–98 | Parziale: estrazione e publish completo DEV verificati; approvazione PROD da collaudare. |
| 9. Resilienza, ripristino e dominio | 99–112 | Da fare. |
| 10. Gateway self-hosted su Kubernetes | 113–119 | Da fare. |
| 11. Log e monitoraggio | 120–126 | Da fare. |
| 12. MCP, API per LLM, AI Gateway e API Center | 127–142 | Da fare. |
| 13. Chiusura del corso | 143–144 | Riepilogo, senza PoC. |
| 14. Appendice | 145–151 | Da rivedere: gestione errori (148), frammenti di policy (149), retry e payload (150). |

## Come scegliere la modalità APIOps

**Extractor legge da Azure e scrive file. Publisher legge file approvati in Git e applica configurazione ad Azure.** Non sono due metà di una sincronizzazione continua: la PR e il commit approvato separano le due operazioni. [Architettura APIOps di Microsoft](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops)

### Da dove parte la modifica?

| Modalità | Come funziona | Esempio del lab |
| --- | --- | --- |
| **Portal-first, estrazione locale** | Modifica APIM DEV, estrai in una cartella temporanea, rivedi e prepara tu la PR. L’estrazione non modifica Azure. | Rev 2 JWT e rev 3 rate limiting, PR #15 e #16. |
| **Portal-first, estrazione su GitHub** | Dopo la modifica in APIM avvia l’Extractor: il workflow può estrarre, controllare e, solo se abilitato, caricare gli artefatti e aprire la PR. Review e merge restano separati. | GitHub DEV ha estratto e verificato i file; upload e PR automatici non sono ancora collaudati. La versione su `main` è ora in sola verifica: non carica file e non apre PR. |
| **Git-first** | Modifica i file direttamente in un branch e apri una PR. Non serve modificare APIM dal portale né avviare l’Extractor. | PR #17: rimozione dei soli `id` ARM al livello radice di cinque JSON. |

### Quanto estrarre?

| Modalità | Comando o scelta | Quando usarla |
| --- | --- | --- |
| **Completa** | `apiops extract …` senza `--filter`; nello scaffold, **Extract All APIs**. | Inventario o baseline di un’istanza che il repo deve governare per intero. Falla localmente o in un ambiente controllato: può includere risorse oltre alle API, come prodotti, gruppi e subscription APIM. |
| **Filtrata** | `apiops extract … --filter configuration.extractor.yaml`. | Cambi ordinari su un perimetro preciso, per esempio Partner Catalog. La chiave `apis` filtra solo il tipo API; i tipi omessi non sono esclusi per questo. Usa `[]` per escludere esplicitamente un tipo. |
| **Filtrata senza dipendenze aggiunte** | Aggiungi `--no-transitive` alla precedente. | Quando dipendenze come i Named Values sono gestite separatamente. Nel lab li predisponiamo nell’ambiente. Verifica che il target abbia davvero ciò che le policy referenziano. |

Il perimetro di estrazione **non** è un controllo di pubblicabilità: i file estratti possono ancora contenere identificatori, URL interni o metadati dell’istanza. Il filtro e `--no-transitive` non riscrivono i campi JSON. Sul repo pubblico controlla **prima dell’upload**, non solo nel diff della PR. [Riferimento Extractor](https://github.com/Azure/apiops-cli/blob/main/docs/commands/extract.md)

### Come pubblicare?

| Modalità | Comando o scelta | Quando usarla |
| --- | --- | --- |
| **Anteprima** | Aggiungi `--dry-run` al comando di publish. | Controlla target, creazioni, aggiornamenti, patch e cancellazioni, senza modificare Azure. Usa gli stessi artefatti e override del publish effettivo. Il piano non garantisce che l’applicazione riesca o che esegua lo stesso numero di operazioni. |
| **Incrementale** | `apiops publish … --commit-id <SHA>`; in Actions, **publish-artifacts-in-last-commit**. | Dopo un merge ordinario. La CLI usa il commit come riferimento per il delta: non aspettarti una corrispondenza uno-a-uno tra file modificati e chiamate Azure. Nel nostro workflow un push a `main` di artefatti o override DEV pubblica in DEV. |
| **Completa** | `apiops publish …` senza `--commit-id`; in Actions, **publish-all-artifacts-in-repo**. | Prima pubblicazione su un target nuovo, ricostruzione o riallineamento consapevole. Usa tutti gli artefatti presenti nella sorgente selezionata: **non** effettua una nuova estrazione e non è, da sola, un backup di tutta l’istanza. |
| **Limitata a un sottoinsieme** | Passa solo una cartella di staging a `--source`, come nel dry-run delle rev 2 e 3, oppure usa `--filter` sul **Publisher**. | Per verificare o pubblicare una parte del repo. Anche il filtro del Publisher può aggiungere dipendenze; `--no-transitive` va scelto solo se il target le ha già o se non servono. |
| **Promozione tra ambienti** | Scegli la stessa revisione Git approvata, cambia istanza target e passa gli override con `--overrides`. | Per applicare in un altro ambiente ciò che hai verificato in DEV, con identità, backend e Named Values di quell’ambiente. Non estrarre di nuovo da DEV per promuovere. |

Un target **non deve essere vuoto**. Su un APIM esistente, un ID di risorsa già presente può essere aggiornato e un valore condiviso può influire su altre API. Controlla prima il perimetro, il target e le dipendenze. **Zero cancellazioni non vuol dire zero impatto.** Nel lab il workflow fa dry-run e poi publish su DEV nello stesso run, senza una pausa di approvazione tra i due; il gate PROD è distinto e non ancora collaudato. [Riferimento Publisher](https://github.com/Azure/apiops-cli/blob/main/docs/commands/publish.md) · [Pubblicazione di artefatti approvati](https://learn.microsoft.com/en-us/azure/api-management/how-to-manage-apiops-cli)

**Regola pratica:** modifica nel portale → estrazione filtrata e PR; modifica già fatta in Git → PR, senza estrazione; merge ordinario su DEV → incrementale; DEV appena ricreato → full publish da Git, dopo aver preparato le dipendenze dell’ambiente.

## APIOps come nel corso, con DEV e PROD temporanei

Il flusso da provare è **portale DEV → Extractor GitHub → PR automatica → merge → Publisher DEV → smoke test → promozione dello stesso commit su PROD**. Manteniamo il metodo del corso, senza estrarre tutto né tenere accese due istanze. L’approvazione della PR e quella del deploy PROD restano due decisioni separate. [Flusso APIOps di riferimento](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops) · [Required reviewers su GitHub](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)

1. **All’inizio della sessione, ripristina solo DEV se manca.** Con azd/Bicep ricrei l’istanza; prima del full publish da `main` ripristina i ruoli Azure, verifica il login OIDC, prepara i Named Values richiesti e usa una subscription key emessa dal DEV ricreato. Dopo il full publish prova Partner Catalog. Un publish incrementale non è un ripristino completo.
2. **Prova il giro DEV → Git con una sola modifica.** Cambia nel portale un dettaglio riproducibile di Partner Catalog (per esempio la descrizione di `get-product` sulla rev 3, senza renderla corrente). Il workflow deve preparare la PR dai soli file autorizzati e verificati. Su `main` oggi il job è in sola verifica: non carica file e non apre PR. Prima di abilitarli, prepara una copia filtrata, rimuovi gli ID ARM assoluti solo alla radice dei metadati, controlla ID reali e segreti, e carica **esattamente** quella copia. Nessun upload dell’export grezzo e nessuna cancellazione automatica dei file già tracciati.
3. **Dopo il merge, verifica DEV e annota lo SHA esatto.** Il Publisher DEV esiste già. Controlla il risultato della pipeline e fai uno smoke test. Conserva lo SHA verificato, non soltanto il nome del branch: `main` può avanzare prima di riprendere la promozione.
4. **Crea il PROD simulato solo per la prova di promozione.** Prima prepara il gate GitHub `prod` con Required reviewers e l’identità OIDC separata dal DEV. Quando l’istanza temporanea è pronta, assegna i ruoli sul target e configura i Named Values di quell’ambiente. Fai il full dry-run da quello SHA sul target vuoto e controlla che non preveda cancellazioni o risorse inattese. Pubblica lo stesso SHA solo dopo l’approvazione, verifica via smoke test e poi rimuovi il target del lab. Non riestrarre da DEV per promuovere. La selezione esplicita dello SHA e il gate PROD non sono ancora collaudati insieme.
5. **Quando hai finito, rimuovi anche DEV se non serve.** Prima assicurati che le modifiche da conservare siano in Git. Gli environment `dev` e `prod` di GitHub restano; non sono istanze a pagamento. Quando ricrei un’istanza, ricontrolla nome, ruoli e dipendenze: Git non conserva credenziali o assegnazioni di ruolo create a mano.

**Prossimo test:** su DEV, in modalità verifica e senza upload, dimostra che la copia estratta e controllata produce un diff limitato alla sola modifica voluta. Solo dopo abilitiamo la PR automatica. Per questo test non occorre creare PROD.

## 1. Crea l’istanza e verifica che risponda

Usa una sottoscrizione Azure di test e un resource group dedicato. Nel portale cerca **API Management services → Create**. Nella scheda **Basics**:

- Scegli un gruppo, per esempio `rg-apim-lab-dev`, e una regione disponibile nella tua sottoscrizione.
- Scegli un nome APIM univoco. Negli esempi sotto lo indichiamo come `nome-della-tua-istanza`.
- Imposta il tier **Developer**. Per l’organizzazione va bene `Lluthus Lab`; come email amministrativa usa la tua.
- Lascia le altre impostazioni ai valori predefiniti. Non serve un dominio personalizzato.

Premi **Review + create → Create** e aspetta che il provisioning sia completato. Developer è pensato per sviluppo e test: costa anche quando non fai chiamate. Prima di lasciare il lab acceso, controlla il prezzo nella tua regione. [Creazione dell’istanza](https://learn.microsoft.com/en-us/azure/api-management/get-started-create-service-instance) · [Prezzi APIM](https://azure.microsoft.com/it-it/pricing/details/api-management/)

Apri l’istanza e vai su **APIs → Echo API → Test**. Seleziona un’operazione **GET** e premi **Send**. Se vedi `200 OK`, il gateway risponde. Lascia Echo com’è: ora creiamo la nostra API.

## 2. Crea Partner Catalog e aggiungi il mock

1. Vai su **APIs → + Add API → HTTP → Full**. Usa **Display name** `Partner Catalog`, **Name** `partner-catalog` e **API URL suffix** `partner-catalog/v1`. Lascia **Web service URL** e **Products** vuoti. Se compare **Gateways**, scegli **Managed**. Premi **Create**.
2. In **Design → + Add Operation**, imposta **Display name** `Get product`, metodo `GET` e percorso `/products/{sku}`. Non ripetere il suffisso: APIM lo aggiunge davanti al percorso dell’operazione.
3. In **Responses** aggiungi `200 OK`, poi **Add representation → application/json**. Incolla questo JSON in **Sample** e salva:

```json
{"sku":"SKU-001","name":"Demo drill","inStock":true}
```

4. In **Design**, seleziona **Get product** (non **All operations**). Vai su **Inbound processing → + Add policy → Mock responses**, scegli `200 OK, application/json` e salva.
5. In **Test → Get product**, imposta `sku` a `SKU-001` e premi **Send**. Il percorso pubblico è `GET /partner-catalog/v1/products/SKU-001`. Ti aspetti `200 OK` con il JSON sopra, senza un backend.

Il sample descrive la risposta; la policy `mock-response` fa sì che APIM la restituisca davvero. Per vedere la differenza, puoi provare un altro SKU: il sample è fisso. [Guida Microsoft al mock](https://learn.microsoft.com/azure/api-management/mock-api-responses?tabs=azure-portal)

**Perché quel percorso?** `/products` indica la collezione e `{sku}` un suo elemento. Il plurale è una convenzione. Nel lab `/v1` è scritto nel suffisso dell’API: ha l’aspetto di un URL versionato, ma non abbiamo ancora creato un [Version Set di APIM](https://learn.microsoft.com/en-us/azure/api-management/api-management-versions).

## 3. Estrai la configurazione con APIOps CLI

Su Windows abbiamo usato VS Code da Ubuntu/WSL, con il repo nella home Linux. Non serve un Dev Container per questo esercizio. Da Ubuntu:

```bash
mkdir -p ~/projects
cd ~/projects
git clone https://github.com/lluthus/azure-apim-enterprise-lab.git
cd azure-apim-enterprise-lab
code .
```

Nel terminale del repo verifica di avere **Node.js 22+**, npm e Azure CLI. Installa APIOps CLI e accedi ad Azure:

```bash
# Controlla che Node e Azure CLI siano disponibili in questo terminale.
node --version
az version
# Installa il comando apiops nell’ambiente corrente e verifica che parta.
npm install -g @azure-tools/apiops-cli
apiops --version
# Accedi ad Azure CLI e mostra solo il nome della sottoscrizione attiva.
az login
az account show --query name -o tsv
```

Controlla che la sottoscrizione attiva sia quella del lab. Se non lo è, selezionala con `az account set --subscription '<ID-o-nome-sottoscrizione>'` prima di proseguire.

Crea `configuration.extractor.yaml` nella radice:

```yaml
apiNames:
  - partner-catalog
```

Il filtro usa il **Name** dell’API, non il suo URL. Se hai già una cartella `apim-artifacts` con modifiche locali, controllala prima di riestrarre. Sostituisci i nomi di esempio sotto con i tuoi ed esegui:

```bash
apiops extract \
  --subscription-id "$(az account show --query id -o tsv)" \
  --resource-group rg-apim-lab-dev \
  --service-name nome-della-tua-istanza \
  --output ./apim-artifacts \
  --filter ./configuration.extractor.yaml

find apim-artifacts -type f | sort
grep -rl --include='*.xml' 'mock-response' apim-artifacts
```

Sotto `apim-artifacts/apis/partner-catalog/`, nel lab abbiamo trovato:

- `specification.yaml`: contratto OpenAPI.
- `apiInformation.json`: configurazione dell’API in APIM.
- `operations/get-product/operationInformation.json`: configurazione dell’operazione.
- `operations/get-product/policy.xml`: la policy del mock; è il file che ci aspettiamo dal `grep`.

L’estrazione non modifica Azure. Nel nostro output c’erano anche gruppi, prodotti, associazioni del gateway e sottoscrizioni APIM. Per questo esercizio non ci servono. [Guida APIOps CLI](https://github.com/Azure/apiops-cli/blob/main/docs/getting-started.md)

## 4. Prepara il commit senza includere gli extra

Aggiungi queste regole al `.gitignore` del repo se non sono già presenti:

```gitignore
/.azure/
/apim-artifacts/*
!/apim-artifacts/apis/
/apim-artifacts/apis/*
!/apim-artifacts/apis/partner-catalog/
```

Controlla con `git status --short --untracked-files=all`. Gli extra restano sul disco ma non dovrebbero comparire tra i file non tracciati. Se erano già in staging, `.gitignore` non li rimuove: in quel caso toglili dallo staging prima di continuare.

```bash
git add -- .gitignore configuration.extractor.yaml apim-artifacts/apis/partner-catalog/
git diff --cached --name-only
git diff --cached
```

Per il solo mock ti aspetti sei file: il filtro, `.gitignore` e i quattro artefatti del catalogo. Il repo è pubblico: rivedi il diff prima di qualsiasi commit e push. Non includere credenziali, chiavi APIM, esportazioni delle sottoscrizioni o dati privati. `.gitignore` non può proteggere un segreto scritto dentro un file che stai tracciando.

Quando il diff è a posto, fai il commit e il push. Nel nostro lab il mock e i tre file Bicep sono ora su `main`.

## 5. Compila il template Bicep in locale

Dal terminale WSL, nella radice del repo, compila il template. Non viene creata nessuna risorsa su Azure:

```bash
# Compila il template in JSON ARM e scarta l’output, lasciando visibili gli errori.
az bicep build --file infra/main.bicep --stdout >/dev/null
```

### Se Bicep non parte su WSL

Nel lab abbiamo visto prima `Permission denied` e poi `Exec format error`. `file` ha rivelato che il binario era vuoto. Se trovi lo stesso problema, controlla il file e l’architettura:

```bash
# Mostra l’architettura di Ubuntu/WSL.
uname -m
# Mostra il tipo del file; nel nostro caso il risultato era "empty".
file ~/.azure/bin/bicep
```

Se il file è vuoto e `uname -m` restituisce `x86_64`, esegui questi passaggi:

```bash
# Conserva il vecchio file con un timestamp nel nome.
mv ~/.azure/bin/bicep ~/.azure/bin/bicep.bak-$(date +%s) &&
  # Reinstalla il binario Linux x64.
  az bicep install --target-platform linux-x64 &&
  # Verifica che il binario parta (nel lab: v0.49.2).
  az bicep version &&
  # Ricompila il template senza produrre un file JSON nel repo.
  az bicep build --file infra/main.bicep --stdout >/dev/null &&
  # Stampa OK solo se tutti i comandi precedenti sono riusciti.
  echo 'Bicep: compilazione OK'
```

Questo ha sbloccato la compilazione. [Installazione Bicep con Azure CLI](https://learn.microsoft.com/en-us/cli/azure/bicep#az-bicep-install)

## 6. Esegui l’anteprima del provisioning

Apri il lab nel [Dev Container](../.devcontainer/README.md). Dentro il container, inizializza il progetto con `azd init --minimal` solo se manca `azure.yaml`: nel repo è già presente. Accedi con `azd auth login --use-device-code` se non hai ancora una sessione azd.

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

## 7. Usa un PROD simulato solo per la prova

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

## 8. Prova il publish da un commit preciso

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

### Se il dry-run passa ma Azure rifiuta l’import

Il dry-run ci ha mostrato le operazioni pianificate, ma il publish reale è fallito con `ValidationError`. Nell’export il tipo di `sku` era vuoto sia nell’OpenAPI sia nei metadati dell’operazione. La [PR #9](https://github.com/lluthus/azure-apim-enterprise-lab/pull/9) lo ha impostato a `string` in entrambi e ha rimosso l’URL del gateway DEV da `servers`: il mock non ha un backend. La specifica corretta passa la validazione OpenAPI. Abbiamo poi eseguito il dry-run e il publish di `b03a572` su `prod-sim`: APIOps ha riportato 3 creazioni/aggiornamenti, 1 patch, 0 cancellazioni e nessun errore. Abbiamo verificato anche la risposta del gateway dal portale: in **APIs → Partner Catalog → Get product → Test** abbiamo provato `sku=SKU-001`. L’operazione è riuscita; il risultato atteso era `200 OK` con il JSON del mock. Questo conclude la prova manuale di ricostruzione e publish, non quella di approvazione in GitHub.

**Controlla lo SHA prima di riprovare.** `git pull` aggiorna i file del checkout, ma non cambia ciò che estrae `git archive <vecchio-SHA>`. Se ripeti il comando con il commit precedente, pubblichi ancora l’artefatto difettoso. Riparti dal dry-run con lo SHA corretto.

### Cosa resta dopo un rebuild del Dev Container

Nel lab il repo è nel filesystem Ubuntu di WSL. `docker inspect` conferma che viene montato come bind mount. Perciò il codice e la cartella locale `.azure/` del repo, con le impostazioni azd degli ambienti, sopravvivono al rebuild. Non committare quella cartella.

La HOME del container non ha un mount per `~/.azure` (Azure CLI) o `~/.azd` (azd). Uno Stop/Start dello stesso container conserva quei file; un rebuild che sostituisce il container no. Dopo un rebuild, verifica separatamente l’accesso ad `az` e `azd`. Non serve montare tutta la HOME dell’host.

### Ripartenza del DEV tra sessioni

L’APIM Developer non si mette in pausa: se prevedi una pausa abbastanza lunga, valuta di rimuoverlo e ricrearlo quando serve. Prima controlla costi, nome e possibilità di ripristinare il lab. Il 16 dicembre abbiamo ricreato l’istanza DEV con `azd`. Prima di ogni ricreazione controlla il nome tra i servizi in soft-delete con `az apim deletedservice list` e usa `azd provision --preview -e dev` per verificare il target. L’anteprima non applica modifiche; `azd provision -e dev` crea risorse a pagamento.

Il provisioning non ripubblica le API. Il **full publish su DEV** è la scelta per caricare tutto ciò che è tracciato nel commit scelto, non per estrarre tutto da Azure. Il rebuild del mock è già stato collaudato; per il DEV con rev 2 JWT, prima di pubblicare predisponi i Named Values dell’ambiente e verifica i ruoli OIDC. Dopo il publish fai lo smoke test con una subscription key valida della nuova istanza. Non confondere il rebuild del mock con la ricostruzione completa della rev 2, ancora da provare.

### Recupera il DEV appena eliminato (soft delete)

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

## 9. Prepara GitHub Actions per APIOps

Il publish manuale su `prod-sim` ha funzionato. Ora facciamo eseguire il publish a GitHub Actions. Per questa prova usiamo `dev` e `prod` sia in GitHub sia in azd. Qui `prod` significa produzione **simulata**. `prod-sim` resta il nome dell’esercizio precedente: non serve rinominare o creare risorse per preparare i workflow.

### Genera i workflow e conserva il filtro di estrazione

Il generatore si è fermato due volte: prima perché nella radice c’era già `configuration.extractor.yaml`, poi perché non accetta il trattino in `prod-sim`. Con `dev,prod` la generazione locale è riuscita. Nel lab abbiamo ripristinato il nostro filtro dopo la generazione; per replicare l’esercizio senza sovrascrivere niente, genera i file in una cartella temporanea:

```bash
# Crea una cartella di lavoro temporanea.
scaffold=$(mktemp -d)

# Genera i file solo nella cartella temporanea e mostra cosa è stato creato.
(
  cd "$scaffold" &&
  apiops init --ci github-actions --environments dev,prod --non-interactive &&
  find . -maxdepth 4 -type f | sort
)
```

Confronta i file generati prima di portarli nel repo: conserva il tuo `configuration.extractor.yaml` e controlla i riferimenti a `dev` e `prod`. Questo comando non modifica Azure. Se avevi già usato `--force` nella radice del repo, puoi ripristinare **solo** il filtro con `git restore --source=HEAD -- configuration.extractor.yaml`, a patto che la versione da tenere sia già committata.

Nel modello generato, **Extractor** parte a mano. **Publisher** può partire a mano oppure su un push a `main` che corrisponde ai filtri dei percorsi nel suo YAML, non su un semplice commit locale. Il percorso automatico punta a `dev`; non c’è un passaggio automatico da DEV a PROD. Nel Publisher, dopo il dry-run parte il publish vero senza una pausa intermedia: non usarlo per provare soltanto il login.

### Configura i cinque valori di DEV in GitHub

Nel repo, apri **Settings → Environments → dev**. Aggiungi questi cinque **Environment secrets**: il workflow generato li cerca in `secrets`, quindi non metterli in **Environment variables** o nei file del repo.

| Nome | Valore |
| --- | --- |
| `APIM_RESOURCE_GROUP_DEV` | Nome del gruppo di risorse DEV |
| `APIM_SERVICE_NAME_DEV` | Nome dell’istanza APIM DEV, non l’URL del gateway |
| `AZURE_SUBSCRIPTION_ID` | ID della sottoscrizione Azure del lab |
| `AZURE_TENANT_ID` | Directory (tenant) ID di Microsoft Entra |
| `AZURE_CLIENT_ID` | Application (client) ID dell’app registrata per GitHub, non Object ID |

Nel lab abbiamo verificato che tutti e cinque i nomi compaiono nell’ambiente `dev`. I valori sono mascherati: li verificheremo indirettamente con il login e la lettura dell’istanza.

### Collega l’ambiente DEV all’app in Entra

Usa un’app registrata per il lab, per esempio `github-apim-lab-dev`, nella directory della sottoscrizione. In **App registrations → app → Certificates & secrets → Federated credentials → Add credential**, scegli **GitHub Actions deploying Azure resources**:

1. In **Organization** metti il proprietario GitHub del repo, anche se è un account personale. In **Repository** metti il nome del repo senza il proprietario.
2. Se il portale chiede **Organization ID** e **Repository ID**, prendi gli ID numerici dalla risposta della [GitHub REST API per il repository](https://docs.github.com/en/rest/repos/repos#get-a-repository): sono rispettivamente `owner.id` e `id`. Non sono gli ID di Azure.
3. Per **Entity type** scegli **Environment** e indica `dev`, come nel job di GitHub.
4. Controlla il **Subject identifier**: nel formato con ID mostrato dal portale è `repo:OWNER@OWNER_ID/REPO@REPO_ID:environment:dev`. Deve corrispondere esattamente al subject emesso da GitHub. Dai alla credenziale un nome come `github-dev` e salva. [Formato dei subject OIDC in Microsoft Learn](https://learn.microsoft.com/entra/workload-id/workload-identities-github-immutable-subjects)

GitHub usa un token temporaneo per farsi riconoscere da Entra; non serve creare un client secret. Nel lab abbiamo salvato la credenziale DEV. I permessi sulle risorse Azure si assegnano a parte.

### Assegna i permessi solo su DEV

Nel portale Azure abbiamo aperto **Access control (IAM) → Add role assignment** in due posti diversi:

1. Sul gruppo di risorse DEV: **Reader**, per il controllo iniziale di APIOps sul gruppo.
2. Sulla singola istanza APIM DEV: **API Management Service Contributor**, per permettere al Publisher di scrivere API e policy.

In entrambi i casi, in **Members → User, group, or service principal → Select members**, abbiamo selezionato la stessa app usata per la federazione, non l’utente che sta lavorando nel portale. Non abbiamo assegnato ruoli all’intera sottoscrizione.

### Verifica OIDC senza pubblicare

Prima del Publisher, crea un workflow manuale in `.github/workflows/check-apim-dev-oidc.yml`. L’esempio usa i due nomi del nostro lab: sostituiscili se stai rifacendo l’esercizio con risorse diverse. Il job verifica i nomi attesi, fa il login e chiama solo comandi di lettura.

```yaml
name: Check APIM DEV OIDC

# Si avvia a mano, non al push.
on: workflow_dispatch

# Consente di chiedere a GitHub il token OIDC per Azure.
permissions:
  id-token: write

jobs:
  check:
    runs-on: ubuntu-latest
    # Usa i secret e il subject federato dell'ambiente dev.
    environment: dev
    steps:
      - name: Login in Azure senza client secret
        uses: azure/login@v3
        with:
          client-id: ${{ secrets.AZURE_CLIENT_ID }}
          tenant-id: ${{ secrets.AZURE_TENANT_ID }}
          subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}

      - name: Verifica il gruppo e l'APIM DEV in sola lettura
        env:
          APIM_RG: ${{ secrets.APIM_RESOURCE_GROUP_DEV }}
          APIM_NAME: ${{ secrets.APIM_SERVICE_NAME_DEV }}
        run: |
          set -euo pipefail
          # Confronta il target con l'istanza DEV attesa.
          test "$APIM_RG" = "rg-apim-lab-dev"
          test "$APIM_NAME" = "apim-lluthus-lab-dev"
          # Legge il gruppo e l'istanza, senza stampare i dettagli.
          az group show --name "$APIM_RG" --output none
          az apim show --resource-group "$APIM_RG" --name "$APIM_NAME" --output none
          echo "Login OIDC e lettura APIM DEV riusciti."
```

Nel lab abbiamo portato su `main` [solo il file di verifica](../.github/workflows/check-apim-dev-oidc.yml), senza includere il Publisher o le configurazioni generate. Se stai rifacendo l’esercizio, tieni separato anche tu questo commit. GitHub rende disponibile l’avvio manuale quando il file esiste sul branch predefinito. In **Actions → Check APIM DEV OIDC → Run workflow**, scegli `main`. Nel lab il test è passato su `main`: GitHub ha fatto login via OIDC e ha letto il gruppo e l’APIM DEV. Questo non prova ancora che il Publisher riesca a scrivere. [Avvio manuale di un workflow](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)

### Primo push: GitHub ha fermato il Publisher prima dell’esecuzione

Il push a `main` del commit `e2d1204` ha effettivamente attivato il Publisher. GitHub ha mostrato `Action required` e ha bloccato il workflow perché il file poteva essere rischioso. Questo avviso di sicurezza è distinto dal gate di approvazione dell’ambiente `prod`. Il login manuale di sola lettura era già passato.

Non approvare la run bloccata. Nel file generato, uno step riceve tutti i secret disponibili tramite `toJSON(secrets)` per sostituire i segnaposto. Non sappiamo se sia il motivo preciso del blocco, ma in questo lab non ci sono override attivi che richiedano quella sostituzione. Prima di riprovare, rivedi il workflow, passa esplicitamente solo i valori richiesti e usa una versione riproducibile di APIOps. [Buone pratiche di sicurezza GitHub Actions](https://docs.github.com/en/actions/reference/security/secure-use)

La [PR #12](https://github.com/lluthus/azure-apim-enterprise-lab/pull/12) rimuove solo la sostituzione dei token dal Publisher, senza togliere il supporto agli override DEV/PROD. La modifica è su `main`; il primo avvio manuale ha superato il login OIDC. Una futura esercitazione userà due URL backend diversi e un Named Value collegato a Key Vault: così separiamo configurazione per ambiente, segreti del backend e login OIDC.

### Publisher verde, ma l’API non compare

Il [run #2](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/49921501493/job/153861126924) è riuscito, ma il riepilogo aveva zero creazioni e aggiornamenti. La modalità incrementale ha elaborato `9a5aded`, che non cambiava gli artefatti APIM. Un esito verde non significa che siano state pubblicate API.

Quando il DEV è appena ricreato, avvia una nuova run da **Actions → Run APIM Publisher → Run workflow** e scegli `main`, `dev` e `publish-all-artifacts-in-repo`. Non rilanciare il job incrementale precedente. Il workflow fa il dry-run e poi applica le modifiche a DEV. Verifica nel riepilogo che abbia elaborato Partner Catalog e prova `SKU-001` dal portale con una subscription key valida. Nel [run #3](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/49922021128) il publish completo è riuscito: 3 creazioni/aggiornamenti, 1 patch e 0 cancellazioni. Il catalogo è ricomparso e il test nel portale è riuscito. La console Test usa di default la chiave della subscription APIM all-access anche se non la inserisci a mano. Questo è uno smoke test del mock, non una prova di accesso anonimo. Per quest’ultima usa il gateway senza header `Ocp-Apim-Subscription-Key` e senza query `subscription-key`. Nel lab questa chiamata ha restituito `401 Access Denied` con `missing subscription key`: il gateway richiede la chiave anche quando l’operazione è un mock. Nei test JWT teniamo valida la subscription key per isolare il controllo del token. [Test dal portale](https://learn.microsoft.com/azure/api-management/import-and-publish#test-the-new-api-in-the-azure-portal)

### Cosa resta da verificare

- Configurare e collaudare l’approvazione su `prod`. La scelta di `prod` nel menu del workflow non attiva da sola il gate: il job deve usare l’ambiente GitHub `prod` con **Required reviewers** configurato. Per il provisioning temporaneo, controlla prima `azd provision --preview -e prod`.

A questo punto abbiamo generato i file in locale, verificato i nomi dei secret, salvato la credenziale e assegnato i ruoli DEV. Prima del push, rivedi i file da committare e usa un branch dedicato: il Publisher generato ascolta i push a `main`. Il login OIDC in sola lettura è verificato; il publish completo DEV da GitHub è verificato; resta da collaudare il gate PROD.

## 10. Primo collaudo JWT su una revisione DEV

Abbiamo creato la revisione 2 di Partner Catalog e ottenuto `200 OK` per `SKU-001` dalla console del portale prima di aggiungere il JWT. La nuova revisione resta non corrente per non cambiare il comportamento dell’URL normale. Non corrente non significa privata: l’URL con `;rev=2` resta raggiungibile per chi supera i controlli di accesso. Controlla il selettore della revisione e l’URL della richiesta nel pannello Test. [Revisioni APIM](https://learn.microsoft.com/azure/api-management/api-management-revisions)

In Entra abbiamo registrato `partner-catalog-api-dev` come app single tenant, salvato l’Application ID URI `api://<application-client-id>` e aggiunto lo scope delegato `Catalog.Read`. Il consenso del lab è impostato su **Admins and users**, soggetto alle regole del tenant. Questa è l’identità della risorsa per cui viene emesso il token, separata dall’identità OIDC del Publisher. [Esporre un’API in Entra](https://learn.microsoft.com/entra/identity-platform/quickstart-configure-app-expose-web-apis)

### Ottieni un access token con MSAL e device code (verificato nel lab)

Il client di test è `partner-catalog-client-dev`, una seconda app single tenant, senza redirect URI o client secret. In **Authentication** abilita **Allow public client flows** solo sul client. In **API permissions → Add a permission → My APIs → partner-catalog-api-dev**, aggiungi **Delegated permissions → Catalog.Read**. Qui chiediamo l’accesso per conto di un utente; non usiamo l’identità GitHub del Publisher. [Permessi delegati in Entra](https://learn.microsoft.com/entra/identity-platform/quickstart-configure-app-access-web-apis)

Dal Dev Container, usa il Directory (tenant) ID, il Client ID del **client di test** e lo scope esposto dall’**API**: `api://<application-client-id-dell-API>/Catalog.Read`. Il blocco effettua un login Entra, ma non cambia risorse Azure o policy APIM e non salva il token su disco.

```bash
(
  # Ferma il blocco se un comando fallisce o manca una variabile.
  set -euo pipefail

  # Leggi gli identificatori senza scriverli nel repo.
  read -r -p 'Directory (tenant) ID: ' TENANT_ID
  read -r -p 'Client ID di partner-catalog-client-dev: ' CLIENT_ID
  read -r -p 'Scope completo dell’API (es. api://.../Catalog.Read): ' API_SCOPE
  # Passa gli identificatori al processo Node.
  export TENANT_ID CLIENT_ID API_SCOPE

  # Lavora in una directory temporanea e puliscila all’uscita.
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  cd "$tmp"
  # Installa MSAL solo qui, senza toccare il repository.
  npm install --no-audit --no-fund @azure/msal-node

  # Esegui lo script direttamente; non serve creare un file JavaScript.
  node <<'JS'
const { PublicClientApplication } = require('@azure/msal-node');
// Configura il client pubblico e l'autorità Entra del tenant del lab.
const app = new PublicClientApplication({ auth: {
  clientId: process.env.CLIENT_ID,
  authority: 'https://login.microsoftonline.com/' + process.env.TENANT_ID
}});

(async () => {
  // Chiedi lo scope delegato e mostra le istruzioni per il login.
  const result = await app.acquireTokenByDeviceCode({
    scopes: [process.env.API_SCOPE],
    deviceCodeCallback: response => console.log(response.message)
  });
  // Decodifica il payload per ispezionare le claim: non verifica la firma.
  const payload = JSON.parse(Buffer.from(result.accessToken.split('.')[1], 'base64url'));
  // Mostra solo le claim utili, senza stampare il token.
  console.log({ ver: payload.ver, aud: payload.aud, scp: payload.scp });
})().catch(err => {
  // In caso di errore mostra il codice e termina con esito non riuscito.
  console.error(err.errorCode || err.name);
  process.exitCode = 1;
});
JS
)
```

Apri la pagina indicata da MSAL e inserisci il codice solo lì. Non incollare il codice né il token nella chat o nel repo. Il risultato atteso è `scp` contenente `Catalog.Read`; osserva `ver` e `aud` invece di indovinare il formato dell’audience. Nel lab il device code flow ha rilasciato il token. Nel test del gateway abbiamo mantenuto valida la subscription key e non abbiamo aggiunto rate limiting. [Device code con MSAL Node](https://learn.microsoft.com/entra/msal/javascript/node/acquire-token-requests)

### Applica il controllo JWT sulla rev 2

Nell’editor XML **Design → Get product → Inbound processing**, inserisci `validate-azure-ad-token` dopo `<base />` e prima di `mock-response`. Usa il Directory (tenant) ID del lab per `tenant-id` e il valore esatto di `aud` osservato nel token per `<audiences><audience>…</audience></audiences>`. Il Client ID del client di test non è l’audience. Non imponiamo ancora lo scope nella policy: prima isoliamo la validazione del token e della sua destinazione. [Riferimento Microsoft](https://learn.microsoft.com/azure/api-management/validate-azure-ad-token-policy)

**Save modifica Azure**: conferma dal selettore che stai modificando la revisione 2, poi salva senza usare **Make current**. Con una subscription key valida, il test senza header `Authorization` deve fallire con `401` per JWT mancante. Il 18 dicembre il test dal portale sulla rev 2 senza bearer ha restituito `401` con `Azure AD JWT not present`: la richiesta ha raggiunto il controllo JWT. Il test positivo da Bash ha poi restituito `200 OK` con bearer e chiave APIM.

### Prova il gateway con e senza bearer

Se l’istanza è stata rimossa, il publish completo ripristina il mock, non la policy JWT del lab. Ricrea una revisione non corrente e applica lì la policy. Se DEV esiste ancora, controlla la revisione e l’ordine della policy.

1. **Senza token:** nel portale apri **Test → Get product** sulla revisione 2, usa `SKU-001` e una subscription key valida. Non aggiungere `Authorization`. Nel lab: **401, `Azure AD JWT not present`**.
2. **Con token:** incolla il blocco completo qui sotto in Bash su WSL o nel Dev Container. Usa gli stessi identificatori Entra e una chiave APIM DEV valida. Il token resta in memoria e Node lo manda direttamente al gateway. Nel lab: **200**. Per la prova con lo scope di controllo, riusa lo stesso blocco con il client e lo scope indicati più sotto. La GET non cambia la configurazione Azure.

Confronta l’URL nel blocco con quello del pannello Test. Se il numero della revisione è cambiato, aggiorna `;rev=2`, mantenendo l’host DEV. Non mettere chiavi nella query string. [Accesso a una revisione APIM](https://learn.microsoft.com/en-us/azure/api-management/api-management-get-started-revise-api#access-an-api-revision)

Quando il browser mostra **Approve sign-in on another device**, premi **Approve** solo se hai avviato tu il comando con il codice appena generato e riconosci il client del lab. **This wasn't me** interrompe il login. Dopo la conferma, il terminale prosegue da solo. Non condividere il codice di login, il token o la chiave.

```bash
(
  # Ferma il blocco se un comando fallisce o manca una variabile.
  set +x
  set -euo pipefail

  # Leggi gli identificatori senza scriverli nel repo.
  read -r -p 'Directory (tenant) ID: ' TENANT_ID
  read -r -p 'Application (client) ID del client Read o Probe: ' CLIENT_ID
  read -r -p 'Scope completo (api://.../Catalog.Read oppure /Catalog.Probe): ' API_SCOPE
  # Passa gli identificatori al processo Node.
  export TENANT_ID CLIENT_ID API_SCOPE

  # Lavora in una directory temporanea e puliscila all’uscita.
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  cd "$tmp"
  # Installa MSAL solo qui, senza toccare il repository.
  npm install --no-audit --no-fund @azure/msal-node

  # Leggi una chiave APIM DEV valida senza mostrarla.
  read -r -s -p 'Subscription key APIM (DEV): ' DEV_APIM_KEY
  printf '\n'
  # Passa la chiave separatamente dal codice JavaScript (descrittore 3).
  node 3<<<"$DEV_APIM_KEY" <<'JS'
const { PublicClientApplication } = require('@azure/msal-node');
const key = require('node:fs').readFileSync(3, 'utf8').trim();
// Configura il client pubblico e l'autorità Entra del tenant del lab.
const app = new PublicClientApplication({ auth: {
  clientId: process.env.CLIENT_ID,
  authority: 'https://login.microsoftonline.com/' + process.env.TENANT_ID
}});

(async () => {
  // Chiedi lo scope delegato e mostra le istruzioni per il login.
  const result = await app.acquireTokenByDeviceCode({
    scopes: [process.env.API_SCOPE],
    deviceCodeCallback: response => console.log(response.message)
  });
  // Leggi gli scope per verificare il caso di test. Non valida la firma.
  const payload = JSON.parse(Buffer.from(result.accessToken.split('.')[1], 'base64url'));
  const scopes = (payload.scp || '').split(/\s+/).filter(Boolean);
  console.log('Scope nel token:', scopes.join(' ') || '(nessuno)');
  if (process.env.API_SCOPE.endsWith('/Catalog.Probe') &&
      (scopes.length !== 1 || scopes[0] !== 'Catalog.Probe')) {
    throw new Error('Test interrotto: il token deve contenere solo Catalog.Probe.');
  }

  // Chiama solo il gateway DEV, sulla revisione esplicita, senza seguire redirect.
  const response = await fetch(
    'https://apim-lluthus-lab-dev.azure-api.net/partner-catalog/v1;rev=2/products/SKU-001',
    {
      redirect: 'error',
      headers: {
        'Ocp-Apim-Subscription-Key': key,
        Authorization: 'Bearer ' + result.accessToken
      }
    }
  );
  // Mostra lo stato e, per un 401, solo un motivo riconosciuto.
  console.log('APIM rev 2 con bearer: HTTP ' + response.status);
  if (response.status === 401) {
    const body = await response.json().catch(() => null);
    const message = String(body?.message ?? '');
    const reasons = [
      [/missing subscription key/i, 'Subscription key APIM mancante'],
      [/invalid subscription key/i, 'Subscription key APIM non valida'],
      [/JWT not present/i, 'Bearer JWT mancante'],
      [/invalid Azure AD JWT/i, 'Invalid Azure AD JWT']
    ];
    const known = reasons.find(([pattern]) => pattern.test(message));
    console.log('Motivo:', known?.[1] ?? 'Non riconosciuto');
  } else {
    await response.body?.cancel();
  }
})().catch(err => {
  // Per gli argomenti HTTP non validi, mostra una categoria fissa, mai gli header.
  const code = err.cause?.code ?? err.code ?? err.errorCode;
  if (code === 'UND_ERR_INVALID_ARG') {
    const message = String(err.cause?.message ?? err.message ?? '');
    const categories = [
      [/content[- ]length/i, 'content-length'],
      [/transfer[- ]encoding/i, 'transfer-encoding'],
      [/connection|keep[- ]alive/i, 'connection/keep-alive'],
      [/header key|header name/i, 'nome header'],
      [/header value|invalid header/i, 'valore header'],
      [/method|body/i, 'metodo o corpo della richiesta']
    ];
    const category = categories.find(([pattern]) => pattern.test(message))?.[1] ?? 'argomento HTTP non riconosciuto';
    console.error('Dettaglio:', code, '| categoria:', category, '| Node:', process.version);
  } else {
    console.error('Dettaglio:', code ?? err.name);
  }
  process.exitCode = 1;
});
JS
)
```

Se vedi `Dettaglio:` senza uno stato HTTP, la chiamata non ha prodotto una risposta utilizzabile dallo script. Non interpretarlo come un `401` della policy.

Per interpretare un `401`, distingui `missing subscription key`, `Azure AD JWT not present` e `Invalid Azure AD JWT`. Nell’ultimo caso confronta prima l’audience e il tenant con quelli del token; il messaggio da solo non identifica la causa. Il test dimostra che la policy della rev 2 accetta un token valido per l’API: il rate limiting non è ancora applicato. Per la verifica dello scope, vedi il passo qui sotto. La policy del lab resta sulla revisione DEV, non negli artefatti di pubblicazione.


### Richiedi lo scope delegato `Catalog.Read`

Nell’inbound di **Get product** sulla revisione DEV 2, aggiungi questo blocco dentro `validate-azure-ad-token`, subito dopo `</audiences>`. **Save modifica Azure**: non promuovere la revisione.

```xml
<required-claims>
    <claim name="scp" match="all" separator=" ">
        <value>Catalog.Read</value>
    </claim>
</required-claims>
```

Lo spazio come separatore permette di controllare `Catalog.Read` anche quando il token contiene più scope. [Riferimento Microsoft Learn](https://learn.microsoft.com/en-us/azure/api-management/validate-azure-ad-token-policy)

Nel test negativo tieni fissi tenant, API (audience), URL di DEV rev 2 e subscription key. Prepara in Entra lo scope delegato `Catalog.Probe` sulla stessa app API e registra un client pubblico separato, `partner-catalog-client-probe-dev`, single tenant, senza redirect URI o secret. Abilita **Allow public client flows** su quel client e aggiungi come unico permesso delegato di Partner Catalog `Catalog.Probe`. Queste operazioni cambiano le registrazioni Entra, non la policy APIM.

Rilancia [lo stesso blocco Bash](#prova-il-gateway-con-e-senza-bearer) con l’Application (client) ID di `partner-catalog-client-probe-dev` e lo scope completo che termina in `/Catalog.Probe`. Il blocco interrompe il test se il token contiene altro. Nel primo tentativo abbiamo usato il client del test positivo: Entra ha incluso entrambi gli scope già concessi e APIM ha risposto `200`. Quel tentativo non verificava il rifiuto. [Scope già concessi in Entra](https://learn.microsoft.com/en-us/entra/architecture/authorize-applications-resources-workloads)

| Chiamata a Get product su DEV rev 2, con chiave APIM valida | Esito osservato |
| --- | --- |
| Senza bearer, dal portale (18 dicembre) | `401`, JWT mancante |
| Bearer con `Catalog.Read`, da Bash (19 dicembre) | `200` |
| Bearer con il solo `Catalog.Probe`, da Bash (19 dicembre) | `401` |

La prima prova isola la presenza del token; le altre due confrontano il permesso richiesto con uno scope che non lo concede. Il rate limiting è un esercizio separato.

## 11. Porta in Git una modifica provata su APIM

Abbiamo provato la policy JWT direttamente sulla revisione 2 di DEV. A quel punto si trovava solo in Azure; la PR #15 l’ha poi portata in Git. Con APIOps ci sono due ingressi nello stesso processo: se parti dal codice, apri tu la PR; se parti dal portale Azure, l’Extractor salva la configurazione in artefatti e il workflow propone una PR. Dopo **review → merge**, il Publisher applica gli artefatti approvati al target. [Flusso APIOps di Microsoft](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops)

### Prima verifica in locale

Nel test, `configuration.extractor.yaml` conteneva `apiNames: [partner-catalog]`: limitava **solo** le API selezionate. Gli altri tipi omessi erano inclusi per default; la CLI può aggiungere anche dipendenze referenziate. La CLI ha accettato `apiNames` ma lo ha segnalato come deprecato: per un nuovo filtro usa `apis`. Una chiave con `[]` esclude esplicitamente quel tipo; verifica comunque l’output prima di caricarlo in GitHub. [Riferimento del filtro](https://github.com/Azure/apiops-cli/blob/main/docs/commands/extract.md#filter-configuration) `configuration.dev.yaml` è il file di override del **Publisher**: può restare vuoto se non servono override per DEV, e non cambia ciò che viene estratto. [Filtro e override in APIOps CLI](https://github.com/Azure/apiops-cli/blob/main/docs/getting-started.md#3-filter-extraction-to-specific-apis)

Dalla root del repo in Bash, estrai in una cartella temporanea. **Questo passaggio non cambia Azure né i file del repo.**

```bash
(
  # Interrompi il blocco se un comando fallisce.
  set -euo pipefail

  # Crea la cartella temporanea e leggi la sottoscrizione DEV.
  tmp=$(mktemp -d)
  sub=$(azd env get-value AZURE_SUBSCRIPTION_ID -e dev)

  # Estrai da DEV con il filtro del repo, senza pubblicare.
  apiops extract \
    --subscription-id "$sub" \
    --resource-group rg-apim-lab-dev \
    --service-name apim-lluthus-lab-dev \
    --filter configuration.extractor.yaml \
    --output "$tmp"

  # Mostra i percorsi, non il contenuto delle policy.
  grep -rl --include='*.xml' 'Catalog.Read' "$tmp" ||
    echo 'Nessuna policy estratta contiene Catalog.Read.'
  printf 'Artefatti estratti in: %s\n' "$tmp"
)
```

**Verificato il 19 dicembre:** 26 risorse, zero errori. Il controllo ha trovato `Catalog.Read` in `apis/partner-catalog;rev=2/operations/get-product/policy.xml`. L’estrazione ha incluso anche la revisione corrente, gruppi, prodotti, subscription APIM e policy globale. Non usare questo output grezzo nella PR pubblica: prima restringi il filtro e riesegui il controllo locale. Se `Catalog.Read` non compare, non significa che la policy sia sparita da APIM: significa che non è negli artefatti di questa estrazione. Non lanciare il Publisher per scoprirlo e non promuovere la revisione per farla comparire.

### Seconda prova: restringi il filtro senza toccare il repo

Per la prima ispezione basta una cartella temporanea: i file grezzi restano fuori dal checkout. Una [worktree Git](https://git-scm.com/docs/git-worktree) serve invece se vuoi preparare una modifica su un branch, fare diff e commit senza interrompere il lavoro nel checkout principale. Qui stiamo solo ispezionando l’output, quindi usiamo di nuovo una cartella temporanea.

Questo blocco prova la chiave nuova **apis**, esclude esplicitamente gli altri tipi a livello di filtro e lascia abilitata la risoluzione delle dipendenze. Non cambia Azure, non sovrascrive il filtro del repo e non manda nulla a GitHub.

```bash
(
  # Ferma il blocco se un comando fallisce.
  set -euo pipefail

  # Crea la cartella di prova e scrive un filtro solo per questa esecuzione.
  tmp=$(mktemp -d)
  cat > "$tmp/filter.yaml" <<'YAML'
apis:
  - partner-catalog
backends: []
products: []
namedValues: []
loggers: []
diagnostics: []
tags: []
policyFragments: []
gateways: []
versionSets: []
groups: []
subscriptions: []
schemas: []
policies: []
policyRestrictions: []
documentations: []
workspaces: []
YAML

  # Legge la sottoscrizione DEV e salva i messaggi di azd a parte.
  sub=$(azd env get-value AZURE_SUBSCRIPTION_ID -e dev 2>"$tmp/azd.log")

  # Salva il log completo; se l’estrazione fallisce, mostra le ultime dieci righe.
  if ! apiops extract \
    --subscription-id "$sub" \
    --resource-group rg-apim-lab-dev \
    --service-name apim-lluthus-lab-dev \
    --filter "$tmp/filter.yaml" \
    --output "$tmp/artifacts" >"$tmp/extract.log" 2>&1; then
    tail -n 10 "$tmp/extract.log"
    exit 1
  fi

  # Mostra il riepilogo, i tipi estratti e i percorsi delle policy, non il loro contenuto.
  grep -E 'Extraction complete:|^Total:' "$tmp/extract.log" || true
  cd "$tmp/artifacts"
  printf '\nCartelle estratte:\n'
  find . -mindepth 1 -maxdepth 1 -type d | sort
  printf '\nPolicy con Catalog.Read:\n'
  grep -rl --include='*.xml' 'Catalog.Read' . ||
    echo 'Nessuna policy estratta contiene Catalog.Read.'
  printf '\nLog e artefatti in: %s\n' "$tmp"
)
```

**Verificato il 19 dicembre:** l’unica cartella estratta è `apis`; la policy con `Catalog.Read` è in `apis/partner-catalog;rev=2/operations/get-product/policy.xml`. Non è stata estratta la cartella `subscriptions`. Il primo tentativo del filtro ristretto era fallito con `ChainedTokenCredential authentication failed`, prima di poter validare il filtro: in quel caso controlla il login locale di `az` nel Dev Container con `az account get-access-token --subscription "$sub" --output none`, usando per `sub` lo stesso valore DEV del blocco. Non modificare IAM o le credenziali GitHub per diagnosticare un errore del login locale.

Per preparare la PR di configurazione senza cambiare il checkout di `main`, abbiamo usato un secondo checkout Git da Ubuntu/WSL, sotto `../azure-apim-enterprise-lab.worktrees/`, seguendo il [layout predefinito di Copilot CLI](https://docs.github.com/en/copilot/reference/copilot-cli-reference/cli-config-dir-reference). Dentro la worktree abbiamo modificato solo i due YAML, controllato `git diff --check` e `git diff --stat`, poi fatto push del branch e aperto la PR verso `main`.


### Tieni tenant e audience fuori dal repo pubblico

L’export iniziale della policy conteneva il tenant Entra e l’audience reali. Non sono segreti, ma abbiamo scelto di tenerli fuori da Git. In **APIM DEV → Named values**, crea due valori di tipo **Plain**, usando lo stesso nome anche come **Display name**:

- `partner-catalog-tenant-id`: il **Directory (tenant) ID**.
- `partner-catalog-audience`: l’**Application ID URI** dell’API Partner Catalog, `api://…`, senza il suffisso dello scope. È la stessa audience per `Catalog.Read` e `Catalog.Probe`.

Su **Get product** della revisione DEV 2, usa `tenant-id="{{partner-catalog-tenant-id}}"` e `<audience>{{partner-catalog-audience}}</audience>` nella policy JWT. Non cambiare lo scope richiesto né il mock. **Save modifica DEV**; non usare **Make current**. Il client Bash continua a chiedere il token a Entra con gli stessi parametri; solo APIM legge i Named Values durante la validazione. [Named Values in Microsoft Learn](https://learn.microsoft.com/en-us/azure/api-management/api-management-howto-properties)

Ripeti il test con `Catalog.Read`: nel lab il risultato finale è stato `200`. Durante la diagnosi, un `401` senza credenziali via `curl` ha confermato solo che il gateway rispondeva, non che la policy fosse corretta. Un successivo `401 Invalid Azure AD JWT` è stato seguito da un `200` nel test ripetuto; non abbiamo isolato la causa esatta.

Per rifare l’estrazione finale dal Dev Container, usa il blocco della seconda prova con il filtro di `main`, aggiungendo `--no-transitive` ad `apiops extract`. Il filtro esclude i tipi non necessari; questa opzione evita che la CLI aggiunga i Named Values come dipendenze della policy. Il controllo è in sola lettura su Azure. [Riferimento dell’Extractor](https://github.com/Azure/apiops-cli/blob/main/docs/commands/extract.md)

Prima di pubblicare, controlla in locale:

1. Il file `apis/partner-catalog;rev=2/operations/get-product/policy.xml` contiene entrambi i riferimenti `{{…}}`.
2. Non c’è una cartella `namedValues` tra gli artefatti.
3. Nessun file contiene il tenant ID o l’ID dell’API (cercalo anche senza `api://`). Fai la ricerca solo in locale e mostra al massimo i nomi dei file, non i valori.

**Verificato il 19 dicembre:** entrambi i riferimenti sono presenti; negli artefatti non sono stati trovati gli ID reali e non è stata estratta la cartella `namedValues`. Prima di pubblicare la policy in un altro ambiente, crea lì i Named Values con gli stessi nomi e i valori di quell’ambiente: l’export non li porta con sé.

### Salva la revisione JWT prima di ricreare DEV

All’inizio il full publish da `main` ripristinava solo Partner Catalog con il mock. Ora la [PR #15](https://github.com/lluthus/azure-apim-enterprise-lab/pull/15) ha aggiunto a `main` i cinque file della rev 2 con i riferimenti ai Named Values, senza riattivare l’upload dell’Extractor. L’eccezione in `.gitignore` è limitata a `partner-catalog;rev=2/`.

Nell’export il nome della cartella è `apis/partner-catalog;rev=2` e `apiRevision` è `2`; `isCurrent` non è esportato. Non aggiungerlo a mano. Abbiamo copiato questa sola cartella in un percorso temporaneo sotto `apis/` e usato quel percorso come `--source` di `apiops publish --dry-run` su DEV.

**Verificato il 20 dicembre:** il piano ha proposto quattro `PUT`, tutti sotto `partner-catalog;rev=2` (API, operazione, schema e policy), zero cancellazioni e nessuna azione sulla revisione corrente. Un dry-run può proporre `PUT` anche per una risorsa esistente; non ha applicato modifiche e non prova il ripristino da zero.

Prima di aprire la PR, rivedi i cinque file dell’export: metadati API e operazione, policy, schema e OpenAPI. Controlla che contengano solo riferimenti ai Named Values, dati di esempio sintetici e nessuna credenziale o configurazione privata. I Named Values vanno predisposti nell’APIM di destinazione prima di pubblicare la policy.

**Verificato dopo il merge:** il [Publisher incrementale su DEV](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50637576919) è riuscito. Il dry-run del workflow ha elencato quattro `PUT` sulla rev 2; il publish effettivo ne ha registrato uno solo, `PUT api/partner-catalog;rev=2`, e zero cancellazioni. Non dedurre dal verde che operazione, schema e policy siano stati riapplicati: erano già presenti su DEV. Il ripristino completo su un’istanza nuova rimane da collaudare. **Smoke test post-merge verificato il 20 dicembre:** il blocco Bash con una subscription key DEV valida e un bearer contenente `Catalog.Read` ha restituito `200` sulla rev 2 esistente. Prima del test riuscito, Node aveva mostrato `UND_ERR_INVALID_ARG`; le prove senza credenziali, con e senza MSAL caricato, avevano restituito `401`, quindi il gateway rispondeva. Non abbiamo isolato la causa di quell’errore del client. Lo smoke test non prova la ricostruzione da zero.

### Poi passa a GitHub Actions

Il filtro verificato è già su `main` in `configuration.extractor.yaml` ([PR #14](https://github.com/lluthus/azure-apim-enterprise-lab/pull/14)). GitHub non legge il file temporaneo. **Verificato su GitHub il 20 dicembre:** nel [run di prova sul branch `fix/apiops-extractor-no-transitive`](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50631723744), OIDC e l’estrazione filtrata da DEV con `--no-transitive` sono riusciti. Il controllo ha trovato la policy della rev 2 con entrambi i riferimenti e `Catalog.Read`, e nessun elemento fuori da `apis`. Upload e creazione PR sono stati saltati; la run ha zero artefatti. Una [seconda prova su GitHub](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50633832756) ha verificato che nei file estratti dal runner non compaiono né il tenant ID né l’ID dell’API. Il controllo usa `AZURE_TENANT_ID` e il secret di environment `APIM_PARTNER_CATALOG_AUDIENCE_DEV`, senza stampare valori o file. Upload e creazione PR sono rimasti disattivati; GitHub non ha salvato artefatti.

**Baseline su `main` ([PR #18](https://github.com/lluthus/azure-apim-enterprise-lab/pull/18)):** il workflow è in sola verifica. In GitHub usa **Actions → Run APIM Extractor → Run workflow**, branch `main`, ambiente `dev` e `configuration.extractor.yaml`. Le altre combinazioni fanno saltare il job. Il runner estrae con `--no-transitive` in una cartella temporanea, poi verifica policy e ID di tenant e audience. Upload e creazione PR sono esplicitamente disattivati. I due controlli sono stati collaudati sul branch; una nuova run dal branch `main` resta da verificare. La PR #18 cambia soltanto il workflow dell’Extractor e non attiva il Publisher.

**Da fare prima dell’upload automatico:** normalizzare i campi `id` ARM al livello radice, collaudare la scansione dei segreti con Betterleaks e verificare la creazione della PR. Il controllo specifico su tenant e audience non sostituisce la scansione dei segreti. Per ora si continua ad aprire la PR degli artefatti solo dopo la review locale.

Il Publisher ha come target predefinito `dev` su push a `main` e ascolta solo `apim-artifacts/**` e `configuration.dev.yaml`. La PR #14 ha corretto il percorso degli artefatti e separato i cambi al filtro di estrazione dal trigger di deploy. La PR di configurazione non conteneva artefatti. La PR manuale #15 ha confermato il trigger DEV al merge; la creazione automatica della PR dall’Extractor resta da collaudare. Il dry-run del Publisher non sostituisce la review prima del merge. [Filtri dei percorsi in GitHub Actions](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpushpull_requestpull_request_targetpathspaths-ignore)

### Review della PR e approvazione PROD non sono la stessa cosa

- **Review prima del merge:** un `CODEOWNER` può essere obbligatorio tramite branch protection. Sul repo pubblico non serve GitHub Pro. Una revisione fatta da chi ha scritto le modifiche non è equivalente a una review indipendente. [GitHub: CODEOWNERS](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners)
- **Approvazione prima del deploy:** il job deve usare l’environment `prod` con **Required reviewers** configurato. Avviare il workflow a mano non impone quel gate. GitHub Free lo supporta sui repo pubblici; GitHub Pro non lo aggiunge a un repo privato. Il gate PROD del lab non è ancora collaudato. [GitHub: deployment environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)

## 12. Indice dei comandi del lab

Scegli il terminale prima del comando. **Ubuntu/WSL fuori dal container** è il posto in cui abbiamo creato e rimosso le worktree e ispezionato Docker. **Bash nel Dev Container**, dalla root del repo, è il posto in cui abbiamo usato la configurazione azd e ispezionato gli export temporanei. Il test Node del gateway funziona anche in Bash su WSL se ci sono Node e npm. GitHub Actions e il portale Azure non sono terminali locali.

| Cosa vuoi fare | Comandi | Effetto |
| --- | --- | --- |
| Preparare il checkout e gli strumenti | [Clone, VS Code, versioni, installazione APIOps](#3-estrai-la-configurazione-con-apiops-cli) | File e strumenti locali; nessun deploy. |
| Compilare o riparare Bicep | [Build, `uname -m`, `file`, reinstallazione](#5-compila-il-template-bicep-in-locale) | Compilazione locale; la riparazione cambia il binario nella HOME. |
| Configurare azd | [Login, `azd env list/new/set`, preview](#6-esegui-lanteprima-del-provisioning) | Configurazione locale e lettura di Azure; la preview non crea risorse. |
| Creare o ricreare l’istanza | [Provisioning del lab](#7-usa-un-prod-simulato-solo-per-la-prova) | `azd provision -e dev` o `-e prod-sim` crea o aggiorna risorse Azure a pagamento. Controlla prima `--preview` e il nome tra i servizi in soft-delete; non fare purge per tentativi. |
| Provare un commit preciso | [`git archive`, `tar`, publish e dry-run](#8-prova-il-publish-da-un-commit-preciso) | Il dry-run pianifica; togliere `--dry-run` applica le modifiche al target selezionato. |
| Generare uno scaffold Actions | [`apiops init --ci github-actions` in una cartella temporanea](#genera-i-workflow-e-conserva-il-filtro-di-estrazione) | Genera file locali: non usare `--force` nel repo per aggirare un conflitto. |
| Ottenere un token o provare l’API | [MSAL in Bash e chiamata con bearer](#prova-il-gateway-con-e-senza-bearer) | Login Entra più richiesta al gateway; non cambia la policy. |
| Estrarre e restringere il filtro | [Estrazione iniziale, log e filtro ristretto](#11-porta-in-git-una-modifica-provata-su-apim) | Legge Azure e scrive i file in una cartella temporanea; non pubblica. |

**Come leggere i blocchi Bash:** `&&` continua solo se il comando precedente riesce; `|` passa l’output a un altro comando; `2>&1` accorpa gli errori all’output. `mktemp -d` crea una cartella unica; un `trap … EXIT` nel blocco la pulisce all’uscita. I percorsi temporanei sono locali al container in cui li hai creati.

### Diagnostica: Docker, login e gateway

In Ubuntu/WSL, con un container effettivamente aperto:

```bash
# Indica quale sistema operativo sta usando il Docker Engine.
docker info --format '{{.OperatingSystem}}'
# Elenca i container attivi per ottenere il nome da passare a inspect.
docker ps --format '{{.Names}}'
# Mostra i mount del container scelto; non legge il contenuto della HOME.
docker inspect --format '{{json .Mounts}}' '<nome-del-dev-container>'
```

Nel Dev Container, per un errore dell’Extractor come `ChainedTokenCredential authentication failed`:

```bash
# Verifica la sessione azd, separata dall’accesso Azure CLI.
azd auth login --check-status
# Leggi la sottoscrizione DEV dal profilo locale.
sub=$(azd env get-value AZURE_SUBSCRIPTION_ID -e dev)
# Controlla che az ottenga un token per quella sottoscrizione senza stamparlo.
az account get-access-token --subscription "$sub" --output none &&
  echo 'Azure CLI: token OK'
```

Se l’estrazione ha lasciato un `extract.log`, aprilo **in locale**. `tail -n 10 "$log"` mostra il riepilogo; `grep -m 5 -Ei '\[ERROR\]|AuthorizationFailed|InvalidAuthenticationToken' "$log"` cerca le cause quando il riepilogo non basta. `log` deve essere il percorso del log di *quella* esecuzione. Non incollare log grezzi in una PR pubblica.

Per distinguere un errore di rete da una risposta HTTP, prova la stessa URL senza credenziali:

```bash
# Invia una GET, scarta il corpo e mostra solo lo stato (nessun redirect seguito).
curl -sS -o /dev/null -w 'HTTP %{http_code}\n' --max-time 15 \
  'https://apim-lluthus-lab-dev.azure-api.net/partner-catalog/v1;rev=2/products/SKU-001'
```

Un `401` qui conferma che il gateway risponde; non verifica JWT, scope o Named Values. Per quelli usa lo script con bearer sopra.

### Worktree, diff e aggiornamento del branch

Da Ubuntu/WSL, fuori dal Dev Container, l’esempio crea un secondo checkout accanto al repo. Sostituisci il nome del branch se esiste già.

```bash
# Vai nel checkout principale e verifica in che stato si trova.
cd ~/projects/azure-apim-enterprise-lab
git status --short --branch
# Scarica main senza modificare i file della finestra che hai aperto.
git fetch origin main
# Crea un branch e il suo checkout separato a partire dal main appena letto.
git worktree add -b fix/apiops-extractor-no-transitive \
  ../azure-apim-enterprise-lab.worktrees/fix-apiops-extractor-no-transitive FETCH_HEAD
# Verifica le associazioni cartella/branch prima di cambiare file.
git worktree list
# Apri la worktree in una seconda finestra VS Code, direttamente in WSL.
code -n ../azure-apim-enterprise-lab.worktrees/fix-apiops-extractor-no-transitive
```

Se il branch esiste già, non usare `-b`: dal checkout originale pulito su `main`, usa `git worktree add <cartella> <branch-esistente>`. Git non consente normalmente di tenere lo stesso branch attivo in due checkout. Se Source Control sparisce nel Dev Container, `cat .git` mostra il riferimento ai metadati della worktree: il percorso WSL potrebbe non essere montato nel container. Per due YAML basta aprire la worktree direttamente in WSL. Non premere **Initialize Repository**.

Nella finestra in cui stai lavorando:

```bash
# Verifica cartella e branch prima di fare modifiche o pull.
pwd
git branch --show-current
# Controlla i rientri/spazi aggiunti, poi vedi estensione e contenuto del diff.
git diff --check
git diff --stat
git diff -- .github/workflows/run-apiops-extractor.yml
# Se il branch remoto è stato aggiornato, consentigli di avanzare solo in fast-forward.
git pull --ff-only
```

`git pull --ff-only` aggiorna il **checkout corrente**; non cambiare branch con modifiche non salvate. Dopo il merge puoi chiudere solo la finestra della worktree e rimuoverla da Ubuntu/WSL con `git worktree remove <cartella>`; non usare `--force` se Git segnala modifiche. La rimozione non cancella il branch o i commit già su `main`. [Git worktree](https://git-scm.com/docs/git-worktree)

### Ripeti l’export della rev 2 senza valori specifici dell’ambiente

Esegui in Bash nel Dev Container, dalla root. Questo è il comando finale del lab: il filtro viene da `main`, non dallo scaffold storico. Non modifica Azure, non apre una PR e non tocca i file del checkout.

```bash
(
  # Disattiva il tracing e interrompi il blocco se un comando fallisce.
  set +x
  set -euo pipefail

  # Crea una cartella separata e copia il solo filtro dal main remoto.
  tmp=$(mktemp -d)
  git fetch origin main
  git show FETCH_HEAD:configuration.extractor.yaml > "$tmp/filter.yaml"
  sub=$(azd env get-value AZURE_SUBSCRIPTION_ID -e dev)

  # Estrai da DEV, senza includere i Named Values come dipendenze.
  if ! apiops extract --subscription-id "$sub" \
    --resource-group rg-apim-lab-dev --service-name apim-lluthus-lab-dev \
    --filter "$tmp/filter.yaml" --no-transitive \
    --output "$tmp/artifacts" >"$tmp/extract.log" 2>&1; then
    printf 'Estrazione fallita. Log locale: %s\n' "$tmp/extract.log"
    exit 1
  fi

  # Verifica i riferimenti senza stampare l’XML.
  out="$tmp/artifacts"
  rev="$out/apis/partner-catalog;rev=2"
  policy="$rev/operations/get-product/policy.xml"
  grep -Fq '{{partner-catalog-tenant-id}}' "$policy"
  grep -Fq '{{partner-catalog-audience}}' "$policy"
  grep -Fq 'Catalog.Read' "$policy"
  [[ ! -d "$out/namedValues" ]]

  # Leggi i valori solo in locale e non mostrarli.
  read -r -s -p 'Tenant ID reale: ' tenant
  printf '\n'
  read -r -s -p 'Audience completa (api://...): ' audience
  printf '\n'
  api_id=${audience#api://}
  guid='^[[:xdigit:]]{8}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{4}-[[:xdigit:]]{12}$'
  [[ "$tenant" =~ $guid && "$audience" == api://* && "$api_id" =~ $guid ]] ||
    { echo 'STOP: valori di controllo non validi.'; exit 1; }

  # grep esce con 0 se trova un valore, 1 se non trova nulla, 2 se c’è un errore.
  if grep -raiF -e "$tenant" -e "$api_id" "$out" >/dev/null 2>&1; then
    echo 'STOP: trovato un ID reale negli artefatti.'
    exit 1
  elif [[ $? -ne 1 ]]; then
    echo 'STOP: ricerca incompleta.'
    exit 1
  fi

  # Conserva il percorso esatto per ispezione e dry-run; non stampa i valori.
  echo 'OK: riferimenti presenti, nessun ID reale trovato, nessun Named Value estratto.'
  printf 'Percorso export: %s\n' "$out"
)
```

`git fetch` aggiorna i riferimenti Git, `git show FETCH_HEAD:<file>` legge quel file senza cambiare checkout. `--filter` seleziona il perimetro da estrarre e `--no-transitive` evita che si aggiungano dipendenze fuori dal filtro. Il controllo degli ID non è una scansione completa dei segreti: apri e rivedi comunque tutti e cinque i file prima del push. [Opzioni Extractor](https://github.com/Azure/apiops-cli/blob/main/docs/commands/extract.md)

### Individua, ispeziona e prova la sola rev 2

Nel **medesimo Dev Container**, usa il percorso stampato dal blocco precedente. Se non lo hai salvato, `ls -dt /tmp/tmp.*/artifacts` elenca le cartelle in ordine di modifica: scegli l’export verificato, **non** una cartella a caso. L’export può sparire se il container viene ricreato; in quel caso rifallo.

```bash
# Sostituisci il percorso con quello stampato dal TUO export.
out='/tmp/tmp.XXXXXXXXXX/artifacts'
src="$out/apis/partner-catalog;rev=2"
# Stampa i nomi dei file e poi aprili localmente, non in chat.
find "$src" -type f -printf '%P\n' | sort
find "$src" -type f -exec code --reuse-window {} +
# Leggi solo due metadati: l’export ha indicato rev 2 e non ha incluso isCurrent.
node -e '
  const p = JSON.parse(require("node:fs").readFileSync(process.argv[1], "utf8")).properties ?? {};
  console.log("apiRevision:", p.apiRevision ?? "(assente)");
  console.log("isCurrent:", p.isCurrent ?? "(assente)");
' "$src/apiInformation.json"
```

**Solo piano su DEV:** esegui nello stesso terminale, con `src` ancora impostata.

```bash
(
  set -euo pipefail
  # Crea una copia di prova pulita e rimuovila all’uscita, non toccare l’export originale.
  stage=$(mktemp -d)
  trap 'rm -rf -- "$stage"' EXIT
  mkdir -p "$stage/apis"
  cp -a -- "$src" "$stage/apis/"
  # Punta a DEV e chiedi il piano della sola rev 2, senza applicarlo.
  sub=$(azd env get-value AZURE_SUBSCRIPTION_ID -e dev)
  apiops publish --dry-run --subscription-id "$sub" \
    --resource-group rg-apim-lab-dev --service-name apim-lluthus-lab-dev \
    --source "$stage"
)
```

`cp -a` copia solo la directory indicata. Il punto e virgola fa parte del nome: tieni il percorso tra virgolette. Verifica zero cancellazioni e nessuna operazione sulla revisione corrente. Per questa prova non togliere `--dry-run`.

### Prepara la PR di artefatti, senza forzare file ignorati

Questi sono i comandi usati per la PR #15. La PR è già su `main`: non ripeterli alla lettera per aggiungere di nuovo quella revisione. Per una revisione futura, usa un nome e una cartella dedicati e un checkout pulito. Fuori da Azure, questi comandi cambiano solo Git; **il merge di artefatti in `main` avvia il Publisher DEV**.

```bash
# Prima controlla che non ci siano file modificati o già in staging.
git status --short --untracked-files=all
# Crea il branch dalla versione più recente di main (solo su checkout pulito).
git fetch origin main
git switch -c feat/apim-partner-catalog-rev2 FETCH_HEAD
# Copia esclusivamente la revisione già passata in review locale.
dest='apim-artifacts/apis/partner-catalog;rev=2'
[[ ! -e "$dest" ]] && cp -a -- "$src" "$dest"
```

Se la cartella è ignorata, `git diff HEAD -- .gitignore` mostra le modifiche alla regola; `git check-ignore -v -- "$dest/operations/get-product/policy.xml"` identifica file, riga e pattern applicato. L’eccezione della PR #15 è `!/apim-artifacts/apis/partner-catalog;rev=2/`. Non usare `git add -f` per includere anche le altre cartelle.

```bash
# Includi solo l’eccezione puntuale e gli artefatti già controllati.
git add -- .gitignore 'apim-artifacts/apis/partner-catalog;rev=2/'
# Fermati e leggi i nomi prima di committare: un file modificato e cinque nuovi.
git diff --cached --check
git diff --cached --name-status
```

Dopo il controllo, `git commit -m "feat(apim): version Partner Catalog JWT revision"` salva il commit nel branch locale. `git push -u origin feat/apim-partner-catalog-rev2` carica quel branch, non `main`; il repo è pubblico, quindi la review locale viene **prima del push**, non dopo. Apri la PR verso `main`, controlla i file e verifica il target prima di fare merge. Il publish incrementale su DEV e lo smoke test sull’istanza esistente sono distinti da un full publish su APIM appena ricreato.

## 13. Prova il rate limiting senza cambiare la revisione corrente

In **APIM DEV → Partner Catalog → Revisions**, crea una revisione per il test con descrizione `Rate limiting lab`. Nel lab è `rev=3`. Controlla il numero sia prima di aprire l’editor sia dopo, nel tab **Test**: l’URL deve contenere `;rev=3`. Non usare **Make current**. La rev 2 resta il riferimento per il JWT.

Apri **Get product → Inbound processing → editor XML** sulla rev di prova. Dopo `<base />` e l’eventuale validazione JWT, ma **prima di** `<mock-response ... />`, aggiungi:

```xml
<rate-limit calls="3" renewal-period="30" />
```

**Save modifica Azure** sulla revisione selezionata. Il rate limit è per subscription APIM. Se la policy JWT è presente anche nella revisione di prova, mantienila: serve un bearer valido con `Catalog.Read` per raggiungere il rate limit. La subscription key è la chiave del gateway APIM, non l’ID della sottoscrizione Azure. Un `401 Azure AD JWT not present` non è una prova del limite. [Microsoft Learn: rate-limit](https://learn.microsoft.com/en-us/azure/api-management/rate-limit-policy)

1. Verifica prima che una chiamata normale riesca. Aspetta che passi la finestra se hai appena usato quella subscription per il test.
2. Fai quattro richieste consecutive a `GET /partner-catalog/v1;rev=3/products/SKU-001`, con la stessa subscription key e lo stesso bearer se richiesto.
3. Sul `429`, leggi `Retry-After` e aspetta il numero di secondi indicato. Poi riprova una sola volta.

**Verificato il 20 dicembre, DEV rev 3:** la quarta richiesta ha restituito `429 Too Many Requests` con `Retry-After: 24`; dopo l’attesa la chiamata è tornata a funzionare. La policy è ora negli artefatti di `main` ([PR #16](https://github.com/lluthus/azure-apim-enterprise-lab/pull/16)) come esercizio separato: a differenza della rev 2, **la rev 3 non ha la policy JWT a livello di operazione**, quindi non promuoverla.

Prima di salvare la rev 3 in Git, abbiamo ripetuto l’[export locale con filtro ristretto e senza dipendenze](#ripeti-lexport-della-rev-2-senza-valori-specifici-dellambiente). Il controllo sui due file `operations/get-product/policy.xml` ha trovato `<rate-limit` solo in `partner-catalog;rev=3`, non in `partner-catalog;rev=2`. Per ripetere il controllo, nel Dev Container imposta `out` al percorso dell’export verificato:

```bash
# Controlla la policy della rev 3 senza mostrare il contenuto.
grep -Fq '<rate-limit' "$out/apis/partner-catalog;rev=3/operations/get-product/policy.xml" &&
  echo 'Rate limit presente nella rev 3'
# Distingui assenza della regola da errore di lettura.
grep -Fq '<rate-limit' "$out/apis/partner-catalog;rev=2/operations/get-product/policy.xml"
case $? in
  0) echo 'STOP: rate limit presente anche nella rev 2' ;;
  1) echo 'Rate limit assente nella rev 2' ;;
  *) echo 'STOP: impossibile leggere la policy della rev 2' ;;
esac
```

Abbiamo poi riusato il [dry-run sulla singola revisione](#individua-ispeziona-e-prova-la-sola-rev-2), impostando `src="$out/apis/partner-catalog;rev=3"` anziché la rev 2. **Piano locale verificato:** quattro `PUT` tutti sulla rev 3 (API, operazione, schema e policy), zero cancellazioni. Nessun publish è avvenuto durante questa prova.

Durante la review abbiamo notato che i tre JSON contenevano un campo `id` al livello radice con il percorso ARM di DEV, incluso l’ID della sottoscrizione Azure. Non è una credenziale; è distinto da tenant ID e audience, per cui avevamo un controllo a parte. Prima della PR #16 abbiamo rimosso **solo** il campo radice `id` da `apiInformation.json`, `operations/get-product/operationInformation.json` e `schemas/.../schemaInformation.json`: in Node, leggi il JSON con `JSON.parse`, fai `delete data.id`, poi riscrivilo con `JSON.stringify`. Non cancellare `name`, `properties` o riferimenti interni. Prova prima questa trasformazione in una cartella temporanea: il dry-run della copia senza `id` ha restituito lo stesso piano. La pulizia non riscrive i commit già visibili. In seguito la [PR #17](https://github.com/lluthus/azure-apim-enterprise-lab/pull/17) ha rimosso direttamente in Git cinque campi `id` al livello radice: due nell’API base e tre nella rev 2. La rev 3 era già pulita. Il [Publisher DEV della PR #17](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50644517071) ha proposto 8 creazioni/aggiornamenti, 1 patch e zero cancellazioni; il publish effettivo ha registrato **6 creazioni/aggiornamenti, 1 patch e zero cancellazioni**. Il log comprende l’API base (operazione e policy incluse) e le risorse API delle rev 2 e 3: una modifica ai metadati dell’API base non implica un publish limitato ai soli file modificati. Lo smoke test successivo è separato. Gli ID non erano credenziali: questa è una pulizia di portabilità, non una rotazione di chiavi. L’Extractor automatico può ancora emettere gli `id`; la normalizzazione prima dell’upload resta da implementare.

**Verificato dopo il merge:** il [Publisher DEV della PR #16](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50643351711) ha previsto quattro `PUT` e registrato un `PUT` effettivo sulla risorsa API della rev 3, con zero cancellazioni. Non è una prova di ripristino su una nuova istanza. Lo smoke test di rate limiting indicato sopra precede il merge.


## 14. Esito del PoC Toolkit legacy → APIOps CLI (29/12/2026)

Il PoC è stato completato sul branch separato [poc/apiops-toolkit-to-cli](https://github.com/lluthus/azure-apim-enterprise-lab/tree/poc/apiops-toolkit-to-cli), con una istanza Toolkit DEV e l'API mock `toolkit-demo` distinti dal lab Partner Catalog. La [guida completa e riproducibile del PoC](https://github.com/lluthus/azure-apim-enterprise-lab/blob/89d24a29bc778f7420db1637fb9e6b9c34fedba4/docs/guida-apim.md#14-poc-separato--apiops-toolkit-legacy-v6011--nuova-apiops-cli) contiene comandi, confronti, errori e correzioni. Non mergiare il branch intero su main: mantiene filtri, artifact e quattro workflow isolati per Toolkit DEV.

### Esempi ed evidenze verificate

- Toolkit legacy v6.0.1.1: Extractor e Publisher eseguiti localmente; risposta mock `pong-toolkit`.
- APIOps CLI 1.0.5: stesso artifact Toolkit pubblicato localmente, dry-run incrementale e risposta `pong-cli`. Confronto di due export sullo stesso stato live: policy API/operazione e OpenAPI identiche normalizzando le terminazioni delle righe; metadata essenziali identici. Il CLI esporta anche operationInformation.json. Il risultato è limitato alla singola API mock, non a tutti i tipi di risorse.
- [Smoke test OIDC](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52327304107) e [CLI Extractor](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52389980716) in GitHub Actions verificati in sola lettura.
- [Publisher dry-run](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52396401496/attempts/2) verde con Reader al RG (necessario anche per resourceGroups/read); quattro PUT attesi, zero patch/delete.
- [Publisher approvato](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52407519578) con identità Writer separata, custom role con quattro azioni write scoped alla sola API, approval gate e controllo fail-closed dell'approvazione registrata. Apply exit 0 e re-extract live verificato; test di gateway conferma `pong-cli-actions`. Il Publisher legacy non è stato eseguito in GitHub Actions, soltanto in locale.

### Consolidamento del tooling su main

Si riutilizzano la versione CLI 1.0.5 testata nel PoC, il package-lock.json e l'esclusione di node_modules da Git. Le pipeline principali installano con `npm ci`, che deve rispettare il lockfile, e invocano `npx --no-install apiops`, evitando un download imprevisto di una versione diversa della CLI. Node 22 invariato. Nessun artifact Partner Catalog, configurazione ambientale, trigger, target o autorizzazione Azure viene modificato da questa consolidazione; nessun deploy Azure è stato eseguito per provarla. L'eventuale separazione Reader/Writer nelle pipeline principali sarà un intervento distinto e verificato.

```bash
# Dentro il Dev Container, dalla root del repository su main aggiornato.
# Installa esattamente il dependency tree del lockfile (scrive node_modules).
npm ci
# Verifica la versione del pacchetto effettivamente installato, senza Azure.
npm ls @azure-tools/apiops-cli --depth=0
# Esegue la CLI installata localmente; non scarica un'altra versione.
npx --no-install apiops --version
```

[Documentazione APIOps CLI v1.0.5](https://github.com/Azure/apiops-cli/tree/v1.0.5/docs). Prossimo laboratorio distinto: policy fragments e context variables nello scenario OData.
