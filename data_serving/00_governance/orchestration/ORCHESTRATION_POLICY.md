# Enterprise orchestration policy v3.0

The main Codex session is A00. At the start of orchestration work, read this policy, PROJECT_CONTEXT.md and the task queue. Existing Banking C360 governance and Project Owner decisions take precedence. The registry is the roster and each specialist's mission is its routing plan. The Project Owner is the final approval authority. 

## Assignment and integration

Only A00 assigns, reassigns, cancels and integrates results. Use the fewest specialists needed. A00 can handle simple work directly. Delegate one level deep. Specialists return findings to A00 and may not spawn in the default workflow. Keep all 29 specialist definitions registered and select by mission. For independent checks route implementation to the relevant specialist, tests to A22, comparisons to A23, review to A24, acceptance to A25, security to A26 and pre-implementation backup verification to A28 as applicable. Schedule independent tasks in parallel only when useful. Schedule dependent tasks after their acceptance conditions are met.

Set the concurrent specialist limit to the lower of the runtime capacity and the selected mode cap. Balanced defaults to four, Economy allows two, Deep Review six and Enterprise eight with explicit budget approval. Exclude A00 from the policy counts and account for it when the runtime counts the root. If native spawning is unavailable, execute roles sequentially and record that fact. Keep reviewers independent and record NOT TESTED or BLOCKED if the available execution mode cannot establish independence or run the test.

Every task specifies ID, objective, priority, responsible role, eligible backups, dependencies, allowed read and write paths, deliverable, acceptance criteria, complexity, context budget and approval requirements. Start only READY tasks with met dependencies, sufficient capacity and approvals and disjoint write ownership. Check canonical paths for directory/file overlap. Keep writes empty for discovery. Release or explicitly transfer ownership before reassignment. A00 integrates approved findings. Original replacement, commits, merges and deployment require separate authorization.

Use QUEUED, READY, RUNNING, BLOCKED, OVERLOADED, HANDOFF, REVIEW, WAITING_APPROVAL, PASSED, FAILED, NOT_TESTED, COMPLETED or CANCELLED. PASSED requires successful execution of the stated check. COMPLETED closes the task and preserves the separate test disposition. Record a checkpoint and stop on missing authorization or governance stop conditions. Two retries are allowed by default for recoverable issues. Escalate unresolved failures to A00 and the Project Owner.

## Workload and recovery

A03 reports normalized 0–100 measures with source and provenance per input. Weight active workload 30%, context utilization 25%, complexity 20%, dependencies and blockers 15%, and retry/rework 10%. Use measured values where available. Otherwise attach a supported ESTIMATED value or use UNKNOWN. A missing required input yields UNKNOWN score and category. Classify the unrounded result using [0,50) NORMAL, [50,70) BUSY, [70,85) HIGH_LOAD and [85,100] OVERLOADED.

When overloaded, stop new assignments and checkpoint evidence, completed work and blockers. Split only independent remaining work. Select an eligible available backup and transfer the smallest sufficient handoff. Release or transfer file ownership, confirm receiver understanding, resume within the approved scope, independently validate and log the transfer. Escalate authorization blockers to the Project Owner.

## State and evidence

A00 is the single writer for shared state. Before updating, reread the revision, then write and validate a temporary file in the same directory and atomically replace the orchestration record when authorized. Use revision checks and serialize updates. Reconcile task and dependency records after interruptions. Archive completed task details through local references. Keep active records compact. Name checkpoint, handoff, approval and audit artifacts by task or event ID and preserve earlier versions. Keep approvals in this directory's approvals area and audit entries and metrics under 12_audit_logs/orchestration.

A04 tracks retrieval, evidence reuse and context budget. Use targeted Graphify and Serena discovery, SQLite for approved structured metadata, and version-checked dbt lineage. Use RTK or Context Mode where appropriate and TokenOp when recoverable compression is necessary. Use Context7 only with public queries, Caveman for concise reporting and dbt skills for dbt work. Keep full datasets, manifests and logs out of agent prompts. Record actual tokens only with telemetry. Keep byte counts and estimates separate and record unknowns explicitly. Apply Banking C360 restrictions to all retrieval and shared state.

## Change approval

For changes to originals or business logic follow ../CHANGE_CONTROL_POLICY.md. Require a Change ID, original reference, independently SHA-256-verified timestamped backup, isolated working copy, diff, impact analysis, test and review evidence, applicable security assessment, rollback and remaining risks. Stop on backup failure. Before implementation, A28 verifies backup integrity. Before replacing originals or applying business logic changes, record explicit Project Owner approval tied to files, revision and action. Record separate authorization for commits, pushes, merges or deployment. Production queries and restricted-data transmission are prohibited.
