## Tool routing

- Select only the tools needed for the task. Reuse existing results and avoid redundant calls and duplicate compression. Do not automatically onboard tools or scan the entire repository.
- Preserve exact code, SQL, error messages, and test details during retrieval and compression. Preserve business logic unless the task explicitly calls for a change.
- Never send confidential source code, credentials, or banking data to any external service, including MCP services. Use local tools for work involving those inputs.
- Preserve existing instructions, tool configurations, and hooks. Do not install additional tools or skills or rebuild graphs during routing work. Report only essential changes.

## Graphify

Start codebase discovery with the local `graphify-out/GRAPH_REPORT.md` and `graphify query`. Use `graphify path` for dependency paths and `graphify explain` for a symbol's neighbors. For impact analysis, verify dependency direction and confirm affected callers or downstream models in source. Check extraction warnings and use targeted source searches for missing or stale graph coverage.

Use the Graphify Conda environment at `~/anaconda3/envs/graphify/bin`. When a full rebuild is explicitly requested, run `graphify extract . --code-only`, then `graphify cluster-only .` and `graphify export html`. Use `graphify update .` for incremental local updates when needed. Apply `.graphifyignore` and keep graph artifacts local.

## dbt lineage

Use Graphify first for code discovery and targeted source lookups. For dbt lineage and model impact, query the local `target/manifest.json` or `graphify-out/dbt-lineage/DBT_LINEAGE.json` by resource ID or model name. Read the lineage snapshot date and check whether the relevant model SQL has changed. Use dbt's resolved dependencies for `ref()` and `source()` and use naming conventions only as layer hints. Graphify SQL file nodes alone do not establish model dependencies.

Prefer inspecting a model's direct parents and children over scanning the repository. Keep the derived lineage artifacts separate from the native Graphify graph. Use existing local metadata for analysis.

## Serena

Use Serena for symbol search and targeted refactoring. Scope lookups to the relevant symbols and files.

## CLI output and context

- Use RTK to summarize verbose CLI output, including Git status, Git logs, and supported test results, when it preserves the details needed for the task.
- Use native commands when exact code, SQL, complete diffs, file lists, full errors, or test details are needed.
- Use Context Mode for large tool results. Keep the underlying output retrievable and pull exact excerpts when needed.
- Use TokenOp for recoverable context compression only when context pressure warrants it. Keep a way to retrieve the original details and avoid recompressing material already handled by Context Mode.

## Documentation and skills

- Use Context7 only for public library documentation. Send only public library names, versions, and generic documentation queries.
- Use dbt skills for analytics engineering work, including modeling, debugging, and validation.
- Use Caveman when the user requests concise responses, preserving essential technical details.
- Use find-skills only when the user explicitly requests skill discovery.

## Banking C360 governance

- Default to read-only discovery. Preserve existing originals, datasets, configurations and completed work in place. Follow the policies and folder mapping in `00_governance/`.
- Never execute production queries or transmit restricted banking data. Use approved local processing and synthetic inputs or explicitly authorized nonproduction testing.
- Before any permitted optimization or modification, record a Change ID and verify a timestamped backup with SHA-256. Optimize only on a separate working copy. Stop if verification fails.
- Require explicit, file- and revision-specific approval before replacing original code or applying business logic changes. Record evidence, test status and decisions in the designated areas. Report conflicting evidence or instructions and pause the affected action.
