"""Run every .sql file in a folder (sorted by name) against PostgreSQL.

Usage:
    python scripts/run_sql.py sql/00_setup.sql
    python scripts/run_sql.py sql/02_staging
"""
import argparse
import os
import sys
from pathlib import Path

import psycopg2
from dotenv import load_dotenv


def get_connection():
    load_dotenv()
    return psycopg2.connect(
        host=os.getenv("PG_HOST", "localhost"),
        port=os.getenv("PG_PORT", "5432"),
        dbname=os.getenv("PG_DB", "rail"),
        user=os.getenv("PG_USER"),
        password=os.getenv("PG_PASSWORD"),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("path", help="A .sql file or a folder containing .sql files")
    args = parser.parse_args()

    target = Path(args.path)
    files = [target] if target.is_file() else sorted(target.glob("*.sql"))
    if not files:
        sys.exit(f"No .sql files found in {target}")

    with get_connection() as conn:
        with conn.cursor() as cur:
            for f in files:
                sql = f.read_text(encoding="utf-8")
                print(f"Running {f} ...")
                if sql.strip():
                    cur.execute(sql)
    print(f"Done: {len(files)} file(s) executed.")


if __name__ == "__main__":
    main()
