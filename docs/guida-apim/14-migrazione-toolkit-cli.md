# 14. Esito del PoC Toolkit legacy → APIOps CLI (29/12/2026)

[← Precedente](13-rate-limiting.md) · [Indice generale](../guida-apim.md) · [Successivo →](15-odata-policy-fragments.md)


Il PoC è stato completato sul branch separato [poc/apiops-toolkit-to-cli](https://github.com/lluthus/azure-apim-enterprise-lab/tree/poc/apiops-toolkit-to-cli), con una istanza Toolkit DEV e l'API mock `toolkit-demo` distinti dal lab Partner Catalog. La [guida completa e riproducibile del PoC](https://github.com/lluthus/azure-apim-enterprise-lab/blob/89d24a29bc778f7420db1637fb9e6b9c34fedba4/docs/guida-apim.md#14-poc-separato--apiops-toolkit-legacy-v6011--nuova-apiops-cli) contiene comandi, confronti, errori e correzioni. Gli artifact e i due filtri sono ora consolidati in main nella directory [poc/toolkit-to-cli](../../poc/toolkit-to-cli/). I quattro workflow sperimentali rimangono esclusivamente sul branch storico. La [copia completa della guida](14-appendice-toolkit.md) è disponibile in questa appendice per non dipendere dal checkout del branch originale.

## Esempi ed evidenze verificate

- Toolkit legacy v6.0.1.1: Extractor e Publisher eseguiti localmente; risposta mock `pong-toolkit`.
- APIOps CLI 1.0.5: stesso artifact Toolkit pubblicato localmente, dry-run incrementale e risposta `pong-cli`. Confronto di due export sullo stesso stato live: policy API/operazione e OpenAPI identiche normalizzando le terminazioni delle righe; metadata essenziali identici. Il CLI esporta anche operationInformation.json. Il risultato è limitato alla singola API mock, non a tutti i tipi di risorse.
- [Smoke test OIDC](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52327304107) e [CLI Extractor](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52389980716) in GitHub Actions verificati in sola lettura.
- [Publisher dry-run](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52396401496/attempts/2) verde con Reader al RG (necessario anche per resourceGroups/read); quattro PUT attesi, zero patch/delete.
- [Publisher approvato](https://github.com/lluthus/azure-apim-enterprise-lab/actions/runs/52407519578) con identità Writer separata, custom role con quattro azioni write scoped alla sola API, approval gate e controllo fail-closed dell'approvazione registrata. Apply exit 0 e re-extract live verificato; test di gateway conferma `pong-cli-actions`. Il Publisher legacy non è stato eseguito in GitHub Actions, soltanto in locale.

## Consolidamento del tooling su main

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

---

[← Precedente](13-rate-limiting.md) · [Indice generale](../guida-apim.md) · [Successivo →](15-odata-policy-fragments.md)
