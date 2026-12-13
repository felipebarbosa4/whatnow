#!/usr/bin/env python3
"""Validate a WhatNow authoring catalog without reading the game or network."""
from __future__ import annotations

import argparse
from datetime import date, datetime, timezone
import json
from pathlib import Path
import sqlite3
import time
from urllib.parse import urlparse
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

BASE = Path(__file__).resolve().parent
BUILD = BASE.parent / "build"
RUNTIME_TABLES = (
    "characters", "observations", "inventory_observations", "price_quotes",
    "activity_progress", "plans", "plan_steps", "eligibility_assessments",
)
TRUSTED_FACT_STATUSES = {"source_supported", "client_verified"}


def _cycles(edges: list[tuple[str, str]]) -> list[list[str]]:
    graph: dict[str, list[str]] = {}
    for origin, target in edges:
        graph.setdefault(origin, []).append(target)
    visiting: list[str] = []
    done: set[str] = set()
    found: list[list[str]] = []
    def walk(node):
        if node in visiting:
            found.append(visiting[visiting.index(node):] + [node])
            return
        if node in done:
            return
        visiting.append(node)
        for target in graph.get(node, []):
            walk(target)
        visiting.pop()
        done.add(node)
    for node in graph:
        walk(node)
    return found


def validate_connection(connection: sqlite3.Connection, expect_empty_runtime=False,
                        as_of: str | None = None) -> dict:
    connection.row_factory = sqlite3.Row
    errors: list[str] = []
    warnings: list[str] = []
    current_date = date.fromisoformat(as_of) if as_of else datetime.now(timezone.utc).date()
    tables = {row[0] for row in connection.execute(
        "SELECT name FROM sqlite_master WHERE type='table'")}
    if connection.execute("PRAGMA user_version").fetchone()[0] != 1:
        errors.append("Schema version must be 1; no implicit upgrade is allowed.")
    if len(tables) != 25:
        errors.append(f"Expected 25 application tables, found {len(tables)}.")
    integrity = [row[0] for row in connection.execute("PRAGMA integrity_check")]
    if integrity != ["ok"]:
        errors.append(f"SQLite integrity check failed: {integrity}")
    for row in connection.execute("PRAGMA foreign_key_check"):
        errors.append(f"Orphan foreign key in {row[0]}, row {row[1]}, parent {row[2]}.")
    for table in tables:
        for column in connection.execute(f"PRAGMA table_info({table})"):
            if column["name"] == "id":
                for row in connection.execute(f"SELECT id FROM {table} WHERE trim(id)=''"):
                    errors.append(f"Empty application ID in {table}.")
    facts = {row["id"]: dict(row) for row in connection.execute("SELECT * FROM facts")}
    activities = {row["id"]: dict(row) for row in connection.execute("SELECT * FROM activities")}
    recurrences = {row["id"]: dict(row) for row in connection.execute("SELECT * FROM recurrence_rules")}
    sources = {row["id"]: dict(row) for row in connection.execute("SELECT * FROM sources")}
    checks = {row["id"]: dict(row) for row in connection.execute("SELECT * FROM source_checks")}
    releases = {row["id"]: dict(row) for row in connection.execute("SELECT * FROM releases")}
    if len(releases) != 1:
        errors.append("A portable catalog must contain exactly one release.")
    for release in releases.values():
        if release["game_flavor"] != "forever" or release["locale"] != "enUS":
            errors.append(f"Release {release['id']}: unsupported flavor or initial locale.")
    dated = {
        "releases": ("created_on", "published_on"),
        "sources": ("last_checked_on", "published_on", "content_effective_on", "next_check_on"),
        "source_checks": ("checked_on",),
        "facts": ("verified_on", "review_due_on"),
    }
    for table, columns in dated.items():
        for row in connection.execute(f"SELECT * FROM {table}"):
            for column in columns:
                if row[column] is not None:
                    try:
                        date.fromisoformat(row[column])
                    except (TypeError, ValueError):
                        errors.append(f"{table}.{column}: expected an ISO date, got {row[column]!r}.")
    for source in sources.values():
        parsed = urlparse(source["url"])
        if source["source_kind"] == "project_design":
            if parsed.scheme not in ("urn", "https", "http"):
                errors.append(f"Source {source['id']}: invalid project design reference.")
        elif parsed.scheme not in ("https", "http") or not parsed.netloc:
            errors.append(f"Source {source['id']}: an attributable absolute HTTP(S) URL is required.")
    for fact in facts.values():
        for field in ("valid_from", "valid_to"):
            value = fact[field]
            if value:
                try:
                    if len(value) == 10:
                        date.fromisoformat(value)
                    else:
                        instant = datetime.fromisoformat(value.replace("Z", "+00:00"))
                        if instant.tzinfo is None:
                            raise ValueError("An offset or Z suffix is required")
                except (ValueError, TypeError):
                    errors.append(f"Fact {fact['id']}: {field} needs an ISO date or timezone-qualified timestamp.")
    evidence_by_fact: dict[str, list[dict]] = {}
    for evidence in connection.execute("SELECT * FROM fact_evidence"):
        row = dict(evidence)
        evidence_by_fact.setdefault(row["fact_id"], []).append(row)
        check = checks.get(row["source_check_id"])
        if check:
            if check["source_id"] != row["source_id"]:
                errors.append(f"Evidence for {row['fact_id']}: source check belongs to another source.")
            if row["verdict"] != "context" and check["result"] in ("unreachable", "not_checked"):
                errors.append(
                    f"Evidence for {row['fact_id']}: source check {check['id']} "
                    f"with result {check['result']} cannot substantiate verdict {row['verdict']!r}."
                )
    for fact in facts.values():
        evidence = evidence_by_fact.get(fact["id"], [])
        supporting = [row for row in evidence if row["verdict"] == "supports"
                      and row["source_id"] in sources]
        if fact["fact_kind"] == "game":
            game_support = [row for row in supporting
                            if sources[row["source_id"]]["source_kind"] != "project_design"]
            if len(game_support) != len(supporting):
                errors.append(f"Game fact {fact['id']}: project design cannot be supporting evidence.")
            supporting = game_support
        if fact["status"] in TRUSTED_FACT_STATUSES and not supporting:
            errors.append(f"Fact {fact['id']}: supported/verified status has no supporting evidence.")
        if fact["status"] in TRUSTED_FACT_STATUSES and any(row["verdict"] == "contradicts" for row in evidence):
            errors.append(f"Fact {fact['id']}: unresolved contradiction requires conflicted status.")
        if fact["status"] in TRUSTED_FACT_STATUSES and not fact["verified_on"]:
            errors.append(f"Fact {fact['id']}: verified_on is required for a supported fact.")
        if fact["review_due_on"] and fact["review_due_on"] < current_date.isoformat():
            warnings.append(f"Fact {fact['id']} is due for source review.")
    def check_reference_release(owner_id, owner_release, fact_id):
        if fact_id and fact_id in facts and facts[fact_id]["release_id"] != owner_release:
            errors.append(f"{owner_id}: referenced fact belongs to a different content release.")
    for table in ("entities", "locations", "recurrence_rules", "travel_edges"):
        for row in connection.execute(f"SELECT * FROM {table}"):
            check_reference_release(row["id"], row["release_id"], row["source_fact_id"])
            if table == "locations" and row["coordinate_status"] != "unknown":
                fact = facts.get(row["source_fact_id"])
                if not fact or fact["status"] not in TRUSTED_FACT_STATUSES:
                    errors.append(f"Location {row['id']}: sourced coordinates require supporting fact.")
            if table == "travel_edges" and row["status"] != "unverified":
                fact = facts.get(row["source_fact_id"])
                if not fact or fact["status"] not in TRUSTED_FACT_STATUSES:
                    errors.append(f"Travel edge {row['id']}: supported route requires supporting fact.")
    for recurrence in recurrences.values():
        if recurrence["reset_timezone"]:
            try:
                ZoneInfo(recurrence["reset_timezone"])
            except ZoneInfoNotFoundError:
                errors.append(f"Recurrence {recurrence['id']}: unknown IANA time zone.")
    required_edges = []
    for dependency in connection.execute("SELECT * FROM activity_dependencies"):
        left = activities.get(dependency["activity_id"])
        right = activities.get(dependency["depends_on_activity_id"])
        if left and right and left["release_id"] != right["release_id"]:
            errors.append("Dependency crosses content releases.")
        if dependency["relationship"] == "requires":
            required_edges.append((dependency["activity_id"], dependency["depends_on_activity_id"]))
    for cycle in _cycles(required_edges):
        errors.append("Required activity dependency cycle: " + " -> ".join(cycle))
    for activity in activities.values():
        aid = activity["id"]
        applicability = json.loads(activity["applicability_json"])
        step_type = applicability.get("step_type")
        required_bindings = applicability.get("required_bindings")
        if step_type is not None and step_type not in ("verification", "planning", "gameplay"):
            errors.append(f"Activity {aid}: unsupported step_type {step_type!r}.")
        if required_bindings is not None and (
                not isinstance(required_bindings, list)
                or any(not isinstance(value, str) or not value.strip() for value in required_bindings)
                or len(required_bindings) != len(set(required_bindings))):
            errors.append(f"Activity {aid}: required_bindings must be unique nonempty string keys.")
        recurrence = recurrences.get(activity["recurrence_id"])
        if recurrence and recurrence["release_id"] != activity["release_id"]:
            errors.append(f"Activity {aid}: recurrence is from another release.")
        links = [dict(row) for row in connection.execute(
            "SELECT * FROM activity_facts WHERE activity_id=?", (aid,))]
        requirements = [dict(row) for row in connection.execute(
            "SELECT * FROM activity_requirements WHERE activity_id=?", (aid,))]
        outcomes = [dict(row) for row in connection.execute(
            "SELECT * FROM activity_outcomes WHERE activity_id=?", (aid,))]
        if activity["status"] == "reviewed" and not links:
            errors.append(f"Activity {aid}: reviewed catalog entries require linked facts.")
        if not json.loads(activity["goals_json"]):
            errors.append(f"Activity {aid}: at least one explicit goal is required.")
        for row in links:
            check_reference_release(aid, activity["release_id"], row["fact_id"])
        for row in requirements + outcomes:
            check_reference_release(aid, activity["release_id"], row["source_fact_id"])
        if activity["readiness"] == "ready":
            if step_type is None or not isinstance(required_bindings, list):
                errors.append(f"Ready activity {aid}: explicit step_type and required_bindings are required.")
            runtime_gates = [r for r in requirements if r["hard_gate"] and not r["is_static"]]
            if step_type == "gameplay" and not runtime_gates:
                errors.append(f"Ready activity {aid}: at least one character/runtime hard gate is required.")
            for row in runtime_gates:
                condition = json.loads(row["condition_json"])
                binding_key, field = condition.get("binding_key"), condition.get("field")
                if not isinstance(binding_key, str) or not binding_key.strip() or not isinstance(field, str) or not field.strip():
                    errors.append(f"Ready activity {aid}: runtime gate {row['id']} needs binding_key and field.")
                elif not isinstance(required_bindings, list) or binding_key not in required_bindings:
                    errors.append(f"Ready activity {aid}: runtime gate {row['id']} binding is not declared in required_bindings.")
            for row in requirements:
                if row["hard_gate"] and row["is_static"]:
                    fact = facts.get(row["source_fact_id"])
                    if not fact or fact["status"] not in TRUSTED_FACT_STATUSES:
                        errors.append(f"Ready activity {aid}: hard static gate {row['id']} has unverified evidence.")
            for row in links:
                if row["role"] in ("eligibility", "recurrence", "route"):
                    fact = facts.get(row["fact_id"])
                    if not fact or fact["status"] not in TRUSTED_FACT_STATUSES:
                        errors.append(f"Ready activity {aid}: critical fact {row['fact_id']} is not supported.")
            if activity["min_level"] is not None and not any(
                    r["requirement_kind"] == "level" and r["hard_gate"] for r in requirements):
                errors.append(f"Ready activity {aid}: min_level needs an explicit runtime level gate.")
            if activity["group_min"] and activity["group_min"] > 1 and not any(
                    r["requirement_kind"] == "group" and r["hard_gate"] for r in requirements):
                errors.append(f"Ready activity {aid}: group size needs an explicit runtime group gate.")
            if recurrence and recurrence["kind"] in ("daily", "weekly", "rolling", "event"):
                spec = json.loads(recurrence["reset_spec_json"])
                if recurrence["scope"] == "unknown" or recurrence["anchor"] == "unknown":
                    errors.append(f"Ready activity {aid}: recurrence scope/anchor remains unknown.")
                if not spec.get("subject_kind") or not spec.get("period_key_basis"):
                    errors.append(f"Ready activity {aid}: recurrence needs subject_kind and period_key_basis.")
                if not any(r["requirement_kind"] in ("reset", "cooldown") and r["hard_gate"] for r in requirements):
                    errors.append(f"Ready activity {aid}: recurring availability requires a runtime reset/cooldown gate.")
                if recurrence["kind"] == "rolling" and recurrence["period_seconds"] is None:
                    errors.append(f"Ready activity {aid}: rolling duration is unknown.")
    type_tables = {
        "activity": "activities", "location": "locations", "entity": "entities",
        "fact": "facts", "recurrence": "recurrence_rules",
    }
    for row in connection.execute("SELECT * FROM localized_text"):
        if row["locale"] != "enUS":
            warnings.append(f"Additional locale {row['locale']} exists; English remains authoritative for this release.")
        table = type_tables.get(row["entity_type"])
        if table and not connection.execute(f"SELECT 1 FROM {table} WHERE id=?", (row["entity_id"],)).fetchone():
            errors.append(f"Localized text refers to missing {row['entity_type']} {row['entity_id']}.")
        elif not table and row["entity_type"] != "ui":
            errors.append(f"Unsupported localization entity_type {row['entity_type']}.")
    runtime_counts = {table: connection.execute(f"SELECT COUNT(*) FROM {table}").fetchone()[0]
                      for table in RUNTIME_TABLES}
    if expect_empty_runtime and any(runtime_counts.values()):
        errors.append(f"Foundation seed must not include runtime/character state: {runtime_counts}")
    actionable = connection.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0]
    return {
        "status": "passed" if not errors else "failed",
        "as_of": current_date.isoformat(),
        "table_count": len(tables),
        "counts": {
            "sources": len(sources), "facts": len(facts), "activities": len(activities),
            "actionable_for_real_characters": actionable,
        },
        "runtime_rows": runtime_counts,
        "errors": sorted(set(errors)),
        "warnings": sorted(set(warnings)),
    }


