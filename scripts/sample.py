"""Generate fictional ERP text exports for the Power Query exercise. Python 3.9+."""
from pathlib import Path
from datetime import date
import random
import sys

ROOT = Path(__file__).resolve().parents[1]
HEADER = "LineID OrderID OrderDate CustomerID ProductID Quantity UnitNetCents".split()

def month_data(month):
    rng = random.Random(4200 + month)
    rows = []
    for order in range(1, 7):
        order_id = f"SO-2025{month:02}-{order:03}"
        stamp = date(2025, month, 4*order).isoformat()
        customer = f"C-{rng.randint(1, 8):03}"
        for line, product in enumerate(rng.sample(range(1, 6), 2), 1):
            price = [895, 1250, 1495, 2240, 3575][product - 1]
            rows.append([f"{order_id}-{line:02}", order_id, stamp, customer,
                         f"P-{product:03}", str(rng.randint(1, 12)), str(price)])
    rng.shuffle(rows)
    return rows

def write(path, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = ''.join('\t'.join(row) + '\r\n' for row in [HEADER] + rows).encode('utf-8')
    if path.exists() and path.read_bytes() != data:
        sys.exit(f"Changed file protected: {path}. Move it before regenerating.")
    path.write_bytes(data)

if __name__ == "__main__":
    for m in (1, 2, 3):
        folder = 'sales' if m < 3 else 'refresh_test'
        write(ROOT / 'data' / folder / f'Sales_2025_{m:02}.txt', month_data(m))
