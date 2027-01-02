# 16. Import OpenAPI, API Version Sets e breaking change

[← Precedente](15-odata-policy-fragments.md) · [Indice generale](../guida-apim.md) · [Successivo →](17-ricostruzione-lab-da-main.md)

## Obiettivo e perimetro

Il 29 dicembre 2026 abbiamo verificato un percorso code-first per generare il contratto OpenAPI e un percorso portal-first per creare e versionare l'API. Riutilizziamo l'istanza DEV del PoC Toolkit (`apim-lluthus-toolkit-dev`, RG `rg-apim-lab-toolkit-dev`, Italy North), ma il branch è `poc/api-import-versioning`, indipendente da `toolkit-demo` e dal PoC OData. Nessun nuovo servizio Azure è stato creato.

Il backend ASP.NET Core serve a produrre un contratto realistico a partire dal codice. Non è stato pubblicato su Azure: APIM non può raggiungere il localhost del PC. Una policy mock permette di collaudare il gateway separatamente dal backend. In seguito useremo il backend reale per routing, sicurezza e observability. Si potrebbe anche scrivere OpenAPI a mano (contract-first). Qui abbiamo provato entrambe le idee: v1 generata dal codice, v2 modificata nel contratto.

## 1. Generare OpenAPI dal codice

**Dove:** PowerShell nativo Windows, nella cartella personale `~/apim-training/ApimLab.Backend`, fuori dal repository e dal Dev Container. Questi comandi creano/eseguono file locali; non modificano Azure. Abbiamo usato il .NET SDK 11 già presente (11.0.101); non occorreva installarlo. Il contratto è esplicitamente OpenAPI 3.0, compatibile con l'import APIM.

```powershell
# Elenca le versioni SDK installate, senza modifiche.
dotnet --list-sdks
# Crea la Minimal API in una cartella separata dal repository, senza restore.
dotnet new webapi --name ApimLab.Backend --output "$HOME\apim-training\ApimLab.Backend" --framework net11.0 --no-restore
```

Sostituisci `Program.cs` con questo esempio (dati sintetici, nessun DB).

```csharp
// Prepara l'host ASP.NET Core.
var builder = WebApplication.CreateBuilder(args);
// Genera un contratto OpenAPI 3.0 utilizzabile in APIM.
builder.Services.AddOpenApi(options =>
{
    options.OpenApiVersion = Microsoft.OpenApi.OpenApiSpecVersion.OpenApi3_0;
});
// Costruisce l'applicazione.
var app = builder.Build();
// Espone la documentazione soltanto in Development.
if (app.Environment.IsDevelopment())
    app.MapOpenApi();
// Definisce GET /customers con dati in memoria.
app.MapGet("/customers", () => new[]
{
    new Customer(1, "Contoso"),
    new Customer(2, "Fabrikam")
})
.WithName("list-customers"); // operationId stabile per import e aggiornamento.
app.Run(); // Avvia il server locale.
record Customer(int Id, string Name); // Contratto dati.
```

```powershell
# Entra nella cartella del backend locale.
Set-Location "$HOME\apim-training\ApimLab.Backend"
# Abilita l'endpoint OpenAPI.
$env:ASPNETCORE_ENVIRONMENT = 'Development'
# Ripristina i package necessari e avvia il server soltanto su localhost.
dotnet run --no-launch-profile -- --urls http://127.0.0.1:5080
```

Lascia il server aperto e, da un secondo PowerShell, scarica il documento generato (non un programma esterno).

```powershell
# Destinazione del file locale da importare.
$specPath = "$HOME\apim-training\ApimLab.Backend\customers-openapi.json"
# Scarica il contratto OpenAPI dal server sul PC.
curl.exe -fsS http://127.0.0.1:5080/openapi/v1.json -o $specPath
# Legge e analizza il JSON.
$spec = Get-Content $specPath -Raw | ConvertFrom-Json
# Controlla la versione dello standard e l'identificatore dell'operazione.
$spec.openapi
$spec.paths.'/customers'.get.operationId
```

OpenAPI 3.0 indica la versione dello standard di descrizione, non quella funzionale dell'API. L'operationId `list-customers` è stato verificato anche negli artifact estratti da APIM.

