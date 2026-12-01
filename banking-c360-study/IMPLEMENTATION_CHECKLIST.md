# Implementation checklist

- [x] Create project-specific instructions and this checklist before opening source content.
- [ ] Register the approved Core Banking metadata and C360 inventory with their revisions, scope, and handling instructions.
- [ ] Extract and cite glossary terms, source systems, tables, columns, domains, and subsystems.
- [ ] Record documented constraints, then document candidate PK/FK joins and produce an ERD with evidence status, cardinality, and open checks.
- [ ] Record Bronze, Silver, and Gold mappings with field-level lineage and transformation evidence.
- [ ] Capture approved business rules. Label proposed quality and reconciliation controls separately and keep undocumented thresholds pending.
- [ ] Trace BA and DE test cases to their rules, acceptance criteria, and expected results. Separate synthetic tests from source-backed verification.
- [ ] Review coverage for Customer, CIF, Loan, Deposit, Card, and Transaction. Triangulate overlapping claims and record conflicts and gaps.
- [x] Generate local synthetic fixtures and verify their intentional exceptions.
- [ ] Complete evidence and handling review before treating study artifacts as approved.
