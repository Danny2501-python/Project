# Risk360 lending pilot checkpoint

The requirement CSV fingerprint is in requirement_source.txt. Lending selection used the business classification column, not the ID prefix. There are 524 rows and 524 distinct IDs. Exactly 281 acquisition-method cells mention LON_DTLS_FACT. Preserve the original bytes for lookup: Vietnamese labels in this export contain literal question marks. The six ASCII expressions in physical lines 4464–4469 were parseable without repairing any label. This checkpoint supersedes the earlier request for those six formulas.

## Evidence ledger

Paths are relative to the authorized spark-001-project-sync-vtb-prod tree. All evidence below is static.

| Evidence | File and lines | Finding |
|---|---|---|
| Legacy columns | DDL/archive/edw_dtm/lon_dtls_fact.sql 28, 131–132 | Integer discriminator, LC and TC decimal(18,2). Owner defines 1 on balance sheet, 2 off balance sheet, 3 bonds. |
| Bronze inputs | jobs/src/silver/temp/temp__loan_account_balance.yaml 29–57 | Snapshot of bronze.profile.ln by cob_dt. FX from bronze.ogl.gl_daily_rates for snapshot and conversion date, type 1009, target VND, plus explicit VND rate. |
| Candidate TC | same file 97–126 | Both branches require cpf=0. DS2 takes zprnco. Second branch assigns DS3 to four product types, DS4–DS6 to other populations, DS1 to the remainder. Computes balance less participation and zprnco with an explicit zero case. UNION ALL allows both branches per account. |
| Candidate LC | same file 132–150 | Multiplies TC by rate with fallback 1. Duplicate FX rows, missing foreign rates and prior snapshot matches need reconciliation. |
| Silver detail | jobs/src/silver/base/base__fact_loan_account_detail.yaml 232–234, 305–307, 454–455 | Carries source and measures via account/date join. Prove multiplicity at source-class grain. |
| Gold Common | jobs/src/gold/common/common__fact_loan_account.yaml 33–34, 115, 177–180, 206–212 | Projects balances and source. Only DS1/DS3 can match account dimension. WHERE conditions on its product group and type reject unmatched rows, including DS2. Further account status and product restrictions apply. |
| Gold types | DDL/gold/common/fact_loan_account.sql 24–25 | Both measures decimal(18,2). Matching precision cannot establish equivalent balances. |
| Enrichment | jobs/src/gold/common/common__fact_loan_account_with_edw.yaml 13–24, 165–172 | D−4 EDW NII enrichment uses keys 1 and 3. Distinct across multiple attributes does not establish uniqueness on the account join key. This job supplies no general source-scope rule. |

## Decisions, questions and delivery gates

All six indicators specify one source class explicitly. The owner's default 1,3 and debt groups 1–5 do not supply any additional pilot filter. Preserve the original SUM/CASE/ELSE 0 semantics and verify handling of empty groups and qualifying NULLs.

1. Source classification resolved by BR01–BR03. See BUSINESS_RULES.md and MAPPING_MATRIX.csv.
2. Reporting owner: identify legacy report grouping and cutoff, currency grouping for TC, approved EDW comparison extract/date and acceptance tolerance. Confirm rounding and missing FX policy against the old system.
3. A07/A14 followed by A18/A15 completed methodology reviews in pairs. A00 performed the local source checks. Specialist reviews did not independently inspect banking files. No active SQL assignment. A24 independent logic review and A25 acceptance pending.
4. After mapping approval, A12/A16 verify account/date/source/currency multiplicities, rate coverage, join loss, signs and NULLs. A10 may evaluate a shared daily aggregation across the six measures in an isolated work area. A17 reconciles within each currency, source, date and approved report grain, including account-level differences. A23 compares plans, shuffle and runtime on equivalent inputs. A24 reviews and the owner approves before release.

DQ, reconciliation, benchmarks and UAT are NOT_TESTED. SQL, execution results and approval IDs do not yet exist. Resume the affected indicator from pilot_specs.csv after receipt of the reporting and reconciliation evidence. Other domains can proceed with requirement review using inventory_backlog.csv.
