# Approved business rules

BR01. The Project Owner confirms DS1, DS2 and DS3 correspond respectively to EDW DATA_SRC_SR_KEY 1, 2 and 3. The six pilot formulas each select their stated key. The owner's default scope of 1 and 3 applies only where no source scope is defined.

BR02. Core Banking ln.zprnco is authoritative for off-balance-sheet outstanding principal. LC conversion, reporting grain and reconciliation tolerances require separate evidence.

BR03. Keep DS4 entrusted lending (vay ủy thác), DS5 syndicated lending (vay hợp vốn) and DS6 other lending (cho vay khác) distinct. Their EDW keys are unknown. Defer DATA_SRC_DIM and product-code catalog investigations until instructed.

Loan classify describes debt groups 1–5. It is independent of source classification.
