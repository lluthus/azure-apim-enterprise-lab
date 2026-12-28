# 9. Prepara GitHub Actions per APIOps

[← Precedente](08-publish-da-commit.md) · [Indice generale](../guida-apim.md) · [Successivo →](10-jwt-entra-id.md)


Il publish manuale su `prod-sim` ha funzionato. Ora facciamo eseguire il publish a GitHub Actions. Per questa prova usiamo `dev` e `prod` sia in GitHub sia in azd. Qui `prod` significa produzione **simulata**. `prod-sim` resta il nome dell’esercizio precedente: non serve rinominare o creare risorse per preparare i workflow.

## Genera i workflow e conserva il filtro di estrazione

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

## Configura i cinque valori di DEV in GitHub

Nel repo, apri **Settings → Environments → dev**. Aggiungi questi cinque **Environment secrets**: il workflow generato li cerca in `secrets`, quindi non metterli in **Environment variables** o nei file del repo.

| Nome | Valore |
| --- | --- |
| `APIM_RESOURCE_GROUP_DEV` | Nome del gruppo di risorse DEV |
| `APIM_SERVICE_NAME_DEV` | Nome dell’istanza APIM DEV, non l’URL del gateway |
| `AZURE_SUBSCRIPTION_ID` | ID della sottoscrizione Azure del lab |
| `AZURE_TENANT_ID` | Directory (tenant) ID di Microsoft Entra |
| `AZURE_CLIENT_ID` | Application (client) ID dell’app registrata per GitHub, non Object ID |

Nel lab abbiamo verificato che tutti e cinque i nomi compaiono nell’ambiente `dev`. I valori sono mascherati: li verificheremo indirettamente con il login e la lettura dell’istanza.

## Collega l’ambiente DEV all’app in Entra

Usa un’app registrata per il lab, per esempio `github-apim-lab-dev`, nella directory della sottoscrizione. In **App registrations → app → Certificates & secrets → Federated credentials → Add credential**, scegli **GitHub Actions deploying Azure resources**:

