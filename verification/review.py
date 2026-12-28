"""Run each user command in a fresh process against isolated real SQLite files."""
import concurrent.futures
import pathlib
import signal
import sqlite3
import subprocess
import sys
import tempfile

exe = sys.argv[1]
initial = '(1,"confirmed",Nothing)'
accepted = '(2,"provisional",Just "S1")'
proposal = 'Proposal (1,"S1","provisional")'


def invoke(directory, command, *args, status=0):
    result = subprocess.run([exe, "agent", command, str(directory), *args],
                            capture_output=True, text=True, timeout=30)
    assert result.returncode == status, (command, result.returncode, result.stdout, result.stderr)
    return (result.stdout + result.stderr).splitlines()


def start(directory):
    assert invoke(directory, "init") == ["model call", "lookup S1", "model call", proposal, "pending"]
    assert invoke(directory, "propose") == [proposal, "pending"]
    assert invoke(directory, "inspect", "1") == [proposal, "pending"]


def approve(directory, *flags, status=0):
    return invoke(directory, "approve", "1", "editor", *flags, status=status)


def verify(root):
    case = root / "lost-ack"
    start(case)
    assert "unauthorized reviewer" in " ".join(invoke(case, "approve", "1", "guest", status=1))
    assert invoke(case, "history") == [initial]
    approve(case, "--kill-after-write", status=-signal.SIGKILL)
    assert invoke(case, "history") == [initial, accepted]
    assert invoke(case, "inspect", "1") == [proposal, "pending"]
    assert approve(case) == [proposal, "accepted"]
    assert approve(case) == [proposal, "accepted"]
    assert invoke(case, "inspect", "1") == [proposal, "accepted"]
    for filename in ["workflow.db", "workflow.db.continuity"]:
        (case / filename).unlink()
    assert invoke(case, "history") == [initial, accepted]

    case = root / "uncertain"
    start(case)
    approve(case, "--kill-before-write", status=-signal.SIGKILL)
    assert "no confirming receipt" in " ".join(approve(case, status=1))
    assert invoke(case, "history") == [initial]

    for decision, outcome in [("decline", "declined"), ("evidence", "needs-evidence")]:
        case = root / decision
        start(case)
        assert invoke(case, decision, "1", "editor") == [proposal, outcome]
        assert "conflict" in " ".join(approve(case, status=1))
        assert invoke(case, "history") == [initial]

    case = root / "changed-source"
    start(case)
    with sqlite3.connect(case / "bulletin.db") as db:
        db.execute("DELETE FROM sources WHERE id='S1'")
    assert approve(case) == [proposal, "missing-evidence"]
    assert invoke(case, "history") == [initial]

    case = root / "stale"
    start(case)
    invoke(case, "edit", "editor")
    assert approve(case) == [proposal, "stale"]
    assert invoke(case, "history") == [initial, '(2,"edited",Nothing)']
    assert invoke(case, "propose")[-1] == "pending"
    assert invoke(case, "approve", "2", "editor")[-1] == "accepted"

    case = root / "race"
    start(case)
    with concurrent.futures.ThreadPoolExecutor(2) as pool:
        results = [
            pool.submit(subprocess.run, [exe,"agent","approve",str(case),"1","editor"],
                        capture_output=True,text=True,timeout=30) for _ in range(2)]
        answers = [f.result() for f in results]
    assert any(r.returncode == 0 for r in answers), answers
    for result in answers:
        if result.returncode == 0:
            assert result.stdout.splitlines() == [proposal, "accepted"], result
        else:
            assert result.returncode == 1 and "no confirming receipt" in result.stderr, result
    assert approve(case) == [proposal, "accepted"]
    assert invoke(case, "history") == [initial, accepted]


with tempfile.TemporaryDirectory() as work:
    verify(pathlib.Path(work))
print("Verified review, restart, duplicate approval, crash recovery and retained history.")
