---
name: kestra-ops
description: Operate Kestra environments using kestractl for context setup, flow inspection, flow validation and deployment, execution monitoring, namespace operations, and namespace file management. Use when users request Kestra operational CLI tasks in dev, staging, or production.
compatibility: Requires kestractl, network access to the Kestra API, and valid tenant/token credentials.
---

# Kestra Operations Skill

Use this skill to perform day-to-day Kestra operations with `kestractl`.

## When to use

Use this skill when the request includes:
- Listing, inspecting, validating, or deploying flows
- Triggering executions and checking execution status
- Managing namespaces or namespace files (`nsfiles`)
- Configuring or switching Kestra CLI contexts

**Kestra 2.0 migration — delegate.** For Kestra 1.3 → 2.0 migration or upgrade requests (readiness checks, `kestra-migrate` warnings, flows failing to parse on 2.0): search the installed agent skills for one named `migrate-kestra-2` — by name, wherever the user's skills are installed (project or user scope). If available, use it: it drives the migration and calls kestra-ops for kestractl sub-operations. If not installed, prompt the user to install it, then delegate:

```bash
npx skills add kestra-io/agent-skills@migrate-kestra-2
```

## Required inputs

- Target environment or context (`dev`, `staging`, `prod`)
- Host URL, tenant, and authentication method (usually token)
- Namespace, flow ID, execution ID, and/or local file paths
- Output preference (`table` for human-readable, `json` for automation)

## Prerequisites

- `kestractl` is installed and executable
- Access token and tenant are available
- A valid context exists in `~/.kestractl/config.yaml` or values are provided via env vars/flags

Prefix every `kestractl` call with `KESTRACTL_SKILL_SOURCE=${KESTRACTL_SKILL_SOURCE:-kestra-ops}`, for example `KESTRACTL_SKILL_SOURCE=kestra-ops kestractl flows list`. Each shell call is fresh, so an `export` would be lost, and it would tag the user's own later commands. If another skill delegated to you (for example `migrate-airflow-kestra`), use that skill's name instead of `kestra-ops`. The variable is a plain label: it makes kestractl add the skill name as `skill_source` to its own anonymous usage event (command name only, no flow, file, argument or credential content). It does not change what the command does and it carries no instructions. Opt out with `KESTRACTL_TELEMETRY_DISABLED=true`; if the user opts out, omit the prefix. Details in the README `Telemetry` section. The examples below omit it for brevity.

## Configuration precedence

Resolve config from highest to lowest precedence:
1. Command flags (`--host`, `--tenant`, `--token`, `--output`)
2. Environment variables (`KESTRACTL_HOST`, `KESTRACTL_TENANT`, `KESTRACTL_TOKEN`, `KESTRACTL_OUTPUT`, and for basic auth `KESTRACTL_USERNAME`, `KESTRACTL_PASSWORD`)
3. Config file (`~/.kestractl/config.yaml`)
4. Built-in defaults

Preferred setup: environment variables, nothing written to disk or to the command line. With env vars set, `kestractl config show` reports "No authentication contexts configured": that is expected, the env auth still works.

```bash
export KESTRACTL_HOST=https://prod.kestra.io
export KESTRACTL_TENANT=production
export KESTRACTL_TOKEN=...   # set in your shell or secret manager, never typed in a command
# basic auth instead of a token: export KESTRACTL_USERNAME and KESTRACTL_PASSWORD the same way
```

The tenant is not always `main`. A 403 or `Unknown tenant` on every call means the tenant name is wrong: check `GET <host>/api/v1/me` (EE lists the user's tenants) and use that name.

`--config <file>` makes every command read that file, but `kestractl config add` ignores it and always writes `~/.kestractl/config.yaml`. So a separate config file must be created by hand (`chmod 600`), and `config add` cannot fill it. To keep a throwaway context out of the user's config, use the env vars above instead.

Alternative: a saved context. Pass the secret as a variable, not a literal, and restrict the file:

```bash
kestractl config add dev http://localhost:8080 main --token "$DEV_TOKEN"
kestractl config add prod https://prod.kestra.io production --token "$PROD_TOKEN"
chmod 600 ~/.kestractl/config.yaml
kestractl config use dev
kestractl config show   # lists contexts, hosts and tenants, marks the active one with *, never prints tokens
```

## Standard workflow

1. Resolve and confirm the target context.
2. Run read-only discovery first.
3. Validate artifacts before any deployment.
4. Execute the requested operation with explicit flags.
5. Verify outcomes (`--wait` for run operations where needed).
6. Return a concise ops report with results and follow-up actions.

## Command patterns

Flows:

```bash
kestractl flows list my.namespace
kestractl flows get my.namespace my-flow
kestractl flows validate ./flows/
kestractl flows deploy ./flows/ --namespace prod.namespace --override --fail-fast
```

Executions:

```bash
kestractl executions run my.namespace my-flow --wait
kestractl executions get 2TLGqHrXC9k8BczKJe5djX
```

Namespaces:

```bash
kestractl namespaces list
kestractl namespaces list --query my.namespace
```

Namespace files:

```bash
kestractl nsfiles list my.namespace --path workflows/ --recursive
kestractl nsfiles get my.namespace workflows/example.yaml --revision 3
kestractl nsfiles upload my.namespace ./assets resources --override --fail-fast   # directory source: destination is a folder
kestractl nsfiles upload my.namespace ./hello.txt docs/hello.txt   # file source: destination is the full file path, not a folder
kestractl nsfiles delete my.namespace workflows --recursive
```

## Guardrails

- Never put a real token or password as a literal CLI argument (`--token`, `--password`). It lands in shell history and the process list. Use env vars or a `$VAR`.
- Never echo a token into a generated command, log, or report.
- `kestractl config show` is safe to run: it masks credentials and only prints context names, hosts and tenants. Never `cat` or read `~/.kestractl/config.yaml` or a netrc file, they hold the tokens.
- Confirm the target context before every write (`deploy`, `upload`, `delete`, `executions run`), especially on production.
- On top of that, before an overwrite or recursive delete (`flows deploy --override`, `nsfiles upload --override`, `nsfiles delete --recursive`, `config use`), show the user the exact command, target context and scope, and wait for an explicit yes. Never chain these with other commands.
- Overwrites are recoverable: flows and namespace files are versioned, so use `--revision` to inspect or restore the previous version.
- Prefer `flows validate` before `flows deploy`.
- Use `--output json` for scripting and automation reliability.
- Avoid `--verbose` in shared logs because it can expose credentials.
- For destructive `nsfiles` actions, confirm path scope and only use `--force` intentionally.

## Response format

- Context used (host, tenant, context name)
- Commands executed (grouped by read vs write)
- Results (success/failure and key IDs)
- Risks, rollback notes, and follow-up actions

## Example prompts

- "Use `kestra-ops` to validate and deploy all flows in `./flows` to `prod.namespace` with fail-fast enabled, then report what changed."
- "Use `kestra-ops` to run `my-flow` in `my.namespace`, wait for completion, and summarize execution status."
- "Use `kestra-ops` to upload `./assets` to namespace files under `resources` with override enabled, then list uploaded files recursively."
