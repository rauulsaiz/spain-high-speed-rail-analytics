"""Extract Madrid <-> {Barcelona, Sevilla, Malaga, Valencia, Alicante} services from a MERITS dump.

MERITS is the UIC timetable exchange format (EDIFACT): TSDUPD holds stations, SKDUPD holds
train records. A record starts with PRD (train number + RICS company code), followed by POP
(validity period + day bitmap) and POR segments (one per call: station, arrival*departure).

Only what the project needs is kept: operator, origin, destination, departure time and the days
the train runs, for the 5 CNMC LD AV end-to-end routes. Train number is kept as an identifier.

Usage:
    python scripts/merits_to_csv.py                       # latest MERITS zip in data/raw/gtfs/ouigo
    python scripts/merits_to_csv.py path/to/merits.zip -o data/processed/merits_services.csv
"""
import argparse
import csv
import io
import re
import unicodedata
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# RICS codes verified against the ERA Organisation Codes register (teleref.era.europa.eu, 2026-12-03).
OPERATORS = {"1171": "Renfe", "3860": "Iryo", "3780": "Ouigo"}

# Corridor end cities (MERITS station names are upper case, without accents).
ENDPOINTS = {"BARCELONA": "MAD-BCN", "SEVILLA": "MAD-SVQ", "MALAGA": "MAD-AGP",
             "VALENCIA": "MAD-VLC", "ALICANTE": "MAD-ALC"}


def norm(s):
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    return re.sub(r"\s+", " ", s).strip().upper()


def segments(fh):
    for line in io.TextIOWrapper(fh, encoding="latin-1"):
        yield line.rstrip().rstrip("'").split("+")


def read_stations(z, names):
    stations = {}
    with z.open(next(n for n in names if n.startswith("TSDUPD"))) as fh:
        for seg in segments(fh):
            if seg[0] == "ALS" and len(seg) > 2:
                code, _, name = seg[2].partition(":")
                stations.setdefault(code, norm(name))
    return stations


def city_of(name):
    for city in ["MADRID", *ENDPOINTS]:
        if name.startswith(city):
            return city
    return None


def hhmm(t):
    """'1630' or '1045:::1' -> ('16:30', day_offset)."""
    if not t:
        return None, 0
    hm, _, rest = t.partition(":::")
    offset = int(rest) if rest.isdigit() else 0
    return f"{hm[:2]}:{hm[2:4]}", offset


def iter_trains(z, names):
    cur = None
    for n in sorted(x for x in names if x.startswith("SKDUPD")):
        with z.open(n) as fh:
            for seg in segments(fh):
                tag = seg[0]
                if tag == "PRD":
                    if cur:
                        yield cur
                    cur = {"train": seg[1].split(":")[0], "company": seg[2] if len(seg) > 2 else "",
                           "pop": None, "calls": []}
                elif cur is None:
                    continue
                elif tag == "POP" and cur["pop"] is None and len(seg) > 1:
                    cur["pop"] = seg[1]
                elif tag == "POR" and len(seg) > 2:
                    arr, _, dep = seg[2].partition("*")
                    cur["calls"].append((seg[1], arr, dep))
    if cur:
        yield cur


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("zip", nargs="?", help="MERITS zip (default: newest zip with SKDUPD files in data/raw/gtfs/ouigo)")
    ap.add_argument("-o", "--out", default=str(ROOT / "data" / "processed" / "merits_services.csv"))
    args = ap.parse_args()

    if args.zip:
        src = Path(args.zip)
    else:
        cands = [p for p in sorted((ROOT / "data" / "raw" / "gtfs" / "ouigo").glob("*.zip"))
                 if any(n.startswith("SKDUPD") for n in zipfile.ZipFile(p).namelist())]
        src = cands[-1]

    out = Path(args.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    n_trains = n_rows = 0
    with zipfile.ZipFile(src) as z, out.open("w", newline="", encoding="utf-8") as fo:
        names = z.namelist()
        stations = read_stations(z, names)
        w = csv.writer(fo)
        w.writerow(["operator_code", "operator", "train_number", "corridor_key", "origin_uic", "origin_name",
                    "destination_uic", "destination_name", "departure_time", "departure_day_offset",
                    "valid_from", "valid_to", "days_bitmap"])
        for t in iter_trains(z, names):
            n_trains += 1
            if t["company"] not in OPERATORS or not t["pop"]:
                continue
            calls = [(code, city_of(stations.get(code, "")), arr, dep) for code, arr, dep in t["calls"]]
            mad = [i for i, c in enumerate(calls) if c[1] == "MADRID"]
            if not mad:
                continue
            m = re.match(r"\d+:(\d{4}-\d{2}-\d{2})/(\d{4}-\d{2}-\d{2})(?:::(\d+))?", t["pop"])
            if not m:
                continue
            for city, key in ENDPOINTS.items():
                other = [i for i, c in enumerate(calls) if c[1] == city]
                if not other:
                    continue
                # first Madrid call and first endpoint call define the direction of this OD pair
                i, j = (mad[0], other[0]) if mad[0] < other[0] else (other[0], mad[0])
                dep, off = hhmm(calls[i][3])
                w.writerow([t["company"], OPERATORS[t["company"]], t["train"], key,
                            calls[i][0], stations.get(calls[i][0], ""), calls[j][0], stations.get(calls[j][0], ""),
                            dep, off, m[1], m[2], m[3] or ""])
                n_rows += 1
    print(f"{src.name}: {n_trains:,} train records read -> {n_rows:,} corridor services written to {out}")


if __name__ == "__main__":
    main()