## 2. Importare nel portale e collaudare il mock

Azure Portal → API Management → APIs → Add API → OpenAPI, scegli il file locale `customers-openapi.json`. Display name `Catalog Versioning`, API ID `catalog-versioning`, suffix `lab-catalog`, subscription richiesta. Inizialmente non versionare l'API. Questi passaggi cambiano Azure.

In Design seleziona GET /customers. A livello di operazione, usa una policy che restituisce una risposta senza chiamare il backend:

```xml
<policies>
    <inbound>
        <base /> <!-- eredita le policy del livello superiore -->
        <return-response> <!-- termina il flusso senza inoltro al backend -->
            <set-status code="200" reason="OK" />
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <set-body>[{"id":1,"name":"Contoso"}]</set-body>
        </return-response>
    </inbound>
    <backend><base /></backend>
    <outbound><base /></outbound>
    <on-error><base /></on-error>
</policies>
```

## 3. Version Set: Original e v2

Nel menu dell'API, Add version → identificatore `v2`, schema Path (Segment nell'ARM), nome API `catalog-versioning-v2`. APIM crea il Version Set e conserva la API Original senza identificatore di versione. Sono due risorse API distinte collegate allo stesso Version Set, non due revisioni della stessa API. La URL Original rimane invariata; il segmento /v2 è aggiunto da APIM. Gli altri schemi, Header e Query string, restano da provare.

Prima del breaking change, entrambe le URL di test restituivano lo stesso array mock. Una revision consente cambiamenti compatibili e il rilascio controllato di una nuova revisione; una version consente contratti differenti in parallelo.

## 4. Breaking change solo su v2

**Dove:** PowerShell Windows. Modifichiamo una copia locale del contratto, non il backend in esecuzione. Introduciamo un oggetto contenitore `items` al posto dell'array radice.

```powershell
# Legge la specifica originale senza sovrascriverla.
$folder = "$HOME\apim-training\ApimLab.Backend"
$spec = Get-Content "$folder\customers-openapi.json" -Raw | ConvertFrom-Json
# Seleziona lo schema della risposta 200 JSON.
$response = $spec.paths.'/customers'.get.responses.'200'.content.'application/json'
$originalSchema = $response.schema
# Inserisce l'array esistente nella proprietà obbligatoria items.
$response.schema = [ordered]@{
    type = 'object'
    properties = @{items = $originalSchema}
    required = @('items')
}
# Indica la versione funzionale del contratto, non dello standard OpenAPI.
$spec.info.version = 'v2'
# Salva un file separato per l'import della v2.
$spec | ConvertTo-Json -Depth 100 | Set-Content "$folder\customers-v2-openapi.json" -Encoding utf8
```

Nel portale importa il secondo file **nell'API v2 esistente**, non in Original. Mantieni `operationId: list-customers`: un reimport può aggiornare le operazioni corrispondenti e rimuovere quelle non più presenti. Controlla sempre il risultato. Aggiorna il solo contenuto `set-body` della policy mock v2 a `{"items":[{"id":1,"name":"Contoso"}]}`. Il backend ASP.NET Core rimane v1.

**Test confermati nel portale (prima della correzione di configurazione descritta sotto):**

| Versione | URL path | Risposta | Stato |
|---|---|---|---|
| Original | `/lab-catalog/customers` | `[{"id":1,"name":"Contoso"}]` | HTTP 200 |
| v2 | `/lab-catalog/v2/customers` | `{"items":[{"id":1,"name":"Contoso"}]}` | HTTP 200 |

Abbiamo inoltre verificato con Azure CLI che entrambe le risorse hanno suffix `lab-catalog`, Original ha versione vuota e v2 ha versione `v2`; il Version Set `Catalog Versioning` usa `Segment`.

## 5. Estrarre soltanto il PoC con APIOps CLI

**Dove:** terminale Linux nel Dev Container, root `/workspaces/azure-apim-enterprise-lab`. Usa il package APIOps CLI 1.0.5 già installato a root. Il branch dedicato è stato creato da main. L'estrazione legge Azure, senza pubblicare; la cartella `/tmp` è nel container, non nel repository né nel Temp Windows.

