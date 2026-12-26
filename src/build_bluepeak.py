import duckdb

con = duckdb.connect("meridian.duckdb")

def run_sql_file(path):
    for stmt in open(path).read().split(";"):
        if stmt.strip():
            con.execute(stmt)

def show(title, sql):
    print("\n==", title)
    for r in con.execute(sql).fetchall():
        print(r)

for name in ["stg_bluepeak", "stg_bluepeak_versions", "conform_bluepeak", "silver_bluepeak"]:
    run_sql_file(f"src/stg/{name}.sql")

show("raw rows, history rows, current rows",
     "SELECT (SELECT count(*) FROM raw_bluepeak), count(*), count(*) FILTER (WHERE is_current) FROM conform_bluepeak")
show("silver + quarantine (must equal history rows)",
     "SELECT (SELECT count(*) FROM silver_bluepeak), (SELECT count(*) FROM quarantine_bluepeak)")
show("current: clean, quarantined",
     "SELECT count(*) FILTER (WHERE len(dq_reasons)=0), count(*) FILTER (WHERE len(dq_reasons)>0) FROM conform_bluepeak WHERE is_current")
show("reasons (current rows)",
     "SELECT r, count(*) FROM (SELECT unnest(dq_reasons) r FROM conform_bluepeak WHERE is_current) GROUP BY 1 ORDER BY 2 DESC, 1")
