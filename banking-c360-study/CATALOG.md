# Metadata and governance catalog

| Source ID | Approved input | Local locator | Revision | Status |
|---|---|---|---|---|
| SRC-01 | Core Banking metadata | Pending | Pending | Pending |
| SRC-02 | C360 project inventory | Pending | Pending | Pending |

Once accessible, record the approved handling requirements and use source IDs with sheet and cell, section and page, or record identifiers. All six priority domains are pending evidence. The table below defines the fields to collect for each deliverable. Include an evidence locator and status on every entry.

| Deliverable | Fields to collect | Primary evidence to inspect |
|---|---|---|
| Business glossary | Term ID, preferred term, definition, aliases, domain, owner | Both inputs |
| Source system inventory | System ID, name, subsystem, ownership, interface, refresh cadence, classification | Both inputs |
| Table dictionary | System ID, qualified object name, object type, description, row grain, documented constraints | SRC-01, then SRC-02 for scope |
| Column dictionary | Qualified object and column, ordinal, native type, length, precision, scale, nullable, default, code set, sensitivity | SRC-01 |
| Domain and subsystem classification | Object ID, primary domain, additional domains, subsystem, classification basis | Both inputs |
| PK/FK and ERD | Parent and child object IDs, ordered key columns, cardinality, optionality, temporal scope, validation results | SRC-01 with SRC-02 context |
| Bronze–Silver–Gold mapping | Layer, target object and column, upstream object and column, transformation, grain, load and change handling | SRC-02 and SRC-01 |
| Lineage | Upstream and downstream IDs, field or dataset scope, transformation ID, job, dependency direction | Both inputs |
| Business rules | Rule ID, scope, conditions, exceptions, effective date, owner, approval | Both inputs where explicitly documented |
| Quality and reconciliation | Check ID, rule ID, population, comparison basis, grouping, tolerance, result and exception handling | Both inputs where explicitly documented |
| BA and DE tests | Test ID, role, rule ID, scenario, input, expected result, execution evidence | Approved rules, mappings, and agreed acceptance criteria |

## Relationship validation

Record declared constraints as documented, including their enforcement status when known. Record semantic joins as candidates until reviewed. Validate uniqueness over the full proposed key, null behavior, child coverage, cardinality, history or effective-date joins, and duplicate fan-out using only approved methods and data. Carry the same status into ERD edges. Track open items with an ID, affected objects, evidence needed, and resolution.

## Proposed controls for review

| ID | Proposed control | Decisions pending |
|---|---|---|
| PQ-01 | Check key completeness and uniqueness at the agreed grain | Key scope, history handling, eligible records |
| PQ-02 | Check reference coverage from product records to their approved party or account relationship | Key and role, optionality, effective date, exception handling |
| PQ-03 | Account for rows from ingestion through acceptance and rejection | Load window, duplicates, replays, and disposition categories |
| PQ-04 | Compare monetary totals between approved control points | Currency, sign, amount basis, business date, reversals, and tolerance |

Business rules, classification assignments, joins, mappings, lineage and thresholds remain pending until evidence is available.
