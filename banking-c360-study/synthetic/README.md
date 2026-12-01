# Fictional banking fixtures

All identifiers, relationships, rules, and mappings below are synthetic. Card identifiers are opaque fixture IDs.

```mermaid
erDiagram
    CUSTOMER ||--o{ CIF : demo_customer_id
    CIF ||--o{ LOAN : demo_cif_id
    CIF ||--o{ DEPOSIT : demo_cif_id
    CIF ||--o{ CARD : demo_cif_id
    DEPOSIT ||--o{ TRANSACTION : demo_deposit_id
```

Each file's first column is its demo PK. Each edge uses the indicated FK on the child and the identically named parent PK. Card DEMO-K02 intentionally violates its FK.

| Layer | Demo mapping and lineage |
|---|---|
| Bronze | Load all six CSVs to their corresponding raw datasets with columns unchanged. |
| Silver | Pass through the six datasets, parse date and decimal fields, and route DEMO-K02 to rejected cards based on the CIF lookup. |
| Gold | Join accepted transactions to deposits by deposit_id and to CIF by cif_id. Group by CIF, posting date, and currency. Emit cif_id from CIF, posting_date and currency from Transaction, and net_amount as the sum of Transaction.amount. |

| Test | Role | Demo rule and input | Expected |
|---|---|---|---|
| BA-01 | BA | Credits increase and debits decrease same-currency net activity. Use the three transaction records. | DEMO-F01 has USD 85.00 and DEMO-F02 has EUR 30.00 on 2025-01-15. |
| DE-01 | DE | The first column in each CSV is populated and unique. | All six files pass. |
| DE-02 | DE | Each child FK resolves to its parent or the row is rejected. | Only DEMO-K02 is rejected. Card counts are 2 input, 1 accepted, 1 rejected. |
| DE-03 | DE | Transaction-to-deposit-to-CIF joins preserve row count and signed totals by posting date and currency. | Three rows after the joins. Gold totals reconcile to USD 85.00 and EUR 30.00. |
