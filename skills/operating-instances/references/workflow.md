# operating-instances operational workflow

How to run an `operating-instances` request safely. Load this when the task is about *how* to
sequence and decide an operation, not just which command to type, command
signatures come from `kestractl <group> <command> --help` (see Command discovery in `SKILL.md`).

## Standard workflow

1. Confirm `kestractl` is present and meets the minimum version, run
   [`../scripts/ensure-kestractl.sh`](../scripts/ensure-kestractl.sh) (dry-run;
   installs only with `--install`). Note the resolved version for the report.
2. Resolve and confirm the target context (host, tenant, context name) and the
   **Kestra edition** (OSS / EE), see Edition awareness below.
3. Run read-only discovery first (`list` / `get` / `search*`).
4. Validate artifacts before any write (`flows validate`, `dashboards validate`,
   `test-suites validate`).
5. Execute the requested operation with explicit flags, never rely on defaults for
   `--namespace`, `--override`, `--fail-fast`.
6. Verify outcomes: `--wait` / `executions watch` for runs, a follow-up `get` /
   `list` for writes.
7. Return a concise ops report (see Ops report format).

## Edition awareness

The user states the edition up front (it is a required input). Do not probe for it.

- **EE-only command groups:** `dashboards`, `apps`, `assets`, `test-suites`, `users`,
  `groups`, `roles`, `service-accounts`, `bindings`, `invitations`, `policies`,
  `reusable-inputs`, `tenants`, and the
  `blueprints flow` / `blueprints custom` subcommands. Everything else is OSS.
- If the request needs an EE-only group and the edition is OSS (or unknown):
  **stop and say so**, name the group, state that it requires EE, and offer the
  closest OSS alternative if one exists. Do not run the command "to see if it works".
- If the edition is unknown and the request is OSS-only, proceed and note the
  assumption in the report.
- An EE command run against OSS returns an authorization/edition error, handle it
  per the failure-handling section, do not retry.

## Per-group decision notes

**flows**, Discovery: `list`, `get`, `dependencies`, `namespace-dependencies`.
Always `flows validate` before `flows deploy`. `deploy` of a directory is a bulk
write: set `--namespace` explicitly, use `--override` only when replacing is
intended, `--fail-fast` to stop on first error. Before any destructive change to a
live flow (`delete`, `namespace-sync --delete`, `bulk-update`), check `flows
revisions` so a rollback target is known; `delete-revisions` is irreversible.
`namespace-sync ... --delete` removes flows absent from the file, confirm the file
is complete first.

**executions**, `run` starts a write (the flow does whatever it does). Use `--wait`
(or `executions watch`, which exits non-zero on failure) when the caller needs the
result inline and the flow is short/bounded; use fire-and-poll (`run`, then
`executions get <id>`) for long-running flows or when you only need the execution
ID. State-control verbs (`kill`, `pause`, `resume`, `restart`, `replay`,
`force-run`, `change-status`) act on live executions, confirm the target ID and
current state first. `delete-by-query --delete-logs --delete-storage` is
destructive and wide, always dry-run the matching `executions list` with the same
filters first and report the count.

**triggers**, Discovery: `list`, `search-for-flow`. `enable` / `disable` /
`update --disabled` change scheduling behavior on a live flow, confirm before prod.
`unlock` clears a stuck lock (safe, but note why it was locked). Backfills
(`create-backfill`, `*-backfill-by-query`) can enqueue a large number of
executions, confirm the `--start` / `--end` window and expected volume before
running.

**kv**, `list` / `get` are safe. `set` takes `<namespace> <type> <key> <value>` (type first); pass secret values from a variable or file, never inline. `set` overwrites silently; `update` fails if the
key is absent (use it when you mean "must already exist"). `delete` is immediate
with no revision history. Namespace KV values may be read by running flows, treat
prod writes as production changes.

**nsfiles**, `list` / `get` are safe. `upload` of a directory nests the source
dir name under the destination unless `--no-root` is passed. With a file source the destination is the full file path, not a folder.
`delete --recursive` removes a whole subtree; confirm the path scope and prefer a
prior `list --recursive` to show exactly what will go. `--force` only to ignore
missing targets, never as a reflex.

**blueprints**, `community search` / `community get` / `community source` are
read-only and OSS, safe for discovery and for pulling a starting flow YAML.
`blueprints flow` / `blueprints custom` are EE.

**plugins**, Offline plugin-JAR download for self-hosted deployments; does not
touch the running instance. Read-mostly and safe.

**mcp-servers**, `list` / `get` / `tools` are safe. `enable` / `disable` / `delete` change what MCP clients can reach, confirm before prod. The `default` server cannot be deleted.

**workers**, `registration-tokens generate` runs offline, no instance required.
Safe.

## Cross-cutting decision rules

- **`--output json` for anything you parse or report on.** Reserve `table` for
  output shown directly to a human with no further processing. Never screen-scrape
  `table`.
