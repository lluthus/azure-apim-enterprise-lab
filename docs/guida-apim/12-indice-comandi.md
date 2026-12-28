# 12. Indice dei comandi del lab

[← Precedente](11-modifica-da-apim-a-git.md) · [Indice generale](../guida-apim.md) · [Successivo →](13-rate-limiting.md)


Scegli il terminale prima del comando. **Ubuntu/WSL fuori dal container** è il posto in cui abbiamo creato e rimosso le worktree e ispezionato Docker. **Bash nel Dev Container**, dalla root del repo, è il posto in cui abbiamo usato la configurazione azd e ispezionato gli export temporanei. Il test Node del gateway funziona anche in Bash su WSL se ci sono Node e npm. GitHub Actions e il portale Azure non sono terminali locali.

| Cosa vuoi fare | Comandi | Effetto |
| --- | --- | --- |
| Preparare il checkout e gli strumenti | [Clone, VS Code, versioni, installazione APIOps](03-estrazione-apiops.md#3-estrai-la-configurazione-con-apiops-cli) | File e strumenti locali; nessun deploy. |
| Compilare o riparare Bicep | [Build, `uname -m`, `file`, reinstallazione](05-bicep.md#5-compila-il-template-bicep-in-locale) | Compilazione locale; la riparazione cambia il binario nella HOME. |
| Configurare azd | [Login, `azd env list/new/set`, preview](06-preview-provisioning.md#6-esegui-lanteprima-del-provisioning) | Configurazione locale e lettura di Azure; la preview non crea risorse. |
| Creare o ricreare l’istanza | [Provisioning del lab](07-prod-simulato.md#7-usa-un-prod-simulato-solo-per-la-prova) | `azd provision -e dev` o `-e prod-sim` crea o aggiorna risorse Azure a pagamento. Controlla prima `--preview` e il nome tra i servizi in soft-delete; non fare purge per tentativi. |
| Provare un commit preciso | [`git archive`, `tar`, publish e dry-run](08-publish-da-commit.md#8-prova-il-publish-da-un-commit-preciso) | Il dry-run pianifica; togliere `--dry-run` applica le modifiche al target selezionato. |
| Generare uno scaffold Actions | [`apiops init --ci github-actions` in una cartella temporanea](09-github-actions.md#genera-i-workflow-e-conserva-il-filtro-di-estrazione) | Genera file locali: non usare `--force` nel repo per aggirare un conflitto. |
| Ottenere un token o provare l’API | [MSAL in Bash e chiamata con bearer](10-jwt-entra-id.md#prova-il-gateway-con-e-senza-bearer) | Login Entra più richiesta al gateway; non cambia la policy. |
| Estrarre e restringere il filtro | [Estrazione iniziale, log e filtro ristretto](11-modifica-da-apim-a-git.md#11-porta-in-git-una-modifica-provata-su-apim) | Legge Azure e scrive i file in una cartella temporanea; non pubblica. |

**Come leggere i blocchi Bash:** `&&` continua solo se il comando precedente riesce; `|` passa l’output a un altro comando; `2>&1` accorpa gli errori all’output. `mktemp -d` crea una cartella unica; un `trap … EXIT` nel blocco la pulisce all’uscita. I percorsi temporanei sono locali al container in cui li hai creati.

## Diagnostica: Docker, login e gateway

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

## Worktree, diff e aggiornamento del branch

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

## Ripeti l’export della rev 2 senza valori specifici dell’ambiente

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

## Individua, ispeziona e prova la sola rev 2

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

## Prepara la PR di artefatti, senza forzare file ignorati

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

---

[← Precedente](11-modifica-da-apim-a-git.md) · [Indice generale](../guida-apim.md) · [Successivo →](13-rate-limiting.md)
