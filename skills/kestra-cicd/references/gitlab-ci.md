# GitLab CI

No official GitLab component, so this uses raw `kestractl`. Replace every `<PLACEHOLDER>`. Create the variables under Settings, CI/CD, Variables. Mark them Masked, and the production ones Protected (available only on the protected branch).

Find the pinned version in `kestra-ops/scripts/ensure-kestractl.sh` (`DEFAULT_VERSION`). Do not use `latest`.

`.gitlab-ci.yml`

```yaml
stages: [validate, deploy-staging, deploy-production]

variables:
  KESTRACTL_VERSION: "<KESTRACTL_VERSION>"   # pinned, e.g. 3.15.0
  FLOWS_DIR: "<FLOWS_DIR>"                   # e.g. flows

.install_kestractl: &install_kestractl
  - apk add --no-cache curl
  - asset="kestractl_${KESTRACTL_VERSION}_linux_amd64"
  - base="https://github.com/kestra-io/kestractl/releases/download/v${KESTRACTL_VERSION}"
  - curl -fsSL -o "$asset" "$base/$asset"
  - curl -fsSL -o checksums.txt "$base/checksums.txt"
  - grep " ${asset}\$" checksums.txt | sha256sum -c -
  - install -m 0755 "$asset" /usr/local/bin/kestractl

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
    KESTRACTL_HOST: $KESTRA_HOST
    KESTRACTL_TENANT: $KESTRA_TENANT
    KESTRACTL_TOKEN: $KESTRA_TOKEN            # EE
    # KESTRACTL_USERNAME: $KESTRA_USERNAME    # OSS
    # KESTRACTL_PASSWORD: $KESTRA_PASSWORD

deploy-staging:
  stage: deploy-staging
  image: alpine:3.20
  environment: { name: staging }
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
