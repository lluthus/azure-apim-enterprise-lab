# 4. Prepara il commit senza includere gli extra

[← Precedente](03-estrazione-apiops.md) · [Indice generale](../guida-apim.md) · [Successivo →](05-bicep.md)


Aggiungi queste regole al `.gitignore` del repo se non sono già presenti:

```gitignore
/.azure/
/apim-artifacts/*
!/apim-artifacts/apis/
/apim-artifacts/apis/*
!/apim-artifacts/apis/partner-catalog/
```

Controlla con `git status --short --untracked-files=all`. Gli extra restano sul disco ma non dovrebbero comparire tra i file non tracciati. Se erano già in staging, `.gitignore` non li rimuove: in quel caso toglili dallo staging prima di continuare.

```bash
git add -- .gitignore configuration.extractor.yaml apim-artifacts/apis/partner-catalog/
git diff --cached --name-only
git diff --cached
```

Per il solo mock ti aspetti sei file: il filtro, `.gitignore` e i quattro artefatti del catalogo. Il repo è pubblico: rivedi il diff prima di qualsiasi commit e push. Non includere credenziali, chiavi APIM, esportazioni delle sottoscrizioni o dati privati. `.gitignore` non può proteggere un segreto scritto dentro un file che stai tracciando.

Quando il diff è a posto, fai il commit e il push. Nel nostro lab il mock e i tre file Bicep sono ora su `main`.

---

[← Precedente](03-estrazione-apiops.md) · [Indice generale](../guida-apim.md) · [Successivo →](05-bicep.md)
