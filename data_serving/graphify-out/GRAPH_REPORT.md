# Graph Report - data_serving  (2026-11-30)

## Corpus Check
- cluster-only mode — file stats not available

## Summary
- 1054 nodes · 603 edges · 578 communities (72 shown, 506 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `7adc9def`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- +materialized
- +column_types
- dbt_project.yml
- +materialized
- steps
- data_serving
- git_sync.py
- +materialized
- models
- models
- models
- models
- models
- models
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- sources
- func_bc_sales_paris
- func_report_marketing_ad_cost_kn
- func_report_marketing_ad_cost_pr
- func_report_operation_team_seeding
- import_banggia_sci
- import_dichvu_sci
- report_erp_source_change
- report_his_supply
- report_hqcd_page
- report_kn_sale_online
- report_marketing_kn_dvda
- report_phone_call_after_service
- report_portal_usage
- report_pr_consultant
- report_pt_dbds_paris
- report_pt_dbds_paris_chinhanh
- report_tong_quan_ds_kn
- report_tong_quan_ds_pr
- report_vong_doi_kh_kn
- stag_his_supply
- common
- stg_frmack_fb_insight_v1_backup.sql
- stg_frmacpr_fb_insight_v1_backup.sql

## God Nodes (most connected - your core abstractions)
1. `data_serving` - 37 edges
2. `+materialized` - 35 edges
3. `+materialized` - 32 edges
4. `+materialized` - 24 edges
5. `+materialized` - 9 edges
6. `+column_types` - 6 edges
7. `run()` - 5 edges
8. `report_convert_kangnam` - 5 edges
9. `report_hh_revenue` - 5 edges
10. `report_hh_sale_online` - 5 edges

## Surprising Connections (you probably didn't know these)
- None detected - all connections are within the same source files.

## Import Cycles
- None detected.

## Communities (578 total, 506 thin omitted)

### Community 0 - "+materialized"
Cohesion: 0.04
Nodes (45): report_convert_kangnam, report_hh_revenue, report_hh_sale_online, report_kn_tele_transfer, report_pr_daily_chinhanh, report_pr_trust_360_TG, report_thv_convert, report_thv_revenue (+37 more)

### Community 1 - "+column_types"
Cohesion: 0.14
Nodes (17): active, chi_tieu, column_name, description, ngay_cap_nhat, ngay_dau_thang, schema_name, table_name (+9 more)

### Community 2 - "dbt_project.yml"
Cohesion: 0.12
Nodes (15): analysis-paths, clean-targets, macro-paths, model-paths, models, name, profile, seed-paths (+7 more)

### Community 3 - "+materialized"
Cohesion: 0.16
Nodes (14): erp_staging, int, mart, stg, employees, payment_transfer, products, +tags (+6 more)

### Community 4 - "steps"
Cohesion: 0.17
Nodes (11): runs-on, steps, jobs, deploy, name, on, push, branches (+3 more)

### Community 5 - "data_serving"
Cohesion: 0.20
Nodes (10): import_dichvu_sci, master_data, report tester, int, mart, stg, +tags, +tags (+2 more)

### Community 7 - "+materialized"
Cohesion: 0.25
Nodes (7): description, name, models, columns, description, name, version

### Community 8 - "models"
Cohesion: 0.25
Nodes (7): description, name, models, columns, description, name, version

### Community 9 - "models"
Cohesion: 0.25
Nodes (7): description, name, models, columns, description, name, version

### Community 10 - "models"
Cohesion: 0.25
Nodes (7): description, name, models, columns, description, name, version

### Community 11 - "models"
Cohesion: 0.25
Nodes (7): description, name, models, columns, description, name, version

### Community 12 - "models"
Cohesion: 0.25
Nodes (7): description, name, models, columns, description, name, version

### Community 13 - "models"
Cohesion: 0.29
Nodes (7): old_view_store, report_marketing_kn_dvda_tq, +materialized, mart, +tags, mart, +tags

### Community 14 - "sources"
Cohesion: 0.29
Nodes (7): report_pr_consultant, +materialized, int, int, mart, stg, +tags

### Community 15 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 16 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 17 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 18 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 19 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 20 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 21 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 22 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 23 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 24 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 25 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 26 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 27 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 28 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 29 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 30 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 31 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 32 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 33 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 34 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 35 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 36 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 37 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 38 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 39 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 40 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 41 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 42 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 43 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 44 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 45 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 46 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 47 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 48 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 49 - "sources"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 50 - "func_bc_sales_paris"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 51 - "func_report_marketing_ad_cost_kn"
Cohesion: 0.29
Nodes (6): sources, name, schema, tables, name, version

### Community 52 - "func_report_marketing_ad_cost_pr"
Cohesion: 0.33
Nodes (5): sources, name, tables, name, version

### Community 53 - "func_report_operation_team_seeding"
Cohesion: 0.40
Nodes (5): func_bc_sales_paris, int, mart, stg, +tags

### Community 54 - "import_banggia_sci"
Cohesion: 0.40
Nodes (5): func_report_marketing_ad_cost_kn, int, mart, stg, +tags

### Community 55 - "import_dichvu_sci"
Cohesion: 0.40
Nodes (5): func_report_marketing_ad_cost_pr, int, mart, stg, +tags

### Community 56 - "report_erp_source_change"
Cohesion: 0.40
Nodes (5): func_report_operation_team_seeding, int, mart, stg, +tags

### Community 57 - "report_his_supply"
Cohesion: 0.40
Nodes (5): import_banggia_sci, int, mart, stg, +tags

### Community 58 - "report_hqcd_page"
Cohesion: 0.40
Nodes (5): report_deposit, int, mart, stg, +tags

### Community 59 - "report_kn_sale_online"
Cohesion: 0.40
Nodes (5): report_erp_source_change, int, mart, stg, +tags

### Community 60 - "report_marketing_kn_dvda"
Cohesion: 0.40
Nodes (5): report_his_supply, int, mart, stg, +tags

### Community 61 - "report_phone_call_after_service"
Cohesion: 0.40
Nodes (5): report_hqcd_page, int, mart, stg, +tags

### Community 62 - "report_portal_usage"
Cohesion: 0.40
Nodes (5): report_kn_sale_online, int, mart, stg, +tags

### Community 63 - "report_pr_consultant"
Cohesion: 0.40
Nodes (5): report_marketing_kn_dvda, int, mart, stg, +tags

### Community 64 - "report_pt_dbds_paris"
Cohesion: 0.40
Nodes (5): report_phone_call_after_service, int, mart, stg, +tags

### Community 65 - "report_pt_dbds_paris_chinhanh"
Cohesion: 0.40
Nodes (5): report_portal_usage, int, mart, stg, +tags

### Community 66 - "report_tong_quan_ds_kn"
Cohesion: 0.40
Nodes (5): report_pt_dbds_paris, int, mart, stg, +tags

### Community 67 - "report_tong_quan_ds_pr"
Cohesion: 0.40
Nodes (5): report_pt_dbds_paris_chinhanh, int, mart, stg, +tags

### Community 68 - "report_vong_doi_kh_kn"
Cohesion: 0.40
Nodes (5): report_tong_quan_ds_kn, int, mart, stg, +tags

### Community 69 - "stag_his_supply"
Cohesion: 0.40
Nodes (5): report_tong_quan_ds_pr, int, mart, stg, +tags

### Community 70 - "common"
Cohesion: 0.40
Nodes (5): report_vong_doi_kh_kn, int, mart, stg, +tags

### Community 71 - "stg_frmack_fb_insight_v1_backup.sql"
Cohesion: 0.40
Nodes (5): stag_his_supply, int, mart, stg, +tags

### Community 72 - "stg_frmacpr_fb_insight_v1_backup.sql"
Cohesion: 0.50
Nodes (4): +materialized, stg_common_tongquan_khachhang_sm_pr, common, +tags

## Knowledge Gaps
- **506 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `data_serving` connect `data_serving` to `+materialized`, `dbt_project.yml`, `+materialized`, `models`, `sources`, `func_report_operation_team_seeding`, `import_banggia_sci`, `import_dichvu_sci`, `report_erp_source_change`, `report_his_supply`, `report_hqcd_page`, `report_kn_sale_online`, `report_marketing_kn_dvda`, `report_phone_call_after_service`, `report_portal_usage`, `report_pr_consultant`, `report_pt_dbds_paris`, `report_pt_dbds_paris_chinhanh`, `report_tong_quan_ds_kn`, `report_tong_quan_ds_pr`, `report_vong_doi_kh_kn`, `stag_his_supply`, `common`, `stg_frmack_fb_insight_v1_backup.sql`, `stg_frmacpr_fb_insight_v1_backup.sql`?**
  _High betweenness centrality (0.019) - this node is a cross-community bridge._
- **Should `+materialized` be split into smaller, more focused modules?**
  _Cohesion score 0.044444444444444446 - nodes in this community are weakly interconnected._
- **Why does `models` connect `dbt_project.yml` to `data_serving`?**
  _High betweenness centrality (0.009) - this node is a cross-community bridge._
- **Should `+column_types` be split into smaller, more focused modules?**
  _Cohesion score 0.13970588235294118 - nodes in this community are weakly interconnected._
- **Should `dbt_project.yml` be split into smaller, more focused modules?**
  _Cohesion score 0.125 - nodes in this community are weakly interconnected._