```bash
# Risolve l'identificatore della risorsa Version Set dal collegamento ARM dell'API.
VERSION_SET_ARM_ID=$(az apim api show \
  -g rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --api-id catalog-versioning \
  --subscription 'Pagamento a consumo' --query apiVersionSetId -o tsv)
# Conserva soltanto l'ultimo segmento, non il percorso ARM completo.
VERSION_SET_ID=$(basename "$VERSION_SET_ARM_ID")
test -n "$VERSION_SET_ID" && echo 'Version Set resolved'
# Crea una cartella temporanea distinta per l'estrazione.
VERSION_DIR=$(mktemp -d /tmp/apiops-versioning.XXXXXX)
# Estrae esclusivamente le risorse indicate nel filtro.
npx --no-install apiops extract \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --filter poc/api-import-versioning/configuration.extractor.yaml \
  --output "$VERSION_DIR/artifacts" --no-transitive --log-level warn
```

Il [filtro del PoC](../../poc/api-import-versioning/configuration.extractor.yaml) seleziona due API e un Version Set, escludendo esplicitamente le altre categorie. In una nuova istanza occorre risolvere nuovamente il nome del Version Set. Il primo export ha prodotto 13 risorse, zero errori e 14 file: metadata, OpenAPI, operazioni, policy, schemi figli, tag description e Version Set. I file figli non equivalgono a risorse globali selezionate nel filtro.

## 6. Sanitizzazione e dry-run

Nel repository pubblico evitiamo gli identificatori di subscription e tenant. Non cancelliamo indiscriminatamente tutti gli ID: la relazione `properties.apiVersionSetId` deve restare, ma come nome della risorsa. `properties.tagId` è un riferimento che il Publisher rimuove per la tag description; il Publisher ricalcola il riferimento ARM al Version Set sul target. Il `id` radice è metadata ARM che il Publisher già rimuove: questa pulizia è per igiene del repository e portabilità, non un requisito generale di ogni deploy.

```bash
# Copia gli artefatti in una directory temporanea separata.
SAFE_DIR=$(mktemp -d "$VERSION_DIR/sanitized.XXXXXX")
cp -a "$VERSION_DIR/artifacts/." "$SAFE_DIR/"
# Rimuove gli ID ARM sorgente non necessari e normalizza il riferimento funzionale.
while IFS= read -r -d '' file; do
  jq 'del(.id, .properties.tagId) |
      if (.properties.apiVersionSetId? | type) == "string"
      then .properties.apiVersionSetId |= (split("/") | last)
      else . end' "$file" > "$file.tmp" && mv "$file.tmp" "$file" || break
done < <(find "$SAFE_DIR" -name '*.json' -print0)
# Verifica che le due API siano ancora associate al Version Set.
jq -s -e --arg expected "$VERSION_SET_ID" \
  'length == 2 and all(.[]; .properties.apiVersionSetId == $expected)' \
  "$SAFE_DIR"/apis/*/apiInformation.json
# Recupera gli ID soltanto in variabili senza stamparli.
SUB_ID=$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)
TENANT_ID=$(az account show --subscription 'Pagamento a consumo' --query tenantId -o tsv)
# Cerca eventuali riferimenti residui senza mostrare il contenuto.
if [[ -n "$SUB_ID" && -n "$TENANT_ID" ]]; then
  grep -RIlF -e "$SUB_ID" -e "$TENANT_ID" "$SAFE_DIR"
  echo "Scan exit code: $?"
else
  echo 'Could not retrieve Azure IDs'
fi
# Elimina le variabili dalla shell.
unset SUB_ID TENANT_ID
```

Risultati: `true`, scan exit code `1` (nessuna corrispondenza). L'exit code 2 indicherebbe errore; prima di procedere controlla anche che tutti i file siano stati sanitizzati.

```bash
# Mostra le azioni pianificate, senza cambiare Azure.
npx --no-install apiops publish \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --source "$SAFE_DIR" --dry-run
```

Dry-run verificato prima della correzione HTTPS: 12 azioni elencate (10 PUT e 2 PATCH), Version Set per primo, due API, operation metadata, tag descriptions e policy. Nessuna DELETE o API estranea nell'elenco. Il dry-run non dimostra l'esito di un publish reale; non abbiamo eseguito l'apply. Gli artefatti revisionati e il filtro sono stati inizialmente salvati sul branch del PoC, poi consolidati in [poc/api-import-versioning](../../poc/api-import-versioning/).

