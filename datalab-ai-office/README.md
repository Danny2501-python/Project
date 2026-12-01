# DataLab AI Office

Local orchestration control center. The initial implementation uses a deterministic Python service and SQLite. Runtime mode is DISCONNECTED until a verified Codex adapter is configured; demo data is explicitly labeled.

## Start

Requires Python 3.11+. Run `python3 -m app` from this folder. The service binds to `127.0.0.1:8765`.

## Scope

Thirty roles are registered without starting model sessions. Scheduling, workload estimates, file ownership, checkpoints, backups and audit records are deterministic. Runtime integration remains disconnected pending a verified supported App Server executable/protocol in this environment.
