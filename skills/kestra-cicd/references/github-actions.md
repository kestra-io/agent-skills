# GitHub Actions

Replace every `<PLACEHOLDER>`. Create the secrets under Settings, Secrets and variables, Actions. Create one Environment per deploy target and add required reviewers on `production` (that is the manual gate).

Find the pinned version and asset naming in `kestra-ops/scripts/ensure-kestractl.sh` (`DEFAULT_VERSION`, `ASSET`). Do not use `latest`.

## Template A: raw kestractl

`.github/workflows/kestra-cicd.yml`

```yaml
name: Kestra CI/CD

on:
  pull_request:
    paths: ["<FLOWS_DIR>/**", ".github/workflows/kestra-cicd.yml"]
  push:
    branches: ["<MAIN_BRANCH>"]

permissions:
  contents: read

env:
  KESTRACTL_VERSION: "<KESTRACTL_VERSION>"   # pinned, e.g. 3.15.0
  FLOWS_DIR: "<FLOWS_DIR>"                   # e.g. flows

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install kestractl (sha256 verified)
        run: |
          set -euo pipefail
          asset="kestractl_${KESTRACTL_VERSION}_linux_amd64"
          base="https://github.com/kestra-io/kestractl/releases/download/v${KESTRACTL_VERSION}"
          curl -fsSL -o "$asset" "$base/$asset"
          curl -fsSL -o checksums.txt "$base/checksums.txt"
          grep " ${asset}\$" checksums.txt | sha256sum -c -
          install -m 0755 "$asset" "$HOME/kestractl"
          echo "$HOME" >> "$GITHUB_PATH"
      - name: Validate flows
        env:
          KESTRACTL_HOST: ${{ secrets.KESTRA_HOST }}
          KESTRACTL_TENANT: ${{ secrets.KESTRA_TENANT }}
          KESTRACTL_TOKEN: ${{ secrets.KESTRA_TOKEN }}          # EE
          # KESTRACTL_USERNAME: ${{ secrets.KESTRA_USERNAME }}  # OSS
          # KESTRACTL_PASSWORD: ${{ secrets.KESTRA_PASSWORD }}
        run: kestractl flows validate "$FLOWS_DIR" --output json

  deploy-staging:
    if: github.ref == 'refs/heads/<MAIN_BRANCH>'
    needs: validate
    runs-on: ubuntu-latest
    environment: staging
    steps:
      - uses: actions/checkout@v4
      - name: Install kestractl (sha256 verified)
        run: |
          set -euo pipefail
          asset="kestractl_${KESTRACTL_VERSION}_linux_amd64"
          base="https://github.com/kestra-io/kestractl/releases/download/v${KESTRACTL_VERSION}"
          curl -fsSL -o "$asset" "$base/$asset"
          curl -fsSL -o checksums.txt "$base/checksums.txt"
          grep " ${asset}\$" checksums.txt | sha256sum -c -
          install -m 0755 "$asset" "$HOME/kestractl"
          echo "$HOME" >> "$GITHUB_PATH"
      - name: Deploy to staging
        env:
          KESTRACTL_HOST: ${{ secrets.KESTRA_HOST }}
          KESTRACTL_TENANT: ${{ secrets.KESTRA_TENANT }}
          KESTRACTL_TOKEN: ${{ secrets.KESTRA_TOKEN }}
        run: kestractl flows deploy "$FLOWS_DIR" --namespace <STAGING_NAMESPACE> --override --fail-fast --output json

  deploy-production:
    if: github.ref == 'refs/heads/<MAIN_BRANCH>'
    needs: deploy-staging
    runs-on: ubuntu-latest
    environment: production   # required reviewers here = the gate
    steps:
      - uses: actions/checkout@v4
      - name: Install kestractl (sha256 verified)
        run: |
          set -euo pipefail
          asset="kestractl_${KESTRACTL_VERSION}_linux_amd64"
          base="https://github.com/kestra-io/kestractl/releases/download/v${KESTRACTL_VERSION}"
          curl -fsSL -o "$asset" "$base/$asset"
          curl -fsSL -o checksums.txt "$base/checksums.txt"
          grep " ${asset}\$" checksums.txt | sha256sum -c -
          install -m 0755 "$asset" "$HOME/kestractl"
          echo "$HOME" >> "$GITHUB_PATH"
      - name: Deploy to production
        env:
          KESTRACTL_HOST: ${{ secrets.KESTRA_HOST_PROD }}
          KESTRACTL_TENANT: ${{ secrets.KESTRA_TENANT_PROD }}
          KESTRACTL_TOKEN: ${{ secrets.KESTRA_TOKEN_PROD }}
        run: kestractl flows deploy "$FLOWS_DIR" --namespace <PROD_NAMESPACE> --override --fail-fast --output json
```

Notes:
- Single environment: keep `validate` and one deploy job.
- Deploy on tags: `on: push: tags: ["v*"]` and `if: startsWith(github.ref, 'refs/tags/')`.
- Remove flows deleted from the repo: `kestractl flows namespace-sync <NAMESPACE> "$FLOWS_DIR" --delete --override`, only if the pipeline owns the namespace.
- Namespace files: add a `kestractl nsfiles upload` step (see `kestractl nsfiles upload --help`).
- arm64 runners: use the `linux_arm64` asset.

## Template B: official actions

Pin to a release tag or commit SHA of `kestra-io/github-actions`. Check the current tag and inputs in its README before use.

```yaml
name: Kestra CI/CD

on:
  pull_request:
    paths: ["<FLOWS_DIR>/**"]
  push:
    branches: ["<MAIN_BRANCH>"]

permissions:
  contents: read

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: kestra-io/github-actions/validate-flows@<TAG_OR_SHA>
        with:
          directory: <FLOWS_DIR>
          server: ${{ secrets.KESTRA_HOST }}
          tenant: <TENANT>
          apiToken: ${{ secrets.KESTRA_TOKEN }}

  deploy-production:
    if: github.ref == 'refs/heads/<MAIN_BRANCH>'
    needs: validate
    runs-on: ubuntu-latest
    environment: production
    steps:
      - uses: actions/checkout@v4
      - uses: kestra-io/github-actions/deploy-flows@<TAG_OR_SHA>
        with:
          directory: <FLOWS_DIR>
          namespace: <PROD_NAMESPACE>
          override: "true"
          server: ${{ secrets.KESTRA_HOST_PROD }}
          tenant: <TENANT>
          apiToken: ${{ secrets.KESTRA_TOKEN_PROD }}
```
