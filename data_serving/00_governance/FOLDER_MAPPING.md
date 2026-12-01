# Folder inventory and mapping

This plan was prepared from a local directory and configuration-path inventory before creating the framework. All existing paths are retained in place. The numbered areas were absent at inspection. Nothing is scheduled for migration.

| New area | Intended contents | Existing paths retained in place |
| --- | --- | --- |
| 00_governance | Policies, approval records and change requests | `AGENTS.md`, `CLAUDE.md`, `README.md` |
| 01_source_documents | Immutable source evidence | Existing source files and documents at their current paths |
| 02_metadata | Extracted and normalized metadata | Source definitions under `models/` and generated metadata in `target/` |
| 03_business_logic | Documented, approved rules with evidence references | Current rules embedded in existing SQL and other code |
| 04_original_code | Immutable baseline copies for approved changes | `models/`, `macros/`, `snapshots/`, `queries/`, `git_sync.py` and existing executable files |
| 05_working_code | Isolated per-change working copies and diffs | Existing implementation stays at current paths |
| 06_testing | Templates, new test implementations and run evidence | `tests/` and existing model-level tests |
| 07_architecture | ERDs, lineage and impact analysis | `graphify-out/` and dbt artifacts in `target/` |
| 08_reports | Non-executable analytical reports | `analyses/` and existing completed reports |
| 09_backups | Versioned, SHA-256-verified backups | Existing copies and Git history at their current locations |
| 10_synthetic_data | Explicitly classified synthetic fixtures | All existing seeds, datasets and fixtures, including `seeds/` and the root CSV |
| 11_knowledge_base | Approved local retrieval indexes | Existing graph and tool state at current paths |
| 12_audit_logs | Append-only governance, approval and execution events | Existing runtime logs in `logs/` |

Repository, editor, environment, tool and workflow configuration, including dot directories, `dbt_project.yml` and `profiles.yml`, stays in place. The existing dbt configuration points to `models/`, `analyses/`, `tests/`, `seeds/`, `macros/` and `snapshots/`. The new templates and working areas are outside those paths. Seed and fixture contents were not inspected or classified. The working tree already contained modified and untracked files at inspection.

### Controls and limitations

The numbered areas are procedural boundaries. Existing originals are protected in place, and new originals are write-once under the governance policy. No filesystem permissions, hooks, or security configuration are changed by this setup. Storage-enforced immutability would require separate authorization.
