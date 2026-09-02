# kestra-ops operational workflow

How to run a `kestra-ops` request safely. Load this when the task is about *how* to
sequence an operation, not just which command to type.

## Standard workflow

1. Resolve and confirm the target context.
2. Run read-only discovery first.
3. Validate artifacts before any deployment.
4. Execute the requested operation with explicit flags.
5. Verify outcomes (`--wait` for run operations where needed).
6. Return a concise ops report with results and follow-up actions.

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


## Ops report format

- Context used (host, tenant, context name)
- Commands executed (grouped by read vs write)
- Results (success/failure and key IDs)
- Risks, rollback notes, and follow-up actions
