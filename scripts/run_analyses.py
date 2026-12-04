"""sql/ klasöründeki analiz sorgularını DuckDB veritabanında çalıştırır ve sonuçları yazdırır.

Kullanım:
  python scripts/run_analyses.py               # hepsi
  python scripts/run_analyses.py 01 03         # sadece seçilenler
"""
import os
import sys
from pathlib import Path

import duckdb

DATA_DIR = Path(os.environ.get("IUN_DATA_DIR", Path.home() / "veri" / "istanbul-ulasim-nabzi"))
SQL_DIR = Path(__file__).resolve().parent.parent / "sql"


def main():
    con = duckdb.connect(str(DATA_DIR / "istanbul.duckdb"), read_only=True)
    secilen = sys.argv[1:]
    for path in sorted(SQL_DIR.glob("*.sql")):
        if secilen and not any(path.name.startswith(s) for s in secilen):
            continue
        print(f"\n{'=' * 80}\n{path.name}\n{'=' * 80}")
        for sorgu in path.read_text(encoding="utf-8").split(";\n"):
            if not sorgu.strip() or all(l.strip().startswith("--") or not l.strip() for l in sorgu.splitlines()):
                continue
            baslik = next((l for l in sorgu.splitlines() if l.startswith("-- ") and l[3:4].isdigit()), "")
            print(f"\n{baslik}")
            con.sql(sorgu).show(max_rows=100, max_width=200)


if __name__ == "__main__":
    main()
