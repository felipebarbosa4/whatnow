# WhatNow — Codex implementation handoff

**Prepared:** 2026-12-08 · **Planning Issue:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15)  
**Repository:** https://github.com/felipebarbosa4/whatnow · **Roadmap:** [#2](https://github.com/felipebarbosa4/whatnow/issues/2)

## 1. Authority and present state

This handoff defines work to perform when the owner starts the Codex implementation task. It is not an instruction to turn this documentation-only delivery into a playable addon now. The later owner's implementation request supplies that scope; do not repeatedly ask permission for ordinary reversible work already authorized in that task.

The implemented baseline is the offline catalog builder/validator, schema-v1 evidence gates, simulated browser preview, Issue workflow and CI. There is no game adapter, actual route engine, complete gear model, live market feed or running source updater. Keep those distinctions in release notes and Issues.

Read `AGENTS.md` first. GitHub Issues remain the source of truth. Read their current state rather than assuming this document is a permanently current backlog. Use `Refs #N` until all acceptance for an Issue is met. This plan's integration closes #15 only; it does not close the implementation Issues.

## 2. Required reading

1. `README.md`, `AGENTS.md`, `docs/ISSUE_TRACKING.md`.
2. `docs/plan/PRODUCT_PLAN.md`.
3. `docs/plan/ARCHITECTURE_AND_DATA.md` and `docs/design/SCHEMA.md`.
4. `docs/plan/RECOMMENDATION_SYSTEMS.md`.
5. `docs/plan/TRAVEL_AND_MAPS.md`.
6. `docs/plan/ACCEPTANCE_MATRIX.md`.
7. `docs/plan/RESEARCH_AND_DECISIONS.md`, the domain source ledgers and `docs/design/UPDATE_POLICY.md`.
8. The current Epic and Issues for the chosen slice.

The source ledgers are not a verified API reference. Resolve actual client interfaces from applicable current documentation/source and a diagnostic run. Proposed interface or table names in the plan are our design, not claimed Blizzard API names.

## 3. Initial reconciliation

Before code changes:

- Inspect the actual branch, working tree, latest main, PRs and open/closed Issues. Preserve the owner's work.
- Establish a branch containing the chosen Issue number; use isolated worktrees for concurrent code writers.
- Select the smallest useful vertical slice and record its exact acceptance and exclusions in the Issue.
- Confirm target game edition/client build/ruleset from reliable evidence. Record unknown values and a minimal verification task where needed.
- Declare the source-pack revision and the intended test scope. Never copy Retail or Era APIs/data into Forever by matching a name alone.
- Identify a verified fixture content subset; unverified templates remain draft and non-actionable.

Do not require every API or the whole world catalog before writing pure fixture-tested modules. Conversely, passing fixtures does not permit an unverified API binding to be called production-compatible.

## 4. Planned module layout

This is a proposed layout, not files already implemented. Adjust through the owning Issue if a verified client constraint requires it.

| Proposed location | Responsibility |
| --- | --- |
| `catalog/` | Existing canonical authoring inputs and validation |
| `tools/export_runtime_catalog.py` | Future deterministic, reviewed conversion into a client-compatible static Lua pack |
| `addon/WhatNow/WhatNow.toc` | Addon metadata and verified client interface compatibility |
| `addon/WhatNow/Core/` | Pure evidence, identity, prerequisite, planning and reservation logic |
| `addon/WhatNow/Adapters/` | Verified game observation and optional dependency boundaries |
| `addon/WhatNow/Profiles/` | Ruleset-scoped class/role/capability policy data |
| `addon/WhatNow/Recommendations/` | Profession, gear, quest and farm candidate generation |
| `addon/WhatNow/Travel/` | Map graph, timed-resource routing, cooldown forecasts and arrival checks |
| `addon/WhatNow/State/` | Character-local persistence, migration and event invalidation |
| `addon/WhatNow/UI/` | Compact current/next, planner views, explanations and setup |
| `addon/WhatNow/Data/` | Generated, immutable compatible content pack with provenance |
| `tests/fixtures/` | Synthetic snapshots and expected decisions |
| `tests/` | Pure-core, adapter-contract, persistence and packaging checks |
| `docs/validation/` | Sanitized actual client/browser evidence, indexed by commit/build |

