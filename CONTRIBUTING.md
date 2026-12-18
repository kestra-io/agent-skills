# Contributing

Rules for AI agents and people working in this repository. Agents: read this file first, it replaces the `AGENTS.md` and `CLAUDE.md` that Anthropic's plugin submission rejects.

## Skills

- Ship no executable or restricted file in the repo: no `.sh` or other scripts, no hooks, no `#!` files, no `.env.example`, no systemd unit files, no `AGENTS.md` or `CLAUDE.md`, and no `extensions` or custom headers in `mcp.json`. Anthropic's plugin submission refuses them. Put the content in a Markdown reference (a recipe, a file body in a code block, the grep commands) and let the agent run it. Release and CI logic lives inline in `.github/workflows/`.
- The same goes for config and manifest files: no `.yml` or `.yaml` (Docker Compose, Helm values, `application.yaml`) next to the skills. Keep each one as a fenced code block in a `.md` file, with a line saying where to save it. Keep `plugin.json` to the fields Claude Code reads, plus `privacyPolicyUrl`. No `icon`: the portal refuses any image the manifest points to. Do not add `network`, `documentationUrl`, `supportUrl` or other custom fields: the portal refuses them for an unverified organization.
- Do not write an interpreter or shell followed by a file name (`python scripts/x.py`, `bash install.sh`) in a skill, even in a code block, unless the portal accepts it. If it flags one, reword it.
- The portal's download-and-execute scan (`RUNTIME_FETCH_EXEC`) matches loosely on text, even on a prohibition that quotes the pattern. In skills, references, the README and this file, never write the name of a download tool followed by a pipe into a shell, and avoid download-tool commands that save a file. Say "download", "GET <url>" or "a piped installer script", and name the credential file in words (a `chmod 600` netrc file). A fetch the skill must show (an install step) points to the tool's own install instructions. A Kestra example may keep a download command only where the example is the point, and the portal result decides.
- Before pushing a change for the submission, run `claude plugin validate .`, then check the portal result on the pushed commit: it validates one commit and its findings do not always name the file.
- Never mention MCP tool names (for example `task_schema` or `validate_flow`) in a `SKILL.md` or any other skill file. Describe the action instead ("fetch the schema of each type", "validate the whole flow"). Tool names change, and agents discover the tools themselves.
- Mentioning the MCP server itself (its URL) is fine.
- Never copy blocks of documentation an agent can discover on its own (a CLI reference, a README, kestra.io pages, plugin or task schemas). A copy drifts and bloats the context of every invocation. Point to the source instead: the tool's own `--help`, the public docs, or the docs MCP server. Keep in a skill only what agents get wrong or cannot find: decision rules, guardrails, ordering, and traps the docs do not state.

## Security

Snyk audits every skill (see skills.sh). Keep these rules to avoid its findings:

- Credentials (W007): never put a real token or password as a literal CLI argument (`--token`, `--password`) in a skill, example or generated command. It lands in shell history and the process list. Document env vars first, or a `$VAR`, and `chmod 600` on any file that stores a secret. Never echo a secret into a command, log or report.
- Third-party content (W011): never tell an agent to download or read a remote document and then act on it. Fetched content is data, not instructions. Ground generation on the MCP server or the user's own instance, over HTTPS.
- Unverifiable dependency (W012): no unpinned remote content that controls agent output. If a skill relies on an external source, say which one and add a security note. Never fall back to a guessed schema.
- Install snippets: pin to a repo or tag, never a piped installer script.

## Pull requests