## 7. Review di sicurezza dopo l'import

L'export iniziale ha rivelato che Original accettava soltanto HTTP e che entrambe le API avevano ereditato `http://127.0.0.1:5080` come backend dal documento OpenAPI. Il gateway Azure non raggiunge l'app sul PC; il mock non richiede un backend. Non inviare subscription key su HTTP. Anche il display name di v2 è stato sovrascritto dall'import (`ApimLab.Backend | v1`), mentre l'ID e la versione funzionale sono rimasti corretti: è un dettaglio di naming ancora da sistemare.

Nel portale, per entrambe le versioni, Settings → HTTPS only e Web service URL vuoto → Save. La lettura seguente ha confermato entrambe le API HTTPS-only e backend nullo.

```bash
# Legge solo protocolli e backend delle due risorse.
az apim api list \
  -g rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --subscription 'Pagamento a consumo' \
  --query "[?starts_with(name,'catalog-versioning')].{Id:name,Protocols:protocols,Backend:serviceUrl}" \
  -o json
```

Abbiamo ripetuto l'estrazione e la sanitizzazione in una nuova directory `/tmp` del container. Verificati: HTTPS esclusivo, backend nullo, relazione col Version Set intatta; scan ID exit 1. Il confronto `diff -qr` ha individuato tre soli file corretti: i due `apiInformation.json` e la `specification.yaml` di Original. Copiati, revisionati e pubblicati su Git (non su Azure). Commit verificato: [HTTPS-only e backend rimossi](https://github.com/lluthus/azure-apim-enterprise-lab/commit/33f554031b07c6305f5c8cdfe542e82db6977afc). Entrambi i documenti OpenAPI in Git ora indicano URL gateway HTTPS. Il 2 gennaio 2027, l'utente ha confermato che i test di entrambe le versioni dopo la correzione HTTPS sono riusciti (i corpi e gli status code non sono stati trascritti separatamente).

## 8. Stato e prossimi passi

- Verificato: generazione OpenAPI locale, import, creazione Version Set Segment, preservazione Original, contratto breaking v2, due risposte mock HTTP 200, estrazione, sanitizzazione, anteprima di publish e review HTTPS.
- Da salvare: i quattro file originali del backend e dei contratti sono ancora sul PC (`Program.cs`, `ApimLab.Backend.csproj`, `customers-openapi.json`, `customers-v2-openapi.json`). Questo capitolo conserva la procedura e il codice dell'esercizio, ma non sostituisce i file originali.
- Da verificare: Header e Query versioning; pubblicazione effettiva da Git su un target di prova; altre modalità di import; deploy del backend reale e forward, autenticazione e tracing.
- Non mescolare PoC: gli artifact sono ora disponibili in main tramite consolidamento selettivo; nessun deploy del Partner Catalog e nessun nuovo workflow. La pubblicazione su una nuova istanza resta da collaudare.

## Riferimenti ufficiali

- [ASP.NET Core: generazione OpenAPI](https://learn.microsoft.com/en-us/aspnet/core/fundamentals/openapi/aspnetcore-openapi?view=aspnetcore-11.0)
- [Import OpenAPI in APIM](https://learn.microsoft.com/en-us/azure/api-management/import-api-from-oas)
- [Versioning in APIM](https://learn.microsoft.com/en-us/azure/api-management/api-management-get-started-publish-versions)
- [Restrizioni import e aggiornamento](https://learn.microsoft.com/en-us/azure/api-management/api-management-api-import-restrictions#update-an-existing-api)
- [APIOps CLI v1.0.5: extract](https://github.com/Azure/apiops-cli/blob/v1.0.5/docs/commands/extract.md)
- [APIOps CLI: normalizzazione riferimenti](https://github.com/Azure/apiops-cli/blob/v1.0.5/src/services/resource-publisher.ts#L1360-L1410)

[← Precedente](15-odata-policy-fragments.md) · [Indice generale](../guida-apim.md) · [Successivo →](17-ricostruzione-lab-da-main.md)
