# bps-splitter

Basis-point fee splitter for teams that need deterministic on-chain payouts.

## Quick start

```sh
git clone https://github.com/osha-an/bps-splitter.git
cd bps-splitter
python3 scripts/compile.py --out build
```

The compile helper expects `solc` on `PATH` or supplied with `--solc`.

## Compile helper flags

| Flag | Default | Purpose |
| --- | --- | --- |
| `--solc` | `solc` | Compiler executable or absolute path. |
| `--out` | `build` | Directory for `FeeSplitter.json`. |
| `--quiet` | off | Suppress the JSON summary on success. |

## Environment

| Variable | Effect |
| --- | --- |
| `SOLC` | Not read by the helper; pass `--solc` explicitly. |
| `PATH` | Used to resolve the default `solc` binary. |

## Exit codes

| Code | Meaning |
| --- | --- |
| `0` | Compilation completed and ABI/bin were written. |
| `2` | Argument parsing failed. |
| `3` | `solc` could not be found. |
| `4` | `solc` returned a compilation error. |

## Sample input

```sh
python3 scripts/compile.py --solc /usr/local/bin/solc --out build
```

## Sample output

```text
source=/work/FeeSplitter.sol
out=build
```

## Contract surface

- `split()` splits `msg.value` by the configured shares and emits payout events.
- `shares()` returns recipient addresses and basis-point shares.
- `previewSplit(amount)` returns expected payouts without moving value.
- `configureRecipients()` replaces the table and requires a 10,000 total.
- `updateShare()` adjusts one share while preserving the total.

## Checks

```sh
solc --bin --abi FeeSplitter.sol >/dev/null
python3 scripts/compile.py --out build --quiet
```

Share totals must equal 10,000 basis points. Rounding dust goes to the final recipient.
