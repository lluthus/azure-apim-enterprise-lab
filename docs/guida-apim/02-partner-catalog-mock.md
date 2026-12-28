# 2. Crea Partner Catalog e aggiungi il mock

[← Precedente](01-creare-istanza.md) · [Indice generale](../guida-apim.md) · [Successivo →](03-estrazione-apiops.md)


1. Vai su **APIs → + Add API → HTTP → Full**. Usa **Display name** `Partner Catalog`, **Name** `partner-catalog` e **API URL suffix** `partner-catalog/v1`. Lascia **Web service URL** e **Products** vuoti. Se compare **Gateways**, scegli **Managed**. Premi **Create**.
2. In **Design → + Add Operation**, imposta **Display name** `Get product`, metodo `GET` e percorso `/products/{sku}`. Non ripetere il suffisso: APIM lo aggiunge davanti al percorso dell’operazione.
3. In **Responses** aggiungi `200 OK`, poi **Add representation → application/json**. Incolla questo JSON in **Sample** e salva:

```json
{"sku":"SKU-001","name":"Demo drill","inStock":true}
```

4. In **Design**, seleziona **Get product** (non **All operations**). Vai su **Inbound processing → + Add policy → Mock responses**, scegli `200 OK, application/json` e salva.
5. In **Test → Get product**, imposta `sku` a `SKU-001` e premi **Send**. Il percorso pubblico è `GET /partner-catalog/v1/products/SKU-001`. Ti aspetti `200 OK` con il JSON sopra, senza un backend.

Il sample descrive la risposta; la policy `mock-response` fa sì che APIM la restituisca davvero. Per vedere la differenza, puoi provare un altro SKU: il sample è fisso. [Guida Microsoft al mock](https://learn.microsoft.com/azure/api-management/mock-api-responses?tabs=azure-portal)

**Perché quel percorso?** `/products` indica la collezione e `{sku}` un suo elemento. Il plurale è una convenzione. Nel lab `/v1` è scritto nel suffisso dell’API: ha l’aspetto di un URL versionato, ma non abbiamo ancora creato un [Version Set di APIM](https://learn.microsoft.com/en-us/azure/api-management/api-management-versions).

---

[← Precedente](01-creare-istanza.md) · [Indice generale](../guida-apim.md) · [Successivo →](03-estrazione-apiops.md)
