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

for name in ["stg_cinderflow", "stg_cinderflow_history", "conform_cinderflow", "silver_cinderflow"]:
    run_sql_file(f"src/stg/{name}.sql")

show("events, deals",
     "SELECT count(*), count(DISTINCT contract_id) FROM stg_cf_headers")
show("current deals: clean, quarantined",
     """SELECT (SELECT count(DISTINCT contract_id) FROM silver_cinderflow WHERE is_current),
               (SELECT count(DISTINCT contract_id) FROM quarantine_cinderflow WHERE is_current)""")
show("reasons (current deals)",
     "SELECT r, count(DISTINCT contract_id) FROM (SELECT contract_id, unnest(dq_reasons) r FROM conform_cinderflow WHERE is_current) GROUP BY 1 ORDER BY 2 DESC, 1")
show("orphan lines",
     "SELECT contract_id, line_no FROM quarantine_cinderflow WHERE reasons = 'ORPHAN_LINE_NO_HEADER'")
