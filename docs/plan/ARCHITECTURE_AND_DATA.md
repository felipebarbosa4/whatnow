# WhatNow architecture and data contracts

**Status:** implementation design, not an implemented addon. **Planning issue:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15). **Date:** 2026-12-08. **Language:** English.

This design expands the existing [planner specification](../design/PLANNER_SPEC.md) and [schema foundation](../design/SCHEMA.md). It leaves schema version 1, the existing catalog and the standalone preview unchanged. Every module, table extension and internal contract below is **proposed** unless explicitly identified as existing. Internal contract names are application concepts, not claimed WoW API functions.

## 1. Architecture decision

Build an offline-first assistant with a pure, deterministic planning core. The core consumes a versioned catalog and a frozen, explicitly qualified character snapshot; it returns recommendations and explanations. A thin client adapter observes only supported public game state. The player performs every travel, interaction, cast, flight selection, quest choice, purchase, sale and profession change.

Use Python and SQLite for the existing authoring/validation toolchain. Plan a Lua runtime and a compact exported Lua data pack for the eventual supported client. The game runtime will not run Python or SQLite, and WhatNow's runtime design contains no HTTP client, scraped webpage, cloud decision service or language-model call. External source review and catalog compilation are separate maintainer tasks. Their scheduling is still future work, not an active service.

Use the same pure Lua decision modules in an offline replay harness and the future client integration. Do not independently implement a second Python production planner with subtly different behavior. Python may prepare fixtures, validate catalog data and inspect replay results. Select the actual Lua language baseline only after the supported client build is established; no particular interpreter/API version is promised by this document.

### Module boundaries

| Proposed area | Owns | Must not own |
| --- | --- | --- |
| `catalog/` (existing) | Reviewed seed/schema, authoring database, validation, provenance | Live character data or implied client eligibility |
| Future pack compiler | Typed condition validation, deterministic serialization, indexes, pack manifest | Scraping, runtime observations, gameplay commands |
| Future `addon/WhatNow/Adapters/` | Client build/capability probes and normalized public observations | Recommendation policy or attempts to recover hidden values |
| Future `addon/WhatNow/Core/` | Evidence evaluation, applicability, dependencies, resource accounting, ranking, route planning | UI frames, network calls, protected actions, wall-clock reads inside pure decisions |
| Future `addon/WhatNow/State/` | Snapshot reduction, local preferences, observation history, completion and reservations | Importing catalog updates over player history |
| Future `addon/WhatNow/UI/` | One direction/destination cue and one English phrase of at most three words; optional details, maps and next queue | Inferring unknown facts from visual text, changing explicit player preferences silently |
| Future navigation-provider adapter | Owned waypoints and explicit handoff to a verified installed provider | Deleting other guides' waypoints or declaring a straight line traversable |
| Future replay/fixture tools | Deterministic scenario execution, invariant checks, sanitized diagnostics | Claiming a replay is a live-client test |

```mermaid
flowchart TD
    Catalog["Reviewed catalog pack"] --> Core["Deterministic planning core"]
    Adapter["Verified client adapter"] --> Snapshot["Qualified character snapshot"]
    Local["Local preferences and history"] --> Snapshot
    Snapshot --> Core
    Core --> Decision["Recommendation and alternatives"]
    Decision --> Compact["Current and next steps"]
    Decision --> Explain["Reasons and missing evidence"]
    Adapter --> History["Observed completion ledger"]
    History --> Local
```

The catalog is a source of world definitions. The snapshot is a source of character observations. A recommendation cannot write itself back as observed truth.

## 2. Compatibility and identity

### Compatibility is a tuple

A usable pack declares game flavor/ruleset, client-build compatibility, content revision/phase where relevant, supported regions or realm rules, schema version and planner contract version. A content phase is not a client-build number. A matching item or quest name is not sufficient evidence that a different edition's record applies.

The supported class set comes from the verified ruleset manifest. Every supported class must pass the common acceptance suite, including class-restricted content and available travel capabilities. The architecture does not hard-code a fixed list of classes or import a Retail specialization model into Forever. Unknown or newly added class IDs get useful class-neutral planning plus a coverage warning; they do not inherit Hunter defaults.

