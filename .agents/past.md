# Decision history

- 2026-12-25 — [Synaphe #6](https://github.com/black-belt-badger/synaphe/issues/6) assigns this repository responsibility for example applications so integration dependencies stay outside the libraries. [Issue #1](https://github.com/black-belt-badger/synaphe-demo/issues/1) establishes the Stack scaffold.

## First integrated example

Issue #3 uses a synthetic bulletin and deterministic source lookup for the first cross-package caller. The receiver records the accepted revision and stable effect key together, allowing recovery after a lost acknowledgement.

## Replay across two callers

[Issue #7](https://github.com/black-belt-badger/synaphe-demo/issues/7) checks the engine's R4 result against two offline callers. Looking up an answer by position alone reused a change of 20 for evidence that implied 30. Both callers rejected changed bindings with the existing storage port. Keep the shared host in the [research fixtures](../docs/developer/architecture/replay-callers.md) while recovery inside a call remains open.
