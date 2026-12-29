"""Export Sales_Operations_V2.xlsx as M source. Python 3.10+, standard library.

Run scripts/export_m_v2.py [--list | --check] from any working directory.
Only power_query/v2/Section1.m and power_query/v2/queries/*.pq are generated.
The workbook is opened read-only. Exporting never executes or refreshes M.
"""
import argparse
import base64
import io
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[1]
BOOK = ROOT / "Sales_Operations_V2.xlsx"
OUT = ROOT / "power_query" / "v2"
CORE = {"cfg_Settings", "cfg_QualityRules", "fnProcessSales", "fnReconcile",
        "fnQualityGate", "fnReadSales", "fnValidateSales"}


def read_section(path):
    parts = []
    with ZipFile(path, "r") as book:
        for name in book.namelist():
            if re.fullmatch(r"customXml/item[0-9]+\.xml", name):
                xml = ET.fromstring(book.read(name))
                if xml.tag.split("}")[-1] == "DataMashup":
                    parts.append(base64.b64decode("".join((xml.text or "").split()),
                                                  validate=True))
    if len(parts) != 1:
        raise ValueError(f"Expected one DataMashup, found {len(parts)}")
    raw = parts[0]
    if len(raw) < 8:
        raise ValueError("Incomplete DataMashup header")
    size = int.from_bytes(raw[4:8], "little")
    if not 0 < size <= len(raw) - 8:
        raise ValueError("Invalid DataMashup package length")
    with ZipFile(io.BytesIO(raw[8:8 + size])) as package:
        sections = [n for n in package.namelist()
                    if n.startswith("Formulas/") and n.endswith(".m")]
        if sections != ["Formulas/Section1.m"]:
            raise ValueError(f"Unexpected M sections: {sections}")
        return package.read(sections[0]).decode("utf-8-sig").replace("\r\n", "\n")


def statements(code):
    """Split at semicolons outside M strings, quoted identifiers and comments."""
    start = i = 0
    while i < len(code):
        if code.startswith("//", i):
            end = code.find("\n", i + 2)
            i = len(code) if end < 0 else end + 1
        elif code.startswith("/*", i):
            end = code.find("*/", i + 2)
            if end < 0:
                raise ValueError("Unclosed M comment")
            i = end + 2
        elif code[i] == '"':
            i += 1
            while True:
                end = code.find('"', i)
                if end < 0:
                    raise ValueError("Unclosed M string or quoted identifier")
                i = end + 1
                if not code.startswith('"', i):
                    break
                i += 1
        else:
            if code[i] == ";":
                yield code[start:i]
                start = i + 1
            i += 1
    if re.sub(r"//[^\n]*|/\*.*?\*/", "", code[start:], flags=re.S).strip():
        raise ValueError("Unterminated M definition")


def split_queries(code):
    chunks = iter(statements(code))
    if not re.fullmatch(r"\s*section\s+Section1\s*", next(chunks, "")):
        raise ValueError("Expected section Section1")
    queries = {}
    seen = set()
    for chunk in chunks:
        match = re.match(
            r'^(?:\s|//[^\n]*\n|/\*.*?\*/)*'
            r'(?:\[(?:[^"\]]|"(?:[^"]|"")*")*\]\s*)?'
            r'shared\s+(#"(?:[^"]|"")*"|[\w.]+)\s*=', chunk, flags=re.S)
        if not match:
            raise ValueError(f"Unsupported M declaration: {chunk.strip()[:65]}")
        name = match.group(1)
        if name.startswith('#"'):
            name = name[2:-1].replace('""', '"')
        if (not re.fullmatch(r"[\w][\w .-]*", name) or name.endswith((".", " "))
                or re.match(r"(?i)^(con|prn|aux|nul|com\d|lpt\d)(\.|$)", name)):
            raise ValueError(f"Unsupported output name: {name!r}")
        if name.casefold() in seen:
            raise ValueError(f"Duplicate query filename: {name}")
        seen.add(name.casefold())
        expression = chunk[match.end():].strip()
        if not expression:
            raise ValueError(f"Empty expression: {name}")
        queries[name] = expression + "\n"
    return queries


def run(mode):
    code = read_section(BOOK)
    queries = split_queries(code)
    print(f"{len(queries)} shared queries in {BOOK.name}")
    if mode == "list":
        print("\n".join(sorted(queries)))
        return
    missing = CORE.difference(queries)
    if missing:
        raise ValueError("Missing V2 queries: " + ", ".join(sorted(missing)))
    folder = OUT / "queries"
    outputs = {OUT / "Section1.m": code}
    outputs.update({folder / f"{name}.pq": body for name, body in queries.items()})
    stale = set(folder.glob("*.pq")).difference(outputs)
    if stale:
        raise ValueError("Review obsolete files: " + ", ".join(sorted(p.name for p in stale)))
    if mode == "check":
        changed = [p.name for p, expected in outputs.items()
                   if not p.is_file() or p.read_text(encoding="utf-8-sig") != expected]
        if changed:
            raise ValueError("Missing or outdated: " + ", ".join(changed))
        print("OK: V2 source files match the saved workbook.")
    else:
        folder.mkdir(parents=True, exist_ok=True)
        for path, body in outputs.items():
            path.write_bytes(body.encode("utf-8"))
        print(f"Exported Section1.m and {len(queries)} .pq files to {OUT}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--list", action="store_true", help="List queries without writing files")
    group.add_argument("--check", action="store_true", help="Check saved exports without writing")
    options = parser.parse_args()
    try:
        run("list" if options.list else "check" if options.check else "export")
    except (OSError, ValueError, BadZipFile, KeyError, ET.ParseError) as error:
        sys.exit(f"ERROR: {error}")
