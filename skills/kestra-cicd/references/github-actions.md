# GitHub Actions

Replace every `<PLACEHOLDER>`. Create the secrets under Settings, Secrets and variables, Actions. Create one Environment per deploy target and add required reviewers on `production` (that is the manual gate).

Default to **Template A** (official Kestra actions). Use **Template B** only when the user needs full flag control, a pinned and checksum-verified binary, or parity with a GitLab pipeline.

## Template A: official Kestra actions (default)

Three actions, one per job type:

| Action | Use |
|---|---|
| `kestra-io/validate-flows-action-v2` | validate flows on PR |
| `kestra-io/deploy-flows-action-v2` | deploy flows on merge |
| `kestra-io/deploy-namespace-files-action` | upload namespace files on merge (only if the repo has them) |

These repos publish no tags, so pin each to a commit SHA of `main`, and bump it deliberately. Look up the current SHA with `gh api repos/kestra-io/<repo>/commits/main --jq .sha`. Before use, read each `action.yml` (inputs may change). Always set `kestractlVersion` to a pinned release: its default is `latest`.

Auth: `apiToken` (EE) or `user` and `password` (OSS), always from `secrets`. `tenant` defaults to `main`.

`.github/workflows/kestra-cicd.yml`

```yaml
name: Kestra CI/CD

on:
  pull_request:
    paths: ["<FLOWS_DIR>/**", "<NSFILES_DIR>/**", ".github/workflows/kestra-cicd.yml"]
  push:
    branches: ["<MAIN_BRANCH>"]

permissions:
  contents: read

env:
  KESTRACTL_VERSION: "<KESTRACTL_VERSION>"   # pinned, e.g. 3.15.0

jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: kestra-io/validate-flows-action-v2@<SHA>
        with:
          directory: <FLOWS_DIR>
          server: ${{ secrets.KESTRA_HOST }}
          tenant: <TENANT>
          apiToken: ${{ secrets.KESTRA_TOKEN }}        # EE
          # user: ${{ secrets.KESTRA_USERNAME }}       # OSS
          # password: ${{ secrets.KESTRA_PASSWORD }}
          kestractlVersion: ${{ env.KESTRACTL_VERSION }}

  deploy-staging:
    if: github.ref == 'refs/heads/<MAIN_BRANCH>'
    needs: validate
    runs-on: ubuntu-latest
    environment: staging
    steps:
      - uses: actions/checkout@v4
      - uses: kestra-io/deploy-flows-action-v2@<SHA>
        with:
          directory: <FLOWS_DIR>
          namespace: <STAGING_NAMESPACE>      # omit to keep each flow's own namespace
          override: "true"
          failFast: "true"
          server: ${{ secrets.KESTRA_HOST }}
          tenant: <TENANT>
          apiToken: ${{ secrets.KESTRA_TOKEN }}
          kestractlVersion: ${{ env.KESTRACTL_VERSION }}
      # Only if the repo has namespace files:
      - uses: kestra-io/deploy-namespace-files-action@<SHA>
        with:
          localPath: <NSFILES_DIR>
          namespacePath: /
          namespace: <STAGING_NAMESPACE>
          override: "true"
          server: ${{ secrets.KESTRA_HOST }}
          tenant: <TENANT>
          apiToken: ${{ secrets.KESTRA_TOKEN }}
          kestractlVersion: ${{ env.KESTRACTL_VERSION }}

  deploy-production:
    if: github.ref == 'refs/heads/<MAIN_BRANCH>'
    needs: deploy-staging
    runs-on: ubuntu-latest
    environment: production   # required reviewers here = the gate
    steps:
      - uses: actions/checkout@v4
      - uses: kestra-io/deploy-flows-action-v2@<SHA>
        with:
          directory: <FLOWS_DIR>
          namespace: <PROD_NAMESPACE>
          override: "true"
          failFast: "true"
          server: ${{ secrets.KESTRA_HOST_PROD }}
          tenant: <TENANT_PROD>
          apiToken: ${{ secrets.KESTRA_TOKEN_PROD }}
          kestractlVersion: ${{ env.KESTRACTL_VERSION }}
      # Only if the repo has namespace files:
      - uses: kestra-io/deploy-namespace-files-action@<SHA>
        with:
          localPath: <NSFILES_DIR>
          namespacePath: /
          namespace: <PROD_NAMESPACE>
          override: "true"
          server: ${{ secrets.KESTRA_HOST_PROD }}
          tenant: <TENANT_PROD>
          apiToken: ${{ secrets.KESTRA_TOKEN_PROD }}
          kestractlVersion: ${{ env.KESTRACTL_VERSION }}
```

Notes:
- Single environment: keep `validate` and one deploy job. No namespace files: drop the `deploy-namespace-files-action` steps.
- Deploy on tags: `on: push: tags: ["v*"]` and `if: startsWith(github.ref, 'refs/tags/')`.
- The actions have no `namespace-sync --delete` equivalent. To delete flows removed from the repo, use Template B.
- The actions install `kestractl` with the upstream installer script at runtime and the binary is not checksum-verified by us. That is why they are pinned by SHA and `kestractlVersion` is set. If that is not acceptable, use Template B.

---

## Template B: raw kestractl (fallback)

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
