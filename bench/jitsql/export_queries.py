"""Write DuckDB's 22 TPC-H query texts (tpch_queries()) to DIR/qNN.sql, so Spark runs exactly the SQL DuckDB answers."""
import os, sys, duckdb

out = sys.argv[1]
os.makedirs(out, exist_ok=True)
con = duckdb.connect()
con.execute("INSTALL tpch; LOAD tpch")
for q, sql in con.execute("SELECT query_nr, query FROM tpch_queries() ORDER BY 1").fetchall():
    open(os.path.join(out, f"q{q:02d}.sql"), "w").write(sql.strip() + "\n")
print(f"{len(os.listdir(out))} queries in {out}")
