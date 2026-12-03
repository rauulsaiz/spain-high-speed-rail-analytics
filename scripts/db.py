"""Shared PostgreSQL connection helper (reads credentials from the project's .env)."""
import os
from pathlib import Path

import psycopg2
from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[1]


def get_connection(dbname=None):
    load_dotenv(ROOT / ".env")
    return psycopg2.connect(
        host=os.getenv("PG_HOST", "localhost"),
        port=os.getenv("PG_PORT", "5432"),
        dbname=dbname or os.getenv("PG_DB", "rail"),
        user=os.getenv("PG_USER"),
        password=os.getenv("PG_PASSWORD"),
    )
