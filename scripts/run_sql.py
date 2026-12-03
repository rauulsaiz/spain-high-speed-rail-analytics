"""Run every .sql file in a folder (sorted by name) against PostgreSQL.

Each file runs in its own transaction. Server NOTICEs (RAISE NOTICE) are printed, so SQL files
can report short summaries.

Usage:
    python scripts/run_sql.py sql/00_setup.sql
    python scripts/run_sql.py sql/02_staging
"""
import argparse
import sys
import time
from pathlib import Path

from db import get_connection


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("path", help="A .sql file or a folder containing .sql files")
    args = parser.parse_args()

    target = Path(args.path)
    files = [target] if target.is_file() else sorted(target.glob("*.sql"))
    if not files:
        sys.exit(f"No .sql files found in {target}")

    conn = get_connection()
    try:
        for f in files:
            sql = f.read_text(encoding="utf-8")
            if not sql.strip():
                continue
            t0 = time.time()
            with conn.cursor() as cur:
                cur.execute(sql)
            conn.commit()
            print(f"{f.as_posix()}: ok ({time.time() - t0:,.1f} s)")
            for n in conn.notices:
                if "does not exist, skipping" not in n:   # noise from DROP ... IF EXISTS
                    print("   ", n.strip().removeprefix("NOTICE:").strip())
            conn.notices.clear()
    finally:
        conn.close()


if __name__ == "__main__":
    main()
