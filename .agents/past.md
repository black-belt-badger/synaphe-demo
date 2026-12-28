# Decision history

- 2026-12-25 — [Synaphe #6](https://github.com/black-belt-badger/synaphe/issues/6) assigns this repository responsibility for example applications so integration dependencies stay outside the libraries. [Issue #1](https://github.com/black-belt-badger/synaphe-demo/issues/1) establishes the Stack scaffold.

## First integrated example

Issue #3 uses a synthetic bulletin and deterministic source lookup for the first cross-package caller. The receiver records the accepted revision and stable effect key together, allowing recovery after a lost acknowledgement.
