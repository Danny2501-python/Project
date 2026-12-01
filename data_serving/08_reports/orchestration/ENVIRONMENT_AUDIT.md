# Orchestration environment audit

## Scope and evidence

Read-only bootstrap audit of the current workspace. The root AGENTS.md, its home-level counterpart and RTK include, and the Banking C360 governance, testing and change-control policies were inspected. Workspace path, numbered governance areas and the existing dbt layout match the approved scope. Existing worktree changes were already present. No governance conflict was found. Version claims below describe the current session or locally observed artifacts.

| Item | Finding | Evidence |
| --- | --- | --- |
| Codex | VERIFIED runtime reports 0.172.0. Standalone executable was unavailable on PATH, so an independent CLI invocation is NOT TESTED. | CODEX_VERSION environment variable and executable lookup |
| Native multi-agent | VERIFIED two native thread launches and handoff. Current runtime advertises four total slots. Use a conservative cap of three specialists here with A00 occupying a slot. | Runtime tooling and synthetic smoke test |
| Native config | DOCUMENTED standalone .codex/agents TOML with name, description and developer_instructions. Live CLI discovery is NOT TESTED. | [OpenAI subagents guide](https://learn.chatgpt.com/docs/agent-configuration/subagents) |
| MCP and hooks | VERIFIED global configuration declares Graphify, Context Mode and Serena. Global hooks list SessionStart, UserPromptSubmit, PreToolUse and PostToolUse. Context7 is exposed by this session. | Global config section names, hook event keys and current tool catalog |
| Graphify and Serena | VERIFIED local executable paths present. Graphify report exists. No graph rebuild or symbol scan was needed. | Project Graphify report, Conda graphify executable and local Serena executable |
| Context Mode | VERIFIED context resume callable. | Session resume result |
| RTK | VERIFIED instructions present. Command lookup and existing wrapper invocation could not resolve the executable. | Home RTK include and shell lookup |
| TokenOp | VERIFIED token-budget skill and TokenOp script path inspected. Compression was unnecessary. | Existing token-budget skill |
| Caveman | VERIFIED installed skill. | Existing Caveman SKILL.md |
| dbt | VERIFIED analytics engineering skill and local dbt executable present. No database was contacted. | Project skill and virtual environment executable |
| Local metadata and lineage | VERIFIED graph report, dictionary and lineage artifacts present. Lineage file dated 2026-11-30 identifies its manifest as generated 2026-09-28. Model-level freshness was outside bootstrap scope. | graphify-out/dbt-lineage and target/manifest.json |

## Assumptions, risks and limitations

Central state and file ownership are procedural controls managed by A00. The runtime sandbox applies separately. Tool presence does not establish authorization to process restricted data. A standalone CLI and custom-agent discovery were not executed in this environment.

## Test status and next actions

The native synthetic role workflow passed. Business and database tests are NOT TESTED. For a future CLI session, verify discovery of a single custom definition using approved synthetic input before relying on custom role loading. No existing files were modified, and no backup was created because the bootstrap created new orchestration files and performed no optimization.
