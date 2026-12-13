# TPC-H queries

The 22 TPC-H queries as Trino's own product tests run them
(`testing/trino-product-tests/src/test/resources/sql-tests/testcases/hive_tpch/` in trinodb/trino, Apache-2.0;
commit in `SOURCE`), over tables with the standard column names (Trino's `tpch` connector with
`tpch.column-naming=STANDARD`). One change: q15's view is written as an equivalent `WITH` clause, so each query is
one statement. `bench/trino/run.sh` loads each scale into the schema the queries run in, unqualified as written, and runs each query on the
Iceberg connector and on the jit connector, comparing the rows.
