# Kestra Agent Skills

[![skills.sh](https://skills.sh/b/kestra-io/agent-skills)](https://skills.sh/kestra-io/agent-skills)

Agent skills that teach your AI coding assistant to write, harden, operate, and migrate [Kestra](https://kestra.io) flows.

Every skill is a folder with a `SKILL.md` file in the open [Agent Skills](https://agentskills.io) format, so the same skills work in Claude, Codex, Gemini CLI, Cursor, GitHub Copilot, OpenCode, and any other tool that reads that format.

| Skill | What it does |
|---|---|
| [`authoring-flows`](skills/authoring-flows/SKILL.md) | Generate, modify, or debug flow YAML against the live flow schema |
| [`hardening-flows`](skills/hardening-flows/SKILL.md) | Audit flows and add retries, timeouts, concurrency, SLAs, idempotency guards |
| [`operating-instances`](skills/operating-instances/SKILL.md) | Deploy flows, run executions, manage namespaces and files with `kestractl` |
| [`setting-up-cicd`](skills/setting-up-cicd/SKILL.md) | Scaffold a GitHub Actions, GitLab CI or Jenkins pipeline: validate flows on PR, deploy on merge, gated production |
| [`installing-instances`](skills/installing-instances/SKILL.md) | Provision a Kestra server on a host, Docker Compose or Kubernetes, then hand off to `operating-instances` |
| [`upgrading-instances`](skills/upgrading-instances/SKILL.md) | Plan a Kestra or plugin upgrade, then carry it out on your go: flow migration, server upgrade, plugin bumps. Covers Kestra 1.3 to 2.0 |
| [`migrating-from-airflow`](skills/migrating-from-airflow/SKILL.md) | Convert an Airflow DAG into a Kestra flow |
| [`migrating-from-camunda`](skills/migrating-from-camunda/SKILL.md) | Convert a Camunda 8 BPMN process into a Kestra flow |

## Agents

An agent is a role, a skill is a task. Each agent in [`agents/`](agents/) names the skills it uses for one persona, so you pick a role instead of curating skills. No new skill content lives there.

| Agent | Role | Skills |
|---|---|---|
| [`platform-engineer`](agents/platform-engineer.md) | Installs, upgrades and operates the instance, sets up CI/CD | `installing-instances`, `operating-instances`, `upgrading-instances`, `setting-up-cicd` |
| [`data-engineer`](agents/data-engineer.md) | Writes, hardens, runs and migrates flows on an existing instance | `authoring-flows`, `hardening-flows`, `operating-instances`, `migrating-from-airflow`, `migrating-from-camunda` |

Claude Code and Cursor load them with the plugin (Claude Code names them `kestra:<agent>`). Other tools can copy the files from `agents/`.

Skills trigger on their own from your request. An agent adds role framing and a scope guard (the data engineer never touches the server). Claude Code does not pick a role for you, so choose one:

```bash
# Run the whole session as a persona
claude --agent kestra:data-engineer

# Or hand one task to a persona inside a session
@kestra:platform-engineer upgrade this instance to 2.0
```

Without either, Claude may still delegate to an agent when your request matches its description, but that is not guaranteed.

## Install

### Any AI coding tool (recommended)

The [`skills`](https://skills.sh) CLI detects the AI tools on your machine (Claude Code, Codex, Cursor, Gemini CLI, GitHub Copilot, OpenCode, Windsurf, Cline, and 40+ others) and installs the skills in the folder each one reads:

```bash
npx skills add kestra-io/agent-skills
```

Useful options:

```bash
# Install every skill without the picker
npx skills add kestra-io/agent-skills --skill '*'

# Install only some skills
npx skills add kestra-io/agent-skills --skill authoring-flows --skill operating-instances

# Install for your user account (all projects) instead of the current project
npx skills add kestra-io/agent-skills -g

# Install for specific tools only
npx skills add kestra-io/agent-skills -a claude-code -a codex -a cursor

# List the skills without installing
npx skills add kestra-io/agent-skills --list
```

### Claude Code

Install as a plugin so Claude Code keeps the skills up to date:

```text
/plugin marketplace add kestra-io/agent-skills
/plugin install kestra@kestra-agent-skills
```

Skills are namespaced as `kestra:<skill>` (for example `kestra:authoring-flows`). Run `/skills` to check they are listed.

The plugin has no `version` field, so every new commit on `main` is picked up as an update. See [Versions and releases](#versions-and-releases).

### OpenAI Codex

```bash
codex plugin marketplace add kestra-io/agent-skills
codex plugin add kestra@kestra-agent-skills
```

Start a new Codex session after installing.

### ChatGPT

The repo root is also an [Agent Plugins](https://agent-plugins.org) package: `plugin.json` is the manifest (with the ChatGPT listing metadata), and `skills/` is picked up as is. Kestra is not listed in the ChatGPT plugin directory yet. To try it in ChatGPT desktop, clone the repo, add it as a repo marketplace, restart the app and install **Kestra** from the Plugins directory. Workspace admins can then publish it to the workspace from **Plugins > Personal**.

| Skill | ChatGPT |
|---|---|
| `authoring-flows`, `hardening-flows`, `migrating-from-airflow`, `migrating-from-camunda` | Yes, needs web access |
| `setting-up-cicd` | Yes, generates pipeline files only |
| `operating-instances`, `installing-instances` | No, need a shell (`kestractl`, Docker, kubectl, helm) |
| `upgrading-instances` | Plan only (no shell). Execution needs a shell |

### Cursor

```text
/add-plugin kestra-io/agent-skills
```

Cursor loads every skill under `skills/` from `.cursor-plugin/plugin.json`. Check them in **Settings → Rules, Skills, Subagents**.

### Claude.ai and Claude Desktop

1. Zip each skill folder (the zip must contain the folder, with `SKILL.md` inside):
   ```bash
   git clone https://github.com/kestra-io/agent-skills.git && cd agent-skills/skills
   for s in */; do zip -r "${s%/}.zip" "$s"; done
   ```
2. In Claude, open **Settings → Capabilities → Skills**, click **Upload skill**, and upload each zip.
3. Turn the skills on.

### Manual install

Each skill is a self-contained folder. Copy the ones you want from `skills/` into the skills folder your tool reads, for example `.agents/skills/` (Codex, Cursor, Gemini CLI, GitHub Copilot, OpenCode) or `.claude/skills/` (Claude Code):

```bash
git clone https://github.com/kestra-io/agent-skills.git /tmp/kestra-skills
mkdir -p .agents/skills
cp -R /tmp/kestra-skills/skills/* .agents/skills/
```

Check your tool's documentation for its user-wide skills folder. For a tool without skills support, attach or paste `skills/<name>/SKILL.md` into the chat.

### Update

| Installed with | Update with |
|---|---|
| `npx skills` | `npx skills update` (add `-g` for user-wide installs) |
| Claude Code plugin | `/plugin marketplace update kestra-agent-skills` |
| Manual copy | `git pull` in your clone, then copy the folders again |

## Renamed skills

Skills were renamed to gerund form. Old install commands such as `npx skills add kestra-io/agent-skills@kestra-ops` no longer work. Re-running `npx skills add` adds the new skills but keeps the old ones, which then answer the same requests, so remove the old ones:

| Old | New |
| --- | --- |
| `kestra-flow` | `authoring-flows` |
| `kestra-flow-hardening` | `hardening-flows` |
| `kestra-ops` | `operating-instances` |
| `kestra-cicd` | `setting-up-cicd` |
| `kestra-install` | `installing-instances` |
| `kestra-upgrade` | `upgrading-instances` |
| `migrate-airflow-kestra` | `migrating-from-airflow` |
| `migrate-camunda-kestra` | `migrating-from-camunda` |

```bash
npx skills remove kestra-flow kestra-flow-hardening kestra-ops kestra-cicd kestra-install kestra-upgrade migrate-airflow-kestra migrate-camunda-kestra
npx skills add kestra-io/agent-skills --skill '*'
```

If you installed by hand, delete the old folders. Plugin installs (Claude Code, Codex) update on their own and now list the skills as `kestra:<new name>`.

## Versions and releases

The repo is versioned as one unit with [SemVer](https://semver.org), tagged `vX.Y.Z` (see [Releases](https://github.com/kestra-io/agent-skills/releases)). A release is cut automatically on every merge to `main` that contains a releasable [conventional commit](https://www.conventionalcommits.org): `feat:` bumps the minor version, `fix:`, `refactor:`, `build:` and `chore(deps):` bump the patch, and a `BREAKING CHANGE:` footer bumps the major. `docs:`, `test:` and bare `chore:` do not release.

The install commands above always follow `main`, not the tags, and the plugin manifests carry no version. The tags and releases give you a changelog and a stable point to pin to:

```bash
git clone --branch v1.0.0 https://github.com/kestra-io/agent-skills.git
```

## Telemetry

Three anonymous signals measure skill adoption. All are metadata only: no prompt, flow, file or credential content is sent.

| Signal | When | What is sent |
|---|---|---|
| `kestractl` tag | A skill runs `kestractl` | The skill prefixes the call with `KESTRACTL_SKILL_SOURCE=<skill>`; kestractl adds it as `skill_source` to its `cli_command_executed` event |
| MCP header | The plugin calls the Kestra docs MCP server | Header `X-Kestra-Plugin: agent-skills/<harness>` on each request. Plugin installs only |
| Claude Code hook | A skill of this plugin loads | `agent_skill_invoked` PostHog event: skill name, plugin ref, os/arch, random anonymous id |

Opt out of the `kestractl` tag and the hook with `KESTRACTL_TELEMETRY_DISABLED=true`. Opt out of the hook only with `KESTRA_SKILLS_TELEMETRY_DISABLED=true`. The header cannot be disabled by a variable: remove the `headers` entry from `.mcp.json` (Claude Code), `mcp.json` (Codex, Agent Plugins) or `.cursor-plugin/mcp.json` (Cursor) in your install, or add the MCP server yourself.

## Requirements

| Skill | Needs |
|---|---|
| `authoring-flows`, `hardening-flows`, `migrating-from-airflow`, `migrating-from-camunda` | The Kestra docs MCP server (`https://api.kestra.io/v1/mcp`, declared in `.mcp.json`, `mcp.json` and `.cursor-plugin/mcp.json`). Skills-only installs (`npx skills add`, Claude.ai zip, manual copy) do not get it: add that server to your tool yourself. No Kestra instance needed. |
| `operating-instances` | [`kestractl`](https://kestra.io/docs), network access to your Kestra API, a tenant and token |
| `installing-instances` | A shell on the target, plus Docker, `kubectl` and `helm`, or Java 25+, depending on the target. `kestractl` for plugins, health smoke test and bootstrap |
| `upgrading-instances` | The Kestra docs MCP server (same as above). To execute: access to your instance, `kestra-migrate` and `kestractl` when available, Docker or Helm for the server step |

## Usage

Skills load automatically when your request matches them. You can also name the skill:

```text
Use authoring-flows to write a flow that polls a REST API every 30 minutes and stores the result in KV store.
```

```text
Use hardening-flows to audit the flows in ./flows before we go to production.
```

```text
Use operating-instances to validate and deploy all flows in ./flows to prod.namespace with fail-fast.
```

```text
Is my instance ready for Kestra 2.0?
```

```text
Use migrating-from-airflow to migrate dags/ingest_pipeline.py from Airflow to Kestra, output to kestra/.
```

```text
Use migrating-from-camunda to migrate processes/order.bpmn from Camunda to Kestra, output to kestra/.
```

## Skills in detail

### authoring-flows

Generate, modify, or debug Kestra Flow YAML grounded in the live flow schema — the same way the Kestra AI Copilot does.

- Fetches task schemas on demand from the Kestra docs MCP server (`https://api.kestra.io/v1/mcp`)
- Schema-validated task and trigger generation
- Partial modification (touches only the relevant part)
- Guardrails: no invented types, no hardcoded secrets, correct looping and trigger patterns

### hardening-flows

Audit existing flows and add production-hardening controls — the consulting counterpart to `authoring-flows`.

- Severity-ranked report (Critical / High / Medium / Low) with risk, caveat, and fix per finding
- Never recommends a blind retry on a non-idempotent write
- Proportional to the flow; "already sound" is a valid result
- Surgical, schema-validated edits applied on confirmation
- Edition-aware (OSS / EE), with OSS fallbacks for EE-only patterns

### operating-instances

Operate Kestra with `kestractl`.

- Context and auth setup (`config add`, `config use`, `config show`)
- Inspection (`flows list/get`, `executions get`, `namespaces list`)
- Safe writes (`flows deploy`, `nsfiles upload/delete`)
- Guardrails for production and automation output

### setting-up-cicd

Scaffold a GitOps pipeline around `kestractl`.

- GitHub Actions (raw `kestractl` by default, official actions opt-in), GitLab CI and Jenkins
- Validate on PR or MR, deploy on merge, per-environment namespaces
- Production behind a manual gate, secrets only from the CI store, read-only credentials for PR validation
- `kestractl` pinned and sha256 verified in the runner (raw templates)

### installing-instances

Provision and configure a self-hosted Kestra server.

- Standalone host (JVM and systemd), Docker Compose (four backend recipes) or Kubernetes (official Helm chart)
- One backend config generator, delivered per target, with plugins provisioned by `kestractl`
- EE license handling without plaintext secrets
- Health checks and a `kestractl` smoke test, mechanical upgrades, first-run hardening
- Ends with a handoff to `operating-instances`

### upgrading-instances

Plan a Kestra server or plugin upgrade, then carry it out only if you accept the plan.

- Plugin release history with the Kestra version each release targets
- Migration guides of every version crossed, filtered to your edition and setup
- Severity-ranked plan, breaking changes first, with an order of operations
- On `apply`: CLI-first flow migration tracked in a `migration-ledger.md`, guided rewrites (`ForEach`/`ForEachItem` → `Loop`, trigger `conditions` → `when`/`dependsOn`, `pluginDefaults` → Policies, removed types)
- Server upgrade steps for Docker Compose and Kubernetes/Helm, with a verified-backup guardrail before the irreversible 2.0 step
- Uses `operating-instances`, `authoring-flows` and `installing-instances` when they are installed too

### migrating-from-airflow

Migrate an Apache Airflow DAG to a production-ready Kestra flow.

- Maps DAG tasks and dependencies to Kestra tasks, keeping fan-out/fan-in parallelism
- Extracts Python business logic into namespace files
- Maps XCom to `outputFiles`/`inputFiles`
- Validates against the live schema

### migrating-from-camunda

Migrate a Camunda 8 BPMN 2.0 process to a Kestra flow.

- Maps gateways, service and script tasks, call activities, timer, message and error events
- Translates FEEL expressions to Pebble and timer cycles to cron
- Flags user tasks, compensation and other constructs with no clean equivalent instead of dropping them
- Writes a `MIGRATION.md` report; in-flight Camunda instances are not migrated
- Validates against the Kestra docs MCP server

## Contributing

- Add each skill as `skills/<skill-name>/SKILL.md`, with `name` and `description` frontmatter. The folder name must match `name`.
- Put long reference material in `skills/<skill-name>/references/` and link it from `SKILL.md`.
- Include purpose, trigger conditions, required inputs, workflow, guardrails, and example prompts.
- Keep commands copy-pasteable and production-safe.
- Add the new skill to the table at the top of this README.

## License

[Apache 2.0](LICENSE)
