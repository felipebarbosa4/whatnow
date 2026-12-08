# WhatNow — Planner Specification

**Design version:** 0.3 · **Reviewed:** 2026-12-08 · **Language:** English

**Status:** proposed behavior and acceptance criteria. This document does not implement a planner, establish WoW API compatibility, or claim access to the character. The database and future game integration are separate deliverables.

The [complete all-class product plan](../plan/PRODUCT_PLAN.md) expands this foundation. Detailed domain contracts, travel logic and the implementation sequence are in `docs/plan/`. Schema v1 and the current preview remain unchanged by that design expansion.

## 1. Purpose and boundaries

Choose an achievable **Next Step** toward the player's goals, explain the choice, and preserve progress between sessions. Supported goal categories are equipment, professions, crafting, material farming, gold, reputation, access/unlocks, PvP, and exploration. **Today** and **Weekly** are views of eligible work, not compulsory checklists.

The core is class independent. Class, specialization and pet details constrain relevant content profiles only. The Hunter preparation profile is an optional example; it establishes no character's profession choices, build, or account-wide progress.

Combat rotations, interrupts and crowd control are outside this planner. The routine pauses its presentation during combat. It never moves the character, casts, joins a queue, sends messages, buys, sells, abandons quests, changes professions or spends resources automatically.

### Default Auto policy

The latest [UI contract](UI_SPEC.md) uses automatic guidance without a required setup wizard. Store the active Auto system policy separately from explicit player goals and observations. With no preferences, select a conservative feasible progression or verification step from supported content and keep existing professions/loadouts. Ordinary public flights may use the documented bounded Auto allowance; purchases, crafting and other commitments still need their applicable resource policy, and unknown role/group choices cannot authorize a commitment. Missing session duration stays unknown: use a bounded rolling queue without claiming that a whole itinerary fits a session. Explicit goals, exclusions, manual pause and navigation ownership remain authoritative.

Present only the current direction/destination and one English benefit/action phrase of at most three words. The queue, scoring reasons, prerequisites and uncertainty details remain available on deliberate request. The planner advances on confirmed step evidence; arriving at an NPC does not complete the interaction. Research and implementation proceed under [AUTONOMOUS_DELIVERY.md](../plan/AUTONOMOUS_DELIVERY.md).

## 2. Separate definitions, observations and plans

- **Catalog definition:** versioned activity, requirements, recurrence, destination, rewards and supporting evidence.
- **Observation:** a character fact, with source, timestamp, scope and freshness.
- **Plan:** a proposed sequence evaluated against a catalog revision and observation snapshot.
- **History:** what was completed, deferred, rejected or corrected, with provenance.

A recommendation is not an observation. A plan reservation is not resource consumption. A navigation arrival is not completion of a purchase, training, quest or dungeon.

Every prerequisite has three results: **Satisfied**, **Not Satisfied**, or **Unknown**. An AND requires all terms satisfied; an OR requires at least one satisfied. Unknown terms cannot prove either completion or eligibility. Missing data must never become zero, false, absent or incomplete.

Bind each instantiated template to its exact subject, quantity and context. A true condition for one recipe, quest variant, boss or market cannot authorize another. Unbound templates remain reference material, not executable routes.

## 3. Identity, scope and recurrence

Evaluate edition, build, content phase, region, realm and character applicability before recommending execution. Build compatibility and region/reset timing are different dimensions. Never infer either from the computer's timezone.

Store completion at the verified scope. Default to a character-scoped observation when account sharing is unverified; do not claim that it proves account-wide completion. Conflicting or insufficient scope remains **Needs Verification**.

Use distinct recurrence types:

| Type | Instance identity and reopening rule |
|---|---|
| One-Time | Permanent completion predicate; no reopening at login or reset. |
| Daily | Activity or verified shared group plus its confirmed reset period. |
| Weekly | Activity/shared group, applicable variant and confirmed weekly period. |
| Repeatable | Player-selected run or quantity; no invented deadline. |
| Rolling Cooldown | Availability derived from that action's confirmed cooldown, independently of daily reset. |

A new weekly period invalidates the old variant's availability, not historical records. An expired accepted quest must not remain an executable plan step. Shared completion across variants is applied only when supported. Currency collection per eligible boss, boss defeat, dungeon access and wanted item acquisition remain independent predicates.

## 4. Evidence and freshness leases

Each observation needs an expiry or invalidation policy appropriate to its type. A **lease** means the observation is usable within its defined context; it is not a guarantee that the game still matches it.

- Inventory, money and group readiness are revalidated before a dependent action becomes **Next Step**.
- Bank and alt snapshots remain **Last Observed** unless their accessibility and freshness are confirmed.
- Location and transport changes invalidate affected travel assumptions.
- Reset observations expire at the applicable boundary; unknown boundaries do not generate countdowns.
- Prices retain market, source and timestamp. Expired prices cannot support “cheapest” or profit claims.
- Stable quest history can remain useful while required access-item possession needs a separate fresh observation.

