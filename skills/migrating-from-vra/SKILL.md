---
name: migrating-from-vra
description: Assess a VMware vRA / vRO estate for a move to Kestra, then convert the workflows the assessment marks "convert" into schema-validated Kestra flows. Runs the Kestra Migration Assistant on an export to get an inventory, a recommendation per workflow and a wave plan, then hands each wave to flow authoring. Use when users want to move off vRA or vRO, size a vRO migration, or turn vRO workflows into Kestra flows.
argument-hint: "<path-to-export-folder> [output-dir]"
compatibility: Needs a shell with uv (or pipx) and git to run the Kestra Migration Assistant (https://github.com/kestra-io/migration-assistant). Flow conversion needs the Kestra docs MCP server (https://api.kestra.io/v1/mcp, declared in mcp.json and .mcp.json). No Kestra instance required to generate; one is needed to validate and deploy.
---

# Migrate a vRA / vRO estate to Kestra

Goal: a reviewed assessment of the estate, then Kestra flows for the workflows worth converting, each validated against the live schema.

The assessment tool does the first half. It reads an export, never connects to the user's systems, and writes an HTML brief with an inventory, one outcome per workflow (convert, wrapper, near-duplicate, plugin-covered library, needs owner input, manual, rebuild, retire) and a wave plan. It does not convert anything. The conversion is this skill's job.

## Name clash

The tool's command is `kestra-migrate`, the same name as the Kestra 1.3 to 2.0 flow migrator used by `upgrading-instances`. They are unrelated. Use the `vra` subcommand (`kestra-migrate vra run <folder>`) and check `kestra-migrate --help` shows `vra` before relying on it.

## Install

Pin a release tag, never `@main`, because the tool's output drives what you generate. Find the latest tag on the releases page of https://github.com/kestra-io/migration-assistant, then:

```bash
uv tool install git+https://github.com/kestra-io/migration-assistant@<tag>
```

Tell the user which tag you installed. The README of that repo is the source for options, inputs and output layout: read it rather than guessing.

## Run the assessment

The export may hold hostnames, credentials in configuration elements, and business logic. The tool sends content to a language model unless told not to, so the choice of model is the user's:

- Run `kestra-migrate vra run <folder> --no-model` first. Ask the user to check the redaction report and the sanitized copy before any run that uses an external model.
- A model run prints a call count and a cost and asks to proceed. Pass that question to the user. Do not answer it for them, and do not use `--batch` on a model run to skip it.
- Never print or paste values from the export or from `answers.yaml` into chat, commands or reports. Refer to them by file and key.

The output is `kestra-assessment/` inside the export folder. Start from `report/BRIEF.md`, it holds the same brief as the HTML.

A `--no-model` run gives the inventory, call graph, systems and plugin coverage, but no outcome per workflow and no waves: what a workflow does and whether to convert it need a model. Say so to the user, and offer a model run (with its cost) before any conversion. If they decline, stop at the assessment. `--batch` is fine with `--no-model`, since it only skips the estate questions and nothing is billed.

## Convert

Treat the brief as the plan and the export as the source of truth. For each workflow marked convert, in wave order:

- Generate the flow with `authoring-flows`, so it follows the live schema and its guardrails. Map the brief's "what each element becomes" table, and use the plugins it names.
- Validate each flow against the schema. Deploy and test only if the user has an instance and asks for it, with `operating-instances`.
- Keep behavior the same as the vRO workflow, even where it looks wrong. The brief lists defects to fix after the migration, so keep them out of the conversion.

For every other outcome, do not generate a flow silently. Wrappers, near-duplicates and plugin-covered libraries point at another workflow or plugin: say which. Needs owner input, manual, rebuild and retire go in the report with the reason the brief gives.

## Done when

- Each converted flow validates against the schema.
- A `MIGRATION.md` next to the flows lists, per workflow, its outcome, the flow file or the reason none was written, and the open questions from the brief.
- The user has been told which assessment tag ran, whether a model was used, and what was not tested.
