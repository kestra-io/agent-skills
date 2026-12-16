# Agent instructions

## Versions

One SemVer for the whole repo. CI sets it, you do not edit it by hand: `.github/workflows/bump-version.yml` writes the next version into every manifest on the PR branch, and `.github/workflows/auto-tag.yml` tags it on merge.

Manifests that carry the version:

- `.claude-plugin/plugin.json` (Claude Code) and `.claude-plugin/marketplace.json` (`plugins[].version`)
- `.cursor-plugin/plugin.json` and `.cursor-plugin/marketplace.json` (`plugins[].version`) (Cursor)
- `plugin.json` at the root (Codex and ChatGPT)

When you add a harness or any new manifest with a version field, add its path to the `for f in ...` loop in `bump-version.yml` in the same PR, so it never drifts from the tag. Keep the PR title a conventional commit (`fix:`, `feat:`, `!`): the title decides the bump on a squash merge.
