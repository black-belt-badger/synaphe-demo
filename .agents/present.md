# Current state

The agent CLI runs an offline bulletin review with the public Synaphe engine, AI and persistence packages. The [walkthrough](../docs/user/README.md) covers restart, refusal, stale revisions and duplicate approval. The verification script exercises process kills on either side of the receiver write. FX and EDGAR are planned scenarios.

The [replay tests](../docs/developer/architecture/replay-callers.md) exercise a scripted bounded agent and synthetic offline filing review with reopened SQLite. These are test fixtures. The bulletin remains the runnable review CLI.
