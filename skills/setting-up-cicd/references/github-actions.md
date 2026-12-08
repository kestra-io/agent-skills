# GitHub Actions

Replace every `<PLACEHOLDER>`. Create one Environment per deploy target (`staging`, `production`) and add required reviewers on `production` (that is the manual gate).

Secret placement matters, the gate is only as strong as this:
- Deploy secrets (`KESTRA_HOST`, `KESTRA_TENANT`, `KESTRA_TOKEN` for staging, the `*_PROD` ones for production) are **Environment secrets** (Settings, Environments, `<env>`, Environment secrets). Never repository secrets: a repository secret is readable by any workflow run, so a pushed branch could deploy to production with no approval.
- `validate` uses its own read-only credentials as repository secrets (`KESTRA_VALIDATE_HOST`, `KESTRA_VALIDATE_TENANT`, `KESTRA_VALIDATE_TOKEN`), because it runs on `pull_request` and the workflow can be edited in the PR branch. It must not hold a token that can write.
- Each deploy job sets `concurrency` with `cancel-in-progress: false`, so approvals approved out of order cannot roll production back to older flows. A stale run still deploys its own commit: for strict ordering, add a first step that exits when `github.sha` is no longer the branch head.

Default to **Template B** (raw `kestractl`, checksum-verified). Use **Template A** (official Kestra actions) only if the user accepts that the actions install `kestractl` through the upstream installer script at runtime, which is not checksum-verified by us.

## Template B: raw kestractl (default)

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
          KESTRACTL_HOST: ${{ secrets.KESTRA_VALIDATE_HOST }}
          KESTRACTL_TENANT: ${{ secrets.KESTRA_VALIDATE_TENANT }}
          KESTRACTL_TOKEN: ${{ secrets.KESTRA_VALIDATE_TOKEN }}          # EE, read-only
          # KESTRACTL_USERNAME: ${{ secrets.KESTRA_VALIDATE_USERNAME }}  # OSS, read-only
          # KESTRACTL_PASSWORD: ${{ secrets.KESTRA_VALIDATE_PASSWORD }}
        run: kestractl flows validate "$FLOWS_DIR" --output json

  deploy-staging:
    if: github.ref == 'refs/heads/<MAIN_BRANCH>'
    needs: validate
    runs-on: ubuntu-latest
    environment: staging   # staging secrets live on this Environment
    concurrency:
      group: kestra-deploy-staging
      cancel-in-progress: false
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
    environment: production   # required reviewers here = the gate; prod secrets live here
    concurrency:
      group: kestra-deploy-production
      cancel-in-progress: false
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

---

## Template A: official Kestra actions (opt-in)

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
          server: ${{ secrets.KESTRA_VALIDATE_HOST }}
          tenant: <TENANT>
          apiToken: ${{ secrets.KESTRA_VALIDATE_TOKEN }}        # EE, read-only
          # user: ${{ secrets.KESTRA_VALIDATE_USERNAME }}       # OSS, read-only
          # password: ${{ secrets.KESTRA_VALIDATE_PASSWORD }}
          kestractlVersion: ${{ env.KESTRACTL_VERSION }}

  deploy-staging:
    if: github.ref == 'refs/heads/<MAIN_BRANCH>'
    needs: validate
    runs-on: ubuntu-latest
    environment: staging   # staging secrets live on this Environment
    concurrency:
      group: kestra-deploy-staging
      cancel-in-progress: false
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
    environment: production   # required reviewers here = the gate; prod secrets live here
    concurrency:
      group: kestra-deploy-production
      cancel-in-progress: false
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
- The actions install `kestractl` with the upstream installer script (unpinned, from `main`) at runtime, whatever the action SHA. The binary is not checksum-verified by us. Pinning the action SHA and `kestractlVersion` reduces, but does not remove, that risk. If that is not acceptable, use Template B.
