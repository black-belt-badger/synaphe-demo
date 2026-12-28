# Can two callers reuse a saved answer safely?

The [bounded agent and offline filing scenarios](../requirements/reference-scenarios.md) both reused a completed answer after SQLite reopened. Neither caller repeated a callback. When a filing changed, a lookup by storage position alone returned the old increase of 20 units. Checking the request rejected that lookup. A fresh analysis found 30 units.

**Recommendation.** Keep the binding check in the application for now. Both callers can use the existing storage port. They share the mechanics of recording a completed answer, but they need different evidence checks. This experiment provides no reason to require persistence for an ordinary AI call or to add a resumable AI API.

## What was measured

[The schedules](../../../test/ReplaySpec.hs) count actual calls to the scripted model, lookup and retrieval functions. A write means a committed publication row in the separate receiver database. Storing a workflow observation does not count as a publication. Each schedule starts with new files.

| Operation | Expected and observed result | New model calls | New lookups or retrievals | New publications |
| --- | --- | ---: | ---: | ---: |
| Run the agent on S1 | `provisional [S1]` | 2 | 1 | 0 |
| Analyse 100 and 120, in either retrieval order | Revision 1, +20, citations A and B | 1 | 2 | 0 |
| Reopen and replay both answers | Same claim and draft | 0 | 0 | 0 |
| Change each of six fields for each caller, then swap callers | 14 conflicts, both originals still readable | 0 | 0 | 0 |
| Omit B or give B two conflicting values, per case | Abstain and replay the abstention | 0 | 2 | 0 |
| Change B to 130 at revision 2 and approve the old draft twice | Two stale decisions, no receipt | 0 | 0 | 0 |
| Analyse the new revision at a fresh position | Revision 2, +30, citations A and B | 1 | 2 | 0 |
| Approve it, discard the acknowledgement, reopen and repeat approval | Matching receipt, one publication in total | 0 | 0 | 1 |

A separate interruption discards the agent's answer after its third callback and before recording it. Two retries return `Held`. The counters stay at two model calls and one lookup. A start without a recorded answer cannot establish how much work ran. Only the test observer knows the actual count.

## Where the check belongs

[The R4 engine experiment](https://github.com/black-belt-badger/synaphe/blob/e573350d52ee4a36cca073205739bd1d38802bf7/verification/binding/README.md) checks a pending worker action. This test takes the caller's perspective. [The test host](../../../test/Replay/Store.hs) keeps the business key and operation ID fixed for an occupied position. It binds the workflow family, context, codec, callback budget, action and arguments in the start input. Only a newly created start calls the application. An exact retry checks the operation receipt and business binding before decoding the completed result. A conflicting retry cannot consume or replace it.

[The agent](../../../test/Replay/Agent.hs) runs the public bounded loop and checks its trace against the rules. [The filing caller](../../../test/Replay/Filing.hs) retrieves two sections independently of that loop. The evidence values and revision are part of its request. Completion order is incidental. The deliberately broken `slotOnly` control reads the prior draft for a revised filing because its codec still matches.

[The receiver](../../../test/Replay/Receiver.hs) handles one synthetic filing. Explicit approval checks revision, arithmetic and citations inside the transaction that inserts the publication. The revision is the unique key. Recovery checks the stored change and citations as well. A request for +20 cannot claim the receipt for +30.

## Reproduce and interpret

Run `stack test` from the demo root. The [lock file](../../../stack.yaml.lock) pins synaphe `e573350`, synaphe-ai `cece787` and synaphe-persistence `6a59c82`. Run `verification/review.sh` separately for the existing bulletin process tests and exact revisions. Both suites use synthetic inputs and run offline once the dependencies are installed.

The replay tests use sequential, single-process reopens and a logical clock. They discard an acknowledgement after a real SQLite commit. They do not simulate a power loss, race starts, enforce reviewer permissions, model hidden transport retries or resume individual callbacks. The application supplies trusted immutable inputs and stable rule versions. A changed definition needs a new binding. The fixture measures callback counts and outcomes. Provider billing and restart performance remain unmeasured.
