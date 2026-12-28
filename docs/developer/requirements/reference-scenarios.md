# Five reference scenarios for Synaphe

These specifications define the inputs and observations for comparing implementations. Run with scripted providers, synthetic data and a logical clock. Count logical requests, actual model and tool invocations, accepted observations, business writes and unresolved operations separately. For recovery experiments also record the remaining budget, persisted bytes and elapsed restart time.

## FX quote and order

Use the engine alone. The application owns quote selection, reservations and the bank ledger. Reuse the [bookshop simulator and its schedules](https://github.com/black-belt-badger/synaphe/blob/1b1b40f/engine-tests/domain/Simulator.hs) as the independent oracle. Give two applicants a shared budget that can cover only one reservation. Deliver a quote and the collection timer in both orders at the same tick. Lose the selected order's fill report and deliver matching late proof after restart.

Compare the chosen quote, reserved amount, orders and bookings against the simulator after each input. A definite rejection releases the hold. Silence preserves the unresolved order. A confirmed fill books once. A duplicate delivery must never spend the budget twice. This is an engine regression today and a proposed standalone public demo.

## Typed extraction

Use a direct model client as the baseline. Supply one synthetic invoice reading “Invoice A17. Total USD 12.50” and an application result type containing invoice ID, currency and integer minor units. A fixed response must validate as A17, USD and 1250. A structurally valid answer for A18 must fail the application's source check. Try a refusal, malformed output and cancellation halfway through streamed JSON.

Count model attempts, validation failures and returned values. Require zero tool invocations and zero business writes. Incomplete output must never become a valid invoice. Compare caller setup with the bare client. This proposed case requires neither a database nor an autonomous loop.

## Bounded agent

Use one source S1 with value “provisional” and a budget of three callbacks. The model asks for a lookup, receives its result and proposes a cited answer. Run a scripted exchange and a recorded native Ollama exchange with different wire IDs and equivalent decoded arguments. Require the same application verdict, two model invocations, one lookup and zero callbacks on replay. The application decides whether the claim requires an observed lookup.

Repeat with zero budget, an unknown tool, repeated ID, malformed arguments and two simultaneous calls in one response. Record explicit rejection or exhaustion and verify that no rejected tool executes. Preserve provider correlation when IDs are absent. Count network attempts separately when injecting a client retry. The [bounded loop and native adapter](https://github.com/black-belt-badger/synaphe-ai/tree/580fe4e/ollama) already have independent fixtures. The [scripted agent](../../../test/Replay/Agent.hs) also checks the cited answer and its replay after SQLite reopens. Passing one policy across equivalent wire formats remains a research target.

## Bulletin review

Use the existing [process suite](../../../verification/review.py) and separate workflow and bulletin databases. Prepare two proposals for the same fresh revision concurrently. Pause both immediately after lookup observes no workflow. Release them together and count callbacks and persistently visible drafts. The current whole-loop implementation can run inference twice. Compare that baseline with a caller requiring a durable start before paid work.

Approve one inspected draft and kill the process after the receiver writes but before acknowledgement. Retry twice. Expect one accepted revision and one consistent receipt. Repeat after changing the revision and after removing the source. Those two rejections currently leave no receipt and recovery stays unresolved. Any alternative must establish the receiver decision before reporting success. Open a second evidence round as a candidate behavior and deliver an answer for the first round. Require zero writes from a stale or unauthorized decision. Track terminal, pending and unresolved outcomes independently.

## Offline EDGAR analysis

Use a frozen synthetic filing excerpt with two sources. Section A reports 100 units for the prior period. Section B reports 120 for the current period. The application asks for the change and requires both citations plus the filing revision. Retrieve the sections in both completion orders. Expect a supported increase of 20 units with stable citations. Withhold B or supply contradictory current-period figures and require abstention or a request for evidence.

Pause after drafting, replace B with a new filing revision and deliver the old approval twice. Expect zero publications. Reanalyse, review the new draft, publish once to a keyed local receiver and drop its acknowledgement. A restart can confirm that publication from the matching receipt. Count retrievals, model invocations, publications and receiver writes. The application owns filing identity, arithmetic validation and permission to publish. The [offline replay tests](../architecture/replay-callers.md) exercise this schedule with a scripted caller and a local SQLite receiver. A standalone filing CLI remains proposed.

## Research handoff

For each candidate record its package revisions, seed or schedule, expected and actual observations, and whether a broken control failed for the expected reason. Compare the disposable AI loop, application-managed durable steps and a reusable resumable AI workflow under identical inputs. Keep a domain rule in the application unless independent consumers or a correctness counterexample justify promotion.
