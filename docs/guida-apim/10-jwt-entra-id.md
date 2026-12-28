# 10. Primo collaudo JWT su una revisione DEV

[← Precedente](09-github-actions.md) · [Indice generale](../guida-apim.md) · [Successivo →](11-modifica-da-apim-a-git.md)


Abbiamo creato la revisione 2 di Partner Catalog e ottenuto `200 OK` per `SKU-001` dalla console del portale prima di aggiungere il JWT. La nuova revisione resta non corrente per non cambiare il comportamento dell’URL normale. Non corrente non significa privata: l’URL con `;rev=2` resta raggiungibile per chi supera i controlli di accesso. Controlla il selettore della revisione e l’URL della richiesta nel pannello Test. [Revisioni APIM](https://learn.microsoft.com/azure/api-management/api-management-revisions)

In Entra abbiamo registrato `partner-catalog-api-dev` come app single tenant, salvato l’Application ID URI `api://<application-client-id>` e aggiunto lo scope delegato `Catalog.Read`. Il consenso del lab è impostato su **Admins and users**, soggetto alle regole del tenant. Questa è l’identità della risorsa per cui viene emesso il token, separata dall’identità OIDC del Publisher. [Esporre un’API in Entra](https://learn.microsoft.com/entra/identity-platform/quickstart-configure-app-expose-web-apis)

## Ottieni un access token con MSAL e device code (verificato nel lab)

Il client di test è `partner-catalog-client-dev`, una seconda app single tenant, senza redirect URI o client secret. In **Authentication** abilita **Allow public client flows** solo sul client. In **API permissions → Add a permission → My APIs → partner-catalog-api-dev**, aggiungi **Delegated permissions → Catalog.Read**. Qui chiediamo l’accesso per conto di un utente; non usiamo l’identità GitHub del Publisher. [Permessi delegati in Entra](https://learn.microsoft.com/entra/identity-platform/quickstart-configure-app-access-web-apis)

Dal Dev Container, usa il Directory (tenant) ID, il Client ID del **client di test** e lo scope esposto dall’**API**: `api://<application-client-id-dell-API>/Catalog.Read`. Il blocco effettua un login Entra, ma non cambia risorse Azure o policy APIM e non salva il token su disco.

```bash
(
  # Ferma il blocco se un comando fallisce o manca una variabile.
  set -euo pipefail

  # Leggi gli identificatori senza scriverli nel repo.
  read -r -p 'Directory (tenant) ID: ' TENANT_ID
  read -r -p 'Client ID di partner-catalog-client-dev: ' CLIENT_ID
  read -r -p 'Scope completo dell’API (es. api://.../Catalog.Read): ' API_SCOPE
  # Passa gli identificatori al processo Node.
  export TENANT_ID CLIENT_ID API_SCOPE

  # Lavora in una directory temporanea e puliscila all’uscita.
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  cd "$tmp"
  # Installa MSAL solo qui, senza toccare il repository.
  npm install --no-audit --no-fund @azure/msal-node

  # Esegui lo script direttamente; non serve creare un file JavaScript.
  node <<'JS'
const { PublicClientApplication } = require('@azure/msal-node');
// Configura il client pubblico e l'autorità Entra del tenant del lab.
const app = new PublicClientApplication({ auth: {
  clientId: process.env.CLIENT_ID,
  authority: 'https://login.microsoftonline.com/' + process.env.TENANT_ID
}});

(async () => {
  // Chiedi lo scope delegato e mostra le istruzioni per il login.
  const result = await app.acquireTokenByDeviceCode({
    scopes: [process.env.API_SCOPE],
    deviceCodeCallback: response => console.log(response.message)
  });
  // Decodifica il payload per ispezionare le claim: non verifica la firma.
  const payload = JSON.parse(Buffer.from(result.accessToken.split('.')[1], 'base64url'));
  // Mostra solo le claim utili, senza stampare il token.
  console.log({ ver: payload.ver, aud: payload.aud, scp: payload.scp });
})().catch(err => {
  // In caso di errore mostra il codice e termina con esito non riuscito.
  console.error(err.errorCode || err.name);
  process.exitCode = 1;
});
JS
)
```

Apri la pagina indicata da MSAL e inserisci il codice solo lì. Non incollare il codice né il token nella chat o nel repo. Il risultato atteso è `scp` contenente `Catalog.Read`; osserva `ver` e `aud` invece di indovinare il formato dell’audience. Nel lab il device code flow ha rilasciato il token. Nel test del gateway abbiamo mantenuto valida la subscription key e non abbiamo aggiunto rate limiting. [Device code con MSAL Node](https://learn.microsoft.com/entra/msal/javascript/node/acquire-token-requests)

## Applica il controllo JWT sulla rev 2

Nell’editor XML **Design → Get product → Inbound processing**, inserisci `validate-azure-ad-token` dopo `<base />` e prima di `mock-response`. Usa il Directory (tenant) ID del lab per `tenant-id` e il valore esatto di `aud` osservato nel token per `<audiences><audience>…</audience></audiences>`. Il Client ID del client di test non è l’audience. Non imponiamo ancora lo scope nella policy: prima isoliamo la validazione del token e della sua destinazione. [Riferimento Microsoft](https://learn.microsoft.com/azure/api-management/validate-azure-ad-token-policy)

**Save modifica Azure**: conferma dal selettore che stai modificando la revisione 2, poi salva senza usare **Make current**. Con una subscription key valida, il test senza header `Authorization` deve fallire con `401` per JWT mancante. Il 18 dicembre il test dal portale sulla rev 2 senza bearer ha restituito `401` con `Azure AD JWT not present`: la richiesta ha raggiunto il controllo JWT. Il test positivo da Bash ha poi restituito `200 OK` con bearer e chiave APIM.

## Prova il gateway con e senza bearer

Se l’istanza è stata rimossa, il publish completo ripristina il mock, non la policy JWT del lab. Ricrea una revisione non corrente e applica lì la policy. Se DEV esiste ancora, controlla la revisione e l’ordine della policy.

1. **Senza token:** nel portale apri **Test → Get product** sulla revisione 2, usa `SKU-001` e una subscription key valida. Non aggiungere `Authorization`. Nel lab: **401, `Azure AD JWT not present`**.
2. **Con token:** incolla il blocco completo qui sotto in Bash su WSL o nel Dev Container. Usa gli stessi identificatori Entra e una chiave APIM DEV valida. Il token resta in memoria e Node lo manda direttamente al gateway. Nel lab: **200**. Per la prova con lo scope di controllo, riusa lo stesso blocco con il client e lo scope indicati più sotto. La GET non cambia la configurazione Azure.

Confronta l’URL nel blocco con quello del pannello Test. Se il numero della revisione è cambiato, aggiorna `;rev=2`, mantenendo l’host DEV. Non mettere chiavi nella query string. [Accesso a una revisione APIM](https://learn.microsoft.com/en-us/azure/api-management/api-management-get-started-revise-api#access-an-api-revision)

Quando il browser mostra **Approve sign-in on another device**, premi **Approve** solo se hai avviato tu il comando con il codice appena generato e riconosci il client del lab. **This wasn't me** interrompe il login. Dopo la conferma, il terminale prosegue da solo. Non condividere il codice di login, il token o la chiave.

```bash
(
  # Ferma il blocco se un comando fallisce o manca una variabile.
  set +x
  set -euo pipefail

  # Leggi gli identificatori senza scriverli nel repo.
  read -r -p 'Directory (tenant) ID: ' TENANT_ID
  read -r -p 'Application (client) ID del client Read o Probe: ' CLIENT_ID
  read -r -p 'Scope completo (api://.../Catalog.Read oppure /Catalog.Probe): ' API_SCOPE
  # Passa gli identificatori al processo Node.
  export TENANT_ID CLIENT_ID API_SCOPE

  # Lavora in una directory temporanea e puliscila all’uscita.
  tmp=$(mktemp -d)
  trap 'rm -rf -- "$tmp"' EXIT
  cd "$tmp"
  # Installa MSAL solo qui, senza toccare il repository.
  npm install --no-audit --no-fund @azure/msal-node

  # Leggi una chiave APIM DEV valida senza mostrarla.
  read -r -s -p 'Subscription key APIM (DEV): ' DEV_APIM_KEY
  printf '\n'
  # Passa la chiave separatamente dal codice JavaScript (descrittore 3).
  node 3<<<"$DEV_APIM_KEY" <<'JS'
const { PublicClientApplication } = require('@azure/msal-node');
const key = require('node:fs').readFileSync(3, 'utf8').trim();
// Configura il client pubblico e l'autorità Entra del tenant del lab.
const app = new PublicClientApplication({ auth: {
  clientId: process.env.CLIENT_ID,
  authority: 'https://login.microsoftonline.com/' + process.env.TENANT_ID
}});

(async () => {
  // Chiedi lo scope delegato e mostra le istruzioni per il login.
  const result = await app.acquireTokenByDeviceCode({
    scopes: [process.env.API_SCOPE],
    deviceCodeCallback: response => console.log(response.message)
  });
  // Leggi gli scope per verificare il caso di test. Non valida la firma.
  const payload = JSON.parse(Buffer.from(result.accessToken.split('.')[1], 'base64url'));
  const scopes = (payload.scp || '').split(/\s+/).filter(Boolean);
  console.log('Scope nel token:', scopes.join(' ') || '(nessuno)');
  if (process.env.API_SCOPE.endsWith('/Catalog.Probe') &&
      (scopes.length !== 1 || scopes[0] !== 'Catalog.Probe')) {
    throw new Error('Test interrotto: il token deve contenere solo Catalog.Probe.');
  }

  // Chiama solo il gateway DEV, sulla revisione esplicita, senza seguire redirect.
  const response = await fetch(
    'https://apim-lluthus-lab-dev.azure-api.net/partner-catalog/v1;rev=2/products/SKU-001',
    {
      redirect: 'error',
      headers: {
        'Ocp-Apim-Subscription-Key': key,
        Authorization: 'Bearer ' + result.accessToken
      }
    }
  );
  // Mostra lo stato e, per un 401, solo un motivo riconosciuto.
  console.log('APIM rev 2 con bearer: HTTP ' + response.status);
  if (response.status === 401) {
    const body = await response.json().catch(() => null);
    const message = String(body?.message ?? '');
    const reasons = [
      [/missing subscription key/i, 'Subscription key APIM mancante'],
      [/invalid subscription key/i, 'Subscription key APIM non valida'],
      [/JWT not present/i, 'Bearer JWT mancante'],
      [/invalid Azure AD JWT/i, 'Invalid Azure AD JWT']
    ];
    const known = reasons.find(([pattern]) => pattern.test(message));
    console.log('Motivo:', known?.[1] ?? 'Non riconosciuto');
  } else {
    await response.body?.cancel();
  }
})().catch(err => {
  // Per gli argomenti HTTP non validi, mostra una categoria fissa, mai gli header.
  const code = err.cause?.code ?? err.code ?? err.errorCode;
  if (code === 'UND_ERR_INVALID_ARG') {
    const message = String(err.cause?.message ?? err.message ?? '');
    const categories = [
      [/content[- ]length/i, 'content-length'],
      [/transfer[- ]encoding/i, 'transfer-encoding'],
      [/connection|keep[- ]alive/i, 'connection/keep-alive'],
      [/header key|header name/i, 'nome header'],
      [/header value|invalid header/i, 'valore header'],
      [/method|body/i, 'metodo o corpo della richiesta']
    ];
    const category = categories.find(([pattern]) => pattern.test(message))?.[1] ?? 'argomento HTTP non riconosciuto';
    console.error('Dettaglio:', code, '| categoria:', category, '| Node:', process.version);
  } else {
    console.error('Dettaglio:', code ?? err.name);
  }
  process.exitCode = 1;
});
JS
)
```

Se vedi `Dettaglio:` senza uno stato HTTP, la chiamata non ha prodotto una risposta utilizzabile dallo script. Non interpretarlo come un `401` della policy.

Per interpretare un `401`, distingui `missing subscription key`, `Azure AD JWT not present` e `Invalid Azure AD JWT`. Nell’ultimo caso confronta prima l’audience e il tenant con quelli del token; il messaggio da solo non identifica la causa. Il test dimostra che la policy della rev 2 accetta un token valido per l’API: il rate limiting non è ancora applicato. Per la verifica dello scope, vedi il passo qui sotto. La policy del lab resta sulla revisione DEV, non negli artefatti di pubblicazione.


## Richiedi lo scope delegato `Catalog.Read`

Nell’inbound di **Get product** sulla revisione DEV 2, aggiungi questo blocco dentro `validate-azure-ad-token`, subito dopo `</audiences>`. **Save modifica Azure**: non promuovere la revisione.

```xml
<required-claims>
    <claim name="scp" match="all" separator=" ">
        <value>Catalog.Read</value>
    </claim>
</required-claims>
```

Lo spazio come separatore permette di controllare `Catalog.Read` anche quando il token contiene più scope. [Riferimento Microsoft Learn](https://learn.microsoft.com/en-us/azure/api-management/validate-azure-ad-token-policy)

Nel test negativo tieni fissi tenant, API (audience), URL di DEV rev 2 e subscription key. Prepara in Entra lo scope delegato `Catalog.Probe` sulla stessa app API e registra un client pubblico separato, `partner-catalog-client-probe-dev`, single tenant, senza redirect URI o secret. Abilita **Allow public client flows** su quel client e aggiungi come unico permesso delegato di Partner Catalog `Catalog.Probe`. Queste operazioni cambiano le registrazioni Entra, non la policy APIM.

Rilancia [lo stesso blocco Bash](#prova-il-gateway-con-e-senza-bearer) con l’Application (client) ID di `partner-catalog-client-probe-dev` e lo scope completo che termina in `/Catalog.Probe`. Il blocco interrompe il test se il token contiene altro. Nel primo tentativo abbiamo usato il client del test positivo: Entra ha incluso entrambi gli scope già concessi e APIM ha risposto `200`. Quel tentativo non verificava il rifiuto. [Scope già concessi in Entra](https://learn.microsoft.com/en-us/entra/architecture/authorize-applications-resources-workloads)

| Chiamata a Get product su DEV rev 2, con chiave APIM valida | Esito osservato |
| --- | --- |
| Senza bearer, dal portale (18 dicembre) | `401`, JWT mancante |
| Bearer con `Catalog.Read`, da Bash (19 dicembre) | `200` |
| Bearer con il solo `Catalog.Probe`, da Bash (19 dicembre) | `401` |

La prima prova isola la presenza del token; le altre due confrontano il permesso richiesto con uno scope che non lo concede. Il rate limiting è un esercizio separato.

---

[← Precedente](09-github-actions.md) · [Indice generale](../guida-apim.md) · [Successivo →](11-modifica-da-apim-a-git.md)