- **Prefer `*-by-query` / `*-bulk` over a scripted loop** of single-item commands
  (`delete-by-query`, `disable-by-query`, `set-labels-by-query`, `*-bulk`, ...):
  one atomic server-side operation, one result to report. Before running a
  `*-by-query` **write**, run the matching read (`list` with the same `--namespace`
  / `--filter`) and report how many items match.
- **`--wait` vs. poll:** `--wait` / `watch` for short bounded runs where the result
  is needed now; `run` + later `executions get` for long or fire-and-forget runs.
- **Revision-awareness:** inspect `flows revisions` before deleting or force-syncing
  a live flow; `delete-revisions` is irreversible.
- **Explicit flags always:** `--namespace`, `--override`, `--fail-fast`, `--yes`
  are never assumed, pass them deliberately or not at all.

## Failure handling

`kestractl` exits `1` for **any** command error (Cobra `RunE` → `os.Exit(1)`) and
writes a message to stderr. There are no per-class exit codes, **classify by the
stderr message, not the exit code.** A non-zero exit from `flows validate` or
`executions watch` is a *result* signal (the flow is invalid / the execution
failed), not a CLI malfunction, treat those per their rows below.

| Class | Signal | What to do |
|-------|--------|-----------|
| **Auth** | `401`, `Authentication required`, `unauthorized`, `invalid token`, `authentication failed` | Stop. Surface it and prompt for re-auth (new token, or `config add`/`config use`). **Never retry a write with the same credentials.** |
| **Tenant / permission** | `403`, `Access denied`, `Unknown tenant` on every call | Likely a wrong tenant name (it is not always `main`; EE instances often use `default`). On EE try `kestractl tenants list` (needs instance-owner rights) to see the tenants. If the user has exactly one tenant and the operation is read-only, use it and say so in the report. Otherwise ask the user, do not guess. If the tenant is right, it is a permission problem: report it, do not retry. |
| **Connectivity** | `connection refused`, `no such host`, `i/o timeout`, `context deadline exceeded`, TLS errors | Stop and report the host that failed. **Do not** silently retry against another configured context, confirm the target with the user first. |
| **Validation** | `flows validate` (or `dashboards validate` / `test-suites validate`) exits non-zero | Expected outcome, not a recoverable error. Surface the reported detail (constraint / line) and **do not proceed to `deploy`**. |
| **Partial / bulk** | `deploy ./dir/`, `nsfiles upload ./dir`, `*-by-query`, `*-bulk` exits non-zero | Some items may have succeeded. Re-list or parse the JSON output and report **which items succeeded and which failed**, item by item, never a single pass/fail. Do not assume `--fail-fast` was set (without it, later items still ran). |
| **Not found / conflict** | `404`, `not found`, `already exists` | Report as-is. For `already exists` on a write, ask before re-running with `--override`. |

**Never auto-retry a write** (`deploy`, `run`, `upload`, `delete`, `set`,
`enable`/`disable`, `*-by-query`, `*-bulk`, `namespace-sync`) after a failure -
the partial state is unknown. Read-only retries (`list`, `get`, `search*`) are
fine, e.g. one retry on a transient connectivity blip.

## Guardrails

- Never put a real token or password as a literal CLI argument (`--token`, `--password`). It lands in shell history and the process list. Use env vars (`KESTRACTL_TOKEN`) or a `$VAR`.
- Never echo a token into a generated command, log, or report.
- `kestractl config show` is safe to run: it masks credentials and only prints context names, hosts and tenants. Never `cat` or read `~/.kestractl/config.yaml` or a netrc file, they hold the tokens.
- Confirm the target context before every write (`deploy`, `run`, `upload`, `delete`, `set`, `enable` / `disable`, `*-by-query`, `*-bulk`, `namespace-sync`), especially on production.
- Before an overwrite or recursive delete (`flows deploy --override`, `nsfiles upload --override`, `nsfiles delete --recursive`, `config use`), show the user the exact command, target context and scope, and wait for an explicit yes. Never chain these with other commands.
- Overwrites are recoverable: flows and namespace files are versioned, so use `--revision` to inspect or restore the previous version.
- Validate before deploy (`flows validate`, `dashboards validate`, `test-suites validate`).
- `--output json` for anything parsed or reported; `table` only for direct display.
- Never `--verbose` in shared logs, it prints credentials in HTTP requests.
- Destructive actions (`delete`, `delete-revisions`, `delete-by-query`, `nsfiles delete --recursive`, `namespace-sync --delete`): confirm scope, show the matching read first, use `--force` / `--yes` only intentionally.
- Never auto-run an EE command against an OSS instance to test edition.
- Prefer env vars or the config file over credential flags on the command line: `KESTRACTL_TOKEN` over `--token`, `KESTRACTL_USERNAME` / `KESTRACTL_PASSWORD` over `--password` (both land in shell history and the process list).

## Ops report format

- Context used (host, tenant, context name, edition, kestractl version)
- Commands executed (grouped by read vs write)
- Results (success / failure and key IDs; for bulk ops, counts per outcome)
- Failures, if any: the class (auth / connectivity / validation / partial / …), the
  stderr detail, and, for bulk ops, the per-item success/failure list
- Risks, rollback notes, and follow-up actions
