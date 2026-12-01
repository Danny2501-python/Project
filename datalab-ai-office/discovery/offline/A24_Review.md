# A24 independent review

Reviewed the historical 524-ID baseline, 459 A07 field references, 5,355 A12 model evidence rows and all five specialist business files. The five business files contain exactly 524 distinct IDs with one row per ID. Every A12 file/line interval and every parsed specialist file/line interval resolves within the current source tree or supplied EDW ZIP. This checks traceability of locations. Semantic equivalence for every expression remains open.

A07 retains 397 unresolved references, 54 source field candidates, five scoped direct flows and three partial pilot fields. Each affected KPI must retain its individual missing mapping, join, filter, grain or datatype question before approval.

Independent source reads confirmed the account-only NII join and COB minus four filter in common__fact_loan_account_with_edw.yaml lines 15–26 and 165–172, including the DOUBLE cast and overwrite mode. EDW overdue bucket 1_9 includes day zero, while bucket 0 uses negative overdue days, in TMP_LON_ODUE_BILL.sql lines 34–45 and 57–59. Preserve exact predicates in field mapping decisions.

The two differences in Requirement_Changes_3011.csv restore Vietnamese characters in CASE result labels for CV_0119 and CV_0231. Predicates, references and operators agree. Describe these as text or literal restoration and keep both source versions.

The 30/11 workbook introduces 48 additional IDs. Additional_48_Indicators.csv records these. Additional field mapping is underway and requires follow-up review. The 524 baseline is the set checked here for complete specialist row coverage.

A24_Review.csv records eleven findings and concrete actions. Grain, macros, FX policy and CV_0554 retain the owner's deferred status. Model mapping workbooks still require complete reconciliation against source. Runtime uniqueness, join multiplicity, report totals and financial equivalence have no database execution evidence in this offline review.

Follow-up QA10 reviewed all 48 supplemental rows and verified 100 parsed DDL/job pointers. The set matches Additional_48_Indicators exactly. States are 24 source evidenced candidates, 16 unresolved and eight missing methods. Country code is a literal VN in the Lake branch source; address is NULL in one union branch; customer full_nm changes case, diacritics and whitespace. Preserve these limitations in per-ID gaps.

QA11 reviewed the rerun A18 97 rows and A19 60 rows. Revised evidence intervals resolve. The MTD release amount, absent outer ELSE, NULL branch behavior, LTD currency accumulation and rate precision corrections are supported by source. TC average KPI rows should explicitly keep the LC candidate as a unit mismatch, pending further derivation evidence. Projection precision and declared output precision remain separate evidence.
