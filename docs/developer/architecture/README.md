# Synaphe Demo architecture

The executable lists the planned FX, local agent and EDGAR examples. It makes no network calls and runs no workflow yet.

## Planned examples

| Command | Planned behaviour | Libraries |
| --- | --- | --- |
| `fx` | Request a quote, accept it, submit an order and record execution | Engine only |
| `agent` | Ask local Ollama to select a tool and use its result | Engine and AI |
| `edgar` | Fetch a filing, analyse it, pause for review, restart and publish after approval | Engine, AI and persistence |

The demo owns the filing selection, approval policy, business records and action interpreters. An agent can request publication. The application must check approval before allowing that action.

Exercise the crash between successful publication and recording the outcome. A checkpoint cannot establish whether the external service acted. Compare retry with receiver-side deduplication using a stable action ID.

## Related repositories

| Repository | Responsibility |
| --- | --- |
| [synaphe](https://github.com/black-belt-badger/synaphe) | Workflow decisions, scheduling, suspension, recovery, checkpoint contract and Quint models |
| [synaphe-ai](https://github.com/black-belt-badger/synaphe-ai) | Agent behaviour, model and memory interfaces, tool requests and provider adapters |
| [synaphe-persistence](https://github.com/black-belt-badger/synaphe-persistence) | Checkpoint storage implementations and adapter conformance tests |
| [synaphe-demo](https://github.com/black-belt-badger/synaphe-demo) | Executables, application policy, business records and integration examples |

See the [engine architecture](https://github.com/black-belt-badger/synaphe/blob/main/docs/developer/architecture/README.md) for the dependency diagrams. The libraries have no cross-repository build dependencies at this stage.
