# Event catalog

The splitter emits enough detail to rebuild payouts without reading storage.

## Distribution lifecycle

1. `RecipientsConfigured` records the active table.
2. `Distribution` opens a split summary.
3. `Payout` records each recipient transfer.
4. `DustSwept` records rounding value sent to the final recipient.

## Indexing notes

- Filter `Payout` by recipient to build per-address totals.
- Use `Distribution` for transaction-level counts.
- Treat `DustSwept` as part of the final recipient payout.
- `ShareUpdated` is emitted before `RecipientsConfigured` during single-share edits.
- Batch by transaction hash when a split has many recipients.

## Field guide

| Event | Key fields |
| --- | --- |
| `Distribution` | operator, totalAmount, recipientCount |
| `Payout` | recipient, amount, share |
| `DustSwept` | recipient, amount |
| `ShareUpdated` | recipient, previousShare, newShare |
