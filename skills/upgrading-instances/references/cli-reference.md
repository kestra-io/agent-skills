# CLI reference — kestra-migrate + kestractl

## kestra-migrate

Zero-config Go binary over **local YAML files** — no API access, no kestractl context, no network. Install: download the binary of a pinned release from https://github.com/kestra-io/kestra2-flow-migration/releases, verify its checksum, put it on the `PATH`. Never pipe a remote script into a shell.

One root command:

```bash
kestra-migrate --check ./flows/                        # triage: never writes, exit 1 if anything needs migration
kestra-migrate -o v2-flows/ ./flows/                   # migrate into v2-flows/ preserving directory structure
kestra-migrate --stay-v1-compatible -o out/ ./flows/   # only rules whose output still parses on 1.3
```

- Default output (no `-o`) is stdout; there is no in-place flag.
- Unchanged flows come back byte-identical, so re-running on migrated flows doubles as a CI gate (`--check` exit 0 = clean).
- `--stay-v1-compatible` skips the trigger-conditions rewrite, `checks.when`, `PurgeKV.behavior`, and `workerSelector` — the constructs 1.3 can't parse — and is the transition tool for in-place migrations that must keep deploying to 1.3 before cutover.

### Parsing its output (no JSON — strip ANSI first: `sed 's/\x1b\[[0-9;]*m//g'`)

**Migration mode**: migrated YAML to stdout/files; warnings to **stderr**, one per line, exit 0 even with warnings — read stderr, not the exit code:

```
⚠  <file>: <taskId> uses <type> (<reason>)
```

**`--check` mode** (all stdout): `✔ <name>` compatible · `✎ <name>` + unified diff (auto-rewrites) · indented `✗ <warning>` per manual item · `✗ <name>: <error>` parse failure · summary `⚠  N/M flows need migration` (exit 1) or `✔  All M flows are v2-compatible` (exit 0).

`✗` manual-rewrite warnings print **without a filename** and land under whatever `✔`/`✎` header preceded them — attribute warnings to files by their task IDs, never by position. The authoritative warning→file map is migration mode: run `-o` into a scratch directory and read stderr, where every warning carries its `⚠ <file>:` prefix.

### Blind spots — grep these yourself

Older `kestra-migrate` builds do not detect two hard breaks: the `json()` Pebble function (now `fromJson()`) and the `pluginDefaults:` block (fails to parse on 2.0). Release 2.6.14 rewrites `json()` and warns on `pluginDefaults`, but the pinned release you install may differ, so grep for them as a cross-check, on an absolute flows directory. Only Pebble inside `{{ … }}` and `{% … %}` counts, not `response.json()` or `json.dumps()` in Script tasks.

```bash
d=<flows-dir>
grep -rnE --include='*.yml' --include='*.yaml' '(\{\{|\{%)([^}]*[^A-Za-z0-9_.])?json\(' "$d"
grep -rnE --include='*.yml' --include='*.yaml' '^[[:space:]]*"?pluginDefaults"?[[:space:]]*:' "$d"
# expressions where json( sits on a later line than the {{ or {% (perl ships on Linux and macOS, BSD grep has no -P)
find "$d" -type f \( -name '*.yml' -o -name '*.yaml' \) -exec perl -0777 -ne 'print "$ARGV\n" if /(\{\{|\{%)(?:(?!\}\}|%\}).)*?(?<![A-Za-z0-9_.])json\(/s; close ARGV' {} +
```

A grep exit of 1 means no match, 2 means it could not scan (bad path): never read 2 as clean. The `find` line prints the files that hit and exits 0 either way, so run it only on a directory that passed that check. Confirm the directory holds at least one `.yml` or `.yaml` file first.

Also worth sweeping (silent behavior changes no tool flags): `fs.local.Delete` on directories without `recursive:`, `read(` on ION outputs followed by string operations, Flow triggers relying on `PAUSED` in default states.

## kestractl (export / validate / deploy)