| Identity | Contract |
| --- | --- |
| Character | Persistent local opaque key; optionally mapped to a readable game identity within a verified ruleset/realm namespace |
| Realm/ruleset | Explicit namespace, with a documented unknown state; never inferred from computer timezone or character name |
| Class/profile | Verified native class identity plus versioned capability/profile ID; inferred role and user-chosen goal remain separate |
| Native world entity | `(ruleset, entity_kind, native_id)` within its supported revision scope; local catalog IDs are not fake game IDs |
| Market | Region/realm/faction or other verified market scope, commodity/item identity and quote source |
| Map location | Ruleset, map ID, floor/instance context when applicable, coordinate space and revision |
| Concrete activity | Template ID plus canonical bound subjects, quantities and relevant recurrence identity |
| Recurrence occurrence | Verified completion scope, recurrence subject and period/run key; account sharing is not assumed |
| Decision | Catalog revision + snapshot revision + policy revision + concrete activity identity |

The runtime must not merge two local characters merely because their names match. Moving characters or changing realms creates a reconciliation task: preserve historical provenance and re-evaluate market, faction, access and completion scope. If a realm or region remains unknown, class-neutral local tasks may remain useful; cross-realm pricing and reset claims remain unavailable.

For concrete activity identity, canonically sort binding keys, include the bound subject identity and versioned identity rules, and generate one stable key. Quantities that materially change the task, selected recipe or boss, quest variant and occurrence belong to this context. Do not key by display title or queue position. A newer unknown assessment invalidates an older true assessment only for that same instance, as established by the existing #12 fix. Reusing an instance key for incompatible bindings is an error, not a tie-breaker.

## 3. Observation contract

The future adapter returns an envelope, never an unqualified number or boolean:

| Field | Meaning |
| --- | --- |
| `subject` and `metric` | What was observed, with stable identity and units |
| `availability` | Readable, partial, unknown, unavailable/restricted or stale |
| `value` | Present only when the chosen availability state permits a value |
| `origin` | Current client observation, manual confirmation, imported historical observation or model estimate |
| `scope` | Character, ruleset/realm, map, storage or occurrence context relevant to the fact |
| `observed_at` | Timestamp with its clock domain; session identity where necessary |
| `freshness` | Expiry or invalidation policy and its basis |
| `coverage` | Exact subjects/storage/nodes included; absent from a partial list does not mean absent in the world |
| `revision` | Monotonic snapshot/input revision used to reject stale calculations |
| `capability_evidence` | Supported client build/adapter probe/source reference, without private account data |

Existing schema-v1 states use `hidden` for concealed data and store timestamps as epoch values. The runtime envelope above is a proposed wider contract; it must be mapped through a reviewed migration rather than silently changing meanings in existing fields.

A successful read can still be partial or unsuitable for a decision. Examples: a taxi map observed from one flight master does not establish every connection in the world; an unopened bank is not an empty bank; a selected gear inspection is not every item the character can use; a listing is not a sale. If an observation is unavailable, the UI asks only the smallest useful question or offers a feasible alternative. It does not repeatedly ask for the same blocked result.

### Source conflict policy

Select evidence by applicability, authority for the particular field, specificity, effective date and observed freshness. Do not reduce all of that to a global confidence percentage. A source-owned guide can support a strategy; it cannot establish the user's current inventory. A game observation can establish current possession but not the permanent drop table. A manual confirmation is clearly labeled and expires on relevant contradiction. Unknown, restricted or stale values cannot satisfy a hard action gate.

## 4. Clock domains and cooldowns

Use separate clock domains with an explicit clock adapter. No production algorithm reads the system clock directly; the decision snapshot supplies the relevant time so tests can replay it.

- **Session monotonic time:** short-lived measurements, debouncing, observed cast/cooldown timing where the client provides it, and performance budgets. A saved number from a previous client session is not meaningful in a new session.
- **Verified server/calendar time:** reset windows, UTC histories, source effective dates and recurrence periods when a supported observation establishes the mapping.
- **Wall-clock estimates:** proposed future arrival/completion times derived from a route, with uncertainty. They are not observations of cooldown readiness or server reset state.

A cooldown observation contains capability/item identity, observed remaining duration or start/duration, its clock domain, session ID, observed enabled/usable state and verified shared group if any. Prefer current supported observations when they exist. Preserve expired/unavailable as distinct outcomes. On reload/login, re-observe before treating a previous countdown as current; do not infer offline cooldown behavior unless its semantics have been verified.

The route may forecast that a Hearthstone will be ready at a future leg. Mark that as **Expected ready** and check again before presenting **Use Hearthstone** as an executable step. An interrupted cast does not prove the item was used, the cooldown started or the character arrived. A successful use observation still requires arrival/context confirmation before a dependent action advances.

