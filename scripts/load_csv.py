"""Load a CSV file (plain or inside a zip) into an existing table of the `raw` schema using COPY.

Columns are matched by position, so the raw table must have exactly as many columns as the CSV
header (raw tables use clean snake_case names; source headers are often messy). The file is
streamed: nothing is extracted to disk.

Usage:
    python scripts/load_csv.py data/raw/cnmc/ds_24408_1.csv cnmc_ds24408 --delimiter ";" --encoding utf-8-sig
    python scripts/load_csv.py data/raw/kaggle_renfe/archive.zip kaggle_trips --member thegurus-opendata-renfe-trips.csv
"""
import argparse
import codecs
import csv
import io
import time
import zipfile
from contextlib import contextmanager
from pathlib import Path

from psycopg2 import sql

from db import get_connection

PG_ENCODING = {"utf-8": "UTF8", "utf-8-sig": "UTF8", "latin-1": "LATIN1", "cp1252": "WIN1252"}


@contextmanager
def open_binary(path, member=None):
    if member:
        with zipfile.ZipFile(path) as z, z.open(member) as fh:
            yield fh
    else:
        with open(path, "rb") as fh:
            yield fh


def read_header(path, member, delimiter, encoding):
    with open_binary(path, member) as fh:
        first = fh.readline()
    if encoding == "utf-8-sig" and first.startswith(codecs.BOM_UTF8):
        first = first[len(codecs.BOM_UTF8):]
    return next(csv.reader(io.StringIO(first.decode(encoding)), delimiter=delimiter))


def load(path, table, member=None, delimiter=",", encoding="utf-8", truncate=True, conn=None):
    own = conn is None
    conn = conn or get_connection()
    header = read_header(path, member, delimiter, encoding)
    target = sql.Identifier("raw", table)
    with conn.cursor() as cur:
        cur.execute("SELECT count(*) FROM information_schema.columns WHERE table_schema = 'raw' AND table_name = %s", (table,))
        n_cols = cur.fetchone()[0]
        if n_cols != len(header):
            raise SystemExit(f"raw.{table} has {n_cols} columns but {Path(path).name} has {len(header)}: {header}")
        if truncate:
            cur.execute(sql.SQL("TRUNCATE {}").format(target))
        copy_stmt = sql.SQL("COPY {} FROM STDIN WITH (FORMAT csv, HEADER true, DELIMITER {}, ENCODING {})").format(
            target, sql.Literal(delimiter), sql.Literal(PG_ENCODING[encoding]))
        t0 = time.time()
        with open_binary(path, member) as fh:
            cur.copy_expert(copy_stmt.as_string(conn), fh, size=1 << 20)
        cur.execute(sql.SQL("SELECT count(*) FROM {}").format(target))
        n = cur.fetchone()[0]
    conn.commit()
    if own:
        conn.close()
    src = f"{Path(path).name}::{member}" if member else Path(path).name
    print(f"raw.{table:<24} {n:>12,} rows  <- {src} ({time.time() - t0:,.0f} s)")
    return n


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("path", help="CSV file, or zip file when --member is given")
    parser.add_argument("table", help="Target table name in schema raw")
    parser.add_argument("--member", help="File name inside the zip")
    parser.add_argument("--delimiter", default=",")
    parser.add_argument("--encoding", default="utf-8", choices=sorted(PG_ENCODING))
    parser.add_argument("--append", action="store_true", help="Do not truncate the table first")
    a = parser.parse_args()
    load(a.path, a.table, a.member, a.delimiter, a.encoding, truncate=not a.append)


if __name__ == "__main__":
    main()
