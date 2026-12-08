#!/usr/bin/env python3
"""Build an offline WhatNow authoring database and portable catalog export.

No networking, scraping, addon installation, gameplay, or character-data import.
Only the catalog collections below are accepted in seed.json.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import tempfile

from validate_database import RUNTIME_TABLES, validate_connection

SCHEMA_VERSION = 1
BASE = Path(__file__).resolve().parent
BUILD = BASE.parent / "build"
COLLECTIONS = (
    "update_policies", "sources", "source_checks", "facts", "fact_evidence",
    "entities", "locations", "recurrence_rules", "activities",
    "activity_requirements", "activity_outcomes", "activity_dependencies",
    "activity_facts", "localized_text", "travel_edges",
)
RELEASE_SCOPED = {
    "facts", "entities", "locations", "recurrence_rules", "activities",
    "localized_text", "travel_edges",
}


def strict_load(path: Path) -> dict:
    def reject_constant(value: str):
        raise ValueError(f"Non-finite JSON value is not allowed: {value}")
    def reject_duplicate(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError(f"Duplicate JSON key: {key}")
            result[key] = value
        return result
    value = json.loads(path.read_text(encoding="utf-8"),
                       parse_constant=reject_constant,
                       object_pairs_hook=reject_duplicate)
    if not isinstance(value, dict):
        raise ValueError("The seed must be a JSON object.")
    return value


def insert_row(connection: sqlite3.Connection, table: str, row: dict) -> None:
    if not isinstance(row, dict):
        raise ValueError(f"{table}: every row must be a JSON object.")
    columns = {r[1] for r in connection.execute(f"PRAGMA table_info({table})")}
    extra = set(row) - columns
    if extra:
        raise ValueError(f"{table}: unsupported columns {sorted(extra)}")
    if not row:
        raise ValueError(f"{table}: empty rows are not permitted.")
    prepared = {}
    for key, value in row.items():
        if key.endswith("_json"):
            if value is None and key != "value_json":
                # Explicit null is not an empty object. Let constraints reject it.
                prepared[key] = None
            elif value is None and key == "value_json" and table == "activity_outcomes":
                prepared[key] = None
            else:
                prepared[key] = json.dumps(value, ensure_ascii=False,
                                           separators=(",", ":"), allow_nan=False)
        elif isinstance(value, bool):
            prepared[key] = int(value)
        elif isinstance(value, (dict, list)):
            raise ValueError(f"{table}.{key}: structured values require a _json column.")
        else:
            prepared[key] = value
    names = list(prepared)
    sql = f"INSERT INTO {table} ({','.join(names)}) VALUES ({','.join('?' for _ in names)})"
    connection.execute(sql, [prepared[name] for name in names])


def check_existing_output(path: Path, force: bool) -> None:
    if not path.exists():
        return
    if not force:
        raise FileExistsError(f"{path.name} exists; use --force only for a catalog rebuild.")
    connection = sqlite3.connect(f"file:{path.resolve()}?mode=ro", uri=True)
    try:
        if connection.execute("PRAGMA user_version").fetchone()[0] != SCHEMA_VERSION:
            raise ValueError("Refusing to replace an unknown schema. Migration is required.")
        tables = {r[0] for r in connection.execute(
            "SELECT name FROM sqlite_master WHERE type='table'")}
        if not {"releases", *RUNTIME_TABLES}.issubset(tables):
            raise ValueError("Refusing to replace a database that is not this catalog schema.")
        nonempty = {table: connection.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
                    for table in RUNTIME_TABLES}
        nonempty = {key: count for key, count in nonempty.items() if count}
        if nonempty:
            raise ValueError(f"Refusing to overwrite character/runtime state: {nonempty}")
    finally:
        connection.close()


def build(seed_path: Path, output: Path, export_path: Path, force: bool = False) -> dict:
    seed = strict_load(seed_path)
    allowed = {"schema_version", "release", "metadata", *COLLECTIONS}
    unsupported = set(seed) - allowed
    if unsupported:
        raise ValueError(f"Unsupported seed collections/keys: {sorted(unsupported)}")
    if seed.get("schema_version") != SCHEMA_VERSION:
        raise ValueError("Unsupported schema_version. No implicit migration is performed.")
    release = seed.get("release")
    if not isinstance(release, dict) or not release.get("id"):
        raise ValueError("A release object with a stable application ID is required.")
    if release.get("game_flavor") != "forever" or release.get("locale") != "enUS":
        raise ValueError("This foundation targets game_flavor=forever and locale=enUS.")
    for table in COLLECTIONS:
        if table in seed and not isinstance(seed[table], list):
            raise ValueError(f"{table} must be an array.")
    source_paths = {seed_path.resolve(), (BASE / "schema.sql").resolve(),
                    Path(__file__).resolve(), (BASE / "validate_database.py").resolve()}
    if output.resolve() in source_paths or export_path.resolve() in source_paths:
        raise ValueError("Output must not replace source inputs.")
    if output.resolve() == export_path.resolve():
        raise ValueError("Database and JSON export paths must differ.")
    output.parent.mkdir(parents=True, exist_ok=True)
    export_path.parent.mkdir(parents=True, exist_ok=True)
    check_existing_output(output, force)
    if export_path.exists() and not force:
        raise FileExistsError(f"{export_path.name} exists; use --force for a catalog rebuild.")
    schema = (BASE / "schema.sql").read_text(encoding="utf-8")
    fd, temp_name = tempfile.mkstemp(prefix=".whatnow-build-", suffix=".sqlite",
                                   dir=output.parent)
    os.close(fd)
    temp_database = Path(temp_name)
    temp_export = None
    connection = None
    try:
        connection = sqlite3.connect(temp_database)
        connection.row_factory = sqlite3.Row
        connection.executescript(schema)
        connection.execute(
            "INSERT INTO schema_migrations(version,applied_on,description) VALUES(?,?,?)",
            (SCHEMA_VERSION, release["created_on"], "Initial catalog/runtime separation"))
        insert_row(connection, "releases", release)
        for table in COLLECTIONS:
            for input_row in seed.get(table, []):
                if not isinstance(input_row, dict):
                    raise ValueError(f"{table}: every row must be a JSON object.")
                row = dict(input_row)
                if table in RELEASE_SCOPED:
                    row.setdefault("release_id", release["id"])
                insert_row(connection, table, row)
        connection.commit()
        report = validate_connection(connection, expect_empty_runtime=True,
                                     as_of=release["created_on"])
        if report["errors"]:
            raise ValueError("Validation failed:\n- " + "\n- ".join(report["errors"]))
        exported = {
            "schema_version": SCHEMA_VERSION,
            "release": dict(connection.execute("SELECT * FROM releases").fetchone()),
            "runtime_decisions_available": False,
            "runtime_state_included": False,
            "seed_sha256": hashlib.sha256(seed_path.read_bytes()).hexdigest(),
            "schema_sha256": hashlib.sha256(schema.encode()).hexdigest(),
            "metadata": seed.get("metadata", {}),
        }
        for table in COLLECTIONS:
            exported[table] = []
            for record in connection.execute(f"SELECT * FROM {table} ORDER BY rowid"):
                row = dict(record)
                for key, value in list(row.items()):
                    if key.endswith("_json") and value is not None:
                        row[key] = json.loads(value)
                    elif key in ("hard_gate", "is_static"):
                        row[key] = bool(value)
                exported[table].append(row)
        text = json.dumps(exported, ensure_ascii=False, indent=2, allow_nan=False) + "\n"
        fd, export_name = tempfile.mkstemp(prefix=".whatnow-export-", suffix=".json",
                                         dir=export_path.parent)
        temp_export = Path(export_name)
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(text)
        connection.close()
        connection = None
        os.replace(temp_database, output)
        os.replace(temp_export, export_path)
        return {
            "status": "built",
            "database": str(output.resolve()),
            "export": str(export_path.resolve()),
            "runtime_decisions_available": False,
            "validation": report,
        }
    finally:
        if connection:
            connection.close()
        if temp_database.exists():
            temp_database.unlink()
        if temp_export and temp_export.exists():
            temp_export.unlink()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed", type=Path, default=BASE / "seed.json")
    parser.add_argument("--output", type=Path, default=BUILD / "whatnow_catalog.sqlite")
    parser.add_argument("--export", type=Path, default=BUILD / "whatnow_catalog.json")
    parser.add_argument("--force", action="store_true",
                        help="Replace only an existing, empty-runtime authoring catalog.")
    args = parser.parse_args()
    try:
        result = build(args.seed, args.output, args.export, args.force)
    except (ValueError, OSError, sqlite3.Error) as error:
        print(json.dumps({"status": "failed", "error": str(error)}, ensure_ascii=False))
        return 1
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
