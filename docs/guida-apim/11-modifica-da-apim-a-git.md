# 11. Porta in Git una modifica provata su APIM

[← Precedente](10-jwt-entra-id.md) · [Indice generale](../guida-apim.md) · [Successivo →](12-indice-comandi.md)


Abbiamo provato la policy JWT direttamente sulla revisione 2 di DEV. A quel punto si trovava solo in Azure; la PR #15 l’ha poi portata in Git. Con APIOps ci sono due ingressi nello stesso processo: se parti dal codice, apri tu la PR; se parti dal portale Azure, l’Extractor salva la configurazione in artefatti e il workflow propone una PR. Dopo **review → merge**, il Publisher applica gli artefatti approvati al target. [Flusso APIOps di Microsoft](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops)

## Prima verifica in locale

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

## Seconda prova: restringi il filtro senza toccare il repo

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


## Tieni tenant e audience fuori dal repo pubblico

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

## Salva la revisione JWT prima di ricreare DEV

All’inizio il full publish da `main` ripristinava solo Partner Catalog con il mock. Ora la [PR #15](https://github.com/lluthus/azure-apim-enterprise-lab/pull/15) ha aggiunto a `main` i cinque file della rev 2 con i riferimenti ai Named Values, senza riattivare l’upload dell’Extractor. L’eccezione in `.gitignore` è limitata a `partner-catalog;rev=2/`.

Nell’export il nome della cartella è `apis/partner-catalog;rev=2` e `apiRevision` è `2`; `isCurrent` non è esportato. Non aggiungerlo a mano. Abbiamo copiato questa sola cartella in un percorso temporaneo sotto `apis/` e usato quel percorso come `--source` di `apiops publish --dry-run` su DEV.

**Verificato il 20 dicembre:** il piano ha proposto quattro `PUT`, tutti sotto `partner-catalog;rev=2` (API, operazione, schema e policy), zero cancellazioni e nessuna azione sulla revisione corrente. Un dry-run può proporre `PUT` anche per una risorsa esistente; non ha applicato modifiche e non prova il ripristino da zero.

Prima di aprire la PR, rivedi i cinque file dell’export: metadati API e operazione, policy, schema e OpenAPI. Controlla che contengano solo riferimenti ai Named Values, dati di esempio sintetici e nessuna credenziale o configurazione privata. I Named Values vanno predisposti nell’APIM di destinazione prima di pubblicare la policy.

**Verificato dopo il merge:** il [Publisher incrementale su DEV](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50637576919) è riuscito. Il dry-run del workflow ha elencato quattro `PUT` sulla rev 2; il publish effettivo ne ha registrato uno solo, `PUT api/partner-catalog;rev=2`, e zero cancellazioni. Non dedurre dal verde che operazione, schema e policy siano stati riapplicati: erano già presenti su DEV. Il ripristino completo su un’istanza nuova rimane da collaudare. **Smoke test post-merge verificato il 20 dicembre:** il blocco Bash con una subscription key DEV valida e un bearer contenente `Catalog.Read` ha restituito `200` sulla rev 2 esistente. Prima del test riuscito, Node aveva mostrato `UND_ERR_INVALID_ARG`; le prove senza credenziali, con e senza MSAL caricato, avevano restituito `401`, quindi il gateway rispondeva. Non abbiamo isolato la causa di quell’errore del client. Lo smoke test non prova la ricostruzione da zero.

## Poi passa a GitHub Actions

Il filtro verificato è già su `main` in `configuration.extractor.yaml` ([PR #14](https://github.com/lluthus/azure-apim-enterprise-lab/pull/14)). GitHub non legge il file temporaneo. **Verificato su GitHub il 20 dicembre:** nel [run di prova sul branch `fix/apiops-extractor-no-transitive`](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50631723744), OIDC e l’estrazione filtrata da DEV con `--no-transitive` sono riusciti. Il controllo ha trovato la policy della rev 2 con entrambi i riferimenti e `Catalog.Read`, e nessun elemento fuori da `apis`. Upload e creazione PR sono stati saltati; la run ha zero artefatti. Una [seconda prova su GitHub](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50633832756) ha verificato che nei file estratti dal runner non compaiono né il tenant ID né l’ID dell’API. Il controllo usa `AZURE_TENANT_ID` e il secret di environment `APIM_PARTNER_CATALOG_AUDIENCE_DEV`, senza stampare valori o file. Upload e creazione PR sono rimasti disattivati; GitHub non ha salvato artefatti.

**Baseline su `main` ([PR #18](https://github.com/lluthus/azure-apim-enterprise-lab/pull/18)):** il workflow è in sola verifica. In GitHub usa **Actions → Run APIM Extractor → Run workflow**, branch `main`, ambiente `dev` e `configuration.extractor.yaml`. Le altre combinazioni fanno saltare il job. Il runner estrae con `--no-transitive` in una cartella temporanea, poi verifica policy e ID di tenant e audience. Upload e creazione PR sono esplicitamente disattivati. I due controlli sono stati collaudati sul branch; una nuova run dal branch `main` resta da verificare. La PR #18 cambia soltanto il workflow dell’Extractor e non attiva il Publisher.

**Da fare prima dell’upload automatico:** normalizzare i campi `id` ARM al livello radice, collaudare la scansione dei segreti con Betterleaks e verificare la creazione della PR. Il controllo specifico su tenant e audience non sostituisce la scansione dei segreti. Per ora si continua ad aprire la PR degli artefatti solo dopo la review locale.

Il Publisher ha come target predefinito `dev` su push a `main` e ascolta solo `apim-artifacts/**` e `configuration.dev.yaml`. La PR #14 ha corretto il percorso degli artefatti e separato i cambi al filtro di estrazione dal trigger di deploy. La PR di configurazione non conteneva artefatti. La PR manuale #15 ha confermato il trigger DEV al merge; la creazione automatica della PR dall’Extractor resta da collaudare. Il dry-run del Publisher non sostituisce la review prima del merge. [Filtri dei percorsi in GitHub Actions](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#onpushpull_requestpull_request_targetpathspaths-ignore)

## Review della PR e approvazione PROD non sono la stessa cosa

- **Review prima del merge:** un `CODEOWNER` può essere obbligatorio tramite branch protection. Sul repo pubblico non serve GitHub Pro. Una revisione fatta da chi ha scritto le modifiche non è equivalente a una review indipendente. [GitHub: CODEOWNERS](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/about-code-owners)
- **Approvazione prima del deploy:** il job deve usare l’environment `prod` con **Required reviewers** configurato. Avviare il workflow a mano non impone quel gate. GitHub Free lo supporta sui repo pubblici; GitHub Pro non lo aggiunge a un repo privato. Il gate PROD del lab non è ancora collaudato. [GitHub: deployment environments](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)

---

[← Precedente](10-jwt-entra-id.md) · [Indice generale](../guida-apim.md) · [Successivo →](12-indice-comandi.md)
