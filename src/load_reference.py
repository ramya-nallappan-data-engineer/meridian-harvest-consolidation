import duckdb
from pathlib import Path

con = duckdb.connect("meridian.duckdb")
for f in sorted(Path("data/reference").glob("*.csv")):
    table = "ref_" + f.stem
    con.execute(f"""CREATE OR REPLACE TABLE {table} AS
                    SELECT * FROM read_csv('{f.as_posix()}', all_varchar=true, header=true)""")
    print("loaded", table, con.execute(f"SELECT count(*) FROM {table}").fetchone()[0])