def run_self_tests() -> dict:
    """Exercise real SQLite constraints and evidence gates using isolated fixtures."""
    schema = (BASE / "schema.sql").read_text(encoding="utf-8")
    passed = []
    def fresh():
        c = sqlite3.connect(":memory:")
        c.row_factory = sqlite3.Row
        c.executescript(schema)
        c.execute("INSERT INTO releases(id,version,game_flavor,locale,status,created_on) VALUES('r','test','forever','enUS','draft','2026-12-08')")
        c.execute("INSERT INTO update_policies(id,label,trigger,owner,method,publication_gate) VALUES('p','Fixture','manual','test','none','test')")
        c.execute("INSERT INTO sources(id,title,url,publisher,source_kind,update_policy_id) VALUES('s','Test fixture','https://example.invalid/fixture','Fixture','editorial','p')")
        c.execute("INSERT INTO facts(id,release_id,subject,predicate,value_json,statement,status,verified_on) VALUES('f','r','fixture','test','true','Fixture claim','source_supported','2026-12-08')")
        c.execute("INSERT INTO fact_evidence(fact_id,source_id,verdict,summary) VALUES('f','s','supports','Synthetic test fixture, not game data')")
        c.execute("INSERT INTO recurrence_rules(id,release_id,kind,scope,anchor) VALUES('once','r','unique','character','none')")
        c.execute("INSERT INTO activities(id,release_id,title,summary,category,recurrence_id,readiness,status,update_policy_id,goals_json,completion_mode) VALUES('a','r','Fixture','Synthetic','preparation','once','needs_client_validation','draft','p','[\"preparation\"]','manual_or_game')")
        c.execute("UPDATE activities SET applicability_json=? WHERE id='a'", (json.dumps({"step_type":"verification","required_bindings":["character"]}),))
        c.execute("INSERT INTO activity_facts VALUES('a','f','context')")
        c.execute("INSERT INTO activity_requirements(id,activity_id,requirement_kind,label,condition_json,hard_gate,is_static) VALUES('live','a','condition','Live state',?,1,0)", (json.dumps({"binding_key":"character","field":"fixture"}),))
        return c
    c = fresh()
    assert not validate_connection(c, True)["errors"]
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    passed.append("Unseeded live state gives zero actionable activities")
    try:
        c.execute("INSERT INTO activity_dependencies VALUES('a','missing','requires')")
        raise AssertionError("Orphan accepted")
    except sqlite3.IntegrityError:
        passed.append("Foreign-key orphan rejected")
    try:
        c.execute("UPDATE activities SET min_level=60,max_level=50 WHERE id='a'")
        raise AssertionError("Invalid level range accepted")
    except sqlite3.IntegrityError:
        passed.append("Invalid numeric bounds rejected")
    c.execute("DELETE FROM fact_evidence")
    assert any("supporting evidence" in e for e in validate_connection(c)["errors"])
    passed.append("Unsupported sourced fact rejected")
    c.close()
    c = fresh()
    c.execute("INSERT INTO source_checks(id,source_id,checked_on,result) VALUES('review','s','2026-12-08','verified')")
    c.execute("UPDATE fact_evidence SET source_check_id='review' WHERE fact_id='f'")
    for result in ("unreachable", "not_checked"):
        c.execute("INSERT INTO source_checks(id,source_id,checked_on,result) VALUES(?, 's','2026-12-09',?)",
                  (result, result))
        c.execute("INSERT INTO fact_evidence VALUES('f','s','context','Later review attempt',?)", (result,))
        assert not validate_connection(c)["errors"]
        c.execute("UPDATE fact_evidence SET source_check_id=? WHERE fact_id='f' AND verdict='supports'", (result,))
        assert any(f"result {result}" in error for error in validate_connection(c)["errors"])
        c.execute("UPDATE fact_evidence SET source_check_id='review' WHERE fact_id='f' AND verdict='supports'")
        c.execute("UPDATE fact_evidence SET verdict='contradicts' WHERE fact_id='f' AND verdict='context'")
        c.execute("UPDATE facts SET status='conflicted' WHERE id='f'")
        assert any(f"result {result}" in error for error in validate_connection(c)["errors"])
        c.execute("DELETE FROM fact_evidence WHERE fact_id='f' AND verdict='contradicts'")
        c.execute("UPDATE facts SET status='source_supported' WHERE id='f'")
    c.execute("INSERT INTO source_checks(id,source_id,checked_on,result) VALUES('conflict','s','2026-12-09','conflict')")
    c.execute("INSERT INTO fact_evidence VALUES('f','s','contradicts','Reviewed conflict','conflict')")
    assert any("unresolved contradiction" in error for error in validate_connection(c)["errors"])
    c.execute("UPDATE facts SET status='conflicted' WHERE id='f'")
    assert not validate_connection(c)["errors"]
    passed.append("Failed source checks retain context without substantiating claims or conflicts")
    c.close()
    c = fresh()
    insert_entity = """INSERT INTO entities(id,release_id,entity_kind,name,native_id,game_flavor,source_fact_id)
        VALUES(?, ?, 'quest', 'Synthetic shared quest', '42', ?, ?)"""
    c.execute(insert_entity, ("forever-quest", "r", "forever", "f"))
    assert not validate_connection(c, True)["errors"]
    try:
        c.execute(insert_entity, ("other-flavor-quest", "r", "other-edition", None))
        raise AssertionError("Quest from another edition accepted")
    except sqlite3.IntegrityError:
        pass
    assert [tuple(row) for row in c.execute("SELECT id, source_fact_id FROM entities")] == [("forever-quest", "f")]

    # Another Forever snapshot may reuse the ID, but its supporting fact has its own scope.
    c.execute("""INSERT INTO releases(id,version,game_flavor,locale,status,created_on)
        SELECT 'next', 'next-test', game_flavor, locale, status, created_on FROM releases WHERE id='r'""")
    c.execute("""INSERT INTO facts(id,release_id,subject,predicate,value_json,statement,status)
        SELECT 'next-fact', 'next', subject, predicate, value_json, statement, 'unverified' FROM facts WHERE id='f'""")
    c.execute(insert_entity, ("next-quest", "next", "forever", "next-fact"))
    assert validate_connection(c)["errors"] == ["A portable catalog must contain exactly one release."]
    c.execute("UPDATE entities SET source_fact_id='next-fact' WHERE id='forever-quest'")
    assert "forever-quest: referenced fact belongs to a different content release." in validate_connection(c)["errors"]
    passed.append("A shared native ID preserves the Forever edition and release evidence boundary")
    c.close()
    c = fresh()
    c.execute("INSERT INTO activities SELECT 'b',release_id,'B',summary,category,recurrence_id,readiness,status,min_level,max_level,group_min,group_max,duration_min_minutes,duration_max_minutes,location_id,update_policy_id,goals_json,applicability_json,completion_mode,notes FROM activities WHERE id='a'")
    c.execute("INSERT INTO activity_dependencies VALUES('a','b','requires')")
    c.execute("INSERT INTO activity_dependencies VALUES('b','a','requires')")
    assert any("dependency cycle" in e for e in validate_connection(c)["errors"])
    passed.append("Required dependency cycle rejected")
    c.close()
    c = fresh()
    c.execute("INSERT INTO characters(id,stable_identity_key) VALUES('char','local-test-id')")
    assert not validate_connection(c)["errors"]
    passed.append("Stable character identity does not require realm metadata")
    try:
        c.execute("INSERT INTO observations(id,character_id,subject_key,metric,availability,value_json,source_kind,observed_at_epoch) VALUES('secret','char','player','health','hidden','5','client',1)")
        raise AssertionError("Hidden value accepted")
    except sqlite3.IntegrityError:
        passed.append("Hidden/unknown observation cannot hold a fabricated number")
    c.execute("UPDATE facts SET status='unverified' WHERE id='f'")
    c.execute("UPDATE activities SET readiness='ready',status='reviewed' WHERE id='a'")
    c.execute("INSERT INTO activity_requirements(id,activity_id,requirement_kind,label,condition_json,hard_gate,is_static,source_fact_id) VALUES('static','a','condition','Source gate','{}',1,1,'f')")
    assert any("unverified evidence" in e for e in validate_connection(c)["errors"])
    passed.append("Ready activity cannot rely on unverified hard static facts")
    c.close()
    c = fresh()
    now = int(time.time())
    c.execute("UPDATE releases SET status='validated'")
    c.execute("UPDATE activities SET readiness='ready',status='reviewed' WHERE id='a'")
    c.execute("INSERT INTO characters(id,stable_identity_key) VALUES('char','local-test-id')")
    c.execute("INSERT INTO observations(id,character_id,subject_key,metric,availability,value_json,source_kind,observed_at_epoch,expires_at_epoch) VALUES('o','char','player','fixture','readable','true','client',?,?)", (now-2,now+100))
    context = json.dumps({"activity_instance_id":"instance-a-1","bindings":{"character":"player"}})
    c.execute("UPDATE observations SET context_json=? WHERE id='o'", (context,))
    gates = json.dumps([{"requirement_id":"live","truth":"true","basis":"client_observation","observation_id":"o"}])
    c.execute("INSERT INTO eligibility_assessments(id,character_id,activity_id,release_id,truth,evaluated_at_epoch,expires_at_epoch,requirements_json) VALUES('e','char','a','r','true',?,?,?)", (now-1,now+100,gates))
    c.execute("UPDATE eligibility_assessments SET context_json=? WHERE id='e'", (context,))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 1
    passed.append("Fresh explicit true gate with readable evidence permits a candidate")
    c.execute("UPDATE observations SET subject_key='another-subject' WHERE id='o'")
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    c.execute("UPDATE observations SET subject_key='player' WHERE id='o'")
    passed.append("An observation for a different subject cannot satisfy the bound requirement")
    c.execute("UPDATE observations SET metric='another-metric' WHERE id='o'")
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    c.execute("UPDATE observations SET metric='fixture' WHERE id='o'")
    passed.append("A different metric cannot satisfy the expected requirement field")
    wrong_context = json.dumps({"activity_instance_id":"instance-a-2","bindings":{"character":"player"}})
    c.execute("UPDATE observations SET context_json=? WHERE id='o'", (wrong_context,))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    c.execute("UPDATE observations SET context_json=? WHERE id='o'", (context,))
    passed.append("Evidence from another activity instance cannot authorize this instance")
    c.execute("UPDATE activities SET applicability_json=? WHERE id='a'", (json.dumps({"step_type":"gameplay","required_bindings":["character","recipe"]}),))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    passed.append("Gameplay with an unbound required recipe remains unavailable")
    c.execute("UPDATE activities SET applicability_json=? WHERE id='a'", (json.dumps({"step_type":"verification","required_bindings":["character"]}),))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 1
    passed.append("Verification can open without requiring the recipe it is meant to discover")
    c.execute("UPDATE activity_requirements SET hard_gate=0 WHERE id='live'")
    c.execute("UPDATE activities SET applicability_json=? WHERE id='a'", (json.dumps({"step_type":"verification","required_bindings":[]}),))
    assert not validate_connection(c)["errors"]
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 1
    passed.append("A verification entry point can open with no discovery-output hard gates")
    c.execute("UPDATE activities SET applicability_json=? WHERE id='a'", (json.dumps({"step_type":"gameplay","required_bindings":[]}),))
    assert any("runtime hard gate" in error for error in validate_connection(c)["errors"])
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    passed.append("The same zero-gate template cannot authorize a gameplay action")
    c.execute("UPDATE activity_requirements SET hard_gate=1 WHERE id='live'")
    c.execute("UPDATE activities SET applicability_json=? WHERE id='a'", (json.dumps({"step_type":"verification","required_bindings":["character"]}),))
    duplicate_gates = json.dumps(json.loads(gates) * 2)
    c.execute("UPDATE eligibility_assessments SET requirements_json=? WHERE id='e'", (duplicate_gates,))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    passed.append("Duplicate gate evidence cannot create an actionable candidate")
    c.execute("UPDATE eligibility_assessments SET requirements_json=? WHERE id='e'", (gates,))
    c.execute("UPDATE activity_facts SET role='eligibility' WHERE activity_id='a'")
    future_unlock = datetime.fromtimestamp(now+3600, timezone.utc).isoformat()
    c.execute("UPDATE facts SET valid_from=? WHERE id='f'", (future_unlock,))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    past_unlock = datetime.fromtimestamp(now-3600, timezone.utc).isoformat()
    c.execute("UPDATE facts SET valid_from=? WHERE id='f'", (past_unlock,))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 1
    passed.append("Exact UTC unlock timestamps are honored within the same calendar day")
    c.execute("INSERT INTO characters(id,stable_identity_key) VALUES('other','other-local-id')")
    c.execute("UPDATE observations SET character_id='other' WHERE id='o'")
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    c.execute("UPDATE observations SET character_id='char' WHERE id='o'")
    passed.append("Another character's observation cannot satisfy a runtime gate")
    c.execute("UPDATE observations SET expires_at_epoch=? WHERE id='o'", (now-1,))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    passed.append("Expired observation removes actionability")
    c.execute("UPDATE observations SET expires_at_epoch=? WHERE id='o'", (now+100,))
    other_context = json.dumps({"activity_instance_id":"instance-b-1","bindings":{"character":"player"}})
    c.execute("INSERT INTO eligibility_assessments(id,character_id,activity_id,release_id,truth,evaluated_at_epoch,expires_at_epoch,requirements_json,context_json) VALUES('other-unknown','char','a','r','unknown',?,?,?,?)", (now,now+100,'[]',other_context))
    assert [r[0] for r in c.execute("SELECT assessment_id FROM v_actionable_catalog")] == ['e']
    passed.append("A newer unknown for instance B does not suppress eligible instance A")
    c.execute("INSERT INTO observations(id,character_id,subject_key,metric,availability,value_json,source_kind,observed_at_epoch,expires_at_epoch,context_json) VALUES('other-observation','char','player','fixture','readable','true','client',?,?,?)", (now-2,now+100,other_context))
    other_gates = json.dumps([{"requirement_id":"live","truth":"true","basis":"client_observation","observation_id":"other-observation"}])
    c.execute("INSERT INTO eligibility_assessments(id,character_id,activity_id,release_id,truth,evaluated_at_epoch,expires_at_epoch,requirements_json,context_json) VALUES('other-true','char','a','r','true',?,?,?,?)", (now,now+100,other_gates,other_context))
    assert {r[0] for r in c.execute("SELECT assessment_id FROM v_actionable_catalog")} == {'e','other-true'}
    passed.append("Fresh eligible instances of the same template coexist independently")
    c.execute("INSERT INTO eligibility_assessments(id,character_id,activity_id,release_id,truth,evaluated_at_epoch,expires_at_epoch,requirements_json,context_json) VALUES('other-tied-unknown','char','a','r','unknown',?,?,?,?)", (now,now+100,'[]',other_context))
    assert [r[0] for r in c.execute("SELECT assessment_id FROM v_actionable_catalog")] == ['e']
    passed.append("Same-timestamp supersession invalidates only its own concrete instance")
    unknown_context = json.dumps({"activity_instance_id":"instance-a-1","bindings":{}})
    c.execute("INSERT INTO eligibility_assessments(id,character_id,activity_id,release_id,truth,evaluated_at_epoch,expires_at_epoch,requirements_json,context_json) VALUES('newer','char','a','r','unknown',?,?,?,?)", (now,now+100,'[]',unknown_context))
    assert c.execute("SELECT COUNT(*) FROM v_actionable_catalog").fetchone()[0] == 0
    passed.append("New same-instance unknown supersedes older true even when bindings are unavailable")
    try:
        c.execute("INSERT INTO activity_progress(id,character_id,activity_id,recurrence_subject_key,period_key,state,completion_origin) VALUES('bad','char','a','a','once','completed','unknown')")
        raise AssertionError("Completion with no evidence accepted")
    except sqlite3.IntegrityError:
        passed.append("Completion requires evidence and an explicit origin")
    c.close()
    c = fresh()
    c.execute("UPDATE sources SET source_kind='project_design',url='urn:whatnow:test' WHERE id='s'")
    assert any("project design cannot" in e for e in validate_connection(c)["errors"])
    passed.append("A design proposal cannot be evidence supporting a game fact")
    c.close()
    return {"status":"passed","checks":passed,"check_count":len(passed)}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("database", type=Path, nargs="?", default=BUILD / "whatnow_catalog.sqlite")
    parser.add_argument("--expect-empty-runtime", action="store_true")
    parser.add_argument("--as-of", help="Optional ISO date for catalog review deadlines.")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    try:
        if args.self_test:
            report = run_self_tests()
        else:
            connection = sqlite3.connect(f"file:{args.database.resolve()}?mode=ro", uri=True)
            try:
                report = validate_connection(connection, args.expect_empty_runtime, args.as_of)
            finally:
                connection.close()
    except (ValueError, OSError, sqlite3.Error, AssertionError) as error:
        print(json.dumps({"status":"failed","error":str(error)},ensure_ascii=False))
        return 1
    print(json.dumps(report,ensure_ascii=False,indent=2))
    return 0 if report["status"] == "passed" else 1


if __name__ == "__main__":
    raise SystemExit(main())
