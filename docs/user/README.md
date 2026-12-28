# Review room 7's booking

Build with `stack build`. Choose a fresh directory. Each invocation below runs in a separate process.

```bash
case_dir="$(mktemp -d)/room7"
stack run synaphe-demo -- agent init "$case_dir"
stack run synaphe-demo -- agent inspect "$case_dir" 1
stack run synaphe-demo -- agent approve "$case_dir" 1 editor
stack run synaphe-demo -- agent approve "$case_dir" 1 editor
stack run synaphe-demo -- agent history "$case_dir"
```

Initialization prints two model calls and one lookup. Inspection prints `Proposal (1,"S1","provisional")` and `pending`. Both approvals report `accepted`. History shows exactly two rows:

```text
(1,"confirmed",Nothing)
(2,"provisional",Just "S1")
```

The revision argument identifies the proposal the reviewer actually inspected. On a fresh case, try `decline` or `evidence` in place of `approve`. These record a review outcome and preserve the original bulletin. The demo supplies synthetic actor labels; the allowed reviewer is `editor`. A deployed caller supplies an authenticated identity.

To simulate a concurrent change, use `agent edit "$case_dir" editor` before approval. Approval of revision 1 then reports `stale`. Run `agent propose "$case_dir"`, inspect revision 2 and explicitly decide on the new proposal.

Run `verification/review.sh` to exercise the crash cases in disposable directories. A kill after the receiver commit leaves the accepted revision and its receipt readable. Repeating approval reconciles the receipt. A kill after dispatch begins but before the receiver writes reports an unresolved outcome on retry. The program performs no blind resend.
