"""Load a CSV file into a table of the `raw` schema using COPY.

The target table must already exist (see sql/01_raw). Columns are matched
by the CSV header.

Usage:
    python scripts/load_csv.py data/raw/kaggle_renfe/renfe.csv kaggle_ticket_prices
    python scripts/load_csv.py file.csv my_table --delimiter ";" --truncate
"""
import argparse
import csv
import os
from pathlib import Path

import psycopg2
from psycopg2 import sql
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
    parser.add_argument("csv_path", help="Path to the CSV file")
    parser.add_argument("table", help="Target table name in schema raw")
    parser.add_argument("--delimiter", default=",", help="CSV delimiter (default ',')")
    parser.add_argument("--encoding", default="utf-8", help="File encoding (default utf-8)")
    parser.add_argument("--truncate", action="store_true", help="Truncate the table before loading")
    args = parser.parse_args()

    path = Path(args.csv_path)
    with path.open(encoding=args.encoding, newline="") as fh:
        header = next(csv.reader(fh, delimiter=args.delimiter))

    table = sql.Identifier("raw", args.table)
    columns = sql.SQL(", ").join(sql.Identifier(c.strip()) for c in header)
    copy_stmt = sql.SQL(
        "COPY {} ({}) FROM STDIN WITH (FORMAT csv, HEADER true, DELIMITER {})"
    ).format(table, columns, sql.Literal(args.delimiter))

    with get_connection() as conn:
        with conn.cursor() as cur:
            if args.truncate:
                cur.execute(sql.SQL("TRUNCATE {}").format(table))
            with path.open(encoding=args.encoding, newline="") as fh:
                cur.copy_expert(copy_stmt.as_string(conn), fh)
            cur.execute(sql.SQL("SELECT count(*) FROM {}").format(table))
            print(f"Loaded {path.name} -> raw.{args.table} ({cur.fetchone()[0]} rows in table)")


if __name__ == "__main__":
    main()