Freshness durations are configurable policies to validate during integration, not invented WoW guarantees. Restricted, unavailable or unreadable observations become **Unknown**; do not infer them from hidden presentation state.

Corrections preserve the earlier evidence, add a replacement/retraction record, and reevaluate dependent steps. A manual completion conflicting with reliable game evidence becomes **Needs Verification**, not a silent overwrite.

## 5. Planning procedure

1. **Capture context.** Establish character, catalog revision, goals, time remaining, budget, reserves and current observations.
2. **Filter applicability.** Exclude incompatible content. Separate unknown prerequisites from known failures.
3. **Expand dependencies.** Build the necessary steps and alternatives; reject cycles and unresolved identities.
4. **Enumerate feasible actions.** A verification step may be available even when its later gameplay objective is unknown.
5. **Apply constraints.** Include travel, preparation, expected activity time, group formation uncertainty and an optional return-trip allowance.
6. **Rank candidates.** Use the policy below, with stable IDs as the final tie-breaker.
7. **Commit a short queue.** Keep a bounded horizon internally and reserve its required resources without deducting them. Show only the current minimal cue by default.
8. **Execute checkpoints.** The player acts; new evidence advances the relevant step.
9. **Reevaluate when warranted.** Preserve the current viable action and update future work.

Distinguish **Verification**, **Planning** and **Action** steps. Opening goal setup cannot require goals already known; reviewing a recipe, offer or access requirement cannot require its discovery output. Only the later purchase, craft, travel or acceptance requires confirmed eligibility and resources. Preparation remains accessible before level 60 and before a group is ready. Unknown blocking inputs produce a bounded verification step, never a recursive request for the same missing result.

Time estimates are explicitly **Estimated**, with provenance and uncertainty. Unknown duration cannot prove a task fits a short session. No precise drop time, enemy time-to-die, guaranteed sale or gold/hour is inferred from a recommendation.

### Ranking policy

Among feasible, relevant actions, compare: player-fixed priority; a confirmed deadline that can reasonably be met; prerequisites blocking chosen goals; progress toward the player's ordered goals; useful overlap across goals; travel and effort; stable task identity.

A fixed priority cannot bypass eligibility, cost or access constraints. Daily status alone gives no priority bonus. Deadline urgency cannot promote an irrelevant or infeasible activity. Until calibrated, use explainable comparisons rather than a purportedly optimal numerical score.

### Decision table

| Condition | Planner response |
|---|---|
| Mandatory requirement unknown | Suggest a specific verification action; withhold execution route. |
| Known requirement unmet | Select a qualified prerequisite or show **Blocked**; explain the requirement only in details. |
| Solo selected | Exclude group execution; preparation may remain eligible. |
| Looking for group | Preserve solo fallback; do not assume group readiness. |
| Group ready | Confirm common destination, access and session constraints. |
| Cost exceeds spending limit or reserve | Offer acquisition, cheaper verified alternative or deferral. |
| Deadline unknown | Use **Needs check** if verification is the current step; details explain the unknown deadline, with no invented urgency. |
| Current step remains valid | Keep its destination even if another candidate improves slightly. |
| No useful action feasible | Show **No suitable task**; keep the reason and alternatives in deliberate details. |

## 6. Professions, farming and economic decisions

Start from confirmed professions, skill, recipes and goals. Read caps and requirements from the applicable catalog; do not assume another edition's profession rules.

Model crafting as inputs, operation and outputs, including intermediate crafts, training, recipe acquisition, tools and facilities. Reserve inputs across the selected queue so two tasks cannot spend the same stack. Outputs may satisfy later inputs, but cannot create circular or self-funding plans. Consume reservations only when execution is confirmed; release them on cancellation or invalidation.

Do not assume a skill point or fixed yield per craft. Plan bounded batches and recheck observed skill, outputs and remaining demand.

Support a session spending ceiling and a minimum gold reserve. Include known incidental costs and optional return travel. Owning a listed material is not proof that it is currently accessible.

The initial Auto policy permits verified ordinary-flight fares within 10% of unreserved liquid gold captured when the active finite-intent plan is first committed, before its new reservations. This is a configurable design default, not a game fact or inferred player preference. Keep that intent's initial allowance, confirmed spending and remaining allowance through replans/reloads; do not replenish it on each leg or rolling-queue replacement. Readable fares/cash/reservations and current affordability are still required. Explicit budgets/reserves override it, and future sales cannot fund it. See [TRAVEL_AND_MAPS.md](../plan/TRAVEL_AND_MAPS.md#flight-allowance-lifetime) for the finite-intent renewal boundary, accounting and invalidation.

Compare buying and farming only with suitable evidence. Auction listings are not guaranteed sale proceeds. Material opportunity cost, fees and uncertain rewards must remain visible. Missing prices prevent confident profitability claims. Prefer quantities and alternative locations over promised farming durations. Profession abandonment, respec and purchases remain separate player decisions.

