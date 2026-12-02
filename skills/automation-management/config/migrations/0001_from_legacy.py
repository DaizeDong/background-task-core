"""Schema 0 -> 1: launcher bindings named by raw variables become schema-shaped machine documents.

Legacy: data/machines/<id>/launcher-binding.json = {"schemaVersion": 1, "runtime": {Python, ...},
"environment": {"BACKGROUND_TASK_CORE_DB": ..., ...}}. Result: config/machines/<id>.json, whose
fields name what each value is for. Which variable fills which field is read from the schema's own
`x-launcher-env` annotations, so the mapping has one home. A variable no field claims, or a field
claimed twice with different values, is a conflict; nothing is guessed and no value is printed.
"""
import json
from pathlib import Path

import skill_config as sc

SOURCE = "data/machines/%s/launcher-binding.json"
TARGET = "config/machines/%s.json"
RUNTIME_NAMES = {"Python": "BACKGROUND_TASK_CORE_PYTHON", "ArtifactResolver": "BACKGROUND_TASK_CORE_ARTIFACT_RESOLVER",
                 "InstalledRoot": "BACKGROUND_TASK_CORE_INSTALLED_ROOT", "RuntimeConfig": "BACKGROUND_TASK_CORE_RUNTIME_CONFIG",
                 "PrivateRoot": "BACKGROUND_TASK_CORE_PRIVATE_ROOT", "StateRoot": "BACKGROUND_TASK_CORE_STATE_ROOT",
                 "VaultRoot": "BACKGROUND_TASK_CORE_VAULT_ROOT"}


def _machine():
    schema = json.loads((Path(__file__).resolve().parents[4] / "config.schema.json").read_text(encoding="utf-8"))
    return schema["$defs"]["machine"]


def _fields(machine):
    """{variable: (group, field)} from config.schema.json $defs/machine."""
    out = {}
    for group, node in machine["properties"].items():
        for field, leaf in node["properties"].items():
            for name in leaf.get("x-launcher-env", []):
                out[name] = (group, field)
    return out


def _complete(doc, machine):
    """Write every field of every present or always-active group, null where the binding had none, so the
    owner's file shows each choice; an optional group the binding never used stays off."""
    for group, node in machine["properties"].items():
        if node.get("x-optional") and group not in doc:
            continue
        slot = doc.setdefault(group, {})
        doc[group] = {field: slot.get(field) for field in node["properties"]}
    return {group: doc[group] for group in machine["properties"] if group in doc}


def migrate(tree, ctx):
    machine_schema = _machine()
    fields = _fields(machine_schema)
    regex = sc.pattern_regex(SOURCE % "*")
    for rel in sorted(tree):
        m = regex.match(rel)
        if not m:
            continue
        machine, legacy = m.group(1), tree.pop(rel)
        if not isinstance(legacy, dict) or set(legacy) - {"schemaVersion", "runtime", "environment"}:
            raise sc.ConfigError("%s has keys outside schemaVersion, runtime and environment" % (SOURCE % "*"))
        flat = {}
        for key, value in (legacy.get("runtime") or {}).items():
            if key not in RUNTIME_NAMES:
                raise sc.ConfigError("%s runtime has a key no field claims" % (SOURCE % "*"))
            flat[RUNTIME_NAMES[key]] = value
        for name, value in (legacy.get("environment") or {}).items():
            if name in flat:
                raise sc.ConfigError("%s names %s twice" % (SOURCE % "*", name))
            flat[name] = value
        doc = {}
        for name, value in flat.items():
            if name not in fields:
                raise sc.ConfigError("%s environment %s has no field in config.schema.json" % (SOURCE % "*", name))
            group, field = fields[name]
            slot = doc.setdefault(group, {})
            if field in slot and slot[field] != value:
                raise sc.ConfigError("%s: %s and another variable fill %s/%s with different values; make them equal "
                                     "in the companion, commit, and rerun" % (SOURCE % "*", name, group, field))
            slot[field] = value
        tree[TARGET % machine] = _complete(doc, machine_schema)
    return tree
