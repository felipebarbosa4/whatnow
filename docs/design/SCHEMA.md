# WhatNow database foundation

**English is the authoritative initial language. This package is an offline authoring database and design foundation, not a working game addon.** The current release contains researched activity templates. It contains no real character records, measured prices, completed quests, current lockouts, or live route decisions.

## What is delivered

| File | Purpose |
| --- | --- |
| `schema.sql` | SQLite schema, constraints, indexes, and two read-only catalog views. |
| `seed.json` | Human-reviewable source registry, facts, activities, localization, and update policies. |
| `build_database.py` | Deterministic data transformation from the seed into SQLite and portable JSON; no network or game access. |
| `validate_database.py` | Structural validation and isolated tests of evidence, expiry, identity, and completion rules. |
| `build/whatnow_catalog.sqlite` | Built authoring database. |
| `build/whatnow_catalog.json` | Portable catalog export with explicit runtime availability flags. |

The schema version is `1`; the content release version is separate. A correction to a source, activity, or translation may create a new content release without a schema change. Changes to table structure require a reviewed migration. The builder never performs an implicit migration.

## The 25 tables

| Area | Tables | Responsibility |
| --- | --- | --- |
| Release and maintenance | `schema_migrations`, `releases`, `update_policies` | Format version, Forever content applicability, release state, review ownership, triggers, and publication gates. |
| Evidence | `sources`, `source_checks`, `facts`, `fact_evidence` | Where each claim came from, when it was checked, what it asserts, and supporting or conflicting evidence. |
| World references | `entities`, `locations`, `travel_edges` | Stable application references for entities and places; optional verified native IDs, coordinates, travel requirements, and duration ranges. |
| Activity catalog | `recurrence_rules`, `activities`, `activity_requirements`, `activity_outcomes`, `activity_dependencies`, `activity_facts` | Task templates, applicability, completion semantics, required conditions, possible outcomes, prerequisite chains, and source links. |
| Language | `localized_text` | Text keyed by entity, field, and locale. Initial content uses `enUS`. |
| Character observations | `characters`, `observations`, `inventory_observations`, `price_quotes` | Character identity and explicitly sourced, time-bounded observations. |
| Runtime planning | `activity_progress`, `plans`, `plan_steps`, `eligibility_assessments` | Completion evidence by recurrence period, user goals, planned steps, and three-valued eligibility results. |

All eight character/runtime tables are empty in the foundation. Their existence defines the contract for later development; it does not imply that a game API can currently provide the fields.

## Claims, proposals, and observations are different records

A **game fact** is a specific claim with a status: `unverified`, `source_supported`, `client_verified`, `conflicted`, or `retired`. Supported facts require an actual supporting source and a verification date. Client-verified facts also require a client build marker. Contradictory evidence prevents a fact from remaining in a supported state until reviewed.

A **design fact** records our proposed product behavior. Its source can be a project design URN. This cannot serve as supporting evidence for a game fact. A route-planning rule such as “prefer a nearby task when benefits are similar” is a product decision, not a claim about a game's mechanics.

A **character observation** records what was readable at a particular time. Availability is `readable`, `unknown`, `hidden`, `stale`, or `partial`. Unknown and hidden records cannot contain a fabricated numeric value. A missing inventory observation does not mean zero items, and an unavailable lockout does not mean that content is open.

`native_id` remains null when the corresponding game identifier has not been established. Local IDs such as `activity.example` are application references, not invented quest or spell IDs. Character identity uses a stable local key; a realm name or readable game GUID is not required to create the record.

## Publication and actionable candidates

An activity has separate review and readiness states:

- Review: `draft`, `reviewed`, or `retired`.
- Readiness: `research_only`, `needs_client_validation`, or `ready`.

`v_catalog_research` exposes catalog entries for review, including unresolved entries. `v_actionable_catalog` is a stricter candidate view. It requires a validated or published release, a reviewed and ready activity, and a fresh, explicit eligibility result for a real character.

Every hard requirement needs exactly one matching true gate result. A static gate must point to its supported, applicable catalog fact. A runtime gate must point to a fresh, readable observation for the same character, subject, metric, and concrete activity instance, with an explicit expiration time and matching evidence origin. A newer unknown result supersedes an older true result only for the same character, activity template, catalog release and concrete `activity_instance_id`. Results for a different instance remain independent. When evaluation timestamps tie, the later inserted assessment wins within that same identity. Duplicate gate results do not count as confirmation.

Each runtime requirement declares `condition_json.binding_key` and `condition_json.field`. An assessment supplies `context_json.activity_instance_id` and an explicit `context_json.bindings` object. Its observation must have the expected bound `subject_key`, the expected `metric`, and matching instance and subject binding in its own context. Thus an observation that recipe A is learned cannot establish that recipe B is learned, and a cleared boss cannot establish another boss's loot eligibility. Instance identifiers must be regenerated when the concrete binding context changes; the future adapter owns that contract.

Supersession deliberately does not require equal binding objects. A newer unknown result for an identified instance must invalidate its previous eligibility even if the new observation cannot recover its bindings. That unknown result cannot authorize execution. An assessment without a valid instance identifier cannot invalidate unrelated identified instances. Reusing one instance identifier for different concrete bindings violates the adapter contract; the supersession filter does not redefine such a mismatch as a new instance.

