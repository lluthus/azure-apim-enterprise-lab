FROM mcr.microsoft.com/devcontainers/javascript-node:4.0.3-22-bookworm

USER root

# Install APIOps into the image so every container starts with the same CLI.
RUN npm install --global --prefix /usr/local @azure-tools/apiops-cli@1.0.5 \
    && apiops --version
