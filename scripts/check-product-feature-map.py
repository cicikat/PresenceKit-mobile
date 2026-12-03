#!/usr/bin/env python3
"""Validate that feature-map source/test references exist in this checkout."""
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
MAP = ROOT / "docs/product-feature-map.md"
text = MAP.read_text(encoding="utf-8")
# Only backtick paths in the feature table are source/test references.
refs = sorted(set(re.findall(r"`((?:lib|test)/[^`]+\.dart)`", text)))
missing = [ref for ref in refs if not (ROOT / ref).is_file()]
if not refs:
    print("Feature map contains no verifiable source/test references", file=sys.stderr)
    sys.exit(1)
if missing:
    print("Missing feature-map references:", *missing, sep="\n- ", file=sys.stderr)
    sys.exit(1)
print(f"Feature map references verified: {len(refs)} existing Dart files")
