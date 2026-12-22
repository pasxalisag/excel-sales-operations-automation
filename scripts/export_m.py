"""Export the workbook's Power Query section without opening Excel. Python 3.9+."""
import argparse
import base64
import io
from pathlib import Path
import re
import struct
import xml.etree.ElementTree as ET
from zipfile import ZipFile


def extract(path):
    with ZipFile(path) as book:
        sheets = ET.fromstring(book.read("xl/workbook.xml")).find("{*}sheets")
        if sorted(s.get("name") for s in sheets) != sorted(
            ["Config", "Sales", "Data Quality", "Exceptions", "Reconciliation", "Notes"]
        ):
            raise ValueError("Expected the six final workbook sheets.")
        parts = []
        for name in book.namelist():
            if re.fullmatch(r"customXml/item[0-9]+\.xml", name):
                element = ET.fromstring(book.read(name))
                if element.tag.split("}")[-1] == "DataMashup":
                    parts.append(base64.b64decode(element.text))
    if len(parts) != 1:
        raise ValueError("Expected one DataMashup XML part.")
    raw = parts[0]
    length = struct.unpack_from("<I", raw, 4)[0]
    with ZipFile(io.BytesIO(raw[8:8+length])) as package:
        code = package.read("Formulas/Section1.m").decode("utf-8-sig")
    names = re.findall(r'(?m)^shared\s+([^=\r\n]+?)\s*=', code)
    required = {"ctl_SalesStatus", "ctl_QualityRules", "ctl_QualityResults",
                "ctl_SalesReady", "rpt_Sales", "rpt_Reconciliation",
                "rpt_Exceptions", "rpt_DataQualitySummary", "test_ExceptionRegression"}
    if len(names) != 50 or len(set(names)) != 50 or "test_Performance" in names or not required.issubset(names):
        raise ValueError(f"Unexpected query inventory ({len(names)} definitions).")
    if len([n for n in names if n.startswith("qa_")]) != 14:
        raise ValueError("Expected 14 quality queries.")
    text = "\n".join(line.rstrip() for line in code.splitlines()).rstrip() + "\n"
    return text.encode("utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    result = extract(root / "Sales_Operations.xlsx")
    target = root / "power_query/Section1.m"
    if args.check:
        if not target.exists() or target.read_text(encoding="utf-8-sig") != result.decode():
            raise SystemExit("Section1.m is missing or out of date.")
    else:
        target.write_bytes(result)
    print("OK: 6 sheets, 50 M definitions, 14 QA queries. Excel refresh not tested.")
