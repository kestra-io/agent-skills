# Jenkins

Declarative `Jenkinsfile` (validate) and `Jenkinsfile.deploy` (deploy) with raw `kestractl`. No official Kestra Jenkins plugin, so the install step is left for you to fill. Replace every `<PLACEHOLDER>`.

Needs: two Jenkins jobs, the Lockable Resources plugin (`lock`), a Linux agent with `bash` and `sha256sum`.

Jenkins cannot restrict a credential to one branch. Credentials on a Multibranch folder or job are visible to every branch build, PR builds included, and a PR author controls the `Jenkinsfile` it runs. So the deploy credentials must never live there. Use two jobs:

1. **Multibranch Pipeline** (PRs and branches), runs `Jenkinsfile`: install and validate only. Folder credentials: the read-only `kestra-validate-*` ones.
2. **Pipeline job outside the multibranch folder**, "Pipeline script from SCM" on the protected branch `<MAIN_BRANCH>` only, runs `Jenkinsfile.deploy`. Trigger it from a push webhook on `<MAIN_BRANCH>`. Put the staging and production credentials on this job only. Require the validate check to pass before merge (branch protection), so only validated code reaches `<MAIN_BRANCH>`.

Credentials (Manage Jenkins, Credentials), all "Secret text", never literal in a file:
- `kestra-validate-host`, `kestra-validate-tenant`, `kestra-validate-token`: read-only, on the multibranch folder.
- `kestra-staging-host`, `kestra-staging-tenant`, `kestra-staging-token`: deploy job only.
- `kestra-prod-host`, `kestra-prod-tenant`, `kestra-prod-token`: deploy job only.

For OSS, use `KESTRACTL_USERNAME` and `KESTRACTL_PASSWORD` credentials instead of a token.

`Jenkinsfile` (multibranch, validate only)

Installing `kestractl` in CI: the templates below have an `<INSTALL_KESTRACTL>` step. Fill it with the install method of your runner: download the `kestractl_<KESTRACTL_VERSION>_linux_amd64` asset and `checksums.txt` from the `v<KESTRACTL_VERSION>` release of `kestra-io/kestractl`, check the asset's sha256 against `checksums.txt`, and put the binary on `PATH`. Never `latest`, never a piped installer. The kestractl README (Installation) has the current asset names. Check only the asset's own line: `grep " <asset>$" checksums.txt | sha256sum -c -`. The Jenkins templates below call `$WORKSPACE/bin/kestractl`, so install into `$WORKSPACE/bin` in the same stage as each use: a `PATH` change does not survive between `sh` steps.

```groovy
pipeline {
  agent any
  environment {
    KESTRACTL_VERSION = '<KESTRACTL_VERSION>'   // pinned, e.g. 3.15.0
    FLOWS_DIR = '<FLOWS_DIR>'                   // e.g. flows
  }
  stages {
    stage('Install kestractl') {
      steps {
        sh '<INSTALL_KESTRACTL>'   // pinned ${KESTRACTL_VERSION}, sha256 verified, binary in $WORKSPACE/bin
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
  }
}
```

`Jenkinsfile.deploy` (separate job, protected branch only)

```groovy
pipeline {
  agent none
  options {
    disableConcurrentBuilds(abortPrevious: false)
    skipDefaultCheckout()   // each stage checks out explicitly, so prod gets the staging commit
  }
  environment {
    KESTRACTL_VERSION = '<KESTRACTL_VERSION>'
    FLOWS_DIR = '<FLOWS_DIR>'
  }
  stages {
    stage('Deploy staging') {
      agent any
      environment {
        KESTRACTL_HOST = credentials('kestra-staging-host')
        KESTRACTL_TENANT = credentials('kestra-staging-tenant')
        KESTRACTL_TOKEN = credentials('kestra-staging-token')
      }
      steps {
        checkout scm
        script { env.DEPLOY_SHA = sh(returnStdout: true, script: 'git rev-parse HEAD').trim() }
        sh '<INSTALL_KESTRACTL>'   // pinned ${KESTRACTL_VERSION}, sha256 verified, binary in $WORKSPACE/bin
        lock('kestra-deploy-staging') {
          sh 'PATH="$WORKSPACE/bin:$PATH" kestractl flows deploy "$FLOWS_DIR" --namespace <STAGING_NAMESPACE> --override --fail-fast --output json'
        }
      }
    }
    stage('Deploy production') {
      agent any
      // the production gate: a human must approve. The input directive runs before
      // agent and environment, so no executor and no prod credential is held while waiting.
      input {
        message 'Deploy to production?'
        submitter '<APPROVERS>'
      }
      environment {
        KESTRACTL_HOST = credentials('kestra-prod-host')
        KESTRACTL_TENANT = credentials('kestra-prod-tenant')
        KESTRACTL_TOKEN = credentials('kestra-prod-token')
      }
      steps {
        // exact commit deployed to staging, even if the branch moved during the approval wait
        checkout([$class: 'GitSCM', branches: [[name: env.DEPLOY_SHA]], userRemoteConfigs: scm.userRemoteConfigs])
        sh '<INSTALL_KESTRACTL>'   // pinned ${KESTRACTL_VERSION}, sha256 verified, binary in $WORKSPACE/bin
        lock('kestra-deploy-production') {
          sh 'PATH="$WORKSPACE/bin:$PATH" kestractl flows deploy "$FLOWS_DIR" --namespace <PROD_NAMESPACE> --override --fail-fast --output json'
        }
      }
    }
  }
}
```

Notes:
- Production deploys the exact commit staging deployed (`DEPLOY_SHA`), even when approved hours later and `<MAIN_BRANCH>` has moved. A newer commit gets its own build, with its own staging deploy and approval. `lock` only serializes deploys, so an older build approved after a newer one can still roll production back. For strict ordering, fail the production stage when `DEPLOY_SHA` is no longer the branch head.
- Single environment: drop one deploy stage.
- Deploy on tags: point the deploy job at tags instead of the branch.
- Remove flows deleted from the repo: `kestractl flows namespace-sync <NAMESPACE> "$FLOWS_DIR" --delete --override`, only if the pipeline owns the namespace.
- Namespace files: add a `kestractl nsfiles upload` step (see `kestractl nsfiles upload --help`).
- arm64 agents: use the `linux_arm64` asset.
