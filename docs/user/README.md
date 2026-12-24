# Synaphe Demo

The executable lists the planned FX, local agent and EDGAR examples. It makes no network calls and runs no workflow yet.

```sh
stack test
stack run synaphe-demo -- --list
stack run synaphe-demo -- edgar
```

Use `fx`, `agent` or `edgar` to inspect one example. An unknown name prints usage and exits unsuccessfully.
