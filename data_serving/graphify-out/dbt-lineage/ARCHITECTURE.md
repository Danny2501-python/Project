# dbt architecture

`dbt_project.yml` identifies `data_serving`. This report uses the local manifest generated 2026-09-28T08:20:42.731158Z by dbt 1.12.5.

## Project layout

- `model-paths` maps to `models`.
- `analysis-paths` maps to `analyses`.
- `test-paths` maps to `tests`.
- `seed-paths` maps to `seeds`.
- `macro-paths` maps to `macros`.
- `snapshot-paths` maps to `snapshots`.

## Resources and dependency evidence

- Snapshot resources: 499 model, 695 source, 19 seed, 0 snapshot, 477 macro, 0 test, 0 unit_test, 5 analysis.
- Inferred model layers: staging 235, intermediate 184, dimension 8, fact 0, mart 70, unclassified 2. Zero fact-classified models means no matching name convention was found.
- Model SQL comparison to snapshot raw code: 59 exact and 440 with outer whitespace differences only. This does not refresh configuration, runtime state, or source schema.
- Model inputs: 630 model, 805 source, and 7 seed edges. Manifest `depends_on.nodes`, `parent_map`, and `child_map` agree.
- `refs` and `sources` retain dbt-parsed call metadata. Resolved identities come from `depends_on.nodes`; recorded macros come from `depends_on.macros`. One direct macro edge from a model targets `macro.dbt.is_incremental`.
- Graphify 0.9.123 emits file-level nodes for these templated SQL files. The directed dbt lineage graph is a separate artifact.

## Coverage limits

- Column metadata is available for 6 of 499 models. The CSV reports manifest declarations only.
- Column-level lineage and live database validation are separate tasks. Zero snapshots or tests in this snapshot does not establish that none exist elsewhere.

## Native Graphify diagnostics

The native JSON uses an undirected, non-multigraph node-link schema with `nodes`, `links` and `hyperedges`. Nodes expose source files and optional locations; links use endpoint IDs, relation and confidence fields. All 505 SQL nodes are isolated file entries with no symbol locations. The two source YAML files each had a leading tab before `version: 2`; the one-byte repair preserved all 32 source declarations and restored extraction. After the repair the native graph has 552 indexed files, 1054 nodes and 603 edges. The added edges came from YAML extraction.
