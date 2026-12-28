# 13. Prova il rate limiting senza cambiare la revisione corrente

[← Precedente](12-indice-comandi.md) · [Indice generale](../guida-apim.md) · [Successivo →](14-migrazione-toolkit-cli.md)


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

Prima di salvare la rev 3 in Git, abbiamo ripetuto l’[export locale con filtro ristretto e senza dipendenze](12-indice-comandi.md#ripeti-lexport-della-rev-2-senza-valori-specifici-dellambiente). Il controllo sui due file `operations/get-product/policy.xml` ha trovato `<rate-limit` solo in `partner-catalog;rev=3`, non in `partner-catalog;rev=2`. Per ripetere il controllo, nel Dev Container imposta `out` al percorso dell’export verificato:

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

Abbiamo poi riusato il [dry-run sulla singola revisione](12-indice-comandi.md#individua-ispeziona-e-prova-la-sola-rev-2), impostando `src="$out/apis/partner-catalog;rev=3"` anziché la rev 2. **Piano locale verificato:** quattro `PUT` tutti sulla rev 3 (API, operazione, schema e policy), zero cancellazioni. Nessun publish è avvenuto durante questa prova.

Durante la review abbiamo notato che i tre JSON contenevano un campo `id` al livello radice con il percorso ARM di DEV, incluso l’ID della sottoscrizione Azure. Non è una credenziale; è distinto da tenant ID e audience, per cui avevamo un controllo a parte. Prima della PR #16 abbiamo rimosso **solo** il campo radice `id` da `apiInformation.json`, `operations/get-product/operationInformation.json` e `schemas/.../schemaInformation.json`: in Node, leggi il JSON con `JSON.parse`, fai `delete data.id`, poi riscrivilo con `JSON.stringify`. Non cancellare `name`, `properties` o riferimenti interni. Prova prima questa trasformazione in una cartella temporanea: il dry-run della copia senza `id` ha restituito lo stesso piano. La pulizia non riscrive i commit già visibili. In seguito la [PR #17](https://github.com/lluthus/azure-apim-enterprise-lab/pull/17) ha rimosso direttamente in Git cinque campi `id` al livello radice: due nell’API base e tre nella rev 2. La rev 3 era già pulita. Il [Publisher DEV della PR #17](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50644517071) ha proposto 8 creazioni/aggiornamenti, 1 patch e zero cancellazioni; il publish effettivo ha registrato **6 creazioni/aggiornamenti, 1 patch e zero cancellazioni**. Il log comprende l’API base (operazione e policy incluse) e le risorse API delle rev 2 e 3: una modifica ai metadati dell’API base non implica un publish limitato ai soli file modificati. Lo smoke test successivo è separato. Gli ID non erano credenziali: questa è una pulizia di portabilità, non una rotazione di chiavi. L’Extractor automatico può ancora emettere gli `id`; la normalizzazione prima dell’upload resta da implementare.

**Verificato dopo il merge:** il [Publisher DEV della PR #16](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/50643351711) ha previsto quattro `PUT` e registrato un `PUT` effettivo sulla risorsa API della rev 3, con zero cancellazioni. Non è una prova di ripristino su una nuova istanza. Lo smoke test di rate limiting indicato sopra precede il merge.

---

[← Precedente](12-indice-comandi.md) · [Indice generale](../guida-apim.md) · [Successivo →](14-migrazione-toolkit-cli.md)
