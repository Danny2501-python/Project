# Pilot reporting knowledge

See BUSINESS_RULES.md for owner decisions, MAPPING_MATRIX.csv for class mappings, pilot_specs.csv for the six exact legacy expressions, and PILOT.md for static evidence paths. The CSV lines are 4464–4469.

| Indicators | Finding and reporting implication |
|---|---|
| CV_0001/0002 | DS1 confirmed. Silver derives TC using the participation adjustment and zero case. Gold Common retains additional status and product filters. Prove population parity before choosing the layer. |
| CV_0003/0004 | DS2 confirmed. In jobs/src/silver/temp/temp__loan_account_balance.yaml lines 42–57, 97–104, the job reads bronze.profile.ln.zprnco for cpf=0 and projects the value as TC. Lines 130–136 derive LC. Lines 169–176 and 193 write source, currency and both balances to silver.temp.loan_account_balance. Gold Common excludes DS2 via its dimension join and downstream WHERE. |
| CV_0005/0006 | DS3 confirmed. Silver assigns the class in the CASE at lines 112–118 and computes TC at 119–122. Check amounts and population against the legacy bond extract. |

DDL/silver/temp/loan_account_balance.sql lines 5–10 declares a varchar account number, varchar class and currency, decimal(18,8) rate and decimal(18,2) balances. The writer casts cid to BIGINT at lines 99 and 110. Check key coercion and leading zeros on approved data.

Silver detail reads class and balances at jobs/src/silver/base/base__fact_loan_account_detail.yaml lines 232–234, joins by account/date at 305–307, projects them at 441 and 454–455, and names its target at 658. Gold maps class at jobs/src/gold/common/common__fact_loan_account.yaml line 115, restricts dimension matches at 178–180 and rejects missing dimension products at 211–212. Its EDW NII enrichment is scoped to NII.

One scan with six conditional measures is a candidate only if the report grain, source population and currency semantics permit it. Preserve ELSE 0 and SQL NULL behavior. Test join multiplicity, class-specific counts, missing FX fallback, TC by approved currency grouping and precision at the reporting boundary. No measured performance or runtime equivalence yet.
