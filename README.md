# Synaphe Demo

The executable lists the planned FX, local agent and EDGAR examples. It makes no network calls and runs no workflow yet.

```sh
stack test
stack run synaphe-demo -- --list
stack run synaphe-demo -- edgar
```

See the [local architecture](docs/developer/architecture/README.md), the [Synaphe repository map](https://github.com/black-belt-badger/synaphe/blob/main/docs/developer/architecture/README.md) and [contributing guide](CONTRIBUTING.md). The scaffold builds independently with Stack 3.11.1, GHC 9.10.3 and LTS 24.67.
