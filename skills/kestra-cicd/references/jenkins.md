# Jenkins

Declarative `Jenkinsfile` with raw `kestractl`. No official Kestra Jenkins plugin, so the checksum-verified install is used. Replace every `<PLACEHOLDER>`.

Needs: a Multibranch Pipeline job (so PRs and the protected branch are built separately), the Lockable Resources plugin (`lock`), a Linux agent with `curl` and `sha256sum`.

Credentials (Manage Jenkins, Credentials), all as "Secret text" and never literal in the file:
- `kestra-validate-host`, `kestra-validate-tenant`, `kestra-validate-token`: read-only, used by `validate` on PRs.
- `kestra-staging-host`, `kestra-staging-tenant`, `kestra-staging-token`: deploy.
- `kestra-prod-host`, `kestra-prod-tenant`, `kestra-prod-token`: deploy.

Scope the deploy credentials to a folder or restrict them to the protected branch job. PR builds run a `Jenkinsfile` the author controls, so they must only see the validate credentials. For OSS, use `KESTRACTL_USERNAME` and `KESTRACTL_PASSWORD` credentials instead of a token.

`Jenkinsfile`

```groovy
pipeline {
  agent any
  options { disableConcurrentBuilds(abortPrevious: false) }
  environment {
    KESTRACTL_VERSION = '<KESTRACTL_VERSION>'   // pinned, e.g. 3.15.0
    FLOWS_DIR = '<FLOWS_DIR>'                   // e.g. flows
  }
  stages {
    stage('Install kestractl') {
      steps {
        sh '''
          set -euo pipefail
          asset="kestractl_${KESTRACTL_VERSION}_linux_amd64"
          base="https://github.com/kestra-io/kestractl/releases/download/v${KESTRACTL_VERSION}"
          curl -fsSL -o "$asset" "$base/$asset"
          curl -fsSL -o checksums.txt "$base/checksums.txt"
          grep " ${asset}\$" checksums.txt | sha256sum -c -
          mkdir -p "$WORKSPACE/bin"
          install -m 0755 "$asset" "$WORKSPACE/bin/kestractl"
        '''
      }
    }
    stage('Validate') {
      environment {
        KESTRACTL_HOST = credentials('kestra-validate-host')
        KESTRACTL_TENANT = credentials('kestra-validate-tenant')
        KESTRACTL_TOKEN = credentials('kestra-validate-token')   // EE, read-only
      }
      steps {
        sh 'PATH="$WORKSPACE/bin:$PATH" kestractl flows validate "$FLOWS_DIR" --output json'
      }
    }
    stage('Deploy staging') {
      when { branch '<MAIN_BRANCH>' }
      environment {
        KESTRACTL_HOST = credentials('kestra-staging-host')
        KESTRACTL_TENANT = credentials('kestra-staging-tenant')
        KESTRACTL_TOKEN = credentials('kestra-staging-token')
      }
      steps {
        lock('kestra-deploy-staging') {
          sh 'PATH="$WORKSPACE/bin:$PATH" kestractl flows deploy "$FLOWS_DIR" --namespace <STAGING_NAMESPACE> --override --fail-fast --output json'
        }
      }
    }
    stage('Deploy production') {
      when { branch '<MAIN_BRANCH>' }
      environment {
        KESTRACTL_HOST = credentials('kestra-prod-host')
        KESTRACTL_TENANT = credentials('kestra-prod-tenant')
        KESTRACTL_TOKEN = credentials('kestra-prod-token')
      }
      steps {
        // the production gate: a human must approve. Restrict who with `submitter`.
        input message: 'Deploy to production?', submitter: '<APPROVERS>'
        lock('kestra-deploy-production') {
          sh 'PATH="$WORKSPACE/bin:$PATH" kestractl flows deploy "$FLOWS_DIR" --namespace <PROD_NAMESPACE> --override --fail-fast --output json'
        }
      }
    }
  }
}
```

Notes:
- The `input` step waits on an executor unless it is declared with `agent none` on the stage. Put `input` in its own stage with `agent none` to free the executor while waiting.
- A production build approved late still deploys its own commit. `lock` only serializes. For strict ordering, fail the stage when the build commit is no longer the branch head.
- Single environment: keep `Validate` and one deploy stage.
- Deploy on tags: `when { buildingTag() }` instead of `branch`.
- Remove flows deleted from the repo: `kestractl flows namespace-sync <NAMESPACE> "$FLOWS_DIR" --delete --override`, only if the pipeline owns the namespace.
- Namespace files: add a `kestractl nsfiles upload` step (see `kestractl nsfiles upload --help`).
- arm64 agents: use the `linux_arm64` asset.
