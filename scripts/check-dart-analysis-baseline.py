#!/usr/bin/env python3
"""Fail when full-project Flutter analyzer diagnostics exceed the reviewed baseline.

The analyzer still runs with the repository's complete analysis_options.yaml. This
script does not suppress diagnostics; it only allows known legacy diagnostics while
changed Dart files are independently required to be clean by CI.
"""
from collections import Counter
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
BASELINE = ROOT / "scripts/dart-analysis-baseline.json"
DIAGNOSTIC_START = re.compile(r"^\s*(error|warning|info)\s+•")
DIAGNOSTIC_END = re.compile(r"•\s*[^•]+:\d+:\d+\s+•\s*([a-z0-9_]+)\s*$")
SUMMARY = re.compile(r"(\d+) issues? found\b")


def parse_diagnostics(output: str) -> Counter[str]:
    counts: Counter[str] = Counter()
    severity: str | None = None
    for line in output.replace("\r", "\n").splitlines():
        start = DIAGNOSTIC_START.match(line)
        if start:
            severity = start.group(1)
        end = DIAGNOSTIC_END.search(line)
        if end:
            if severity is None:
                raise ValueError(f"Analyzer diagnostic has no severity: {line.strip()}")
            counts[f"{severity}.{end.group(1)}"] += 1
            severity = None
    return counts


def main() -> int:
    if not BASELINE.is_file():
        print(f"Missing analyzer baseline: {BASELINE}", file=sys.stderr)
        return 2
    try:
        baseline_data = json.loads(BASELINE.read_text(encoding="utf-8"))
        baseline = Counter(
            {str(key): int(value) for key, value in baseline_data["diagnostics"].items()}
        )
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"Invalid analyzer baseline: {error}", file=sys.stderr)
        return 2

    result = subprocess.run(
        ["flutter", "analyze", "--no-pub"],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        check=False,
    )
    output = result.stdout
    try:
        current = parse_diagnostics(output)
    except ValueError as error:
        print(error, file=sys.stderr)
        print(output, file=sys.stderr)
        return 2

    summary = SUMMARY.search(output)
    no_issues = "No issues found" in output
    if (summary and int(summary.group(1)) != sum(current.values())) or (
        not summary and not no_issues
    ):
        print("Could not reconcile Flutter analyzer output with parsed diagnostics.", file=sys.stderr)
        print(output, file=sys.stderr)
        return 2
    if result.returncode not in (0, 1):
        print(f"flutter analyze exited unexpectedly with status {result.returncode}.", file=sys.stderr)
        print(output, file=sys.stderr)
        return 2

    growth = {
        key: current.get(key, 0) - baseline.get(key, 0)
        for key in set(current) | set(baseline)
        if current.get(key, 0) > baseline.get(key, 0)
    }
    reductions = {
        key: baseline.get(key, 0) - current.get(key, 0)
        for key in set(current) | set(baseline)
        if baseline.get(key, 0) > current.get(key, 0)
    }
    print(
        "Full-project analyzer regression baseline: "
        f"{sum(current.values())} diagnostics (error={sum(v for k, v in current.items() if k.startswith('error.'))}, "
        f"warning={sum(v for k, v in current.items() if k.startswith('warning.'))}, "
        f"info={sum(v for k, v in current.items() if k.startswith('info.'))})."
    )
    if reductions:
        print("Reduced diagnostics:")
        for key, amount in sorted(reductions.items()):
            print(f"  {key}: -{amount}")
    if growth:
        print("New or increased diagnostics exceed the reviewed baseline:", file=sys.stderr)
        for key, amount in sorted(growth.items()):
            print(f"  {key}: +{amount} (current {current.get(key, 0)}, baseline {baseline.get(key, 0)})", file=sys.stderr)
        print(output, file=sys.stderr)
        return 1
    print("No diagnostic category exceeds the reviewed baseline.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
