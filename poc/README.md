# PoC APIM consolidati

Le directory sono separate per ownership e utilizzabili da un solo checkout di `main`. I branch sperimentali restano disponibili come storia; i workflow sperimentali non sono stati portati su main.

| PoC | Sorgente | Filtro di estrazione CLI | Commit storico | Guida |
|---|---|---|---|---|
| Toolkit → CLI | `toolkit-to-cli/artifacts` | `toolkit-to-cli/configuration.extractor.cli.yaml` | [`89d24a2`](https://github.com/lluthus/azure-apim-enterprise-lab/commit/89d24a29bc778f7420db1637fb9e6b9c34fedba4) | [14](../docs/guida-apim/14-migrazione-toolkit-cli.md) |
| OData fragments | `odata-policy-fragments/artifacts` | `odata-policy-fragments/configuration.extractor.yaml` | [`206eccb`](https://github.com/lluthus/azure-apim-enterprise-lab/commit/206eccb6201c8ae7c690b9498721252c54fd25d1) | [15](../docs/guida-apim/15-odata-policy-fragments.md) |
| Import/versioning | `api-import-versioning/artifacts` | `api-import-versioning/configuration.extractor.yaml` | [`ef36c92`](https://github.com/lluthus/azure-apim-enterprise-lab/commit/ef36c92c90f510c62e29a862c1114596f6d69a79) | [16](../docs/guida-apim/16-import-openapi-versioning.md) |

Il lab Partner Catalog rimane in `../apim-artifacts`. I filtri sono per il perimetro di estrazione; il publish deve avere una sorgente esplicita (una directory artifact). Non attivare `--delete-unmatched` sul target condiviso. L'eventuale nuovo Version Set creato dal portale può avere un nuovo nome: il filtro storico non va usato automaticamente per estrarre un nuovo set senza verificare l'ID.

Per installare il CLI, ricreare l'infrastruttura ed eseguire il publish separato con dry-run, consulta il [capitolo 17](../docs/guida-apim/17-ricostruzione-lab-da-main.md). È una procedura da collaudare su una nuova istanza quando serve, non un restore già verificato. Toolkit legacy e automazione storica rimangono descritti nell'[appendice](../docs/guida-apim/14-appendice-toolkit.md).
