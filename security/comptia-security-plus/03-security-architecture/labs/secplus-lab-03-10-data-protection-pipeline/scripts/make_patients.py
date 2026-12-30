#!/usr/bin/env python3
"""Generate a synthetic patient table for Security+ lab 03-10 (deterministic, fake people only).

  make_patients.py <out.csv> [rows]
"""
import csv
import random
import sys

FIRST = ["Lena", "Sam", "Mei", "Jonas", "Amira", "Tomas", "Noah", "Ines", "Ravi", "Olga", "Kofi", "Sara"]
LAST = ["Ortiz", "Okafor", "Tanaka", "Berg", "Haddad", "Novak", "Silva", "Kowalski", "Rao", "Ivanova"]
DIAG = ["asthma", "diabetes type 2", "hypertension", "migraine", "eczema", "influenza"]
ZIPS = ["10115", "10117", "10119", "10243", "10245", "10247"]


def main(out: str, rows: int) -> int:
    rnd = random.Random(803)  # noqa: S311 - synthetic data, not security relevant
    with open(out, "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["patient_id", "name", "email", "dob", "sex", "zip", "diagnosis", "visit_date"])
        for i in range(rows):
            fn, ln = rnd.choice(FIRST), rnd.choice(LAST)
            y, m, d = rnd.randint(1940, 2015), rnd.randint(1, 12), rnd.randint(1, 28)
            w.writerow([f"P{1000 + i}", f"{fn} {ln}", f"{fn.lower()}.{ln.lower()}{i}@example.com",
                        f"{y}-{m:02d}-{d:02d}", rnd.choice("FM"), rnd.choice(ZIPS), rnd.choice(DIAG),
                        f"2026-{rnd.randint(1, 11):02d}-{rnd.randint(1, 28):02d}"])
    print(f"wrote {rows} rows to {out}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 60))