Activity applicability distinguishes `verification`, `planning`, and `gameplay` step types, and declares `required_bindings`. Each required binding must be a known, nonempty identifier. A missing required recipe, boss, destination, market, or other subject blocks the gameplay action. Verification and planning entry points may have no discovery-output gates: opening “Choose a profession” must not require a profession to have already been chosen. A gate-free entry point only opens that workflow; it does not establish a game fact or mark its result complete. Gameplay actions always require at least one explicit runtime hard gate.

Eligibility uses `true`, `false`, and `unknown`. Unknown is not converted to false or assumed true. It should produce a future GUI explanation such as “Check availability” rather than a fabricated instruction to travel.

The SQL view does **not** execute the condition language, rank tasks, calculate paths, inspect the game, or decide whether a runtime interpretation is correct. A future reviewed planner and game adapter must evaluate those conditions and write evidence-backed assessments. The database then rejects structurally incomplete or expired decisions. Validation and the release publication gate must precede distribution of a catalog.

The initial database intentionally returns **zero actionable activities**. The portable JSON contains:

```json
{
  "runtime_decisions_available": false,
  "runtime_state_included": false
}
```

## Resets and completion

Recurring activities distinguish `unique`, `daily`, `weekly`, `rolling`, `free`, and `event` schedules. The scope is independently recorded as character, account, realm, or unknown. A rolling cooldown is anchored to successful use; a server reset is a different concept.

`reset_spec_json` carries the verified recurrence subject and period-key basis. The subject must be specific enough for the mechanic: a quest variant, a boss, an instance, or a shared cooldown group. A shared group must be supported by evidence; it must not be inferred from similar names. Unknown scope or reset details block readiness for a recurring task.

Progress is unique for `(character, activity, recurrence subject, period)`. Therefore completing one boss cannot silently mark every raid boss complete, and the next period does not overwrite the historical completion. A completed row requires a completion time, an explicit origin, and nonempty evidence. Manual completion remains distinguishable from game-confirmed completion.

The schema can represent account-wide or realm-wide recurrence definitions. A later implementation still needs a verified shared-scope resolver before it can compute that availability. The current empty runtime data cannot do this.

## Time, locations, and economic uncertainty

Source review dates use ISO calendar dates. Fact validity can use either ISO dates or timezone-qualified ISO timestamps. Validity intervals are half-open: `[valid_from, valid_to)`. Exact unlock times must use a timestamp with `Z` or a numeric UTC offset. SQL compares them with `julianday`, so a same-day unlock is not treated as available from midnight. Reset timezone names, when known, must be valid IANA names.

Coordinates are nullable normalized values from zero to one, paired with a map identifier and evidence status. Unknown coordinates cannot support a precise arrow. Travel edges have independent requirements and duration ranges; missing travel times are not zero-minute travel. No routable travel graph is implied by the initial catalog.

Inventory rows preserve storage, snapshot identity, coverage, and observation time. Partial bags or an unvisited bank cannot prove that a required material is absent. Price records preserve market scope, source, time, units, and expiry. No quote means no current price, not a free material or a guaranteed profit. Realm metadata is optional storage; a later price-matching rule must still reject an unsuitable or unknown market scope.

## Where and when updates happen

Each source points to an update policy. The source registry holds its URL, publisher, revision, last check, next planned check, effective date, retrieval method, and reuse status. `source_checks` preserves individual review outcomes. A failure to fetch a page is not evidence that its prior content remains current.

The database stores update responsibilities and review schedules; it does not install a scheduler or perform automatic fetching. A future maintainer must follow the update policy, record the check, revise affected facts, review downstream activities, validate the staged release, and publish a versioned data pack. Raw source extraction and licensed-content reuse require separate review.

The seed is the authored input. The SQLite and JSON files are generated outputs. A future update should preserve runtime observations and user progress in their separate store. This builder refuses to overwrite a database containing runtime rows, including when `--force` is supplied.

## Build and verify

From the repository root, using Python 3 with SQLite JSON support:

```bash
python3 catalog/build_database.py
python3 catalog/validate_database.py build/whatnow_catalog.sqlite --expect-empty-runtime --as-of 2026-12-08
python3 catalog/validate_database.py --self-test
```

To rebuild an existing authoring catalog, use `python3 catalog/build_database.py --force`. The builder rejects unknown seed collections, unknown columns, malformed JSON, duplicate keys, foreign-key orphans, invalid numeric bounds, conflicting facts, required dependency cycles, and unsupported readiness. It protects source input paths from being overwritten.

Generated files live in the ignored `build/` directory. Commit the canonical inputs in `catalog/`, not generated databases or exports.

The portable export includes seed and schema SHA-256 digests. These identify the input used for the build; they are not publisher signatures or proof of source accuracy.

The isolated tests verify unknown-state handling, native identity independence, source/evidence separation, exact timestamp unlocks, expired evidence, cross-character and cross-subject evidence rejection, metric and instance matching, discovery entry points, unknown gameplay bindings, duplicate gates, missing completion evidence, and dependency cycles. These are database tests. They do not establish in-game API compatibility, route accuracy, character eligibility, or the optimality of a routine.
