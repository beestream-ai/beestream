"""TPC-H's 22 queries through Apache Spark (CPU, or the RAPIDS Accelerator with --rapids) over the same Parquet files
jitSQL and DuckDB read. The query texts are DuckDB's own (tpch_queries(), exported by export_queries.py), so every
engine runs the same SQL; each answer is checked against DuckDB's CSV (numbers to a relative 1e-6, rows in order, or
as a multiset when ties are ordered differently). One JSON line per run, like jitSQL's bench.

  spark_tpch.py --data DIR --answers DIR --queries DIR --out FILE [--rapids] [--warmup 1] [--runs 5] [--only 1,6]
"""
import argparse, csv, datetime, decimal, json, math, os, sys, time

ap = argparse.ArgumentParser()
ap.add_argument("--data", required=True); ap.add_argument("--answers", required=True)
ap.add_argument("--queries", required=True); ap.add_argument("--out", required=True)
ap.add_argument("--rapids", action="store_true"); ap.add_argument("--warmup", type=int, default=1)
ap.add_argument("--runs", type=int, default=5); ap.add_argument("--only", default="")
ap.add_argument("--memory", default="16g"); ap.add_argument("--sf", default="0")
a = ap.parse_args()

from pyspark.sql import SparkSession  # noqa: E402

b = (SparkSession.builder.appName("tpch").master(f"local[{os.cpu_count()}]")
     .config("spark.driver.memory", a.memory)
     .config("spark.sql.shuffle.partitions", str(max(8, os.cpu_count() * 2)))
     .config("spark.sql.adaptive.enabled", "true")
     .config("spark.sql.files.maxPartitionBytes", "512m")
     .config("spark.ui.enabled", "false"))
if a.rapids:
    b = (b.config("spark.plugins", "com.nvidia.spark.SQLPlugin")
         .config("spark.rapids.sql.enabled", "true")
         .config("spark.rapids.sql.concurrentGpuTasks", "2")
         .config("spark.rapids.memory.pinnedPool.size", "4g")
         .config("spark.rapids.sql.explain", "NONE")
         .config("spark.executor.resource.gpu.amount", "1")
         .config("spark.rapids.sql.variableFloatAgg.enabled", "true")
         .config("spark.rapids.sql.incompatibleOps.enabled", "true"))
spark = b.getOrCreate()
spark.sparkContext.setLogLevel("ERROR")
for t in ["lineitem", "orders", "customer", "part", "partsupp", "supplier", "nation", "region"]:
    spark.read.parquet(os.path.join(a.data, t)).createOrReplaceTempView(t)


def num(x):
    if isinstance(x, (int, float, decimal.Decimal)) and not isinstance(x, bool):
        return float(x)
    try:
        return float(x)
    except (TypeError, ValueError):
        return None


def same_value(x, y):
    fx, fy = num(x), num(y)
    if fx is not None and fy is not None:
        return math.isclose(fx, fy, rel_tol=1e-6, abs_tol=1e-6)
    return str(x).strip() == str(y).strip()


def same_rows(got, want):
    if len(got) != len(want):
        return False
    return all(len(g) == len(w) and all(same_value(x, y) for x, y in zip(g, w)) for g, w in zip(got, want))


def key(r):
    return tuple((0, round(num(v), 4), "") if num(v) is not None else (1, 0.0, str(v).strip()) for v in r)


def check(rows, q):
    f = os.path.join(a.answers, f"q{q:02d}.csv")
    if not os.path.exists(f):
        return "no answer"
    want = list(csv.reader(open(f)))[1:]
    got = [list(r) for r in rows]
    if same_rows(got, want):
        return "match"
    if same_rows(sorted(got, key=key), sorted(want, key=key)):
        return "match, ties reordered"
    return f"DIFFERS ({len(got)} rows vs {len(want)})"


engine = "spark-rapids" if a.rapids else "spark"
qs = [int(x) for x in a.only.split(",") if x] or list(range(1, 23))
with open(a.out, "a") as out:
    for q in qs:
        sql = open(os.path.join(a.queries, f"q{q:02d}.sql")).read().strip().rstrip(";")
        for run in range(a.warmup + a.runs):
            t0 = time.perf_counter()
            try:
                rows = spark.sql(sql).collect()
                ms, ok = (time.perf_counter() - t0) * 1e3, None
            except Exception as e:  # a query Spark cannot run is recorded, not fatal
                ms, rows, ok = (time.perf_counter() - t0) * 1e3, [], f"ERROR {type(e).__name__}: {str(e)[:160]}"
            ok = ok or check(rows, q)
            line = dict(engine=engine, sf=a.sf, query=q, run=run, warmup=run < a.warmup, ms=round(ms, 1), check=ok,
                        ts=datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"))
            out.write(json.dumps(line) + "\n"); out.flush()
            if ok.startswith("ERROR"):
                break
        print(f"q{q:02d} {engine}: {ok}, last {ms:.0f} ms", flush=True)
spark.stop()
