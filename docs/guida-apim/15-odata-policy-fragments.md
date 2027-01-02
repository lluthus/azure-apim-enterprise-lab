# 15. Policy fragments e context variables nello scenario OData (29/12/2026)

[← Precedente](14-migrazione-toolkit-cli.md) · [Indice generale](../guida-apim.md) · [Successivo →](16-import-openapi-versioning.md)

## Obiettivo e perimetro

Due API diverse, Customers e Invoices, devono limitare a 50 gli elementi richiesti tramite `$top`. Non vogliamo copiare la stessa regola in ogni API. Usiamo un fragment condiviso, una context variable di tipo `int` e la riscrittura della query. In questo PoC non c'è un backend OData: dimostriamo il comportamento del gateway APIM, non l'effettiva paginazione del backend.

**Esito verificato:** 12/12 richieste con esito atteso; APIOps CLI 1.0.5 ha estratto 7 risorse, 0 errori e 9 file; verifica dei riferimenti al fragment e rimozione dei soli ID ARM a livello radice. Artefatti e filtro originariamente sul [branch dedicato](https://github.com/lluthus/azure-apim-enterprise-lab/tree/poc/odata-policy-fragments/poc/odata-policy-fragments), ora consolidati in [poc/odata-policy-fragments](../../poc/odata-policy-fragments/), commit [a3b78a9](https://github.com/lluthus/azure-apim-enterprise-lab/commit/a3b78a928f488e2c463636a7cbe07f781fb2d30f). Nessun Publisher eseguito: il round-trip di pubblicazione del fragment non è ancora verificato.

## 1. Isola il laboratorio

Il PoC riutilizza l'istanza attiva `apim-lluthus-toolkit-dev`, nel resource group `rg-apim-lab-toolkit-dev` (Italy North). Non modificare `toolkit-demo`, Echo API o il lab Partner Catalog; non incrementare i costi creando un'istanza inutile. Eseguire i comandi Bash nel Dev Container di VS Code, dalla root `/workspaces/azure-apim-enterprise-lab`.

```bash
# Legge lo stato del working tree: deve essere pulito.
git status -sb
# Verifica lo stato dell'istanza; sola lettura Azure.
az apim show -g rg-apim-lab-toolkit-dev -n apim-lluthus-toolkit-dev \
  --subscription 'Pagamento a consumo' --query provisioningState -o tsv
# Aggiorna la baseline locale senza merge imprevisti e crea il branch solo la prima volta.
git switch main && git pull --ff-only origin main && git switch -c poc/odata-policy-fragments
```

Se il branch esiste già, esegui `git switch poc/odata-policy-fragments` e sincronizzalo con `git pull --ff-only`.

## 2. Crea le API HTTP mock dal portale

Azure Portal → istanza Toolkit DEV → APIs → Add API → HTTP. Crea due API senza Web service URL e con Subscription required attivo; aggiungi una sola operazione GET `/` per ciascuna. Sono configurazioni Azure reali, ma senza backend. Per riprodurre il lab usa gli ID e suffix effettivi qui sotto (Customers ha suffix singolare, attenzione).

| Display name | API ID | URL suffix | Operation ID | Metodo e URL |
| --- | --- | --- | --- | --- |
| OData Customers | `odata-customers` | `customer` | `list-customers` | `GET /` |
| OData Invoices | `odata-invoices` | `invoices` | `list-invoices` | `GET /` |

## 3. Crea un solo policy fragment

APIM → APIs → Policy fragments → Add. Nome: `odata-query-limits`. Un fragment non contiene sezioni come `<inbound>` o `<base/>`: inserisce le istruzioni nel punto in cui viene richiamato. I commenti aiutano a distinguere ogni passaggio.

```xml
<fragment>
    <!-- 1. Crea una context variable di tipo int -->
    <set-variable name="odata-effective-top" value='@{
        /* Legge $top dalla query string. Se assente, usa 50. */
        var raw = context.Request.Url.Query.GetValueOrDefault("$top", "50");
        /* Converte la stringa in un intero. */
        int top;
        /* Valore non numerico o negativo: -1 segnala errore. */
        if (!int.TryParse(raw, out top) || top &lt; 0)
        {
            return -1;
        }
        /* Limita a 50 senza modificare valori già validi. */
        return top > 50 ? 50 : top;
    }' />
    <!-- 2. Interrompe la richiesta se il valore non è valido -->
    <choose>
        <when condition='@((int)context.Variables["odata-effective-top"] &lt; 0)'>
            <return-response>
                <set-status code="400" reason="Invalid $top" />
            </return-response>
        </when>
    </choose>
    <!-- 3. Riscrive davvero il parametro nella richiesta HTTP -->
    <set-query-parameter name="$top" exists-action="override">
        <value>@(((int)context.Variables["odata-effective-top"]).ToString())</value>
    </set-query-parameter>
</fragment>
```

`set-variable` salva un valore tipizzato per la sola richiesta corrente; non modifica da sé la query. `set-query-parameter` sostituisce o aggiunge il parametro HTTP in base al valore calcolato. `&lt;` è la codifica XML di `<` negli attributi. Il valore `-1` è un indicatore interno, non viene inoltrato. Il parser verifica un intero non negativo, non tutta la grammatica OData. Un Named Value è invece una configurazione nominata di APIM, non uno stato per-request. Il vantaggio del fragment è la riusabilità; attenzione al fatto che modificare un fragment condiviso incide su tutte le API che lo includono.

## 4. Includi il fragment nella policy inbound

Apri Customers → All operations → Inbound processing → Code editor. Salva la policy a livello API. Ripeti su Invoices con lo stesso XML: non creare un secondo fragment.

```xml
<policies>
    <inbound>
        <!-- 1. Eredita le policy applicabili dagli scope superiori -->
        <base />
        <!-- 2. Valida e riscrive $top richiamando il fragment condiviso -->
        <include-fragment fragment-id="odata-query-limits" />
        <!-- 3. SOLO PER IL POC: risponde da APIM, senza backend -->
        <return-response>
            <set-status code="200" reason="OK" />
            <!-- Identifica il formato JSON della risposta -->
            <set-header name="Content-Type" exists-action="override">
                <value>application/json</value>
            </set-header>
            <!-- Legge sia la context variable tipizzata sia la query riscritta -->
            <set-body>@(new JObject(
                new JProperty("effectiveTop", (int)context.Variables["odata-effective-top"]),
                new JProperty("rewrittenTop", context.Request.Url.Query.GetValueOrDefault("$top", "missing"))
            ).ToString())</set-body>
        </return-response>
    </inbound>
    <!-- Eredita le policy degli altri stage -->
    <backend><base /></backend>
    <outbound><base /></outbound>
    <on-error><base /></on-error>
</policies>
```

Il `return-response` nell'inbound interrompe la pipeline prima del backend e mostra solo i due valori sintetici, senza loggare header, key o query completa. Verifichiamo la riscrittura leggendo il parametro *dopo* il fragment, non semplicemente ripetendo il valore della variabile. Con un backend reale si rimuove il `return-response` di test, si configura un backend raggiungibile da Azure e si verifica il risultato reale.

## 5. Esegui i test di gateway

Prima dal Test tab di Customers, aggiungi il query parameter `$top=100`. Risposta prevista:

```json
{"effectiveTop":50,"rewrittenTop":"50"}
```

Il primo valore è un intero; il secondo è la stringa della query. Testa quindi entrambe le API dal Dev Container, con la chiave della subscription all-access del solo lab. Non incollarla nel terminale come comando, non salvarla in Git o chat. Questa chiave agevola il test tecnico e non dimostra l'autorizzazione o le policy a livello Product.

```bash
# Legge la chiave in modo interattivo senza mostrarla.
read -rsp 'APIM subscription key: ' APIM_KEY; echo
# Usa i suffix realmente presenti, non gli ID di risorsa.
for api in customer invoices; do
  for value in 100 10 0 absent abc -1; do
    args=()
    # Se presente, codifica il parametro; il dollaro non deve essere espanso da Bash.
    if [[ "$value" != absent ]]; then
      args+=(--data-urlencode "\$top=$value")
    fi
    printf '\n%s | top=%s\n' "$api" "$value"
    # Richiesta GET del mock, con codice HTTP a fine risposta.
    curl -sS -G "https://apim-lluthus-toolkit-dev.azure-api.net/$api/" \
      -H "Ocp-Apim-Subscription-Key: $APIM_KEY" \
      "${args[@]}" -w '\nHTTP %{http_code}\n'
  done
done
# Non conservare la chiave nella variabile della shell.
unset APIM_KEY
```

**Matrice verificata dal terminale il 29/12/2026:**

| `$top` | Customers | Invoices | Valore effectiveTop / rewrittenTop |
| --- | --- | --- | --- |
| 100 | 200 | 200 | 50 / `"50"` |
| 10 | 200 | 200 | 10 / `"10"` |
| 0 | 200 | 200 | 0 / `"0"` |
| assente | 200 | 200 | 50 / `"50"` |
| abc | 400 | 400 | richiesta respinta |
| -1 | 400 | 400 | richiesta respinta |

Se arriva 404, verifica l'effettivo suffix con `az apim api list -g rg-apim-lab-toolkit-dev --service-name apim-lluthus-toolkit-dev --subscription 'Pagamento a consumo' --query '[].{Id:name,Suffix:path}' -o table` (sola lettura). Nel laboratorio il 404 era causato da `customers` invece di `customer`. Il 401 era una subscription key non accettata: usare la chiave valida del lab, senza disabilitare l'autenticazione.

## 6. Estrai solo le risorse del PoC

Il [filtro dedicato](../../poc/odata-policy-fragments/configuration.extractor.yaml) elenca `odata-customers`, `odata-invoices`, `odata-query-limits` e usa `[]` per le altre 15 categorie. Se ometti una chiave, la CLI include per default quella categoria. `--no-transitive` impedisce l'inclusione automatica delle dipendenze; specifichiamo il fragment esplicitamente. Non usare il filtro di Toolkit, che esclude i fragment.

```bash
# Se manca la CLI 1.0.5, installa le dipendenze del package-lock.json con npm ci.
# Questa directory è in /tmp Linux del Dev Container, non Windows Temp né il repository.
ODATA_DIR=$(mktemp -d /tmp/apiops-odata.XXXXXX)
# Legge Azure e scrive i file nella directory temporanea, non pubblica nulla.
npx --no-install apiops extract \
  --subscription-id "$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)" \
  --resource-group rg-apim-lab-toolkit-dev \
  --service-name apim-lluthus-toolkit-dev \
  --filter poc/odata-policy-fragments/configuration.extractor.yaml \
  --output "$ODATA_DIR/artifacts" --no-transitive --log-level warn
# Elenca i nomi dei file; nel lab: 7 risorse, 0 errori, 9 file.
find "$ODATA_DIR/artifacts" -type f -printf '%P\n' | sort
# Verifica il contenuto del fragment JSON senza stampare il valore XML.
jq -e '.properties.value | contains("set-variable") and contains("set-query-parameter")' \
  "$ODATA_DIR/artifacts/policyFragments/odata-query-limits/policyFragmentInformation.json"
# Entrambe le policy devono referenziare lo stesso fragment.
grep -l 'odata-query-limits' "$ODATA_DIR"/artifacts/apis/*/policy.xml
```

La CLI esporta quattro file per API: `apiInformation.json`, `specification.yaml`, `policy.xml`, `operations/<id>/operationInformation.json`; il fragment è un solo `policyFragmentInformation.json`, con XML in `properties.value`. Nel JSON Azure può serializzare escaping/entità XML: il contenuto estratto è conservato senza alterarlo. Non assumere il round-trip di publish senza dry-run e collaudo dedicati.

## 7. Sanitizza e versiona

Il repository è pubblico. Perché la CLI conserva l’ID? Nel sorgente v1.0.5 l’Extractor preserva il payload JSON restituito da ARM (anche proprietà non note), con redazione dei secret; il Publisher costruisce la URL ARM del target e rimuove automaticamente il solo `id` a radice prima della PUT. Quindi non è necessario rimuoverlo manualmente per la pubblicazione: qui lo rimuoviamo per evitare identificativi ambientali nel repository pubblico. Il codice del Publisher conferma questo comportamento, non dimostra il round-trip del nostro fragment (non eseguito). In futuro automatizzare il controllo/sanitizzazione degli artefatti, senza eliminare proprietà funzionali a caso. Riferimenti: [Extractor](https://github.com/Azure/apiops-cli/blob/v1.0.5/src/services/resource-extractor.ts#L116-L127), [stripSourceArmId](https://github.com/Azure/apiops-cli/blob/v1.0.5/src/clients/apim-client.ts#L67-L80) e [PUT](https://github.com/Azure/apiops-cli/blob/v1.0.5/src/clients/apim-client.ts#L502-L512).

Le cinque risorse JSON contenevano l'ARM resource ID nel campo radice `id`; la verifica locale ha identificato esclusivamente questi cinque campi. Non eliminare indiscriminatamente campi funzionali in `properties`. Controllare anche eventuali secret prima di pubblicare: il filtro esclude Named Values e subscription.

```bash
# Memorizza gli ID locali senza stamparli.
SUB_ID=$(az account show --subscription 'Pagamento a consumo' --query id -o tsv)
TENANT_ID=$(az account show --subscription 'Pagamento a consumo' --query tenantId -o tsv)
# Ispeziona solo il nome del campo JSON corrispondente; niente valori in chat.
if [[ -n "$SUB_ID" && -n "$TENANT_ID" ]]; then
  while IFS= read -r -d '' file; do
    echo "$(basename "$file")"
    jq -r --arg sub "$SUB_ID" --arg tenant "$TENANT_ID" \
      'paths(strings) as $p | select(getpath($p) | (contains($sub) or contains($tenant))) | $p | map(tostring) | join(".")' "$file"
  done < <(find "$ODATA_DIR/artifacts" -name '*.json' -print0)
else
  echo 'ID non disponibili: interrompere la procedura'
fi
# Crea una copia separata sotto /tmp, conservando l'export originale.
# Procedere solo dopo aver verificato che i match siano esclusivamente id a radice.
SAFE_DIR=$(mktemp -d "$ODATA_DIR/sanitized.XXXXXX")
cp -a "$ODATA_DIR/artifacts/." "$SAFE_DIR/"
# Rimuove soltanto la proprietà id a radice, preservando il resto del JSON.
while IFS= read -r -d '' file; do
  jq 'del(.id)' "$file" > "$file.tmp" && mv "$file.tmp" "$file" || break
done < <(find "$SAFE_DIR" -name '*.json' -print0)
# Verifica ancora che non ci siano match: grep exit 1 = nessun match; 2 = errore.
if [[ -n "$SUB_ID" && -n "$TENANT_ID" ]]; then
  grep -RIlF -e "$SUB_ID" -e "$TENANT_ID" "$SAFE_DIR"
  echo "Scan exit code: $?"
fi
unset SUB_ID TENANT_ID
```

Solo con esito 1 e dopo review dei contenuti, copia e versiona. I comandi seguenti modificano Git, non Azure.

```bash
# Copia i file sanitizzati nel folder dedicato, non in apim-artifacts/.
mkdir -p poc/odata-policy-fragments/artifacts
cp -a "$SAFE_DIR/." poc/odata-policy-fragments/artifacts/
# Controlla i 10 file attesi (9 artifact + 1 filtro).
git status --short --untracked-files=all -- poc/odata-policy-fragments
# Stage solo della cartella del PoC e review.
git add poc/odata-policy-fragments/
git diff --cached --stat
git diff --cached --check
# Dopo aver rivisto i contenuti, commit e push sul branch dedicato.
git commit -m "Add OData shared policy fragment PoC"
git push -u origin poc/odata-policy-fragments
```

Il commit è stato verificato su GitHub: 10 file aggiunti, 5 JSON senza root `id`, nessun GUID o ARM subscription ID individuato nei file, entrambi i riferimenti al fragment presenti. Il lab non ha modificato i workflow esistenti, il branch main o gli artefatti Partner Catalog. La prova di publish OData è un esercizio separato: non eseguire il Publisher ereditato né usare l'identità Writer del Toolkit, che è limitata a `toolkit-demo`.

## Riferimenti ufficiali

- [Microsoft Learn – Policy fragments](https://learn.microsoft.com/en-us/azure/api-management/policy-fragments)
- [Microsoft Learn – Variable management for policy fragments](https://learn.microsoft.com/en-us/azure/api-management/fragment-variable-management)
- [Microsoft Learn – Set query parameter](https://learn.microsoft.com/en-us/azure/api-management/set-query-parameter-policy)
- [Microsoft Learn – Return response](https://learn.microsoft.com/en-us/azure/api-management/return-response-policy)
- [APIOps CLI v1.0.5 – Extract e filtri](https://github.com/Azure/apiops-cli/blob/v1.0.5/docs/commands/extract.md)

---

[← Precedente](14-migrazione-toolkit-cli.md) · [Indice generale](../guida-apim.md) · [Successivo →](16-import-openapi-versioning.md)
