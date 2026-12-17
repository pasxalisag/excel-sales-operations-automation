"""Verify the synthetic source data, without Excel or third-party packages."""
from pathlib import Path
from csv import DictReader
from collections import Counter
import datetime as dt

root = Path(__file__).resolve().parents[1] / 'data'
rows = []
for m, totals in enumerate([(12,6,82,129235),(24,12,165,305950),(36,18,251,490125)],1):
    path = root / ('sales' if m < 3 else 'refresh_test') / f'Sales_2025_{m:02}.txt'
    with path.open(encoding='utf-8', newline='') as fh:
        part = list(DictReader(fh, delimiter='\t'))
    assert all(dt.date.fromisoformat(r['OrderDate']).month == m for r in part)
    rows.extend(part)
    ids = Counter(r['LineID'] for r in rows)
    assert '' not in ids and all(n == 1 for n in ids.values())
    result = (len(rows), len({r['OrderID'] for r in rows}),
              sum(int(r['Quantity']) for r in rows),
              sum(int(r['Quantity'])*int(r['UnitNetCents']) for r in rows))
    assert result == totals, (result, totals)
    assert [r['ProductID'] for r in reversed(rows) if r['LineID']=='SO-202501-004-02'] == ['P-005']
    print(path.name, 'verified')
assert sum(n>1 for n in Counter(r['LineID'] for r in rows+rows[:12]).values())==12
