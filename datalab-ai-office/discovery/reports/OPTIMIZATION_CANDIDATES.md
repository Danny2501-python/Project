# Candidates pending measurement

- jobs/src/gold/common/common__fact_loan_account.yaml lines 194 and 202 read silver.base.link_crm_product in two branches. Compare predicates, effective dates and fallback multiplicity before considering shared materialization. An execution plan is required to establish physical scans.
- jobs/src/gold/common/common__fact_loan_account_with_edw.yaml lines 14–20 select distinct across account, customer and NII values. Line 166 joins using account alone. Test uniqueness at the join grain before changing DISTINCT or proposing an aggregation. Multiple distinct rows for one account could multiply Gold rows.
- No benchmark or SQL change has been performed.
