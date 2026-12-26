import duckdb, re
from pathlib import Path

DB = "meridian.duckdb"
SOURCES = {
    "raw_astertrade":           ("AsterTrade", "AsterTrade_contracts_*.csv"),
    "raw_bluepeak":             ("BluePeak", "BluePeak_trades_*.csv"),
    "raw_cinderflow_headers":   ("CinderFlow", "CinderFlow_deal_headers_*.csv"),
    "raw_cinderflow_lines":     ("CinderFlow", "CinderFlow_deal_lines_*.csv"),
}

def extract_date(filename):
    # AsterTrade_contracts_20260915.csv --> 2026-09-15
    d = re.search(r"(\d{8})", filename).group(1)
    return f"{d[:4]}-{d[4:6]}-{d[6:]}"
    
def load_source(con, table, system, pattern, folder="data/sources"):
    files = sorted(Path(folder).glob(pattern))
    if not files:
        print(f"WARNING: no files found for {pattern} in {folder}")
    for f in files:
        if table_exists(con, table):
            done = con.execute(
                f"SELECT count(*) FROM {table} WHERE source_file = ?", [f.name]
            ).fetchone()[0]
            if done:
                print(f"skip {f.name} (already loaded)")
                continue
        select = f"""
            SELECT *, '{system}' AS source_system, '{f.name}' AS source_file,
                   DATE '{extract_date(f.name)}' AS extract_date,
                   now() AS ingest_ts
            FROM read_csv('{f.as_posix()}', all_varchar=true, header=true)
        """
        if table_exists(con, table):
            add_missing_columns(con, table, f.as_posix())
            con.execute(f"INSERT INTO {table} BY NAME {select}")
        else:
            con.execute(f"CREATE TABLE {table} AS {select}")
        print(f"loaded {f.name}")
        
def table_exists(con, name):
    return con.execute(
        "SELECT count(*) FROM information_schema.tables WHERE table_name = ?", [name]
    ).fetchone()[0] > 0
    
def add_missing_columns(con, table, csv_path):
    new_cols = [r[0] for r in con.execute(
        f"DESCRIBE SELECT * FROM read_csv('{csv_path}', all_varchar=true, header=true)"
    ).fetchall()]
    existing = [r[0] for r in con.execute(f"DESCRIBE {table}").fetchall()]
    for c in new_cols:
        if c not in existing:
            con.execute(f'ALTER TABLE {table} ADD COLUMN "{c}" VARCHAR')
            print(f"  schema drift: added column {c} to {table}")
    
if __name__ == "__main__":
    con = duckdb.connect(DB)
    for table, (system, pattern) in SOURCES.items():
        load_source(con, table, system, pattern)