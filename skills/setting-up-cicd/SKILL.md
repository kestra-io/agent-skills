---
name: setting-up-cicd
description: Scaffold a GitOps CI/CD pipeline that validates Kestra flows on pull or merge requests and deploys them on merge, wrapping kestractl. Supports GitHub Actions, GitLab CI and Jenkins, per-environment namespaces, and a manual approval gate for production. Use when the user asks to set up CI/CD, GitOps, or an automated validate and deploy pipeline for Kestra flows.
argument-hint: "[github|gitlab|jenkins] [flows-dir]"
compatibility: Generates pipeline files only. Needs no Kestra instance to generate; the generated pipeline needs network access to the Kestra API from the CI runner.
---

# Kestra CI/CD Skill

Generate a pipeline that runs `kestractl flows validate` on every pull or merge request and `kestractl flows deploy` on merge to a protected branch. It writes pipeline files. It does not deploy anything itself.

For interactive `kestractl` work (install, contexts, commands, failure handling), use the `operating-instances` skill. Do not copy its command reference here. For flag details run `kestractl flows deploy --help`.

## Required inputs

Ask once for what is missing, state defaults for the rest:

- CI provider: GitHub Actions (default), GitLab CI or Jenkins
- Flows directory in the repo (and a namespace files directory, if any)
- Kestra edition (OSS or EE), host and tenant per environment
- Environments (single, or dev/staging/prod) and the namespace of each
- Branch or tag that deploys to each environment
- Auth: API token (EE) or username/password (OSS), always from the CI secret store

## Workflow

1. Gather the inputs.
2. Load the reference for the provider and copy its template:
   - [`references/github-actions.md`](references/github-actions.md)
   - [`references/gitlab-ci.md`](references/gitlab-ci.md)
   - [`references/jenkins.md`](references/jenkins.md)
3. Replace every `<PLACEHOLDER>`.
4. Write `.github/workflows/kestra-cicd.yml`, `.gitlab-ci.yml` or `Jenkinsfile` plus `Jenkinsfile.deploy`.
5. Tell the user which secrets and variables to create, what each job does, and how the production gate works. State what you did not test.

If a Kestra instance is reachable, check the templates by running `kestractl flows validate` on the flows directory through `operating-instances`.

## Design rules

- Validate on PR or MR. Deploy only on push to the protected branch (or a release tag), and only after validate passes.
- One job per environment. Production is always gated: GitHub Environment with required reviewers, GitLab `when: manual`, Jenkins `input`. Remove the gate only if the user explicitly asks.
- Pin `kestractl` in the runner. In the raw templates, download the release binary from the `kestra-io/kestractl` GitHub release over HTTPS and verify it against the release `checksums.txt` before use, as the raw templates do. In the official actions, set `kestractlVersion`. Never use `latest`, never pipe a remote script to a shell.
- Credentials reach `kestractl` as `KESTRACTL_HOST`, `KESTRACTL_TENANT`, `KESTRACTL_TOKEN` (or `KESTRACTL_USERNAME` and `KESTRACTL_PASSWORD`) env vars, mapped from the CI secret store. Never write a token in the file or as a literal `--token` or `--password` argument.
- Use `--override --fail-fast` on deploy when the pipeline owns those flows. Use `namespace-sync --delete` only when the pipeline owns the whole namespace; it deletes flows, so say so and keep it behind the same gate.
- Add the label `system.readOnly: "true"` to CI-managed flows so the UI editor is disabled and the repo stays the source of truth.
- Least privilege: a token scoped to the target namespaces when the edition allows it, a separate token per environment.
- PR and MR validation runs code the author controls (the pipeline file can change in the branch). Give `validate` its own read-only credentials. Keep deploy credentials where only the protected branch and the approval gate can reach them: GitHub Environment secrets, GitLab Protected variables, for Jenkins, a separate deploy job on the protected branch outside the multibranch folder, since Jenkins cannot scope a credential to one branch.
- Serialize deploys per environment (GitHub `concurrency` with `cancel-in-progress: false`, GitLab `resource_group`, Jenkins `lock`) so out-of-order approvals cannot roll an environment back.
- No `--verbose` and no secret echo in pipeline logs.

## GitHub templates

Default to the raw `kestractl` template (checksum-verified install). The three official actions (`kestra-io/validate-flows-action-v2`, `kestra-io/deploy-flows-action-v2`, `kestra-io/deploy-namespace-files-action`) are opt-in: they install `kestractl` through an unpinned upstream installer script at runtime, so offer them only after stating that risk. If chosen, pin each to a commit SHA (they publish no tags) and set `kestractlVersion`. Both templates are in the GitHub reference.

## Security note

External sources used by the templates: the `kestra-io/kestractl` GitHub release (binary plus `checksums.txt`, verified before use). The opt-in GitHub actions are pinned by commit SHA but install `kestractl` through the upstream installer script from `main` at runtime, which is unpinned and not checksum-verified. The downloaded binary is data until its checksum matches (raw templates).

## Sources

For anything the skill does not cover, search the Kestra docs through the docs MCP server before answering from memory. Canonical links: [references/sources.md](references/sources.md).
