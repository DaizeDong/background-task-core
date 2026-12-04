"""Schema 1 -> 2, machine-local step: move the files Git does not carry into the layout v2 tree.

`config_cli.py migrate --apply` moves every tracked file and rewrites the machine documents. The
database, the vault, locks, logs and caches are ignored and exist only on the machine that wrote
them, so each machine runs this step once, after the apply and before the migration commit, with
the console, the health monitor and the ingest stopped:

    python skills/automation-management/config/migrations/0002_local.py            # plan
    python skills/automation-management/config/migrations/0002_local.py --apply    # move

Every move is a rename on the same volume where possible, otherwise a copy verified by size and
SHA-256 before the source is removed. Names and sizes are printed, never contents. A destination
that already exists stops the step; rerunning after an interruption continues with what is left.
"""
import argparse
import hashlib
import os
import shutil
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[4]
OLD = "data/background-task-core"


def plan(companion, local):
    """[(source, destination)] for every machine-local file or directory still at a schema 1 path."""
    c, steps = companion, []
    pairs = [
        (c / OLD / "vault", c / "secrets" / "vault"),
        (c / OLD / "runlog-ingest-ok.txt", local / "console" / "runlog-ingest-ok.txt"),
        (c / OLD / "registration" / "locks", c / "data" / "registration" / "locks"),
        (c / OLD / "registration" / "stages", c / "data" / "registration" / "stages"),
        (c / OLD / "registration" / "background-task-core.log", local / "logs" / "console.log"),
        (c / OLD / "registration" / "background-task-core.log.err", local / "logs" / "console.err.log"),
        (c / "data" / "declarations-20260917" / "observations" / "status-snapshot.json",
         local / "observations" / "status-snapshot.json"),
        (c / "data" / "declarations-20260917" / "observations" / ".observation-locks",
         local / "observations" / ".observation-locks"),
        (c / "data" / "user-state" / "convo-cache.json", local / "conversation-cache.json"),
    ]
    for suffix in ("", "-wal", "-shm", "-journal"):
        pairs.append((c / OLD / ("console.sqlite3" + suffix), local / "console" / ("console.sqlite3" + suffix)))
    for src, dst in pairs:
        if src.exists():
            steps.append((src, dst))
    return steps


def size(path):
    return sum(p.stat().st_size for p in path.rglob("*") if p.is_file()) if path.is_dir() else path.stat().st_size


def sha(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def move(src, dst):
    dst.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.rename(src, dst)
        return
    except OSError:
        pass
    if src.is_dir():
        shutil.copytree(src, dst)
        for p in src.rglob("*"):
            if p.is_file() and sha(p) != sha(dst / p.relative_to(src)):
                raise RuntimeError("copy of %s differs; the source is kept" % p.name)
        shutil.rmtree(src)
    else:
        shutil.copy2(src, dst)
        if sha(src) != sha(dst):
            raise RuntimeError("copy of %s differs; the source is kept" % src.name)
        src.unlink()


def prune(companion):
    """Remove the schema 1 directories once nothing is left in them."""
    for rel in (OLD + "/registration", OLD, "data/user-state", "data/assets", "tools"):
        d = companion / rel
        if d.is_dir():
            for sub in sorted((p for p in d.rglob("*") if p.is_dir()), key=lambda p: len(p.parts), reverse=True):
                if not any(sub.iterdir()):
                    sub.rmdir()
            if not any(d.iterdir()):
                d.rmdir()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--config-dir", help="the companion root (default: the layout's resolution)")
    args = ap.parse_args(argv)
    try:
        from fleet_guards.runtime import layout
    except ImportError:
        print('fleet_guards is not installed; run: pip install -e "$(git config --get fleet.guards)"', file=sys.stderr)
        return 2
    lay = layout(source_root=REPO, companion=args.config_dir)
    companion, local = Path(lay.companion_root()), Path(lay.local_root())
    print("companion %s\nlocal root %s" % (companion, local))

    def show(p):
        return p.relative_to(companion).as_posix() if p.is_relative_to(companion) else "<local>/" + p.relative_to(local).as_posix()

    steps = plan(companion, local)
    stop = [d for _, d in steps if d.exists()]
    for src, dst in steps:
        state = "STOP (destination exists)" if dst.exists() else "move"
        print("  %-26s %s -> %s (%d bytes)" % (state, show(src), show(dst), size(src)))
    if not steps:
        print("nothing left to move")
    if stop:
        print("stopped: %d destination(s) already exist; inspect them, then rerun" % len(stop))
        return 1
    if not args.apply:
        print("dry run; rerun with --apply to move")
        return 0
    for src, dst in steps:
        move(src, dst)
    prune(companion)
    print("moved %d item(s)" % len(steps))
    return 0


if __name__ == "__main__":
    sys.exit(main())
