# Guida pratica ad Azure API Management

Partiamo da un’API vuota e le facciamo restituire un prodotto di esempio, senza deployare un backend. Poi usiamo APIOps per portare la configurazione dal portale a Git. Se non hai mai usato APIM, segui gli esercizi nell’ordine.

**Verificato nel lab:** Echo API risponde, il mock restituisce il JSON previsto e APIOps estrae sia la specifica sia la policy. Il template Bicep compila, DEV è stato ricreato con azd e il mock è stato ripubblicato. La rev 2 JWT è ora in Git; la sua ricostruzione completa su un’istanza nuova resta da collaudare.

Cerchi un comando già usato? Parti dall’[indice dei comandi del lab](guida-apim/12-indice-comandi.md#12-indice-dei-comandi-del-lab).

## Indice generale

Leggi i capitoli in ordine. Per riprendere una sessione, puoi aprire direttamente il capitolo o la sottosezione che ti serve. Ogni file ha un collegamento all'indice e ai capitoli adiacenti.

### Introduzione

- [00. Orientamento, mappa del corso e metodo APIOps](guida-apim/00-orientamento-e-metodo.md)
  - <a name="mappa-del-corso-e-dei-poc"></a>[Mappa del corso e dei PoC](guida-apim/00-orientamento-e-metodo.md#mappa-del-corso-e-dei-poc)
  - <a name="come-scegliere-la-modalità-apiops"></a>[Come scegliere la modalità APIOps](guida-apim/00-orientamento-e-metodo.md#come-scegliere-la-modalità-apiops)
  - <a name="da-dove-parte-la-modifica"></a>[Da dove parte la modifica?](guida-apim/00-orientamento-e-metodo.md#da-dove-parte-la-modifica)
  - <a name="quanto-estrarre"></a>[Quanto estrarre?](guida-apim/00-orientamento-e-metodo.md#quanto-estrarre)
  - <a name="come-pubblicare"></a>[Come pubblicare?](guida-apim/00-orientamento-e-metodo.md#come-pubblicare)
  - <a name="apiops-come-nel-corso-con-dev-e-prod-temporanei"></a>[APIOps come nel corso, con DEV e PROD temporanei](guida-apim/00-orientamento-e-metodo.md#apiops-come-nel-corso-con-dev-e-prod-temporanei)

### Parte I — Primi passi e configurazione come codice

- <a name="1-crea-listanza-e-verifica-che-risponda"></a>[1. Crea l’istanza e verifica che risponda](guida-apim/01-creare-istanza.md)
- <a name="2-crea-partner-catalog-e-aggiungi-il-mock"></a>[2. Crea Partner Catalog e aggiungi il mock](guida-apim/02-partner-catalog-mock.md)
- <a name="3-estrai-la-configurazione-con-apiops-cli"></a>[3. Estrai la configurazione con APIOps CLI](guida-apim/03-estrazione-apiops.md)
- <a name="4-prepara-il-commit-senza-includere-gli-extra"></a>[4. Prepara il commit senza includere gli extra](guida-apim/04-preparare-commit.md)

### Parte II — Infrastructure as Code e APIOps

- <a name="5-compila-il-template-bicep-in-locale"></a>[5. Compila il template Bicep in locale](guida-apim/05-bicep.md)
  - <a name="se-bicep-non-parte-su-wsl"></a>[Se Bicep non parte su WSL](guida-apim/05-bicep.md#se-bicep-non-parte-su-wsl)
- <a name="6-esegui-lanteprima-del-provisioning"></a>[6. Esegui l’anteprima del provisioning](guida-apim/06-preview-provisioning.md)
- <a name="7-usa-un-prod-simulato-solo-per-la-prova"></a>[7. Usa un PROD simulato solo per la prova](guida-apim/07-prod-simulato.md)
- <a name="8-prova-il-publish-da-un-commit-preciso"></a>[8. Prova il publish da un commit preciso](guida-apim/08-publish-da-commit.md)
  - <a name="se-il-dry-run-passa-ma-azure-rifiuta-limport"></a>[Se il dry-run passa ma Azure rifiuta l’import](guida-apim/08-publish-da-commit.md#se-il-dry-run-passa-ma-azure-rifiuta-limport)
  - <a name="cosa-resta-dopo-un-rebuild-del-dev-container"></a>[Cosa resta dopo un rebuild del Dev Container](guida-apim/08-publish-da-commit.md#cosa-resta-dopo-un-rebuild-del-dev-container)
  - <a name="ripartenza-del-dev-tra-sessioni"></a>[Ripartenza del DEV tra sessioni](guida-apim/08-publish-da-commit.md#ripartenza-del-dev-tra-sessioni)
  - <a name="recupera-il-dev-appena-eliminato-soft-delete"></a>[Recupera il DEV appena eliminato (soft delete)](guida-apim/08-publish-da-commit.md#recupera-il-dev-appena-eliminato-soft-delete)
- <a name="9-prepara-github-actions-per-apiops"></a>[9. Prepara GitHub Actions per APIOps](guida-apim/09-github-actions.md)
  - <a name="genera-i-workflow-e-conserva-il-filtro-di-estrazione"></a>[Genera i workflow e conserva il filtro di estrazione](guida-apim/09-github-actions.md#genera-i-workflow-e-conserva-il-filtro-di-estrazione)
  - <a name="configura-i-cinque-valori-di-dev-in-github"></a>[Configura i cinque valori di DEV in GitHub](guida-apim/09-github-actions.md#configura-i-cinque-valori-di-dev-in-github)
  - <a name="collega-lambiente-dev-allapp-in-entra"></a>[Collega l’ambiente DEV all’app in Entra](guida-apim/09-github-actions.md#collega-lambiente-dev-allapp-in-entra)
  - <a name="assegna-i-permessi-solo-su-dev"></a>[Assegna i permessi solo su DEV](guida-apim/09-github-actions.md#assegna-i-permessi-solo-su-dev)
  - <a name="verifica-oidc-senza-pubblicare"></a>[Verifica OIDC senza pubblicare](guida-apim/09-github-actions.md#verifica-oidc-senza-pubblicare)
  - <a name="primo-push-github-ha-fermato-il-publisher-prima-dellesecuzione"></a>[Primo push: GitHub ha fermato il Publisher prima dell’esecuzione](guida-apim/09-github-actions.md#primo-push-github-ha-fermato-il-publisher-prima-dellesecuzione)
  - <a name="publisher-verde-ma-lapi-non-compare"></a>[Publisher verde, ma l’API non compare](guida-apim/09-github-actions.md#publisher-verde-ma-lapi-non-compare)
  - <a name="cosa-resta-da-verificare"></a>[Cosa resta da verificare](guida-apim/09-github-actions.md#cosa-resta-da-verificare)

### Parte III — Sicurezza, operatività e verifiche

- <a name="10-primo-collaudo-jwt-su-una-revisione-dev"></a>[10. Primo collaudo JWT su una revisione DEV](guida-apim/10-jwt-entra-id.md)
  - <a name="ottieni-un-access-token-con-msal-e-device-code-verificato-nel-lab"></a>[Ottieni un access token con MSAL e device code (verificato nel lab)](guida-apim/10-jwt-entra-id.md#ottieni-un-access-token-con-msal-e-device-code-verificato-nel-lab)
  - <a name="applica-il-controllo-jwt-sulla-rev-2"></a>[Applica il controllo JWT sulla rev 2](guida-apim/10-jwt-entra-id.md#applica-il-controllo-jwt-sulla-rev-2)
  - <a name="prova-il-gateway-con-e-senza-bearer"></a>[Prova il gateway con e senza bearer](guida-apim/10-jwt-entra-id.md#prova-il-gateway-con-e-senza-bearer)
  - <a name="richiedi-lo-scope-delegato-catalogread"></a>[Richiedi lo scope delegato `Catalog.Read`](guida-apim/10-jwt-entra-id.md#richiedi-lo-scope-delegato-catalogread)
- <a name="11-porta-in-git-una-modifica-provata-su-apim"></a>[11. Porta in Git una modifica provata su APIM](guida-apim/11-modifica-da-apim-a-git.md)
  - <a name="prima-verifica-in-locale"></a>[Prima verifica in locale](guida-apim/11-modifica-da-apim-a-git.md#prima-verifica-in-locale)
  - <a name="seconda-prova-restringi-il-filtro-senza-toccare-il-repo"></a>[Seconda prova: restringi il filtro senza toccare il repo](guida-apim/11-modifica-da-apim-a-git.md#seconda-prova-restringi-il-filtro-senza-toccare-il-repo)
  - <a name="tieni-tenant-e-audience-fuori-dal-repo-pubblico"></a>[Tieni tenant e audience fuori dal repo pubblico](guida-apim/11-modifica-da-apim-a-git.md#tieni-tenant-e-audience-fuori-dal-repo-pubblico)
  - <a name="salva-la-revisione-jwt-prima-di-ricreare-dev"></a>[Salva la revisione JWT prima di ricreare DEV](guida-apim/11-modifica-da-apim-a-git.md#salva-la-revisione-jwt-prima-di-ricreare-dev)
  - <a name="poi-passa-a-github-actions"></a>[Poi passa a GitHub Actions](guida-apim/11-modifica-da-apim-a-git.md#poi-passa-a-github-actions)
  - <a name="review-della-pr-e-approvazione-prod-non-sono-la-stessa-cosa"></a>[Review della PR e approvazione PROD non sono la stessa cosa](guida-apim/11-modifica-da-apim-a-git.md#review-della-pr-e-approvazione-prod-non-sono-la-stessa-cosa)
- <a name="12-indice-dei-comandi-del-lab"></a>[12. Indice dei comandi del lab](guida-apim/12-indice-comandi.md)
  - <a name="diagnostica-docker-login-e-gateway"></a>[Diagnostica: Docker, login e gateway](guida-apim/12-indice-comandi.md#diagnostica-docker-login-e-gateway)
  - <a name="worktree-diff-e-aggiornamento-del-branch"></a>[Worktree, diff e aggiornamento del branch](guida-apim/12-indice-comandi.md#worktree-diff-e-aggiornamento-del-branch)
  - <a name="ripeti-lexport-della-rev-2-senza-valori-specifici-dellambiente"></a>[Ripeti l’export della rev 2 senza valori specifici dell’ambiente](guida-apim/12-indice-comandi.md#ripeti-lexport-della-rev-2-senza-valori-specifici-dellambiente)
  - <a name="individua-ispeziona-e-prova-la-sola-rev-2"></a>[Individua, ispeziona e prova la sola rev 2](guida-apim/12-indice-comandi.md#individua-ispeziona-e-prova-la-sola-rev-2)
  - <a name="prepara-la-pr-di-artefatti-senza-forzare-file-ignorati"></a>[Prepara la PR di artefatti, senza forzare file ignorati](guida-apim/12-indice-comandi.md#prepara-la-pr-di-artefatti-senza-forzare-file-ignorati)
- <a name="13-prova-il-rate-limiting-senza-cambiare-la-revisione-corrente"></a>[13. Prova il rate limiting senza cambiare la revisione corrente](guida-apim/13-rate-limiting.md)

### Parte IV — PoC e migrazioni

- <a name="14-esito-del-poc-toolkit-legacy--apiops-cli-29122026"></a>[14. Esito del PoC Toolkit legacy → APIOps CLI (29/12/2026)](guida-apim/14-migrazione-toolkit-cli.md)
  - <a name="esempi-ed-evidenze-verificate"></a>[Esempi ed evidenze verificate](guida-apim/14-migrazione-toolkit-cli.md#esempi-ed-evidenze-verificate)
  - <a name="consolidamento-del-tooling-su-main"></a>[Consolidamento del tooling su main](guida-apim/14-migrazione-toolkit-cli.md#consolidamento-del-tooling-su-main)

  - [Appendice: procedura storica completa Toolkit v6 → CLI](guida-apim/14-appendice-toolkit.md)
- [15. Policy fragments e context variables nello scenario OData](guida-apim/15-odata-policy-fragments.md)
- [16. Import OpenAPI, API Version Sets e breaking change](guida-apim/16-import-openapi-versioning.md)
- [17. Ricostruire il lab APIM da main](guida-apim/17-ricostruzione-lab-da-main.md)

## Come mantenere la guida

Aggiungere nuovi capitoli in `docs/guida-apim/` con numerazione progressiva; aggiornare l'indice generale e i link di navigazione. Tenere separati i PoC e i loro target Azure. Le evidenze storiche sono conservate nei capitoli, distinguendo gli esperimenti verificati da quelli ancora da fare.