Prefer the **operating-instances** skill when installed. Standalone fallback (connection through the `KESTRACTL_*` env vars set by the user, see `operating-instances`; prefix each `kestractl` call with `KESTRACTL_SKILL_SOURCE=upgrading-instances`: a plain label for kestractl's anonymous usage event, no content, opt out with `KESTRACTL_TELEMETRY_DISABLED=true`):

```bash
kestractl flows export --namespace <ns> --output-file flows.zip              # ZIP of YAML files, unzip into a dedicated empty directory, not the project root
kestractl version                                                            # (`--version` is not a flag)
kestractl flows list [namespace]                                            # inventory / export source (namespace is positional)
kestractl flows validate v2-flows/ --output json                            # server-side, needs a 2.0 endpoint
kestractl flows deploy v2-flows/ --override                                 # --fail-fast to stop on first error. Overwrites: confirm with the user first
```

**Targeting an instance:** there is no `--context` flag: every command runs against whatever `config use` last selected. With two instances live (the side-by-side scenario), v1 and v2 almost always need different credentials, so never share one exported token. Select the target **per command** and leave `config use` untouched mid-run. A validate or deploy aimed at the wrong instance is the single biggest hazard in a two-context migration. The safe way is one config file per instance, created by the user (`chmod 600`), selected per command with `--config`. Credentials stay in the file, never on the command line, and a token for one instance cannot reach another. `kestractl config add` ignores `--config` and would write `~/.kestractl/config.yaml`, so the file is written by hand.

```bash
kestractl --config ~/.kestractl/v1.yaml flows export --namespace <ns> --output-file flows.zip
kestractl --config ~/.kestractl/v2.yaml flows validate v2-flows/ --output json
```

Do not rely on an exported `KESTRACTL_TOKEN` or `KESTRACTL_USERNAME`/`KESTRACTL_PASSWORD` in the agent's shell when two instances are live: every command inherits it, including the ones aimed at the other host. Unset them first.

`validate --output json` returns per-flow `{file_path, flow_id, success, constraints[]}`; exit 1 when any flow fails but stdout stays parseable (empty stdout = auth/host error).

**Validate-failure triage:**

| Constraint message | Meaning | Action |
|---|---|---|
| "Invalid type" | removed type or missing plugin | back to the matching pattern reference |
| "must not be null" | `secret()`/variable unresolvable at validation time | usually ignorable — confirm with the user and record in the ledger |
| "reserved keyword" | flow ID clash (`pause`, `resume`, …) | kestra-migrate already appends `-flow`; check for collisions |

## kestractl (executions, 2d. Verify)

```bash
kestractl executions run <namespace> <flow> [--wait]    # --output json prepends prose; use the raw API when you need parseable JSON
```

Raw-API fallbacks (basic auth through a `chmod 600` netrc file; for an API token use an `Authorization: Bearer` header from a `chmod 600` curl config file instead of `--netrc-file`; never a literal credential; also the cure for client-model skew — `executions list` can fail against other server versions, e.g. `no value given for required property deleted` vs 2.0-SNAPSHOT):

```bash
curl --netrc-file ~/.kestra.netrc -X POST "<host>/api/v1/<tenant>/executions/<namespace>/<flow>" -H 'Content-Type: multipart/form-data' [-F <input>=<value>]
curl -g --netrc-file ~/.kestra.netrc "<host>/api/v1/<tenant>/executions/search?filters[namespace][EQUALS]=<ns>&size=50"
```

**Field gotchas** (observed against real instances):

- kestractl validates client-side with its own model, so **any operation that deserializes flows** can fail against an instance using deprecated aliases (e.g. `ENUM`): a deploy reports `API error: ENUM is not a valid Type` while the 1.3 server **accepted and stored the flow**, and `flows list` hard-fails against exactly the legacy instance being audited. After a reported deploy failure, check server state before retrying; for inventory, fall back to the raw API: `GET <host>/api/v1/<tenant>/flows/<namespace>` (counts: `GET <host>/api/v1/<tenant>/flows/search?size=1`).
- 1.3.x deploy-time validation already rejects some pre-1.3 syntax the migrate CLI has rules for (input `BOOLEAN`, `required: false` with `defaults`). Those CLI rules exist for older exports — expect them to be no-ops on flows exported from a live 1.3.
- Switching between different 2.0 builds (rc → GA → develop) over the same database trips the migration checksum guard (`Checksum mismatch for migration [2.0.01-upgrade]`) and the server refuses to start; use a fresh database or the same build.
