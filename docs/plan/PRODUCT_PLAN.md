# WhatNow — complete product plan

**Design version:** 0.3 · **Prepared:** 2026-12-08 · **Language:** English  
**Design delivery:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15) · **Roadmap:** [#2](https://github.com/felipebarbosa4/whatnow/issues/2)

This is an implementation plan for a later Codex build. The repository currently contains a draft authoring catalog and a simulated interface. This document does not make the proposed runtime, routes, game APIs, markets or class recommendations operational.

## 1. Product promise

WhatNow answers four connected questions:

1. **What is worth doing for this character now?**
2. **What should I prepare before going there?**
3. **How should I get there, and how will I get back?**
4. **What changes when I finish, change my mind or encounter a blocker?**

The answer is a small current-step card, an up-next card and a route. The player can open the reasons, alternatives, missing information and sources. A route is useful only when its destinations and access conditions are established. An unavailable observation produces a useful verification step, not a made-up instruction.

The planner covers equipment, professions, material acquisition, gold, quests, reputation, unlocks, dungeon preparation, optional PvP goals and exploration. It is level-aware and class-independent. Initial content remains centered on the transition to level 60 and endgame routines. Engine support for lower levels does not imply complete 1–60 guide coverage: each data pack must declare which levels, classes, factions and regions it actually covers.

## 2. Document ownership and reading order

| Document | Owns |
| --- | --- |
| This plan | Product behavior, scope, user choices and release definition |
| [RECOMMENDATION_SYSTEMS.md](RECOMMENDATION_SYSTEMS.md) | Class/build context, professions, equipment, quests and economic comparisons |
| [TRAVEL_AND_MAPS.md](TRAVEL_AND_MAPS.md) | Map identity, graph, Hearthstone, flights, transport and route replanning |
| [ARCHITECTURE_AND_DATA.md](ARCHITECTURE_AND_DATA.md) | Proposed runtime modules, state/data contracts, migrations and integration boundaries |
| [ACCEPTANCE_MATRIX.md](ACCEPTANCE_MATRIX.md) | Planned acceptance scenarios and evidence needed |
| [CODEX_HANDOFF.md](CODEX_HANDOFF.md) | Ordered implementation slices, Issue mapping, commands and starter instruction |
| [RESEARCH_AND_DECISIONS.md](RESEARCH_AND_DECISIONS.md) | Original-source inspiration and decisions derived from it |

The existing [planner specification](../design/PLANNER_SPEC.md), [schema](../design/SCHEMA.md), [UI](../design/UI_SPEC.md) and [update policy](../design/UPDATE_POLICY.md) remain the foundation. The new plan adds detail and broader coverage. Schema v1 remains the implemented schema; proposed v2 structures are not present until a separately reviewed migration lands. Conflicting requirements must be resolved in an Issue before implementation rather than silently choosing whichever document is easier.

## 3. Every class, with the actual character as the input

### Class is a filter, not a complete recommendation

A Hunter is not necessarily the same build, level, pet setup or playstyle as another Hunter. A healer may prefer solo farming in a separate loadout. A class with a teleport in a guide may not have learned it. Therefore separate:

- Observed class, level, faction, active talents/build and learned abilities.
- Inferred role, with its evidence and uncertainty.
- The player's intended role and content: solo, dungeon tank/healer/damage, PvP or mixed.
- Equipped loadout and explicitly protected alternate sets.
- Actual travel, utility, gathering and crafting capabilities.
- Current gear, money, inventory coverage, professions, recipes, reputation and unlocks.
- Goals, available time, risk tolerance, willingness to group, spending limits and preferences.

The coverage plan includes Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock and Druid profiles. The supported class set is supplied by the applicable ruleset pack, not assumed to be identical to Retail or another Classic variant. A new or unrecognized class gets generic verified planning plus a visible coverage gap; it must not inherit another class's specialist rules.

All supported classes need fixtures for a low-level state, the level-cap transition, a mixed or changed build, missing data and a changed loadout. Specialized recommendations require verified profile coverage for the chosen build. “All-class compatible” must never be advertised as complete best-in-slot coverage for every possible talent allocation.

## 4. First use and login routine

### Setup once

Read available character facts first. Ask only for decisions or missing inputs that cannot safely be inferred:

| Choice | Examples |
| --- | --- |
| Main goal | Gear, Gold, Professions, Unlocks, Reputation, PvP, Explore |
| Secondary goal | Save toward a mount while preparing a dungeon |
| Session budget | A player-selected number of minutes; no compulsory daily quota |
| Group intent | Solo, Looking for group, Group ready |
| Spending policy | Session cap, minimum liquid-gold reserve, protected materials |
| Profession policy | Keep current, compare alternatives, or a selected target |
| Return preference | Finish near a chosen hub; reserve a Hearthstone use when useful |
| Navigation preference | WhatNow, an optional waypoint provider, or another guide |
| Resume preference | Resume the accepted valid plan on login, or show a small start prompt |

Do not ask the player to copy facts that are already readable and fresh. Do not block the setup screen because a fact is unknown. A manually supplied fact is labeled and can be corrected.

### Every login

1. Restore the character-specific preferences and saved checkpoint.
2. Identify the supported client/ruleset and data-pack revision.
3. Refresh accessible observations; preserve unknown/partial data honestly.
4. Reconcile quest/goal completion, occurrence boundaries and material reservations.
5. Revalidate the current destination, transport, budget and cooldown assumptions.
6. Resume if the player enabled it and the plan is still valid. Preserve a manual pause.
7. If an important prerequisite changed, offer a concrete repair/verification step and the reason.

The login path is incremental. It must not run a whole-world scan or open a full-screen planning window every time.

## 5. Goal selection and what “best” means

There is no unconditional best profession, item or farm. The UI must state the objective used for a comparison: fastest accessible improvement, lowest cost, reliable liquid gold, long-term income, self-sufficiency, group readiness, PvP utility or exploration.

Use the existing explainable ordering among feasible actions:

1. Hard applicability, evidence, access, budget and safety constraints.
2. Player-pinned priority, provided it is still feasible.
3. A relevant confirmed deadline that can actually be met.
4. Prerequisites that unlock the chosen goals.
5. Progress toward the ordered goals and useful overlap between them.
6. Time, money, risk, travel and resource opportunity cost.
7. Stable identifiers for deterministic ties.

Do not turn all rewards into an invented universal gold or DPS score. Where options trade off, present a short comparison such as **Fastest**, **Cheapest** and **Most reliable**. An unsupported comparison is **Not enough data**, with an actionable way to improve it.

A short-horizon planner selects a bounded queue rather than claiming a globally optimal schedule. It includes preparation and a return allowance. A small ranking fluctuation does not replace the current arrow; confirmed invalidation or a meaningful benefit does. Any numerical thresholds are product settings to measure and tune, not game facts.

## 6. Profession advisor

The advisor must compare **keeping and improving the current profession** against switching, not only rank attractive endgame professions.

Inputs include current skill, learned and obtainable recipes, tools, specialization, character/role benefits, access to materials, capital, market evidence and the player's goals. Separate resources already irreversibly spent from future switching costs: sunk cost alone does not justify keeping a profession, but losing a rare recipe or spending more to catch up is a real decision.

Outputs:

- A recommended next profession action and its reason.
- A keep/switch comparison where requested, with loss of recipes/skill clearly described.
- A recipe/trainer/material chain with alternatives: buy, gather, farm, craft intermediate, or postpone.
- Exact required quantities only when the recipe and output are verified.
- Reserved materials and remaining deficits across the whole accepted plan.
- Small crafting batches followed by a state refresh when skill gain or yield is uncertain.

Secondary professions, class-specific tradeskills and progression systems are included only if supported by the ruleset and observed character. Profession slots, caps, recipe levels and bonuses come from the catalog, not assumed Classic constants. No profession is unlearned automatically.

## 7. Gear advisor and acquisition planner

Keep two separate questions: **Would this help my chosen loadout?** and **Is pursuing it worthwhile now?**

The gear module first checks use restrictions and slot combinations. It compares the resulting set, not just one item against the currently equipped icon. Two-hand/off-hand choices, unique restrictions, set bonuses, resistance sets, profession equipment, conditional effects and protected off-spec gear need explicit handling.

Ranking tiers:

- Verified comparable basic stats under a named profile.
- Conditional improvements requiring a known cap, set threshold or role assumption.
- Unmodeled effects/procs: qualitative advice with the gap shown.
- An editorial BiS tag, scoped to its guide/build, kept separate from a character-specific score.

The acquisition planner considers quest rewards, vendors, reputation, currency, crafting, auction listings and dungeon/raid drops when verified. Include prerequisites, availability, budget, grouping and time. Do not promise that a random drop will arrive within a particular session. A small guaranteed upgrade can be the right next step while a larger uncertain target remains a long-term goal.

A reward review may highlight an option, but the player chooses the quest reward or purchase. The planner protects equipment the user has pinned for another role and does not sell, disenchant or equip it automatically.

## 8. Quest, reputation and unlock planner

Represent progression as dependencies with alternatives, not a flat checklist. Each activity distinguishes pickup, objectives, ready-to-turn-in, reward/credit and later unlocks. Include class/faction variants, minimum/maximum applicability, mutually exclusive branches, timed/escort constraints, quest-log capacity and required item possession.

On a returning character, use confirmed history to skip completed work and recover only the missing prerequisites. An outleveled quest may still unlock a valuable chain. A character reaching 60 does not invalidate every leveling quest: a reward, gold conversion or unlock is considered only under verified rules.

Bundle work when it shares a destination or objective and fits the plan. For a dungeon, prepare relevant quests, access requirements, role/loadout, consumables and post-run hand-ins before recommending travel. Do not assume a queued or advertised group is ready.

A daily or weekly is optional eligible work, not a superior category by itself. Use the verified reset/variant/subject identity. Unknown resets do not create timers. A repeatable turn-in is not automatically a daily. Quest and progression visibility can remain useful even when complete automated detection is unavailable.

## 9. Gold and farm planner

Show at least three distinct quantities where evidence supports them:

- **Liquid gold:** actual money received, less actual cash costs.
- **Unsold inventory value:** an estimate with source, age, likely liquidity and alternatives.
- **Time/cost to the goal:** including travel, preparation, gathering, downtime, selling effort and return.

Do not call auction asking prices realized profit. Do not value collected materials as free when comparing crafting against selling them. Do not count the same gathered item both as sold gold and as a reserved crafting input.

Filter routes by access, class capabilities, role, difficulty, group requirement, profession skill, bags, expected downtime and user risk preference. Competition and respawn observations may alter a measured estimate; absence of visible players does not prove an uncontested farm. Start with conservative quantity-based objectives when good measurements do not exist.

Offer a stop/review trigger: material target reached, poor yield relative to the player's chosen threshold, bags full, spending reserve threatened, route blocked, or session nearly over. Give an alternative already evaluated for feasibility. No guaranteed gold/hour, rare spawn schedule or sale outcome is invented.

## 10. Maps, route topology and transport

The navigation system uses a verified graph of relevant places and transitions: hubs, roads/crossings, trainers, vendors, flight masters, entrances, transport docks and useful objective areas. A point on a map is not proof of a reachable path.

Coordinates include a map frame and floor/instance context. Never subtract normalized coordinates from different maps as though they were meters. A route toward a cave/instance objective may first target the correct entrance or transition. Unverified topology is displayed as a coverage gap, not a straight arrow through a mountain.

Consider walking, learned mounts/forms, available flights, boats/zeppelins/tram, portals, Hearthstone and verified class/profession travel capabilities. Keep faction, cost, access, reagent, equipment, cooldown and group constraints on each transition. A destination discovered on one character does not become known on every character.

Flight state distinguishes known, unknown, known unavailable and currently offered routes. Opening a flight map may provide a partial observation; an unlisted destination is not globally unreachable. Record offered fares when available and do not assume a route works in both directions. A future route must be revalidated at the flight master; the player selects the flight.

See [TRAVEL_AND_MAPS.md](TRAVEL_AND_MAPS.md) for the full state and routing contract.

## 11. Hearthstone policy

The planner tracks the actual bound destination, observed cooldown readiness and the conditions for a use. It never assumes every Hearthstone or alternative transport has the same fixed cooldown. It also does not call a spell/item usable merely because a predicted timer reaches zero.

The decision compares the whole relevant session segment:

| Situation | Planned advice |
| --- | --- |
| Ready, bound destination verified, use improves the feasible plan | **Use Hearthstone** with the destination and reason |
| Ready now, but a later committed return benefits more | **Save Hearthstone** and route via another verified method |
| Cooling down, useful work fits nearby | Complete that work, then recheck readiness |
| Waiting would cost more than an available route | Use the alternative; no idle wait solely because Hearthstone exists |
| Bind or cooldown unreadable | Ask for the smallest useful verification; no fabricated destination/timer |
| A learned class travel spell is cheaper/better | Recommend it only when its current requirements are confirmed |
| Changing the inn would benefit the repeated route | Propose **Set hearth here**, explain the lost return option, and confirm the actual new bind afterward |
| Group activity or user-reserved return would be disrupted | Preserve the commitment unless the player changes it |

Readiness predictions are provisional. Combat, loading, an interrupted cast, missing reagents, a changed bind and use by the player outside the plan invalidate relevant assumptions. Arriving somewhere is not enough to mark the intended action complete. Confirm the expected destination and action evidence separately.

## 12. Compact English UI

### Always-small display

Default: two small activity cards, **Now** and **Next**, with a short shared line for destination/progress. The proposed initial icon size remains approximately 48 UI pixels, adjustable and subject to in-game review. Keep diagnostic text and long explanations out of the persistent compact display.

The current card can display:

- Action icon, concise label and relevant quantity.
- Navigation cue for the current verified leg.
- A key binding only when it is identified or explicitly set by the player.
- A real cooldown/wait countdown when its clock and evidence are valid.
- A short status: **Ready**, **Save**, **Cooling down**, **Needs check**, **Blocked** or **Paused**.

The next card is a forecast, with **After this** or **Conditional** where needed. It is not a second simultaneous command. Clicking opens details; a right-click/context menu exposes pause, later, pin, change goal and settings. Hover text is brief and cannot cover the character by default. Color is never the only status signal.

### Expanded views

| View | Purpose |
| --- | --- |
| Today | Bounded session plan, nearby bundles, progress and return |
| Goals | Ordered long-term targets, prerequisites and alternatives |
| Gear | Current/loadout comparison and acquisition paths |
| Professions | Skills, recipe plan, materials, reservations and keep/switch comparison |
| Gold | Quantity goals, liquid gold vs inventory value, farm observations and uncertainty |
| Quests | Chain progress, prerequisites, optional tasks and turn-ins |
| Travel | Full itinerary, mode choices, fare/time estimates, saved return and known-access gaps |
| Sources | Pack version, scope, reviewed sources, uncertainty and correction links |
| Settings | Size, navigation ownership, preferences, privacy and diagnostics |

A suggested **Why this?** panel contains the served goal, prerequisite status, estimated costs, source scope, reason for this alternative and what could change the decision. It should not expose raw API errors or internal identifiers unless diagnostics are explicitly requested.

### Interruption behavior

Manual pause stays paused through combat, reload and logout. Temporary suspension uses a separate cause. Do not reorder transport instructions during a flight or loading transition. After death, a wrong arrival, a missed boat or a group change, reconcile before offering a new itinerary. Recovery must not erase completed objectives or duplicate reservations.

## 13. Learning from play without inventing facts

Allow local measurement of actual travel duration, farm yield and user completion. Each sample records scope, start/end conditions, interruptions and confidence. An interrupted flight measurement must not become a normal duration. A single profitable run is not a population average. Other characters' inaccessible inventory or guide anecdotes do not become observed stock.

The player can report **Wrong location**, **Cannot access**, **Already done**, **Bad estimate** or **Not interested**. Capture only the minimal relevant context and let the player inspect the report. Corrections belong in linked GitHub Issues; no background upload of private gameplay or chat is part of v1.

## 14. Data acquisition and updates

Keep three layers:

1. **Reviewed catalog:** rules, identities, sources, recipes, requirements, rewards and map transitions; versioned outside the game.
2. **Local observations:** character progress, usable routes, inventory, cooldowns, market evidence and preferences.
3. **Derived plan:** decisions, reservations and explanations tied to the first two layers.

Source-check cadence is policy, not a running service. Follow [UPDATE_POLICY.md](../design/UPDATE_POLICY.md): stage changes, compare, review, validate and publish. A future addon receives bundled compatible data; it does not scrape the web while the player logs in. Pack updates preserve local progress. No live LLM, mandatory backend or external paid service is required by the planned v1.

New data must state supported ruleset/build, actual coverage, source date and reuse rights. Sources are chosen by the field being established: an official hotfix for availability, an actual public observation for readiness, a guide for a strategy candidate, and local market evidence for a price. Publication date alone does not settle conflicts.

## 15. Finite first release and honest coverage

The planned v1 is a practical advisor with a bounded verified content pack. Its engine and GUI must handle every supported class, while specialist advice is enabled only where its data is verified.

The first useful vertical slice is: **login → resume one verified goal → complete/verify a prerequisite → choose a valid travel leg → confirm the outcome → advance to Next → reload and resume safely**. Include one current/next UI, one bounded route corridor, a verified bind/cooldown observation, a partial flight observation and a material reservation example. All unknown paths must work before expanding content volume.

Before calling a release all-class, publish a coverage matrix by class/role, faction, level band, map region, domain and client build. Test every supported class's context/fallback and at least one applicable goal. Do not claim best-item or best-profession completeness for uncovered profiles.

Full world navigation, every quest, all item effects, a full 1–60 speedrun route, predictive prices, live group-member state and unattended gameplay are not prerequisites for that first useful release. They are either explicit later content work or outside the intended product. No filler activities are generated to hide missing coverage.

## 16. Implementation and completion

Use [CODEX_HANDOFF.md](CODEX_HANDOFF.md) for the actual build order and linked Issues. This plan is complete when its contracts, scope and implementation gates are reviewed and integrated under #15. The implementation Issues stay open until their behavior is built and tested. A passing catalog test does not close a live navigation or all-class feature.

Success is demonstrated by correct decisions and clear limitations: no wrong-character completion, no invented flight access, no duplicate spending, no falsely ready cooldown, no inappropriate item recommendation and no lost state after a reload. Performance and travel-saving claims require measurement in the supported client and comparison with a defined baseline.
