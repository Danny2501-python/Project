# dbt impact analysis

Verified against local manifest snapshot 2026-09-28T08:20:42.731158Z. Dependency arrows run upstream to downstream.

## Verified example

`cs_ticket_api` → `stg_bsp_ranked_contacts` → `int_bsp_inbox` → `mart_bc_sales_paris`. The first node is the `paris` source table.
The example illustrates one dependency path. The JSON and HTML list all direct neighbors.

## Largest downstream model reach

| Model | Direct downstream models | All downstream models | SQL path |
|---|---:|---:|---|
| `stg_sptr_account_payment` | 3 | 29 | `models/erp_staging/payment_transfer/stg/stg_sptr_account_payment.sql` |
| `stg_sptr_crm_transfer_payment` | 2 | 29 | `models/erp_staging/payment_transfer/stg/stg_sptr_crm_transfer_payment.sql` |
| `int_sptr_recent_crm_scope` | 4 | 28 | `models/erp_staging/payment_transfer/int/int_sptr_recent_crm_scope.sql` |
| `stg_stps_import_product_service_analyst` | 1 | 28 | `models/erp_staging/products/stg/stg_stps_import_product_service_analyst.sql` |
| `stg_stps_product_category` | 2 | 28 | `models/erp_staging/products/stg/stg_stps_product_category.sql` |
| `stg_stps_product_product` | 1 | 28 | `models/erp_staging/products/stg/stg_stps_product_product.sql` |
| `stg_stps_product_template` | 2 | 28 | `models/erp_staging/products/stg/stg_stps_product_template.sql` |
| `stg_stps_sh_medical_health_center_service` | 1 | 28 | `models/erp_staging/products/stg/stg_stps_sh_medical_health_center_service.sql` |
| `stg_stps_sh_medical_health_center_service_category` | 1 | 28 | `models/erp_staging/products/stg/stg_stps_sh_medical_health_center_service_category.sql` |
| `stg_stps_uom_uom` | 1 | 28 | `models/erp_staging/products/stg/stg_stps_uom_uom.sql` |

## Cycles and orphan candidates

- Model strongly connected components containing a cycle: 0.
- Models with neither an upstream nor a downstream manifest node: 0.
- Models isolated in the model-only subgraph: 16. These may still depend on sources or seeds.
- Models with no downstream model: 76. Published outputs may be terminal.
- External consumers, dynamic runtime dependencies, and column-level impact were outside this analysis.
