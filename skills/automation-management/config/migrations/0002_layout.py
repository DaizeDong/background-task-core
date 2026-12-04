"""Schema 1 -> 2: adopt layout.json.

The machine documents, the collector binding and the delete hook's configuration hold absolute
paths, because the registration authority takes its roots as trusted caller arguments and never
infers them. Each such path that points at a schema 1 location is rewritten to the node that now
holds it; every other value is left alone and no value is printed.

The companion root is read from the value itself (the part before the schema 1 relative path), so
a document names the same companion before and after. Machine-local nodes resolve under that
companion's local root, %LOCALAPPDATA%/skill-local/background-task-core-<id8>, the root
fleet_guards' layout resolver computes.

Tracked files move through migrations.json `data_moves`; untracked files (the database, the vault,
locks, logs and caches) move through `local_moves` on each machine. The registration lock and stage
directories get a .gitignore that keeps their contents out of history.
"""
import os
import re

# schema 1 path relative to the companion -> (place, schema 2 path relative to that place)
MOVED = [
    ("data/background-task-core/registration", ("companion", "data/registration")),
    ("data/background-task-core/vault", ("companion", "secrets/vault")),
    ("data/background-task-core/console.sqlite3", ("local", "console/console.sqlite3")),
    ("data/user-state/convo-cache.json", ("local", "conversation-cache.json")),
    ("data/user-state/deleted-tasks", ("companion", "data/deleted-tasks")),
    ("data/declarations-20260917/observations/status-snapshot.json", ("local", "observations/status-snapshot.json")),
    ("tools/delete_followup", ("companion", "data/delete-hook")),
]
# The collector's working directory (snapshot destination and run locks) becomes machine-local.
PRIVATE_DIR = ("data/declarations-20260917/observations", ("local", "observations"))
HOOK = ("tools/delete_followup/config.json", "data/delete-hook/config.json")
BINDING = "data/declarations-20260917/observations/collector-binding.json"
MACHINE = re.compile(r"config/machines/[^/]+\.json\Z")
# Lock files and in-flight stage records stay beside the registration history the authority keeps
# them with, and never enter history.
KEEP_OUT = "*" + chr(10) + "!.gitignore" + chr(10)
IGNORED_DIRS = ("data/registration/locks/.gitignore", "data/registration/stages/.gitignore")


def _local_root(companion, sep):
    """The machine-local root fleet_guards' layout resolver gives this companion."""
    from pathlib import Path
    from fleet_guards.runtime import layout
    repo = Path(__file__).resolve().parents[4]
    local = str(layout(source_root=repo, companion=companion).local_root())
    return local.replace("\\", sep).replace("/", sep)


def _rewrite(value, table):
    """The schema 2 form of one absolute path, or the value unchanged."""
    if not isinstance(value, str) or not value:
        return value
    sep = "\\" if "\\" in value else "/"
    norm = value.replace("\\", "/")
    for old, (place, new) in table:
        for suffix in ("", "/"):
            i = norm.lower().rfind("/" + old.lower() + suffix)
            if i < 0:
                continue
            rest = norm[i + 1 + len(old):]
            if rest and not rest.startswith("/"):
                continue
            companion = norm[:i]
            base = companion if place == "companion" else _local_root(companion.replace("/", os.sep), "/")
            return (base.rstrip("/") + "/" + new + rest).replace("/", sep)
    return value


def _walk(node, table):
    if isinstance(node, dict):
        return {k: _walk(v, table) for k, v in node.items()}
    if isinstance(node, list):
        return [_walk(v, table) for v in node]
    return _rewrite(node, table)


def migrate(tree, ctx):
    out = dict(tree)
    for rel in sorted(out):
        if MACHINE.match(rel) and isinstance(out[rel], dict):
            out[rel] = _walk(out[rel], MOVED)
    if isinstance(out.get(BINDING), dict):
        binding = dict(out[BINDING])
        binding["runtime"] = _walk(binding.get("runtime"), MOVED)
        for key in ("private_dir", "snapshot"):
            binding[key] = _rewrite(binding.get(key), MOVED + [PRIVATE_DIR])
        out[BINDING] = binding
    if HOOK[0] in out:
        out[HOOK[1]] = _walk(out.pop(HOOK[0]), MOVED)
    for rel in IGNORED_DIRS:
        out[rel] = KEEP_OUT
    return out
