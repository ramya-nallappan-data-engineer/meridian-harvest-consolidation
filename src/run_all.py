"""One command: load raw files, build silver per source, then gold and the output CSVs.
Run from the project root: py src\\run_all.py"""
import subprocess
import sys
from pathlib import Path

import duckdb

subprocess.run([sys.executable, "src/ingest.py"], check=True)

con = duckdb.connect("meridian.duckdb")

# reference data is maintained elsewhere, so reload it in full on every run
ref_files = sorted(Path("data/reference").glob("*.csv"))
if not ref_files:
    sys.exit("No reference files found in data/reference")
for f in ref_files:
    con.execute(
        f"CREATE OR REPLACE TABLE ref_{f.stem} AS "
        f"SELECT * FROM read_csv('{f.as_posix()}', all_varchar=true, header=true)"
    )
    print("loaded reference", f.name)

SQL_FILES = [
    "src/stg/stg_astertrade.sql",
    "src/stg/stg_astertrade_versions.sql",
    "src/stg/conform_astertrade.sql",
    "src/stg/silver_astertrade.sql",
    "src/stg/stg_bluepeak.sql",
    "src/stg/stg_bluepeak_versions.sql",
    "src/stg/conform_bluepeak.sql",
    "src/stg/silver_bluepeak.sql",
    "src/stg/stg_cinderflow.sql",
    "src/stg/stg_cinderflow_history.sql",
    "src/stg/conform_cinderflow.sql",
    "src/stg/silver_cinderflow.sql",
    "src/gold/gold.sql",
]

for path in SQL_FILES:
    for stmt in Path(path).read_text().split(";"):
        if stmt.strip():
            con.execute(stmt)
    print("built", path)

Path("output").mkdir(exist_ok=True)
for table in ["fact_commercial_contract", "fact_contract_history", "dq_quarantine", "dq_summary"]:
    con.execute(f"COPY {table} TO 'output/{table}.csv' (HEADER)")
    rows = con.execute(f"SELECT count(*) FROM {table}").fetchone()[0]
    print(f"{table}: {rows} rows")

print("\ncurrent contracts per source")
for row in con.execute(
    "SELECT source_system, count(DISTINCT contract_id), count(*) FROM fact_commercial_contract GROUP BY 1 ORDER BY 1"
).fetchall():
    print(row)
