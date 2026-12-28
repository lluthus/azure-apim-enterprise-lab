# 00. Orientamento, mappa del corso e metodo APIOps

[Indice generale](../guida-apim.md) · [Successivo →](01-creare-istanza.md)

## Mappa del corso e dei PoC

Il programma della [Azure API Management Masterclass di Nitish Shete](https://www.udemy.com/course/azure-api-management-masterclass/) è l’indice del lab personale. Copriamo tutte le sezioni: un micro-PoC per ogni concetto pratico, un breve ripasso per le lezioni teoriche. Non serve creare risorse per intro, quiz o chiusura. Segniamo qui le prove riuscite e teniamo nella Learning Roadmap il focus della prossima sessione. I numeri si riferiscono all’indice del corso, non ai capitoli di questa guida; i quiz non sono inclusi nelle fasce delle lezioni.

| Sezione Udemy | Lezioni numerate | Copertura nel lab |
| --- | --- | --- |
| 1. Azure e costi | 1–8 | Parziale: sottoscrizione, resource group, regione e scelta del tier. |
| 2. Fondamenti API (opzionale) | 9–21 | Parziale: GET e percorso REST di Partner Catalog; usare il resto come ripasso mirato. |
| 3. Primi passi in APIM | 22–36 | Parziale: istanza, Echo API e chiamate con e senza subscription key. |
| 4. Backend, policy, debug, cache ed export | 37–53 | Parziale: mock ed export verificati; backend, tracing, cache e altri scope da approfondire. |
| 5. Sicurezza e Developer Portal | 54–71 | In corso: JWT e autorizzazione con `Catalog.Read` verificati su DEV rev 2 (lezione 57). Rate limiting verificato su DEV rev 3; Developer Portal ancora da provare. |
| 6. Bilanciamento, circuit breaker e credenziali | 72–77 | Da fare. |
| 7. Networking | 78–86 | Da fare. |
| 8. APIOps | 87–98 | Parziale: estrazione e publish completo DEV verificati; approvazione PROD da collaudare. |
| 9. Resilienza, ripristino e dominio | 99–112 | Da fare. |
| 10. Gateway self-hosted su Kubernetes | 113–119 | Da fare. |
| 11. Log e monitoraggio | 120–126 | Da fare. |
| 12. MCP, API per LLM, AI Gateway e API Center | 127–142 | Da fare. |
| 13. Chiusura del corso | 143–144 | Riepilogo, senza PoC. |
| 14. Appendice | 145–151 | Da rivedere: gestione errori (148), frammenti di policy (149), retry e payload (150). |

## Come scegliere la modalità APIOps

**Extractor legge da Azure e scrive file. Publisher legge file approvati in Git e applica configurazione ad Azure.** Non sono due metà di una sincronizzazione continua: la PR e il commit approvato separano le due operazioni. [Architettura APIOps di Microsoft](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops)

### Da dove parte la modifica?

| Modalità | Come funziona | Esempio del lab |
| --- | --- | --- |
| **Portal-first, estrazione locale** | Modifica APIM DEV, estrai in una cartella temporanea, rivedi e prepara tu la PR. L’estrazione non modifica Azure. | Rev 2 JWT e rev 3 rate limiting, PR #15 e #16. |
| **Portal-first, estrazione su GitHub** | Dopo la modifica in APIM avvia l’Extractor: il workflow può estrarre, controllare e, solo se abilitato, caricare gli artefatti e aprire la PR. Review e merge restano separati. | GitHub DEV ha estratto e verificato i file; upload e PR automatici non sono ancora collaudati. La versione su `main` è ora in sola verifica: non carica file e non apre PR. |
| **Git-first** | Modifica i file direttamente in un branch e apri una PR. Non serve modificare APIM dal portale né avviare l’Extractor. | PR #17: rimozione dei soli `id` ARM al livello radice di cinque JSON. |

### Quanto estrarre?

| Modalità | Comando o scelta | Quando usarla |
| --- | --- | --- |
| **Completa** | `apiops extract …` senza `--filter`; nello scaffold, **Extract All APIs**. | Inventario o baseline di un’istanza che il repo deve governare per intero. Falla localmente o in un ambiente controllato: può includere risorse oltre alle API, come prodotti, gruppi e subscription APIM. |
| **Filtrata** | `apiops extract … --filter configuration.extractor.yaml`. | Cambi ordinari su un perimetro preciso, per esempio Partner Catalog. La chiave `apis` filtra solo il tipo API; i tipi omessi non sono esclusi per questo. Usa `[]` per escludere esplicitamente un tipo. |
| **Filtrata senza dipendenze aggiunte** | Aggiungi `--no-transitive` alla precedente. | Quando dipendenze come i Named Values sono gestite separatamente. Nel lab li predisponiamo nell’ambiente. Verifica che il target abbia davvero ciò che le policy referenziano. |

Il perimetro di estrazione **non** è un controllo di pubblicabilità: i file estratti possono ancora contenere identificatori, URL interni o metadati dell’istanza. Il filtro e `--no-transitive` non riscrivono i campi JSON. Sul repo pubblico controlla **prima dell’upload**, non solo nel diff della PR. [Riferimento Extractor](https://github.com/Azure/apiops-cli/blob/main/docs/commands/extract.md)

### Come pubblicare?

| Modalità | Comando o scelta | Quando usarla |
| --- | --- | --- |
| **Anteprima** | Aggiungi `--dry-run` al comando di publish. | Controlla target, creazioni, aggiornamenti, patch e cancellazioni, senza modificare Azure. Usa gli stessi artefatti e override del publish effettivo. Il piano non garantisce che l’applicazione riesca o che esegua lo stesso numero di operazioni. |
| **Incrementale** | `apiops publish … --commit-id <SHA>`; in Actions, **publish-artifacts-in-last-commit**. | Dopo un merge ordinario. La CLI usa il commit come riferimento per il delta: non aspettarti una corrispondenza uno-a-uno tra file modificati e chiamate Azure. Nel nostro workflow un push a `main` di artefatti o override DEV pubblica in DEV. |
| **Completa** | `apiops publish …` senza `--commit-id`; in Actions, **publish-all-artifacts-in-repo**. | Prima pubblicazione su un target nuovo, ricostruzione o riallineamento consapevole. Usa tutti gli artefatti presenti nella sorgente selezionata: **non** effettua una nuova estrazione e non è, da sola, un backup di tutta l’istanza. |
| **Limitata a un sottoinsieme** | Passa solo una cartella di staging a `--source`, come nel dry-run delle rev 2 e 3, oppure usa `--filter` sul **Publisher**. | Per verificare o pubblicare una parte del repo. Anche il filtro del Publisher può aggiungere dipendenze; `--no-transitive` va scelto solo se il target le ha già o se non servono. |
| **Promozione tra ambienti** | Scegli la stessa revisione Git approvata, cambia istanza target e passa gli override con `--overrides`. | Per applicare in un altro ambiente ciò che hai verificato in DEV, con identità, backend e Named Values di quell’ambiente. Non estrarre di nuovo da DEV per promuovere. |

Un target **non deve essere vuoto**. Su un APIM esistente, un ID di risorsa già presente può essere aggiornato e un valore condiviso può influire su altre API. Controlla prima il perimetro, il target e le dipendenze. **Zero cancellazioni non vuol dire zero impatto.** Nel lab il workflow fa dry-run e poi publish su DEV nello stesso run, senza una pausa di approvazione tra i due; il gate PROD è distinto e non ancora collaudato. [Riferimento Publisher](https://github.com/Azure/apiops-cli/blob/main/docs/commands/publish.md) · [Pubblicazione di artefatti approvati](https://learn.microsoft.com/en-us/azure/api-management/how-to-manage-apiops-cli)

**Regola pratica:** modifica nel portale → estrazione filtrata e PR; modifica già fatta in Git → PR, senza estrazione; merge ordinario su DEV → incrementale; DEV appena ricreato → full publish da Git, dopo aver preparato le dipendenze dell’ambiente.

## APIOps come nel corso, con DEV e PROD temporanei

Il flusso da provare è **portale DEV → Extractor GitHub → PR automatica → merge → Publisher DEV → smoke test → promozione dello stesso commit su PROD**. Manteniamo il metodo del corso, senza estrarre tutto né tenere accese due istanze. L’approvazione della PR e quella del deploy PROD restano due decisioni separate. [Flusso APIOps di riferimento](https://learn.microsoft.com/en-us/azure/architecture/example-scenario/devops/automated-api-deployments-apiops) · [Required reviewers su GitHub](https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/manage-environments)

1. **All’inizio della sessione, ripristina solo DEV se manca.** Con azd/Bicep ricrei l’istanza; prima del full publish da `main` ripristina i ruoli Azure, verifica il login OIDC, prepara i Named Values richiesti e usa una subscription key emessa dal DEV ricreato. Dopo il full publish prova Partner Catalog. Un publish incrementale non è un ripristino completo.
2. **Prova il giro DEV → Git con una sola modifica.** Cambia nel portale un dettaglio riproducibile di Partner Catalog (per esempio la descrizione di `get-product` sulla rev 3, senza renderla corrente). Il workflow deve preparare la PR dai soli file autorizzati e verificati. Su `main` oggi il job è in sola verifica: non carica file e non apre PR. Prima di abilitarli, prepara una copia filtrata, rimuovi gli ID ARM assoluti solo alla radice dei metadati, controlla ID reali e segreti, e carica **esattamente** quella copia. Nessun upload dell’export grezzo e nessuna cancellazione automatica dei file già tracciati.
3. **Dopo il merge, verifica DEV e annota lo SHA esatto.** Il Publisher DEV esiste già. Controlla il risultato della pipeline e fai uno smoke test. Conserva lo SHA verificato, non soltanto il nome del branch: `main` può avanzare prima di riprendere la promozione.
4. **Crea il PROD simulato solo per la prova di promozione.** Prima prepara il gate GitHub `prod` con Required reviewers e l’identità OIDC separata dal DEV. Quando l’istanza temporanea è pronta, assegna i ruoli sul target e configura i Named Values di quell’ambiente. Fai il full dry-run da quello SHA sul target vuoto e controlla che non preveda cancellazioni o risorse inattese. Pubblica lo stesso SHA solo dopo l’approvazione, verifica via smoke test e poi rimuovi il target del lab. Non riestrarre da DEV per promuovere. La selezione esplicita dello SHA e il gate PROD non sono ancora collaudati insieme.
5. **Quando hai finito, rimuovi anche DEV se non serve.** Prima assicurati che le modifiche da conservare siano in Git. Gli environment `dev` e `prod` di GitHub restano; non sono istanze a pagamento. Quando ricrei un’istanza, ricontrolla nome, ruoli e dipendenze: Git non conserva credenziali o assegnazioni di ruolo create a mano.

**Prossimo test:** su DEV, in modalità verifica e senza upload, dimostra che la copia estratta e controllata produce un diff limitato alla sola modifica voluta. Solo dopo abilitiamo la PR automatica. Per questo test non occorre creare PROD.

---

[Indice generale](../guida-apim.md) · [Successivo →](01-creare-istanza.md)