Use a Lua language subset verified against the target client; choose the host test interpreter accordingly. Keep one decision implementation shared by replay tests and the addon. Python remains the catalog-authoring tool, not a second production recommendation engine. The addon does not load SQLite or run Python.

No network service or live LLM is required for v1. Data preparation/update discovery happens outside the game; the runtime receives validated bundles. Optional libraries/providers must be versioned and have applicable reuse rights. No code copied from paid guide packages.

## 5. Delivery sequence

These are ordered implementation slices, not a separate status tracker. Actual state and dependencies live in the linked Issues. A dependency gate applies to the facts/interfaces used by the current slice, not completion of every future record in a large Issue.

### M0 — Client capability and data feasibility

**Issues:** [#8](https://github.com/felipebarbosa4/whatnow/issues/8), [#19](https://github.com/felipebarbosa4/whatnow/issues/19), applicable part of [#4](https://github.com/felipebarbosa4/whatnow/issues/4).

Build the smallest read-only diagnostic shell after the owner starts implementation. Report client/ruleset, character identity, class/level/build availability, quest/inventory/currency coverage, current map, hearth possession/bind/cooldown and taxi observations where public data permits. Every field has an availability state and observation source. No recommendations or actions should depend on unreadable data.

Deliver a capability matrix, a sanitized example snapshot, verified native API references and explicit missing capabilities. Diagnose failures without printing private chat, tokens or unrelated account records. If client access is absent, implement the pure fixture side and leave the actual-client acceptance pending.

**Exit gate:** each API used by the next slice is verified or has an explicit unknown/manual fallback. Do not mark all-class gameplay support from one Hunter diagnostic.

### M1 — Small useful end-to-end planner

**Issues:** [#5](https://github.com/felipebarbosa4/whatnow/issues/5), [#19](https://github.com/felipebarbosa4/whatnow/issues/19), [#3](https://github.com/felipebarbosa4/whatnow/issues/3), [#16](https://github.com/felipebarbosa4/whatnow/issues/16).

Implement typed snapshots, three-valued prerequisites, deterministic candidate selection, one active session plan, basic resource reservations and local persistence. Add the two small cards and on-demand explanation. Support pause, defer, pin, explicit manual completion/undo and confirmed external completion.

Use one verified goal and bounded content slice. All supported class profiles must pass generic compatibility/fallback fixtures; do not add specialist rules without evidence. A missing datum should generate one meaningful verification task, not a loop or an invented action.

**Exit gate:** login → current step → evidence-backed completion → next step → reload/resume works. Manual pause survives. No duplicate task or double-spent resource appears. Unknown/stale data cannot authorize execution.

### M2 — Maps and resource-aware travel

**Issues:** [#10](https://github.com/felipebarbosa4/whatnow/issues/10), [#8](https://github.com/felipebarbosa4/whatnow/issues/8), [#16](https://github.com/felipebarbosa4/whatnow/issues/16), applicable [#4](https://github.com/felipebarbosa4/whatnow/issues/4).

Start with one verified corridor containing a walk/road leg, a flight master/destination and a hearth return. Add map identity/floors, bounded graph search, flight knowledge/availability/fare, real cooldown observation, use/save comparison and expected-arrival confirmation. A synthetic fixture can exercise a boat or portal before its real route is verified.

Only then expand to more zones, transport types and class capabilities. Test optional waypoint-provider ownership separately. No universal navmesh or continent-wide fastest-route claim.

**Exit gate:** the route chooses the correct next leg, distinguishes unavailable from unknown flights, preserves a beneficial hearth return, recovers from wrong arrival/reload and blocks invalid coordinates. A controlled actual-client corridor test is recorded separately from offline search tests.

### M3 — Quests, unlocks and recurring routines

**Issues:** [#18](https://github.com/felipebarbosa4/whatnow/issues/18), [#7](https://github.com/felipebarbosa4/whatnow/issues/7), [#4](https://github.com/felipebarbosa4/whatnow/issues/4), [#5](https://github.com/felipebarbosa4/whatnow/issues/5).

Implement explicit quest lifecycle, prerequisite/alternative graph, goal bundles, verified occurrence identities and group readiness. Cover a one-time chain, a recurring activity whose reset is actually verified, and one dungeon-preparation bundle. Unknown resets and unavailable history remain supported states.

**Exit gate:** returning characters recover missing required quests, completed tasks stay complete, group preparation does not imply group readiness, resets do not corrupt rolling cooldowns, and arrival does not falsely finish the activity.

### M4a — Profession/material planning

**Issues:** [#6](https://github.com/felipebarbosa4/whatnow/issues/6), [#16](https://github.com/felipebarbosa4/whatnow/issues/16), [#4](https://github.com/felipebarbosa4/whatnow/issues/4).

Implement current-profession assessment, keep/improve/switch comparison, recipe prerequisites, material deficits, protected reserves and bounded craft batches. Use accessible-stock semantics and explicit storage/market scope. Begin with a small verified recipe chain and a gathering alternative; do not promise all recipes.

**Exit gate:** two tasks cannot reserve the same material twice; stale bank data cannot fund a plan; owned materials retain opportunity cost; switching warns of actual forward costs/lost options and requires the player's decision.

### M4b — Gear and acquisition choices

**Issues:** [#17](https://github.com/felipebarbosa4/whatnow/issues/17), [#16](https://github.com/felipebarbosa4/whatnow/issues/16), [#18](https://github.com/felipebarbosa4/whatnow/issues/18).

Implement equip restrictions, protected loadouts, basic verified comparisons, unmodeled-effect states and acquisition alternatives. Test a deterministic quest/vendor upgrade, a craft alternative and an uncertain drop. Associate any stat model with its exact build/role/ruleset coverage.

**Exit gate:** invalid items are filtered before ranking; a cheap accessible alternative can be recommended over a costly editorial BiS; no invented percentage DPS gain or guaranteed drop time; off-spec items remain protected.

### M4c — Gold/farm measurement and comparison

**Issues:** [#6](https://github.com/felipebarbosa4/whatnow/issues/6), [#5](https://github.com/felipebarbosa4/whatnow/issues/5), [#9](https://github.com/felipebarbosa4/whatnow/issues/9).

Implement scoped price observations, local yield/session measurements, acquisition costs and liquid-gold/unsold-inventory separation. Begin with vendor-valued or quantity-based goals if current AH data cannot be verified. An optional provider is a separate adapter with its own compatibility evidence.

**Exit gate:** asking prices do not become realized income; sale fees and material usage are not double-counted; low sample count and unknown liquidity remain visible; a poor-yield session can propose a feasible alternative.

### M5 — Content maintenance, acceptance and release

**Issues:** [#9](https://github.com/felipebarbosa4/whatnow/issues/9), [#11](https://github.com/felipebarbosa4/whatnow/issues/11), [#4](https://github.com/felipebarbosa4/whatnow/issues/4), [#3](https://github.com/felipebarbosa4/whatnow/issues/3).

Add deterministic pack manifests, provenance/coverage validation, compatible migrations and rollback. Recheck relevant sources for the candidate release. Complete the applicable acceptance matrix, compact UI/manual accessibility review and actual-client smoke tests for the advertised support set.

Declare coverage by client build, ruleset, class/role, level band, faction, region and domain. Unsupported content should produce a clear fallback. Benchmark bounded work on the target client before promising performance.

**Exit gate:** an installable artifact is reproducible; source/license and migration checks pass; every advertised feature has evidence; documented limitations match behavior. Do not close all Issues merely because a ZIP loads in one client.

## 6. Contract details that must survive implementation

- Game fact, observation, plan decision and history are different records.
- Class identity, inferred role and chosen role are different values.
- An ability appearing in a class guide does not prove the character knows it.
- A published flight node does not prove this character can book that route.
- A flight to A does not complete a planned flight to B.
- Hearth possession, bind identity, readiness and current usability are independent.
- Session-clock cooldown timestamps are not server UTC and cannot be persisted across sessions as if they were.
- Spending reservations are not actual consumption, and stale snapshots cannot be committed as current plans.
- A gathered item cannot simultaneously be counted as sold revenue and a crafting input.
- Quest objective completion, turn-in, received reward and unlock completion are separate.
- A manual confirmation is not silently rewritten as a game observation.
- A display arrow is not a traversable-path guarantee.
- A model estimate is not a measured result or universal optimum.

## 7. Baseline checks and later test expansion

Current commands, run from the repository root:

```bash
python3 catalog/build_database.py --force
python3 catalog/validate_database.py --expect-empty-runtime --as-of 2026-12-08
python3 catalog/validate_database.py --self-test
node docs/preview/check_preview.cjs
python3 tools/check_issue_links.py --self-test
```

The pinned date verifies the original snapshot; advancing it does not refresh a source. The current suites cover 26 catalog regressions, 5 preview state groups and 11 Issue-workflow cases. These counts are baseline evidence, not full runtime acceptance.

Add actual-core replay tests and adapter contract tests with the implementation. Do not create a second toy planner that passes tests while the addon uses different logic. Use explicit seeded synthetic fixtures; do not commit private SavedVariables or gameplay logs.

The 80 `WN-*` scenarios in [ACCEPTANCE_MATRIX.md](ACCEPTANCE_MATRIX.md) are planned and marked NOT_IMPLEMENTED. Additional domain `TR-*` and `REC-*` cases refine overlapping behaviors; do not add these counts together and claim that many distinct passing end-to-end tests. Link implemented cases to exact commands, commits and evidence.

## 8. Parallel-work contracts

After interfaces are agreed, tasks may run in isolated worktrees:

| Area | Owns | Must not independently redefine |
| --- | --- | --- |
| Core/state | Evidence, prerequisites, plan commits and reservations | Client APIs or UI execution |
| Client adapters | Safe observed inputs and capability matrix | Ranking or hidden-value inference |
| Travel | Map graph, transport and resource-aware itinerary | Global character identity or currency ledger |
| Domain recommendations | Gear, profession, quest and farm candidates | Core evidence semantics or duplicate inventory accounting |
| UI/QA | Presentation, interactions, replay/manual acceptance | Gameplay facts or independent planner decisions |

One coordinator reconciles Issues and integrates PRs. Give each worker a bounded Issue, module, input/output contract and validation target. A separate read-only review checks the current head before merge. Same-account review does not become a fabricated GitHub approval.

## 9. Ready-to-use Codex starter instruction

Paste this when you want implementation to begin:

```text
Implement WhatNow in https://github.com/felipebarbosa4/whatnow using the current main branch.

Read AGENTS.md and docs/plan/CODEX_HANDOFF.md, then the linked product, architecture, recommendation, travel and acceptance specifications. Reconcile the current Epic #2 and open/closed Issues before changing files.

I am now starting the implementation phase. Begin with M0 and the smallest useful M1 slice. Work through their bounded acceptance without repeatedly asking for routine reversible permission. Use issue-numbered branches and linked PRs; preserve existing work. New distinct bugs or gaps must have Issues.

Build for all supported Forever classes through verified ruleset and capability data. Do not hardcode Hunter assumptions, Retail APIs, universal profession rankings, exact profit, fixed hearth cooldowns, unknown flight access or unverified waypoints. Keep unknowns explicit. The user controls movement, casts, purchases, profession changes and quest actions.

Keep one deterministic runtime core with replay fixtures. Preserve the current catalog/preview checks. Implement the two-card compact UI, evidence-backed current/next transitions, local persistence and safe unknown fallbacks before widening content. Apply acceptance gates to the current slice so incomplete world coverage does not block fixture/core work.

Verify native APIs against the target client. If actual client access is unavailable, finish the useful offline work, record the precise untested capability and request only the minimum diagnostic needed. Never claim in-game success from a mock.

Record actual local/CI/client evidence and remaining limitations in the Issue and PR. Review the current head and pass applicable checks before integration. Report what works, what is still a stub, and the next bounded slice. No public website, paid service, source scraper or game installation is implied unless this session separately authorizes it.
```

This is a project task instruction, not a claim about a particular Codex CLI command or product setting. No such tooling setup is required by the design document.
