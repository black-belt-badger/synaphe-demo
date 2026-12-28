# Synaphe Demo

Run a human-reviewed bulletin correction through the public Haskell engine, bounded AI loop and SQLite adapter. The scripted model reads source S1 and proposes a revision. The application stores it for review across process exits.

From a clean checkout, run `stack test` followed by `verification/review.sh`. The verification prints all four source revisions and runs offline after dependencies have been installed. See the [CLI walkthrough](docs/user/README.md) to review the case yourself and the [architecture](docs/developer/architecture/README.md) for the recovery protocol.
