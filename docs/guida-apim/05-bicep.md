# 5. Compila il template Bicep in locale

[← Precedente](04-preparare-commit.md) · [Indice generale](../guida-apim.md) · [Successivo →](06-preview-provisioning.md)


Dal terminale WSL, nella radice del repo, compila il template. Non viene creata nessuna risorsa su Azure:

```bash
# Compila il template in JSON ARM e scarta l’output, lasciando visibili gli errori.
az bicep build --file infra/main.bicep --stdout >/dev/null
```

## Se Bicep non parte su WSL

Nel lab abbiamo visto prima `Permission denied` e poi `Exec format error`. `file` ha rivelato che il binario era vuoto. Se trovi lo stesso problema, controlla il file e l’architettura:

```bash
# Mostra l’architettura di Ubuntu/WSL.
uname -m
# Mostra il tipo del file; nel nostro caso il risultato era "empty".
file ~/.azure/bin/bicep
```

Se il file è vuoto e `uname -m` restituisce `x86_64`, esegui questi passaggi:

```bash
# Conserva il vecchio file con un timestamp nel nome.
mv ~/.azure/bin/bicep ~/.azure/bin/bicep.bak-$(date +%s) &&
  # Reinstalla il binario Linux x64.
  az bicep install --target-platform linux-x64 &&
  # Verifica che il binario parta (nel lab: v0.49.2).
  az bicep version &&
  # Ricompila il template senza produrre un file JSON nel repo.
  az bicep build --file infra/main.bicep --stdout >/dev/null &&
  # Stampa OK solo se tutti i comandi precedenti sono riusciti.
  echo 'Bicep: compilazione OK'
```

Questo ha sbloccato la compilazione. [Installazione Bicep con Azure CLI](https://learn.microsoft.com/en-us/cli/azure/bicep#az-bicep-install)

---

[← Precedente](04-preparare-commit.md) · [Indice generale](../guida-apim.md) · [Successivo →](06-preview-provisioning.md)
