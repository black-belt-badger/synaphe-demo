# Synaphe Demo architecture

The agent command runs a synthetic review using three public packages pinned by Git commit in Stack. FX and EDGAR remain catalogue entries.

| Owner | State and responsibility |
| --- | --- |
| Bounded AI loop | The application supplies the bulletin revision, lookup registry and pure validator. The script spends two model calls and one tool call. Its temporary exchange history can be discarded once the validated proposal becomes workflow input. |
| Engine and SQLite adapter | The original draft, review signal, publish plan, request receipts, dispatch grant and acknowledgement live in the workflow database and its continuity file. Opening an existing proposal retrieves the original input. |
| Application | The bulletin database holds a per-case authority ID, source records, demo permissions and append-only revisions. The accepted revision and its unique operation key occupy the same row. History is readable independently of the checkpoint. |

The CLI uses one workflow per case and document revision. The case ID, run, reviewer and fixed operation names bind its single decision slot and immutable request IDs. Persisted inputs, plans and receipts let this example reconstruct the same requests. A general host with variable requests must retain exact intents before submission.

A fresh matching Begin grants dispatch. Under an immediate SQLite transaction the receiver checks authorization, expected revision, source and the original operation key. Duplicate approval reuses the recorded decision. After a lost acknowledgement the host queries the receiver by the stable key and checks revision, citation and statement before acknowledging. An absent receipt leaves the attempt unresolved. Changes to source evidence and the decision to request more evidence require human review.

## Related repositories

| Repository | Responsibility |
| --- | --- |
| [synaphe](https://github.com/black-belt-badger/synaphe) | Workflow decisions, scheduling, suspension, recovery, checkpoint contract and Quint models |
| [synaphe-ai](https://github.com/black-belt-badger/synaphe-ai) | Agent behaviour, model and memory interfaces, tool requests and provider adapters |
| [synaphe-persistence](https://github.com/black-belt-badger/synaphe-persistence) | Checkpoint storage implementations and adapter conformance tests |
| [synaphe-demo](https://github.com/black-belt-badger/synaphe-demo) | Executables, application policy, business records and integration examples |

See the [engine architecture](https://github.com/black-belt-badger/synaphe/blob/main/docs/developer/architecture/README.md) for the dependency diagrams. The verification command prints the locked package versions and Git revisions together with the demo revision.

## Offline callers in the test suite

The [R4 follow-up](replay-callers.md) stores a completed agent claim or filing draft under an immutable request. The workflow records one observation. The filing application separately decides whether to publish a reviewed draft against current evidence. These tests leave the bulletin CLI unchanged.
