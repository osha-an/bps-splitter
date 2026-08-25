# Operations

## Deployment checklist

1. Compile with `python3 scripts/compile.py --out build`.
2. Confirm `shares()` returns recipients in the intended payout order.
3. Verify the basis-point total is exactly `10000`.
4. Fund the contract with a small `split()` call before production value.
5. Publish the ABI and the deployed address in the team runbook.

## Event catalog

| Event | Purpose | Indexed fields |
| --- | --- | --- |
| `OwnershipTransferred` | Records admin handover. | previousOwner, newOwner |
| `RecipientsConfigured` | Captures a full table replacement. | operator |
| `ShareUpdated` | Captures a single share change. | recipient |
| `Distribution` | Summarizes one split call. | operator |
| `Payout` | Records each recipient transfer. | recipient |
| `DustSwept` | Records rounding dust sent to the final recipient. | recipient |

## Share policy

- Shares use basis points: `10000` equals 100 percent.
- Every configuration must sum to `10000`; partial tables are rejected.
- Duplicate recipients are rejected to keep accounting unambiguous.
- Zero addresses are rejected because value cannot be recovered from them.

## Failure handling

- A failed transfer reverts the whole split, including earlier payouts.
- Reentrancy is blocked for the duration of `split()`.
- `previewSplit()` is view-only and never transfers value.

## Gas notes

- Recipient storage is read in a loop; keep the table small for predictable gas.
- Event volume grows with recipient count; indexers should batch by transaction hash.
- Rounding dust is intentionally assigned to the final recipient.
