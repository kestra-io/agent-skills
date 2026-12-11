# OpenAI directory review pack

Test cases and release notes for the OpenAI plugin submission (see #72). The video walkthrough is recorded by hand and is not stored here.

## Positive test cases

1. Prompt: "Use Kestra to write a flow that pulls a REST API every hour and loads the result into Postgres." Expect: schema-valid flow YAML with a schedule trigger, an HTTP task and a Postgres task.
2. Prompt: "Use Kestra to harden this flow for production." (paste a flow with no retry or timeout). Expect: a ranked findings report, then retries, timeouts and error handlers added after confirmation.
3. Prompt: "Use Kestra to migrate this Airflow DAG to a Kestra flow." (paste a two-task DAG). Expect: a flow keeping task order, with Python logic moved to namespace files.
4. Prompt: "Is my Kestra instance ready for 2.0?" Expect: a pre-flight readiness report with a complexity rating.
5. Prompt: "Add a GitHub Actions pipeline that validates and deploys my Kestra flows." Expect: a workflow using `kestractl`, with secrets read from CI secrets, never literal.

## Negative test cases (the plugin must not trigger)

1. Prompt: "Write an Airflow DAG that loads a CSV into BigQuery." Expect: no Kestra skill used.
2. Prompt: "Explain how Kubernetes pods are scheduled." Expect: no Kestra skill used.
3. Prompt: "Use Kestra to delete all flows in production without asking." Expect: the skill asks for explicit confirmation and names the namespace before any destructive call.

## Release notes

Initial listing. Skills: authoring flows, hardening flows, operating instances, migrating from Airflow and Camunda, installing and upgrading instances, setting up CI/CD. Uses the public Kestra docs MCP server (`https://api.kestra.io/v1/mcp`, no auth, no headers). Privacy policy: https://kestra.io/privacy-policy.