A Hearthstone's cooldown, bind destination, possession and present usability are four separate inputs. An item named similarly, a different travel spell or a new ruleset may have different behavior. No fixed cooldown duration or shared group is assumed. The detailed use-versus-save policy is in [TRAVEL_AND_MAPS.md](TRAVEL_AND_MAPS.md).

## 5. Character profiles and capabilities

Read class, level and learned abilities where supported. Read talent/build evidence where supported, but keep an uncertain spec uncertain. An explicitly chosen role/goal takes priority. Otherwise the versioned Auto system policy selects conservative feasible progression without claiming the player chose that preference. A class or strongest talent tree does not prove tank/healer/DPS preference, current group role or willingness to respec. Missing session duration stays unknown; plans use a rolling horizon and cannot claim session fit. Ordinary public flights may use the documented bounded Auto allowance; other spending commitments need their applicable policy. Unknown group/role preferences cannot authorize a commitment.

Capabilities are small facts consumed by other modules: can equip an item family, can use a particular transport, has a learned recipe, can gather a material, has a required pet/companion interaction, has sufficient faction access. Each capability carries a versioned rule and current evidence. A class-wide permission is not proof a specific character learned the ability or owns its reagent.

A profile change invalidates dependent gear comparisons, group-role expectations, profession utility and travel edges. It should not erase unrelated quest history or rebuild the whole catalog. Gear and profession advisers must expose the objective they optimize and the facts they lack; no globally hard-coded “best profession for class X” replaces that comparison.

## 6. Condition language and deterministic core

The compiler emits data-only generated Lua tables with correct string escaping and a versioned manifest; it must not copy executable snippets from sources into the pack. Content hashes detect mismatched bytes, not source truth or publisher identity.

The catalog carries an explicitly versioned, declarative condition tree. Future supported operators should be a reviewed allowlist for equality, bounds, membership, existence, conjunction, disjunction and negation. Operator names in the design are not code to evaluate dynamically. Do not execute Lua, Python, SQL or arbitrary expressions supplied by catalog content.

Every expression has typed operands, units, binding names and provenance. Validation rejects unresolved bindings, unknown operators, impossible units, cycles and unsupported contract versions. The runtime evaluator returns true, false or unknown plus evidence and explanation codes. In three-valued evaluation, a known-false term makes an AND false, a known-true term makes an OR true, and negating unknown remains unknown. A missing datum never becomes a false inventory count.

### Planning pipeline

