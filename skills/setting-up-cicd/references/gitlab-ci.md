# GitLab CI

No official GitLab component, so this uses raw `kestractl`. Replace every `<PLACEHOLDER>`. Create the variables under Settings, CI/CD, Variables. Mark them all Masked. Mark every deploy variable (`KESTRA_HOST`, `KESTRA_TENANT`, `KESTRA_TOKEN` for staging, and the `*_PROD` ones) Protected, so only pipelines on a protected branch receive them. MR pipelines on unprotected branches must not hold a token that can write: `validate` uses its own read-only, unprotected variables (`KESTRA_VALIDATE_HOST`, `KESTRA_VALIDATE_TENANT`, `KESTRA_VALIDATE_TOKEN`).

Each deploy job sets `resource_group` so runs are serialized. A manual production job approved out of order would still deploy its own commit: keep `resource_group` and, for strict ordering, check `$CI_COMMIT_SHA` is still the branch head before deploying.

Use the pinned version from the Prerequisites of the `operating-instances` skill. Do not use `latest`.

Installing `kestractl` in CI: the templates below have an `<INSTALL_KESTRACTL>` step. Fill it with the install method of your runner: download the `kestractl_<KESTRACTL_VERSION>_linux_amd64` asset and `checksums.txt` from the `v<KESTRACTL_VERSION>` release of `kestra-io/kestractl`, check the asset's sha256 against `checksums.txt`, and put the binary on `PATH`. Never `latest`, never a piped installer. The kestractl README (Installation) has the current asset names. Check only the asset's own line: `grep " <asset>$" checksums.txt | sha256sum -c -`. On GitLab CI install into `/usr/local/bin` (the job image must allow it), which every later command of the job sees.

`.gitlab-ci.yml`

```yaml
stages: [validate, deploy-staging, deploy-production]

variables:
  KESTRACTL_VERSION: "<KESTRACTL_VERSION>"   # pinned, e.g. 3.15.0
  FLOWS_DIR: "<FLOWS_DIR>"                   # e.g. flows

.install_kestractl: &install_kestractl
  - <INSTALL_KESTRACTL>   # pinned $KESTRACTL_VERSION, sha256 verified, on PATH

validate:
  stage: validate
  image: alpine:3.20
  before_script: [*install_kestractl]
  script:
    - kestractl flows validate "$FLOWS_DIR" --output json
  rules:
    - if: $CI_PIPELINE_SOURCE == "merge_request_event"
    - if: $CI_COMMIT_BRANCH == "<MAIN_BRANCH>"
  variables:
    KESTRACTL_HOST: $KESTRA_VALIDATE_HOST
    KESTRACTL_TENANT: $KESTRA_VALIDATE_TENANT
    KESTRACTL_TOKEN: $KESTRA_VALIDATE_TOKEN            # EE, read-only
    # KESTRACTL_USERNAME: $KESTRA_VALIDATE_USERNAME    # OSS, read-only
    # KESTRACTL_PASSWORD: $KESTRA_VALIDATE_PASSWORD

deploy-staging:
  stage: deploy-staging
  image: alpine:3.20
  environment: { name: staging }
  resource_group: staging
  before_script: [*install_kestractl]
  script:
    - kestractl flows deploy "$FLOWS_DIR" --namespace <STAGING_NAMESPACE> --override --fail-fast --output json
  rules:
    - if: $CI_COMMIT_BRANCH == "<MAIN_BRANCH>"
  variables:
    KESTRACTL_HOST: $KESTRA_HOST
    KESTRACTL_TENANT: $KESTRA_TENANT
    KESTRACTL_TOKEN: $KESTRA_TOKEN

deploy-production:
  stage: deploy-production
  image: alpine:3.20
  environment: { name: production }
  resource_group: production
  before_script: [*install_kestractl]
  script:
    - kestractl flows deploy "$FLOWS_DIR" --namespace <PROD_NAMESPACE> --override --fail-fast --output json
  rules:
    - if: $CI_COMMIT_BRANCH == "<MAIN_BRANCH>"
      when: manual                            # the production gate
  allow_failure: false
  variables:
    KESTRACTL_HOST: $KESTRA_HOST_PROD
    KESTRACTL_TENANT: $KESTRA_TENANT_PROD
    KESTRACTL_TOKEN: $KESTRA_TOKEN_PROD
```

Notes:
- Single environment: keep `validate` and one deploy job.
- Deploy on tags: `if: $CI_COMMIT_TAG` instead of the branch rule.
- Remove flows deleted from the repo: `kestractl flows namespace-sync <NAMESPACE> "$FLOWS_DIR" --delete --override`, only if the pipeline owns the namespace.
- Namespace files: add a `kestractl nsfiles upload` step (see `kestractl nsfiles upload --help`).
- arm64 runners: use the `linux_arm64` asset.