## 7. Active steps, interruptions and navigation

Maintain one active plan per character/context and prevent duplicate activity instances or resource reservations within it. Restoring a saved plan must not create a second daily or weekly task instance.

Checkpoint before travel, before the dependent action and after observed completion. Replan after completion, explicit deferral, changed goals, confirmed reset, lost prerequisite, corrected evidence, incompatible catalog update or material group/context changes. Ordinary movement and small ranking changes do not continuously replace the arrow.

Manual pause persists. Temporary combat suspension ends only when the temporary cause ends; it never clears manual pause. Logout resumes the same valid checkpoint. Death, transport and instance changes reevaluate affected navigation and feasibility without fabricating completion.

A destination needs verified identity and coordinates. Coordinates do not prove a traversable path. Unknown routes show **Direction Unavailable**. TomTom coexistence is a future integration requirement: own only WhatNow waypoints, preserve other guides, and resolve active-navigation conflicts through the player's choice.

Quest/attunement history and possession of a required item are separate. Losing an access item creates a recovery need; it does not automatically reopen the whole completed quest chain.

## 8. Catalog activation and auditability

Validate a candidate catalog before activation. Pin each plan to a revision; reevaluate affected requirements when migrating. Preserve identities and history through renames. Retired content leaves active candidates but remains auditable.

Resolve sources by applicability, authority, specificity, effective date and verification—not merely page publication time. Unresolved conflicts block confident recommendations. Every recommendation must expose **Why This?**, the goal served, requirements, source/version, estimates and missing evidence.

## 9. Acceptance cases

These are specification cases, not claims of executed game tests.

| Case | Expected result |
|---|---|
| 1. Level 58 with level-60 objective | Preparation or preview; no false eligibility. |
| 2. Profession unreadable | **Needs Verification**, not “learn a profession.” |
| 3. Account sharing unverified | No account-wide completion inferred. |
| 4. Solo session | No immediate group execution task. |
| 5. Group search active | Solo fallback remains available. |
| 6. Group ready, different destination | Confirm destination before travel. |
| 7. Short session, unknown duration | Do not claim the task fits. |
| 8. Return-trip cost breaks reserve | Offer alternative or defer. |
| 9. Weekly variant unknown | Verify the current quest. |
| 10. Weekly quest expired | Remove execution eligibility; retain history. |
| 11. Daily reset crosses rolling cooldown | Cooldown availability remains independent. |
| 12. Boss defeated, currency unconfirmed | Keep currency collection unknown. |
| 13. Dungeon completed, item not obtained | Item goal remains incomplete. |
| 14. Arrived at trainer, no training | Training remains pending. |
| 15. Access item destroyed | Recovery need; completed chain retained. |
| 16. Two crafts share one stack | Reservation prevents double spending. |
| 17. Bank snapshot stale | Do not count it as confirmed accessible stock. |
| 18. Price snapshot stale | No confident profit/cheapest claim. |
| 19. Manual pause followed by combat | Stay paused when combat ends. |
| 20. Logout during travel | Resume valid checkpoint without duplicate task. |
| 21. Quest completed outside route | Accept evidence and update dependencies. |
| 22. Manual and game evidence conflict | Preserve audit trail; request verification. |
| 23. Spec, faction or profession changes | Reevaluate dependent content only. |
| 24. Dependency cycle detected | Reject affected plan; explain data issue. |
| 25. Patch changes prerequisite | Explain invalidation and offer valid alternative. |
| 26. External guide owns waypoint | Preserve it; no competing arrow replacement. |
| 27. Source correction retracts a location | Withhold that navigation until verified. |
| 28. Nothing useful is feasible | Explain the gap instead of inventing filler. |
| 29. First login with no goals or profession observations | Setup and relevant verification remain available. |
| 30. Recipe A usable; recipe B selected | A's observation cannot satisfy B's requirement. |
| 31. Offer or budget unknown | Review remains possible; purchase stays gated. |

## 10. Content references and scope

Sources inform catalog entries; the decision policy above is our design proposal. Consult the applicable evidence records before treating a mechanic as current.

- [Mobalytics: What to Do at Level 60](https://mobalytics.gg/wow-forever/guides/what-to-do-at-level-60)
- [Wowhead: Craftsman's Writs](https://www.wowhead.com/forever/guide/professions/craftsmans-writs-overview-recipes-rewards)
- [Wowhead: Weekly Quest Variants](https://www.wowhead.com/news/same-weekly-max-level-gold-quest-as-last-week-in-wow-forever-384030)
- [Wowhead: Tarnished Undermine Real](https://www.wowhead.com/forever/guide/currency/tarnished-undermine-real-overview)

No particular weekly variant, profession, price, item ownership, access state or completion has been established for any live character by this specification.
