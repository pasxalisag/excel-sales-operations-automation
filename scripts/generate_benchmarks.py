"""Run from the sales repository root with Python 3.9+. Uses only the standard library."""
import argparse
import csv
import random
import shutil
import tempfile
from datetime import date, timedelta
from pathlib import Path

FIELDS = 'LineID OrderID OrderDate CustomerID ProductID Quantity UnitNetCents'.split()
NOTE_KEY = 'SO-202501-004-02'
BOOK = 'Sales_Operations_V2.xlsx'
SIZES = (24, 1000, 10000, 100000)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def read(path, schema=None):
    with path.open(encoding='utf-8-sig', newline='') as f:
        rows = csv.DictReader(f, delimiter='\t')
        if schema:
            require(rows.fieldnames == schema, f'Unexpected columns in {path}')
        yield from rows


def active(folder, kind):
    result, seen = {}, set()
    for row in read(folder / (kind + 's.txt')):
        key = row[kind + 'ID'].strip()
        require(key and key not in seen, f'Invalid or duplicate {kind} ID: {key}')
        seen.add(key)
        if row[kind + 'Status'].strip() == 'ACTIVE':
            result[key] = int(row['StandardPriceCents']) if kind == 'Product' else 1
            require(result[key] > 0, f'Invalid price: {key}')
    require(result, f'No active {kind} records')
    return result


def create_sales(folder, size, customers, prices):
    # Retain January and February as the first 24 lines, including the manual note.
    # All larger cases share the same prefix of the deterministic order stream.
    rng = random.Random(42)
    customers = sorted(customers)
    products = sorted(prices)
    if size == 24:
        return
    with (folder / 'Sales_2025_03.txt').open('w', encoding='utf-8', newline='') as f:
        writer = csv.writer(f, delimiter='\t')
        writer.writerow(FIELDS)
        for n in range(1, (size - 24) // 2 + 1):
            order = f'SO-202503-{n:05d}'
            day = date(2025, 3, 1) + timedelta(days=rng.randrange(31))
            buyer = rng.choice(customers)
            for i, product in enumerate(rng.sample(products, 2), 1):
                writer.writerow([f'{order}-{i:02d}', order, day.isoformat(), buyer,
                                 product, rng.randint(1, 12), prices[product]])


def verify(case, size):
    # Re-read the on-disk files independently of generation and Power Query.
    masters = case / 'data/master'
    customers, prices = active(masters, 'Customer'), active(masters, 'Product')
    lines, orders = set(), {}
    units = cents = 0
    for path in sorted((case / 'data/sales_v2').glob('Sales_*.txt')):
        for row in read(path, FIELDS):
            line, order, day, customer, product, qty, price = (row[k] for k in FIELDS)
            require(line and line not in lines and order, f'Invalid key: {line}')
            require(line.startswith(order + '-'), f'Wrong order: {line}')
            require(date.fromisoformat(day).isoformat() == day, f'Invalid date: {day}')
            require(customer in customers and product in prices, f'Invalid reference: {line}')
            require(all(x.isascii() and x.isdigit() and int(x) > 0 for x in (qty, price)),
                    f'Invalid quantity or price: {line}')
            require(orders.setdefault(order, (customer, day)) == (customer, day),
                    f'Inconsistent order: {order}')
            if line == NOTE_KEY:
                require((customer, product, qty, price) == ('C-002', 'P-005', '9', '3575'),
                        'Unexpected delivery-note line')
            lines.add(line)
            units += int(qty)
            cents += int(qty) * int(price)
    require(NOTE_KEY in lines and len(lines) == size and len(orders) == size // 2,
            f'Unexpected totals or missing note key in {case}')
    if size == 24:
        require((units, cents) == (165, 305950), 'Jan-Feb baseline mismatch')
    return [size, len(orders), units, cents, f'{cents//100}.{cents%100:02d}', size + 19]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--data-only', action='store_true', help='Skip workbook copies')
    args = parser.parse_args()
    root = Path.cwd()
    masters = root / 'data/master'
    customers, prices = active(masters, 'Customer'), active(masters, 'Product')
    if not args.data_only:
        require((root / BOOK).is_file(), f'Run from the folder containing {BOOK}')
        require(not (root / ('~$' + BOOK)).exists(), 'Close the V2 Excel workbook first.')
    out = Path(tempfile.mkdtemp(prefix='V2-bench-', dir=str(root.parent)))
    print('Output:', out)
    totals = []
    for size in SIZES:
        case = out / str(size)
        sales = case / 'data/sales_v2'
        sales.mkdir(parents=True)
        (case / 'data/master').mkdir()
        for name in ['Customers.txt', 'Products.txt']:
            shutil.copyfile(masters / name, case / 'data/master' / name)
        for name in ['Sales_2025_01.txt', 'Sales_2025_02.txt']:
            shutil.copyfile(root / 'data/sales_v2' / name, sales / name)
        create_sales(sales, size, customers, prices)
        result = verify(case, size)
        if not args.data_only:
            shutil.copyfile(root / BOOK, case / BOOK)
        totals.append(result)
        print(f'{size:>6} lines | {result[1]:>5} orders | {result[2]:>6} units | EUR {result[4]}')
    with (out / 'expected.csv').open('w', newline='', encoding='utf-8-sig') as f:
        writer = csv.writer(f, delimiter=';')
        writer.writerow(['OrderLines', 'Orders', 'Units', 'NetSalesCents', 'NetSalesEUR',
                         'ExpectedRowsIfClean'])
        writer.writerows(totals)
    with (out / 'timings.csv').open('w', newline='', encoding='utf-8-sig') as f:
        writer = csv.writer(f, delimiter=';')
        writer.writerow(['OrderLines', 'FirstSeconds', 'SecondSeconds', 'ThirdSeconds',
                         'QualityPass', 'ReconciliationPass', 'SalesStatus', 'Notes'])
        for size in SIZES:
            writer.writerow([size] + [''] * 7)
    print('Verified sales files. Excel refresh and the Notes table must be checked in Excel.')


if __name__ == '__main__':
    main()
