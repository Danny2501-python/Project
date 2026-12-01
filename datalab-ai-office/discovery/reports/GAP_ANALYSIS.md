**Historical first pass.** For current pilot decisions, coverage and unresolved dependencies use ../pilot/KNOWLEDGE_BASE.md and ../pilot/TASK_QUEUE.csv.

# Lending discovery, CV_0001 through CV_0014

Paths in the catalogs are relative to /Users/vuongducthang/Downloads/src_20261130/spark-001-project-sync-vtb-prod. The similarly named directory ending in “ 2” was outside this pass. The digest covers the original outer ZIP. Equivalence of the extracted tree to that ZIP remains unverified.

## Classification and scope

The owner identifies Loan classify as debt group 1 through 5. The Silver job jobs/src/silver/base/base__fact_loan_account_detail.yaml reads ln.darcovr at line 205 from bronze.profile.ln at line 305, aliases f.darcovr to loan_clsfy at line 554, and writes Silver at line 658. The Gold job jobs/src/gold/common/common__fact_loan_account.yaml selects that field at line 45 from the detail fact at line 177. DDL/gold/common/fact_loan_account.sql declares varchar at line 35. Verify actual codes, padding, NULLs and population by date using authorized test data. The EDW DDL DDL/archive/edw_dtm/lon_dtls_fact.sql declares separate customer and account group surrogate keys at lines 9–10. Their equivalence to the Gold classification is unresolved.

The owner defines source keys 1 as on-balance-sheet, 2 as off-balance-sheet and 3 as bonds. Use 1 and 3 when an indicator lacks a source-scope rule. In jobs/src/gold/common/common__fact_loan_account_with_edw.yaml lines 13–24, the filter applies to four EDW NII amounts on reporting date minus four days. Lines 165–167 left join on account number. A missing EDW match alone does not remove the Gold row. Base Gold population has separate status and product restrictions at jobs/src/gold/common/common__fact_loan_account.yaml lines 206–212. Coverage of the complete bond population requires reconciliation.

The lexical scan found no direct literal predicate for key 2 or literal assignment in the scanned DDL/job files. Transformed keys, mapping tables, dynamic SQL and other repositories remain possible. Separate processing of key 2 is unresolved.

## Coverage and test status

The source contains 18 SQL files in DDL/gold/risk360 and nine YAML files in jobs/src/gold/risk360. A fact_loan_customer_portfolio DDL exists. No literal CV_0001–CV_0014 identifiers matched in the scanned files. Neither a formula nor a job run has been verified for any of the fourteen. The remaining 510 IDs have not been enumerated. The catalogs are lexical indexes of selected paths and quoted column declarations. Each lineage row identifies a static reference within a job, including references in subqueries. It does not prove data flow at runtime.

NOT_TESTED: Compare row counts and unique account/date counts before and after EDW enrichment. Reconcile balances and four NII periods by source type, debt group, reporting date and currency. Compare unmatched accounts separately from records with zero amounts. Independent specialist review is pending.
