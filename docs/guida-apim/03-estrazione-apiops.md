# 3. Estrai la configurazione con APIOps CLI

[← Precedente](02-partner-catalog-mock.md) · [Indice generale](../guida-apim.md) · [Successivo →](04-preparare-commit.md)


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

---

[← Precedente](02-partner-catalog-mock.md) · [Indice generale](../guida-apim.md) · [Successivo →](04-preparare-commit.md)
