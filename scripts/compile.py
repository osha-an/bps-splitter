#!/usr/bin/env python3
'''Compile FeeSplitter.sol with a local solc binary.'''
from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'FeeSplitter.sol'
DEFAULT_OUT = ROOT / 'build'


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description='Compile FeeSplitter.sol')
    parser.add_argument('--solc', default='solc', help='solc executable or absolute path')
    parser.add_argument('--out', type=Path, default=DEFAULT_OUT, help='output directory')
    parser.add_argument('--quiet', action='store_true', help='suppress success summary')
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    compiler = shutil.which(args.solc)
    if compiler is None and Path(args.solc).is_file():
        compiler = args.solc
    if compiler is None:
        print(f'solc not found: {args.solc}', file=sys.stderr)
        return 3

    args.out.mkdir(parents=True, exist_ok=True)
    command = [compiler, '--combined-json', 'bin,abi', str(SOURCE)]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != 0:
        sys.stderr.write(result.stderr)
        return 4

    target = args.out / 'FeeSplitter.json'
    target.write_text(result.stdout, encoding='utf-8')
    if not args.quiet:
        print(json.dumps({'source': str(SOURCE), 'out': str(args.out)}, sort_keys=True))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