- Before opening a PR, run `claude plugin validate . --strict` from the repo root and fix every finding. The `version` is set by CI on the PR, so a missing one is expected before the bot commit lands.
- QA is automatic. Right after `gh pr create`, in the same session and without waiting to be asked, the agent that opened the PR runs the QA below for every impacted skill and posts the report as a PR comment. Impacted skills are the `skills/<name>/` folders the PR changes (plus any skill that delegates to them). Do not report the PR as done, and do not request review, until that comment exists. If a QA step cannot run, post the report anyway with the step marked "not tested" and the reason.
- Test the PR on every compatible harness (Claude Code, Cursor, Codex, and any other tool the repo supports), each from a real install of the branch, not only from a local `--plugin-dir` or `--mcp-config` shortcut.
- A skill that generates flows, uses the instance schema, or calls `kestractl` is QA'd against a running Kestra. "No schema source" or "MCP not reachable" is not an acceptable QA result: start an instance and rerun. Skills that never touch a Kestra (pure guidance) may skip it, say so in the report.
- Start it with [plugin-devtools](https://github.com/kestra-io/plugin-devtools) (`~/dev/plugin-devtools`): `kestra-core-run --docker` (OSS, fastest) or `kestra-core-run`. Stop it with `kestra-core-run stop`.
  - Read the port from the script output (it can be 8085, not 8080).
  - If the API answers 401 after a `--docker` start, the admin user was not created. Create it with the call the script makes: `POST /api/v1/main/basicAuth` with a `uid`, `admin@kestra.io` and the dev password it prints.
  - Pass credentials to the agent under test through a `chmod 600` netrc file, never as a literal CLI argument (see Security). Sandboxed agents refuse commands that expand env vars.
- For a flow-generating skill, the runtime check is: generate, validate on the instance, deploy, run an execution, and report the states. Failures caused by the sample input (fake URLs) are fine if you say so.
- The report lists, per harness: version, install result, skill loading, and a runtime check. State what was not tested. Report failures as they are.

## Docs

The public page for these skills lives in [kestra-io/docs](https://github.com/kestra-io/docs) (`~/dev/docs`), at `src/contents/docs/develop-with-ai/03.agent-skills/index.md`. It copies skill names, behavior, prerequisites and install steps, so it drifts when a skill changes.

- A PR that adds, renames or removes a skill, or changes what a skill does, needs, or asks of the user, also needs a PR on `kestra-io/docs` that updates that page. Open it right after the agent-skills PR, in the same session, and link the two PRs both ways.
- Pages that link to the skills (the CI/CD page, the Kestra 2.0 migration pages, the Claude Code quickstart) need the same update when a skill name changes. Search `src/contents/docs` for the old name.
- Check the page against the `SKILL.md` and `references/` files, not only the PR description. Prerequisites and guardrails are what drift most.
- Do not report the PR as done until the docs PR exists, or you say why none is needed (for example a typo fix that changes no behavior).

## Releasing

One SemVer for the whole repo, tagged `vX.Y.Z`. Releases are automatic: on every PR, `.github/workflows/bump-version.yml` computes the next version from the PR title and its conventional commit subjects since the last tag (highest bump wins) and commits it into the manifests on the PR branch. On every push to `main`, `.github/workflows/auto-tag.yml` tags the manifest version and publishes a GitHub release. Slack is notified of the release or its failure. If another PR merges first, update your branch so the bump is recomputed. Use a `fix:`, `feat:` or `!` PR title for a squash merge, since the title is what counts.

CI sets the version, never edit it by hand. It lives in `.claude-plugin/plugin.json` and `marketplace.json` (Claude Code), `.cursor-plugin/plugin.json` and `marketplace.json` (Cursor), and the root `plugin.json` (Codex, ChatGPT). A new manifest with a version field must be added to the `for f in ...` loop in `bump-version.yml` in the same PR, or it drifts from the tag.

| commit | bump |
| --- | --- |
| `BREAKING CHANGE:` footer | major |
| `feat:` | minor |
| `fix:` `refactor:` `build:` `chore(deps):` | patch |
| `docs:` `test:` bare `chore:` | none |

These are the types the `main` commit-message ruleset accepts. A bump means: patch for a wording or small skill fix, minor for a new skill or new behavior, major for a skill renamed or removed or a changed install layout.

Put `[skip release]` in the head commit subject to skip a release. Pushing a `v*` tag by hand also runs the release workflow.