1. Capture one immutable snapshot revision and the accepted catalog/policy revision.
2. Determine relevant goals and applicable class/role/ruleset content.
3. Expand exact prerequisites and alternative acquisition paths; reject cycles and unresolved hard identities.
4. Produce feasible gameplay actions, blocked candidates and bounded verification actions separately.
5. Apply budgets, accessible resources, session time, group constraints and required return/safety constraints.
6. Compare eligible actions using the existing explainable priority order: explicit player priority, feasible verified deadlines, enabling prerequisites, ordered goals, useful overlap, travel/effort and stable identity.
7. Construct a short route horizon and compare resource-sensitive alternatives, including saving travel capabilities for later.
8. Commit a plan revision and its provisional reservations together only if the input snapshot is still current. Preserve the finite budget-intent identity, completion predicate, initial ordinary-flight allowance and confirmed spending across queue/route replacement and reload; apply [the travel lifecycle and accounting policy](TRAVEL_AND_MAPS.md#flight-allowance-lifetime) without resetting or double-counting its allowance.
9. Present one current direction/destination cue and one English benefit/action phrase of at most three words. Keep Next, reasons, alternatives and timers in deliberately opened details by default. An optional timer requires explicit display opt-in and supported clock/evidence; it does not open or expand the default cue automatically.
10. Re-evaluate affected work after relevant new evidence. Ordinary movement updates direction without constantly replacing a viable goal.

A detailed gear, craft or route comparison may calculate a domain-specific score. It cannot cross hard gates, hide a missing comparison input or be combined into a supposedly optimal universal score without calibration. If no meaningful action is feasible, explain the gap; do not invent filler or pressure the user to finish every daily.

### Recommendation output

| Field | Contract |
| --- | --- |
| Action identity | Exact activity/subject/occurrence and input revisions |
| State | Ready, blocked, needs verification, stale, waiting, paused or complete |
| Current/next | Ordered action references; next is conditional until rechecked and hidden from the default HUD |
| Compact copy | Localized destination identity plus a separate curated English benefit/action label of at most three whitespace-delimited words; never clip a long explanation into a misleading label |
| Reason | Goal served, main comparison factors and why a close alternative lost |
| Requirements | Passed, failed and unknown gates with their evidence |
| Time/cost | Known values or labeled ranges/unknown, with units and included expenses |
| Destination | Verified route/checkpoint or explicit navigation-unavailable state |
| Cooldown | Current observed remaining time or a labeled forecast, not a guessed duration |
| Resources | Reserved inputs, spending ceiling and protected reserves |
| Completion predicate | What evidence advances the step; arrival alone is insufficient |
| Provenance | Catalog/policy version, source references and observation basis |
| Alternatives | A small list of viable alternatives or specific verification actions |

The UI renders this result and player choices; it does not independently redo eligibility logic.

## 7. Inventory, budget and reservation conservation

Maintain a ledger for the active plan. Ownership, present accessibility, reservation and consumption are different states. A route reservation is a promise inside the plan, not a game inventory change.

For every known accessible stock lot, enforce `sum(active reservations) <= confirmed accessible quantity`. Gold budgets similarly protect the player's reserve and known mandatory travel/repair/preparation costs. Unknown stock cannot cover a hard requirement. Recheck before a purchase, craft, turn-in or other resource-consuming recommendation.

Reservations are scoped by character/context, plan revision, concrete step, resource identity, storage/supply lot, quantity and status. Updating a plan creates a candidate ledger, validates conservation, then swaps plan and ledger as one operation. A stale planning calculation cannot leave reservations for a discarded route. Cancelled/deferred/invalidated steps release their reservations; confirmed consumption reconciles against observed deltas rather than blindly deducting an estimate.

Crafted outputs may feed later planned steps, but only as **conditional future supply** until observed. Track their dependency and provenance. Do not count a future sale as spendable gold, the same crafted output as two stacks, or a planned intermediate as both owned stock and future supply. Bound random yields/skill-up chances and re-evaluate after actual results. Cyclic or self-funding plans without initial confirmed resources are invalid.

Consumptive overlap and progress overlap differ. The same finished quest can legitimately advance multiple non-consumptive goals, but the same item stack cannot simultaneously pay two turn-ins. Gear assigned to an active protected loadout, reserved reagents and required access items must be protected from sale recommendations. Selling, disenchanting, abandoning a profession or choosing a mutually exclusive quest reward always remains a player decision.

## 8. Completion and lifecycle

Separate plan lifecycle, step lifecycle and game completion. A plan can be paused while a quest was independently completed. An item may remain unowned after a completed dungeon. An NPC arrival can finish the travel leg while the interaction is still pending.

Completion is keyed by the verified occurrence identity and records its origin/evidence. Repeated or delayed events must be idempotent. An old observation cannot overwrite a newer contradictory one. Manual completion may advance the view but stays distinguishable; a conflict opens verification rather than deleting either record.

Checkpoint plan and ledger before relevant transitions. On resume, load history, re-observe volatile facts, validate catalog compatibility and continue at the last valid checkpoint. Do not replay presumed purchases/casts or reset weekly work merely because the UI reloaded. Manual pause and combat suspension are separate flags; ending combat cannot clear a user pause.

Deaths, lost access items, group departures, unreachable routes and invalidated sources interrupt the smallest affected portion of the plan. Recovery should preserve completed prerequisites, valid reservations and user goals. Currency receipts, loot ownership and quest reward choices each require their own evidence.

## 9. Proposed data-model extension

Do not add these tables opportunistically during unrelated UI work. The current 25-table schema is a foundation; new normalized models need a reviewed migration and validators. Names below are proposed authoring/runtime entities, not existing database tables.

| Model group | Required content | Placement |
| --- | --- | --- |
| Ruleset and coverage manifest | Edition/build/phase compatibility; verified class set; capability/content coverage; policy contract | Catalog |
| Class/role profiles | Class identity, context-specific model, talents/capability prerequisites, source/date and support status | Catalog; chosen role in local state |
| Items and item variants | Native identity, usable restrictions, slot/family, typed stats, effects and unsupported fields | Catalog |
| Acquisition options | Quest/vendor/craft/dungeon/reputation paths, prerequisites, costs, potential rewards and evidence | Catalog |
| Recipes and operations | Inputs, output ranges, skill/facility/tool requirements, cooldown capability and intermediate dependencies | Catalog |
| Quest graph | Accept/objective/turn-in stages, AND/OR requirements, exclusivity, class/faction restrictions and reward choices | Catalog |
| Map frames and connectors | Coordinate spaces, floors/instance scope, verified transforms, entrances/exits and evidence | Catalog |
| Travel nodes/edges | Directed endpoints, mode, applicability, price/time intervals and required capabilities | Catalog; current usability in observations |
| Cooldown capability definitions | Identity and verified shared group semantics; no character countdowns | Catalog |
| Capability/taxi observations | Known/discovered/available with coverage and observation context | Local state |
| Loadouts and comparison context | Protected gear sets, intended role, current selection and model preferences | Local state |
| Goals and requirements | Ordered goals, explicit constraints, desired quantities and progress semantics | Local state |
| Resource reservation ledger | Stock/supply identity, quantity, plan revision, conditional dependencies and lifecycle | Local state |
| Farm/session measurements | Actual expenses, elapsed travel/activity/sale time, loot and realized receipts with sampling limits | Local state |
| Decision audit | Selected/rejected candidates, input revision, reason codes and uncertainties | Bounded local diagnostics |

Keep source references at field level when data can disagree. A single “verified item” flag cannot prove every proc, drop chance and price. Derived indexes belong in the compiled pack and must be reproducible from source records. Instance identity and release identity remain explicit across models.

### Migration requirements

Use separate versions for authoring schema, exported pack contract, runtime save schema and content revision. A catalog update is not a save migration. Migration fixtures must cover the current v1 seed, an older runtime save, interrupted/failed migrations and rollback.

Migrate in a copy, validate referential integrity, identities, conservation and completion history, then activate atomically. Preserve original backups until validation succeeds. Unsupported future versions must not be overwritten. A failed import leaves the last compatible pack and local history intact; known-invalid facts remain quarantined even if that reduces available recommendations.

No migration may promote unknown to false/zero, relabel manual completion as game-confirmed, replace an observed realm with a guess or erase history because a source renamed/retired a record. Update dependent plans with an explanation and keep the catalog revision used by each historical decision.

## 10. Event-driven invalidation and performance

Create a capability matrix before choosing actual client functions or events. The matrix must list purpose, exact supported build/API evidence, observed return shape, protection/restriction behavior, invalidation triggers and fallback. Native names are deliberately omitted here because client support has not been established by this design.

| Changed input | Re-evaluate |
| --- | --- |
| Position/floor/zone | Direction and route leg; rebuild route only at meaningful deviation/context boundaries |
| Learned flight or transport capability | Reachable travel alternatives and affected estimates |
| Hearth bind/possession/cooldown | Its travel edges and future reservations |
| Quest stage/reward/lockout | Related quest graph, recurrence occurrence and acquisition alternatives |
| Inventory/money/bank accessibility | Relevant material reservations and purchase/craft eligibility |
| Class build/loadout/role | Relevant gear, group and capability-dependent choices |
| Profession skill/recipe | Related craft/gather/acquisition plans |
| Group state | Group actions and synchronized travel; preserve solo fallback |
| New price evidence | Affected economic comparisons within the right market |
| Catalog correction | Only impacted definitions plus their dependent candidates |

Compile indexes by map/region, activity type, class restriction, prerequisite subject, item, recipe and recurrence. Cache eligible/cost/route results by the full relevant revision keys, not merely by level or item name. Debounce bursts and coalesce repeated invalidations. Stale results must carry their input revision and be discarded before replacing the current plan.

Use bounded candidate sets and a short planning horizon. Run expensive enumeration incrementally with cancellation, outside sensitive UI transitions; provide an approximate or unknown result if the budget is exhausted. Never block the UI to search the entire world. Choose measurable per-frame CPU, total replan latency, memory and queue-size budgets after the first supported-client benchmark. These are proposed engineering limits, not measured capabilities today. Record both typical and worst observed behavior and test an explicit worst-case fixture.

## 11. Adapter and integration gates

Each supported-client adapter is isolated from the pure core. A public capability that works in one build, screen or out-of-combat state is not automatically available everywhere. Unavailable/restricted reads return a qualified unknown. Do not parse another addon's visual text, inspect restricted values through alternate paths or infer missing state from a failed comparison.

Optional data and navigation providers must pass availability, flavor, version/contract and reuse checks. Their absence must not prevent manual verification and class-neutral planning. Provider-owned waypoint identities are distinct from WhatNow-owned waypoints. Releasing a WhatNow route cannot wipe another guide's navigation state.

The core package consumes reviewed local data. If a future external updater is implemented, stage and validate updates outside the game; activation is a separate user-visible safe-boundary operation. The current source cadence is policy, not a running task. No authentication tokens or account credentials belong in the addon catalog.

## 12. Diagnostics and privacy

A diagnostic export should be explicit and local. Include application/catalog/policy versions, compatibility results, sanitized capability states, relevant revision IDs, reason codes and a bounded event sequence. Replace character/realm identifiers with export-local aliases unless the user intentionally includes them. Exclude chat, account identifiers, other players, credentials and unrelated inventory by default.

Store only the minimal evidence needed for planning and bounded debugging; prune superseded volatile observations without deleting stable completion provenance. Do not upload player data automatically. A diagnostic must distinguish observed values, manual values, estimates and unknowns.

For the last processed quest turn-in, keep first observations from a ring of at most 64 tracked occurrences per UI load. Track a quest after an acceptance event or when its exact occurrence becomes current. Read only the existing snapshot. Native map proximity, the completion flag, readiness and a confirmed reward are independent. Use fixed report categories and omit evicted or unobserved stages. The next plan with world reads enabled supplies one frozen comparison independent of the cue at report time. The record lives outside SavedVariables and never controls planning. [#952](https://github.com/felipebarbosa4/whatnow/issues/952)

The packager inserts the TOC version into Main.lua and verifies it independently of the client metadata. After setup and the first completed cap-level refresh with enabled world reads, store a single `lastPlannerRelease` value in the existing character state. It contains the embedded version, build and pack revision. It has no effect on planning, compatibility, migration or progression. The local checker reads the client table format without evaluating Lua and reports a match only for a verified archive with a covered build. Old versions can preserve a later record on rollback. Treat it as historical evidence only. [#964](https://github.com/felipebarbosa4/whatnow/issues/964)

A replay fixture reconstructs the relevant qualified snapshot and actions, not the user's whole SavedVariables file. Reproductions become linked Issues with exact expected/actual behavior and the reviewed commit. The acceptance matrix defines where automated fixtures end and actual browser/client evidence is still required.

## 13. Delivery gates for the later Codex build

These are implementation gates, not an additional backlog; [Epic #2](https://github.com/felipebarbosa4/whatnow/issues/2) and its Issues hold status and ownership. Apply gates to the current vertical slice. Do not require the entire catalog to be client-verified before building a capability probe, or require every adviser before proving one route. Related implementation areas: [class profiles #16](https://github.com/felipebarbosa4/whatnow/issues/16), [gear #17](https://github.com/felipebarbosa4/whatnow/issues/17), [quest graph #18](https://github.com/felipebarbosa4/whatnow/issues/18) and [runtime/data boundaries #19](https://github.com/felipebarbosa4/whatnow/issues/19).

1. **Contract gate:** supported-client matrix, ruleset/class coverage, typed evidence/condition contracts and migration design accepted.
2. **Pure-core gate:** deterministic offline fixtures for applicability, dependencies, budgets, identity, recurrence and completion; no live client required.
3. **First vertical slice:** a small verified route end-to-end using qualified observation, one minimal current cue, an internal next queue, explanations on request, evidence-backed completion and persistent pause. Exercise class-neutral logic across parameterized class fixtures and verify the first client pilot context. Broader class coverage stays explicitly unverified until its own checks run; a pilot does not authorize an all-class compatibility claim.
4. **Travel gate:** verified map transitions and public transport observations; Hearthstone use/save/forecast cases; unknown taxi data remains unknown; actions remain manual.
5. **Adviser gate:** bounded verified class/role gear, profession, quest and economic packs; honest unsupported coverage and alternatives.
6. **Release gate:** per-class coverage matrix, real-client acceptance, compatibility fallback, replay regression, load/performance measurement and data-update rollback evidence.

The first useful release should have finite verified content rather than promise a complete world database. Every omitted content category is visible as coverage, not silently treated as nonexistent. Shipping the design documents or passing existing schema tests does not pass any live-client gate.

## 14. Evidence references

This architecture is a project proposal. Its existing-state statements are grounded in [schema documentation](../design/SCHEMA.md), [the current SQL schema](../../catalog/schema.sql), [planner rules](../design/PLANNER_SPEC.md), [update policy](../design/UPDATE_POLICY.md), and [integrated foundation PR #14](https://github.com/felipebarbosa4/whatnow/pull/14). Guide inspiration and current technical source findings are recorded separately in the plan's source documents. No specific game API compatibility claim is established here.
