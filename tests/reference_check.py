"""Hitung hasil pembanding independen dari CSV; tidak mengeksekusi SQL."""
import csv
from collections import Counter, defaultdict
from datetime import date
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

root = Path(__file__).resolve().parents[1]
with (root / "data/service_requests_raw.csv").open(encoding="utf-8", newline="") as f:
    raw = list(csv.DictReader(f))
with (root / "data/unit_mapping.csv").open(encoding="utf-8", newline="") as f:
    mapping = list(csv.DictReader(f))

assert len(raw) == 1500 and len(mapping) == 6
clean = {}
for row in raw:
    row = {k: v.strip() for k, v in row.items()}
    row["status"] = row["status"].lower()
    row["date_received"] = date.fromisoformat(row["date_received"])
    row["date_completed"] = date.fromisoformat(row["date_completed"]) if row["date_completed"] else None
    assert row["status"] in {"selesai", "diproses", "ditolak"}
    assert (row["status"] == "diproses") == (row["date_completed"] is None)
    assert row["request_id"] not in clean or clean[row["request_id"]] == row
    clean[row["request_id"]] = row

assert len(clean) == 1450
assert Counter(r["status"] for r in clean.values()) == {"selesai": 1129, "diproses": 198, "ditolak": 123}
assert len({m["unit_code"] for m in mapping}) == 5

by_unit, by_service = defaultdict(list), defaultdict(list)
for r in clean.values():
    match = [m for m in mapping if m["unit_name"] == r["unit_name"]
             and date.fromisoformat(m["valid_from"]) <= r["date_received"] <= date.fromisoformat(m["valid_to"])]
    assert len(match) == 1, r["request_id"]
    days = (r["date_completed"] - r["date_received"]).days if r["date_completed"] else None
    assert days is None or days >= 0
    m = match[0]
    by_unit[(m["unit_code"], m["unit_name"])].append(days)
    by_service[r["service_type"]].append(days)

assert len(by_service) == 5
assert len(by_unit) == 6
assert len(by_unit[("U05", "Pusat Data dan Informasi")]) == 153
assert len(by_unit[("U05", "Pusat Data dan Teknologi Informasi")]) == 154

print(f"Staging: {len(raw)} | Clean: {len(clean)} | Expected fact: {len(clean)}")
print(f"Duplikat dibuang: {len(raw) - len(clean)}")
for name, groups in (("Unit", by_unit), ("Jenis layanan", by_service)):
    print(f"\n{name}: jumlah | berdurasi | belum selesai | rata-rata hari")
    for key, days in sorted(groups.items()):
        known = [d for d in days if d is not None]
        avg = (Decimal(sum(known)) / len(known)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        label = " - ".join(key) if isinstance(key, tuple) else key
        print(f"{label}: {len(days)} | {len(known)} | {len(days) - len(known)} | {avg}")
print("\nPASS: pemeriksaan independen CSV (bukan pengujian PostgreSQL).")
