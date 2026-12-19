# Apri il lab nel Dev Container

Su Windows, tieni il clone nella home di Ubuntu (WSL), non sotto `/mnt/c`. Il motore Docker deve essere raggiungibile da Ubuntu: prima controlla con `docker info`. Apri il clone da Ubuntu con `code .` e, in VS Code, usa l’estensione **Dev Containers** per scegliere **Dev Containers: Reopen in Container**.

Il container include Node.js 22, Azure CLI, azd, Bicep e APIOps. Non serve installarli anche nell’Ubuntu host per lavorare nel lab. `azd` segue l’ultima versione disponibile; le altre versioni sono indicate in `devcontainer.json` e nel `Dockerfile`.

VS Code installa anche l'estensione Codex nella versione pre-release quando si apre il container.

## Verifica prima di accedere ad Azure

Apri un terminale **dentro il container** e prova:

```bash
node --version
az version
azd version
az bicep version
apiops --version
az bicep build --file infra/main.bicep --stdout >/dev/null
```

L’ultimo comando compila soltanto il template. Non fa provisioning e non richiede un login Azure. Quando ti servirà Azure, effettua il login dentro il container e controlla che la sottoscrizione sia quella del lab. Non committare credenziali o i file locali sotto `.azure/`.
