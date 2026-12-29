"""Read-only regression tests for the Jan-Apr 2025 V2 sample, Python 3.10+.

Run python scripts/check_v2.py from the project root. No Excel refresh or writes.
The baseline is intentionally fixed. Review the controls for new sample months.
"""
import csv
import unittest
from datetime import date
from decimal import Decimal, ROUND_HALF_UP
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
SALES = DATA / "sales_v2"
FIELDS = "LineID OrderID OrderDate CustomerID ProductID Quantity UnitNetCents".split()
# Lines, distinct orders, units, net sales in cents
EXPECTED = {
    "2025_01": (12, 6, 82, 129235),
    "2025_02": (12, 6, 83, 176715),
    "2025_03": (12, 6, 86, 184175),
    "2025_04": (12, 6, 82, 129235),
}


def read_rows(path, fields=None):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream, delimiter="\t", strict=True)
        if fields and reader.fieldnames != fields:
            raise ValueError(f"{path.name}: unexpected header {reader.fieldnames}")
        rows = []
        for row in reader:
            if None in row or any(not v or not v.strip() for v in row.values()):
                raise ValueError(f"{path.name}:{reader.line_num}: missing or extra field")
            rows.append({k: v.strip() for k, v in row.items()})
        return rows


def totals(rows):
    units = sum(int(r["Quantity"]) for r in rows)
    cents = sum(int(r["Quantity"]) * int(r["UnitNetCents"]) for r in rows)
    return len(rows), len({r["OrderID"] for r in rows}), units, cents


class SalesV2(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.months = {m: read_rows(SALES / f"Sales_{m}.txt", FIELDS) for m in EXPECTED}
        cls.rows = [row for rows in cls.months.values() for row in rows]

    def test_file_set(self):
        names = {p.name for p in SALES.iterdir() if p.name.lower().startswith("sales_")
                 and p.suffix.lower() == ".txt"}
        self.assertEqual(names, {f"Sales_{m}.txt" for m in EXPECTED})

    def test_sales_lines(self):
        seen = set()
        orders = {}
        for month, rows in self.months.items():
            for n, row in enumerate(rows, 2):
                line, order = row["LineID"], row["OrderID"]
                with self.subTest(month=month, row=n, line=line):
                    self.assertNotIn(line, seen)
                    seen.add(line)
                    self.assertTrue(line.startswith(order + "-"))
                    day = date.fromisoformat(row["OrderDate"])
                    self.assertEqual(day.strftime("%Y_%m"), month)
                    details = day, row["CustomerID"]
                    self.assertEqual(orders.setdefault(order, details), details)
                    for key in ("Quantity", "UnitNetCents"):
                        self.assertRegex(row[key], r"^[0-9]+$", key)
                        self.assertGreater(int(row[key]), 0, key)

    def test_master_references(self):
        for entity in ("Customer", "Product"):
            key = entity + "ID"
            rows = read_rows(DATA / "master" / f"{entity}s.txt")
            master = {row[key]: row for row in rows}
            self.assertEqual(len(master), len(rows), f"Duplicate {key}")
            for ref in sorted({row[key] for row in self.rows}):
                with self.subTest(entity=entity, reference=ref):
                    self.assertIn(ref, master)
                    self.assertEqual(master[ref][entity + "Status"], "ACTIVE")

    def test_monthly_controls(self):
        for month, rows in self.months.items():
            with self.subTest(month=month):
                self.assertEqual(totals(rows), EXPECTED[month])

    def test_dashboard_controls(self):
        actual = totals(self.rows)
        self.assertEqual(actual, (48, 24, 333, 619360))
        lines, orders, units, cents = actual
        net = Decimal(cents) / 100
        avg = (net / orders).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        self.assertEqual(avg, Decimal("258.07"))
        print(f"Source: {lines} lines | {orders} orders | {units} units | "
              f"EUR {net:.2f} | AOV EUR {avg:.2f}", flush=True)


if __name__ == "__main__":
    unittest.main(verbosity=2)
