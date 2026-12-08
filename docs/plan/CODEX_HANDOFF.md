# WhatNow — Codex implementation handoff

**Prepared:** 2026-12-08 · **Original plan:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15) · **Current direction:** [#21](https://github.com/felipebarbosa4/whatnow/issues/21)  
**Repository:** https://github.com/felipebarbosa4/whatnow · **Roadmap:** [#2](https://github.com/felipebarbosa4/whatnow/issues/2)

## 1. Authority and present state

The owner's latest instruction authorizes Codex to deliver the project end to end: research online, make routine decisions, implement, test, fix, integrate and package the addon with minimal owner involvement. Follow [AUTONOMOUS_DELIVERY.md](AUTONOMOUS_DELIVERY.md). Continue through M0–M5; the smallest useful M1 slice is an intermediate checkpoint, not the delivery endpoint. Do not ask whether to continue at each milestone.

The current #21 change updates these instructions and specifications only. It does not itself implement a playable addon, start an unattended process or prove client access. When the executing environment lacks an indispensable capability, complete unblocked work, record the exact release gate and request only the smallest unavoidable action. Never manufacture a pass or bypass an access control to satisfy an absolute “no questions” promise.

The implemented baseline is the offline catalog builder/validator, schema-v1 evidence gates, simulated browser preview, Issue workflow and CI. There is no game adapter, actual route engine, complete gear model, live market feed or running source updater. Keep those distinctions in release notes and Issues.

Read `AGENTS.md` first. GitHub Issues remain the source of truth. Read their current state rather than assuming this document is a permanently current backlog. Use `Refs #N` until all acceptance for an Issue is met. Integrating a specification does not close the implementation Issues.

## 2. Required reading

1. `README.md`, `AGENTS.md`, `docs/ISSUE_TRACKING.md`.
2. `docs/plan/AUTONOMOUS_DELIVERY.md` and `docs/plan/PRODUCT_PLAN.md`.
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
- Select the next dependency-ready vertical slice and record its exact acceptance and current-step boundaries in the Issue. Keep the full delivery objective; these boundaries do not silently remove required product scope.
- Confirm target game edition/client build/ruleset from reliable evidence. Record unknown values and a minimal verification task where needed.
- Declare the source-pack revision and the intended test scope. Never copy Retail or Era APIs/data into Forever by matching a name alone.
- Identify a verified fixture content subset; unverified templates remain draft and non-actionable.
- Read the owner's existing environment and authorization before requesting setup or diagnostics. Prefer tools that can inspect available evidence directly; on Windows use commands compatible with the actual shell and installed runtimes.

Checkpoint the exact commit, evidence, remaining blocker and next action in the existing Issue at useful boundaries. Resume from that record after an interruption rather than making the owner coordinate each stage. Reconcile new upstream changes without overwriting local work.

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
| `addon/WhatNow/UI/` | One minimal guidance cue; optional views, explanations and settings |
| `addon/WhatNow/Data/` | Generated, immutable compatible content pack with provenance |
| `tests/fixtures/` | Synthetic snapshots and expected decisions |
| `tests/` | Pure-core, adapter-contract, persistence and packaging checks |
| `docs/validation/` | Sanitized actual client/browser evidence, indexed by commit/build |

Use a Lua language subset verified against the target client; choose the host test interpreter accordingly. Keep one decision implementation shared by replay tests and the addon. Python remains the catalog-authoring tool, not a second production recommendation engine. The addon does not load SQLite or run Python.

No network service or live LLM is required for v1. Data preparation/update discovery happens outside the game; the runtime receives validated bundles. Optional libraries/providers must be versioned and have applicable reuse rights. No code copied from paid guide packages.

## 5. Delivery sequence

These are ordered implementation slices, not a separate status tracker or a sequence of owner approvals. Actual state and dependencies live in the linked Issues. A dependency gate applies to the facts/interfaces used by the current slice, not completion of every future record in a large Issue. After a slice is verified and integrated, continue automatically to the next useful slice. In parallel, finish independent required work when one external dependency is blocked.

### M0 — Client capability and data feasibility

**Issues:** [#8](https://github.com/felipebarbosa4/whatnow/issues/8), [#19](https://github.com/felipebarbosa4/whatnow/issues/19), applicable part of [#4](https://github.com/felipebarbosa4/whatnow/issues/4).

Build the smallest read-only diagnostic shell. Report client/ruleset, character identity, class/level/build availability, quest/inventory/currency coverage, current map, hearth possession/bind/cooldown and taxi observations where public data permits. Every field has an availability state and observation source. No recommendations or actions should depend on unreadable data.

Deliver a capability matrix, a sanitized example snapshot, verified native API references and explicit missing capabilities. Diagnose failures without printing private chat, tokens or unrelated account records. If client access is absent, implement the pure fixture side and leave the actual-client acceptance pending.

**Exit gate:** each API used by the next slice is verified or has an explicit unknown/manual fallback. Do not mark all-class gameplay support from one Hunter diagnostic.

### M1 — Small useful end-to-end planner

**Issues:** [#5](https://github.com/felipebarbosa4/whatnow/issues/5), [#19](https://github.com/felipebarbosa4/whatnow/issues/19), [#3](https://github.com/felipebarbosa4/whatnow/issues/3), [#16](https://github.com/felipebarbosa4/whatnow/issues/16).

Implement typed snapshots, three-valued prerequisites, deterministic candidate selection, one active session plan, basic resource reservations and local persistence. Add one minimal direction/destination cue with a single benefit/action phrase of at most three English words. Keep the next step in the model; no default second card, dashboard, automatic hover explanation or mandatory setup wizard. Optional controls provide pause, defer, pin, manual completion/undo and detail; supported external evidence confirms progress automatically.

Use the documented [Auto policy](PRODUCT_PLAN.md#4-first-use-and-login-routine) for unset preferences, preserving explicit choices. An unknown session budget stays unknown; do not assert that a route fits it. Favor feasible, reversible progress and apply the bounded ordinary-flight allowance without requiring a player-defined setup first. Keep its active-plan allowance/spent ledger through replan/reload, revalidate current affordability and honor explicit budgets/reserves. Purchases, material-consuming crafts and profession changes retain their applicable gates. Preserve manual pause and another guide's navigation ownership; the player performs every flight interaction.

Use one verified goal and bounded content slice. All supported class profiles must pass generic compatibility/fallback fixtures; do not add specialist rules without evidence. A missing datum should generate one meaningful verification task, not a loop or an invented action.

**Exit gate:** login → minimal guidance → evidence-backed completion → next step → reload/resume works without mandatory setup when a feasible default exists. Manual pause survives. Copy respects the three-word limit; details stay opt-in. No duplicate task or double-spent resource appears. Unknown/stale data cannot authorize execution. Then continue to M2 and subsequent domains.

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

**Exit gate:** an installable artifact is reproducible; source/license and migration checks pass; every advertised feature has evidence; documented limitations match behavior. Apply the [ready-to-deliver gates](AUTONOMOUS_DELIVERY.md#6-definition-of-ready-to-deliver), including the actual runtime, minimal HUD, applicable client validation, package and repository evidence. Reuse authorized local installation access only after verifying the actual Forever path and preparing a rollback. If access is absent, supply a clearly labeled candidate with the exact blocked live checks. Do not close all Issues merely because a ZIP exists or loads in one client.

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
- An Auto system default is not an observed user preference or a known session budget.
- The hidden next-step queue does not require a second persistent UI card.
- Automatic planning and confirmed progression do not automate player movement or gameplay actions.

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

On Windows, detect the available Python launcher first and use `python` or `py -3` in place of `python3` as appropriate, preserving the script arguments. Do not reinstall working tools merely because their invocation differs from this example. The present Python scripts use the standard library; there is no dependency-install step to invent for them.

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

## 9. Ready-to-use Codex delivery instruction

Use this to start or continue the implementation session with the current direction:

```text
Deliver WhatNow in https://github.com/felipebarbosa4/whatnow as a usable, installable addon. Inspect the current working tree and latest main first; preserve existing work and reconcile upstream changes safely.

Read AGENTS.md, docs/plan/AUTONOMOUS_DELIVERY.md and docs/plan/CODEX_HANDOFF.md, then the linked product, interface, architecture, recommendation, travel and acceptance specifications. Reconcile Epic #2 and open/closed Issues before changing files. Apply the latest minimal-UI and autonomous-delivery direction in #21.

You are authorized to research, make routine implementation decisions, implement, test, fix, review, integrate and package the project. Work through M0–M5 without stopping after the pilot or asking whether to continue at each milestone. Search applicable primary sources yourself and resolve routine problems with available tools. Use issue-numbered branches and linked PRs. New distinct bugs or gaps must have Issues.

The default interface must be extremely simple: one direction/current-destination cue and ONE benefit or action phrase of at most THREE English words. No default Next card, dashboard, long tooltip, source text, diagnostics or mandatory setup wizard. Keep optional details accessible deliberately. Maintain the next-step queue internally. Use the documented Auto defaults, including the bounded ordinary-flight allowance and its persistent active-plan ledger, preserving player preferences, manual pause and navigation ownership. Purchases, crafting and profession changes keep their own gates. Unknown session time is not a time budget.

Build for all supported Forever classes through verified ruleset and capability data. Do not hardcode Hunter assumptions, Retail APIs, universal profession rankings, exact profit, fixed hearth cooldowns, unknown flight access or unverified waypoints. Keep unknowns explicit. The user controls movement, casts, purchases, profession changes and quest actions.

Keep one deterministic runtime core with replay fixtures. Preserve the current catalog/preview checks. Implement evidence-backed step transitions, local persistence and useful unknown fallbacks. Apply gates to each slice so incomplete world coverage does not block useful implementation; continue until the complete requested v1 and release gates are delivered.

Verify native APIs against the target client. Use available authorized game access and diagnostics before asking me to gather information. Reuse applicable installation authorization only for the verified Forever AddOns path, with backup and preservation of other addons/player data. If access is missing, complete all independent work, record the precise blocked acceptance and ask only for one indispensable action. Do not bypass permissions or claim live success from a mock.

Record actual local/CI/client evidence in the Issue and PR. Checkpoint the exact commit and next executable action so work can resume without my coordination. Review the current head and pass applicable checks before integration. Deliver a reproducible installable package, concise installation/rollback instructions and honest tested coverage. If a required release gate remains blocked, label the candidate accordingly instead of calling the project finished. No unrelated service, purchase, account or public website is part of this task.
```

This is a project task instruction, not a claim about a particular Codex CLI command or product setting. No such tooling setup is required by the design document.
