# Banking C360 test templates

Copy a template into a change-specific case record. Use approved evidence to fill the assertions and expected results. Store executable implementations and sanitized run evidence under `06_testing/`, and store synthetic fixtures in `10_synthetic_data/`. Follow the [testing policy](../00_governance/TESTING_POLICY.md). The templates start as NOT TESTED and do not execute queries.

| Template | Coverage |
| --- | --- |
| [Metadata](templates/metadata.md) | Inventory and schema contracts |
| [Source to Bronze](templates/source-to-bronze.md) | Ingestion, mapping and CDC |
| [Bronze to Silver](templates/bronze-to-silver.md) | Conformance and history |
| [Silver to Gold](templates/silver-to-gold.md) | Aggregation and business outputs |
| [Data quality](templates/data-quality.md) | Quality rules, rejects and access |
| [Reconciliation](templates/reconciliation.md) | Counts and financial controls |
| [Regression](templates/regression.md) | Original and proposed equivalence |
| [Performance](templates/performance.md) | Plans, latency and resources |
| [UAT](templates/uat.md) | Business acceptance |