1. In **Organization** metti il proprietario GitHub del repo, anche se è un account personale. In **Repository** metti il nome del repo senza il proprietario.
2. Se il portale chiede **Organization ID** e **Repository ID**, prendi gli ID numerici dalla risposta della [GitHub REST API per il repository](https://docs.github.com/en/rest/repos/repos#get-a-repository): sono rispettivamente `owner.id` e `id`. Non sono gli ID di Azure.
3. Per **Entity type** scegli **Environment** e indica `dev`, come nel job di GitHub.
4. Controlla il **Subject identifier**: nel formato con ID mostrato dal portale è `repo:OWNER@OWNER_ID/REPO@REPO_ID:environment:dev`. Deve corrispondere esattamente al subject emesso da GitHub. Dai alla credenziale un nome come `github-dev` e salva. [Formato dei subject OIDC in Microsoft Learn](https://learn.microsoft.com/entra/workload-id/workload-identities-github-immutable-subjects)

GitHub usa un token temporaneo per farsi riconoscere da Entra; non serve creare un client secret. Nel lab abbiamo salvato la credenziale DEV. I permessi sulle risorse Azure si assegnano a parte.

## Assegna i permessi solo su DEV

Nel portale Azure abbiamo aperto **Access control (IAM) → Add role assignment** in due posti diversi:

1. Sul gruppo di risorse DEV: **Reader**, per il controllo iniziale di APIOps sul gruppo.
2. Sulla singola istanza APIM DEV: **API Management Service Contributor**, per permettere al Publisher di scrivere API e policy.

In entrambi i casi, in **Members → User, group, or service principal → Select members**, abbiamo selezionato la stessa app usata per la federazione, non l’utente che sta lavorando nel portale. Non abbiamo assegnato ruoli all’intera sottoscrizione.

## Verifica OIDC senza pubblicare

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

Nel lab abbiamo portato su `main` [solo il file di verifica](../../.github/workflows/check-apim-dev-oidc.yml), senza includere il Publisher o le configurazioni generate. Se stai rifacendo l’esercizio, tieni separato anche tu questo commit. GitHub rende disponibile l’avvio manuale quando il file esiste sul branch predefinito. In **Actions → Check APIM DEV OIDC → Run workflow**, scegli `main`. Nel lab il test è passato su `main`: GitHub ha fatto login via OIDC e ha letto il gruppo e l’APIM DEV. Questo non prova ancora che il Publisher riesca a scrivere. [Avvio manuale di un workflow](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)

## Primo push: GitHub ha fermato il Publisher prima dell’esecuzione

Il push a `main` del commit `e2d1204` ha effettivamente attivato il Publisher. GitHub ha mostrato `Action required` e ha bloccato il workflow perché il file poteva essere rischioso. Questo avviso di sicurezza è distinto dal gate di approvazione dell’ambiente `prod`. Il login manuale di sola lettura era già passato.

Non approvare la run bloccata. Nel file generato, uno step riceve tutti i secret disponibili tramite `toJSON(secrets)` per sostituire i segnaposto. Non sappiamo se sia il motivo preciso del blocco, ma in questo lab non ci sono override attivi che richiedano quella sostituzione. Prima di riprovare, rivedi il workflow, passa esplicitamente solo i valori richiesti e usa una versione riproducibile di APIOps. [Buone pratiche di sicurezza GitHub Actions](https://docs.github.com/en/actions/reference/security/secure-use)

La [PR #12](https://github.com/lluthus/azure-apim-enterprise-lab/pull/12) rimuove solo la sostituzione dei token dal Publisher, senza togliere il supporto agli override DEV/PROD. La modifica è su `main`; il primo avvio manuale ha superato il login OIDC. Una futura esercitazione userà due URL backend diversi e un Named Value collegato a Key Vault: così separiamo configurazione per ambiente, segreti del backend e login OIDC.

## Publisher verde, ma l’API non compare

Il [run #2](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/49921501493/job/153861126924) è riuscito, ma il riepilogo aveva zero creazioni e aggiornamenti. La modalità incrementale ha elaborato `9a5aded`, che non cambiava gli artefatti APIM. Un esito verde non significa che siano state pubblicate API.

Quando il DEV è appena ricreato, avvia una nuova run da **Actions → Run APIM Publisher → Run workflow** e scegli `main`, `dev` e `publish-all-artifacts-in-repo`. Non rilanciare il job incrementale precedente. Il workflow fa il dry-run e poi applica le modifiche a DEV. Verifica nel riepilogo che abbia elaborato Partner Catalog e prova `SKU-001` dal portale con una subscription key valida. Nel [run #3](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/49922021128) il publish completo è riuscito: 3 creazioni/aggiornamenti, 1 patch e 0 cancellazioni. Il catalogo è ricomparso e il test nel portale è riuscito. La console Test usa di default la chiave della subscription APIM all-access anche se non la inserisci a mano. Questo è uno smoke test del mock, non una prova di accesso anonimo. Per quest’ultima usa il gateway senza header `Ocp-Apim-Subscription-Key` e senza query `subscription-key`. Nel lab questa chiamata ha restituito `401 Access Denied` con `missing subscription key`: il gateway richiede la chiave anche quando l’operazione è un mock. Nei test JWT teniamo valida la subscription key per isolare il controllo del token. [Test dal portale](https://learn.microsoft.com/azure/api-management/import-and-publish#test-the-new-api-in-the-azure-portal)

## Cosa resta da verificare

- Configurare e collaudare l’approvazione su `prod`. La scelta di `prod` nel menu del workflow non attiva da sola il gate: il job deve usare l’ambiente GitHub `prod` con **Required reviewers** configurato. Per il provisioning temporaneo, controlla prima `azd provision --preview -e prod`.

A questo punto abbiamo generato i file in locale, verificato i nomi dei secret, salvato la credenziale e assegnato i ruoli DEV. Prima del push, rivedi i file da committare e usa un branch dedicato: il Publisher generato ascolta i push a `main`. Il login OIDC in sola lettura è verificato; il publish completo DEV da GitHub è verificato; resta da collaudare il gate PROD.

---

[← Precedente](08-publish-da-commit.md) · [Indice generale](../guida-apim.md) · [Successivo →](10-jwt-entra-id.md)
