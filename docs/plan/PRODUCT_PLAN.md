# WhatNow — complete product plan

**Design version:** 0.4 · **Prepared:** 2026-12-08 · **Language:** English  
**Initial design:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15) · **Autonomy/minimal-UI update:** [#21](https://github.com/felipebarbosa4/whatnow/issues/21) · **Roadmap:** [#2](https://github.com/felipebarbosa4/whatnow/issues/2)

This is the implementation contract for Codex's end-to-end delivery. The owner now requests autonomous research, implementation, testing and packaging, with minimal involvement; follow [AUTONOMOUS_DELIVERY.md](AUTONOMOUS_DELIVERY.md). This Issue #21 change updates specifications only. The repository's existing catalog and simulated interface do not make the proposed runtime, routes, APIs or recommendations operational.

## 1. Product promise

WhatNow answers four connected questions:

1. **What is worth doing for this character now?**
2. **What should I prepare before going there?**
3. **How should I get there, and how will I get back?**
4. **What changes when I finish, change my mind or encounter a blocker?**

The default answer is one small direction/action cue, a destination and one benefit/action phrase of at most three English words. The next step stays in the planner and advances automatically when completion is confirmed. Reasons, alternatives, missing information and sources open only on a deliberate request. A route is useful only when its destinations and access conditions are established. An unavailable observation produces another feasible step, bounded verification or a short neutral status, never a made-up instruction.

The product's guidance autopilot chooses and follows a plan; the player performs gameplay actions. Development autonomy means Codex continues through the delivery milestones. These are separate responsibilities.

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
| [AUTONOMOUS_DELIVERY.md](AUTONOMOUS_DELIVERY.md) | End-to-end delivery authority, research, checkpointing, blockers and release evidence |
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

Use shared fixtures for the below-cap gate and level-cap transition. Exercise a mixed or changed build, missing data and a changed loadout for all supported classes. Specialized recommendations require verified profile coverage for the chosen build. “All-class compatible” must never be advertised as complete best-in-slot coverage for every possible talent allocation.

## 4. First use and login routine

For a weekly pickup, prefer a usable live ride. If the map cannot confirm one, use a validated common-frame bearing toward the giver or the departure pier when available. Remember this outcome only with that observed departure, under the same weekly and travel limits. Never reserve a rejected fare. [#1091](https://github.com/felipebarbosa4/whatnow/issues/1091)

For solo Auto with PvE enabled, prioritize a weekly pickup visit at login or reload ahead of ordinary work. Respect active commitments, pinned work, full logs, reset evidence and completion. The offer remains unconfirmed until observed. After acceptance, add one contextual **Join LFG** button for unfinished dungeons. Prepare the native listing only on player input. The player posts and accepts invitations. [#1086](https://github.com/felipebarbosa4/whatnow/issues/1086)

Keep the weekly shortcut independent of the current reward in solo Auto. Apply the same weekly reset and missing-item checks when the client omits fields. A recovered shortcut leaves the selected task, its explanation and its arrow intact and grants no credit. Search only overlapping posted wings on a fresh click. [#1128](https://github.com/felipebarbosa4/whatnow/issues/1128)

For a selected solo dungeon weekly or idle Auto with a confirmed missing item, show one bearing toward its outdoor meeting point or next departure, keeping the actual dungeon visible. Restrict browsing to matching posted wings. Among the remaining missing items with a direct approach inside the session and reset limits, prefer the current zone, then the shortest comparable straight-line trip on the same continent. Use reviewed order for ties, shared gates and missing comparisons. Keep the agreed wing while still needed and confirmed. An arrow to Join LFG or Browse LFG is the fallback when a world direction is unavailable. Preserve commitments, map ownership, deadlines and party confirmation. [#1089](https://github.com/felipebarbosa4/whatnow/issues/1089) · [#1119](https://github.com/felipebarbosa4/whatnow/issues/1119) · [#1122](https://github.com/felipebarbosa4/whatnow/issues/1122)

Before a party agrees on a weekly wing, timed Auto can refine that distance choice using at least three comparable recent visits per measured wing. Require a confirmed missing drop, a direct local approach and any required key in stock. Reserve the approach, longest visit and two minutes strictly inside both clocks. Minimize that total, then the average with travel. Use the ordinary approach comparison when no local visit can be timed. With full evidence and no time to spare, withhold confirmation and recheck as the player moves. A proposal never records a visit, books a trip or changes the agreed destination. [#1176](https://github.com/felipebarbosa4/whatnow/issues/1176)

Keep each measured overrun out of the party proposal even when another wing lacks comparable visits. If all measured options are late, compare only outstanding alternatives with confirmed access and a direct approach strictly within the time left. The proposal covers the meeting only. State the approach estimate, unknown visit duration and skipped alternative in Details. Withhold the party shortcut if no such approach qualifies. Ignore a click when the destination or the scope of the estimate changed since display. [#1179](https://github.com/felipebarbosa4/whatnow/issues/1179)

Beyond the 250-yard local range, keep the same time allowance for the visit. A direct bearing in a shared coordinate frame can support a meeting proposal. Label the approach as a straight-line estimate. When a visit alone uses up the remaining time, exclude it even if travel cannot be compared. After confirmation, reserve that allowance against both clocks before showing the agreed approach. Recheck when the player moves and hand off to the local planner near the gate. Actual entry and progress still require separate evidence. [#1185](https://github.com/felipebarbosa4/whatnow/issues/1185)

For a class book, Auto distinguishes an immediate bag or conversation action from a trip. A reward icon alone cannot justify travel. Keep prerequisite checks in manual review and let Auto consider other work. Use the North bearing with confirmed access, and an exact floor marker or the matching recipient inside. Preserve the quest until a confirmed hand-in. [#1190](https://github.com/felipebarbosa4/whatnow/issues/1190)

For an accepted dungeon unlock, separate the supply count, objective completion, hand-in readiness and receipt. A confirmed group can pursue objectives, but group readiness cannot resolve a missing or unreadable material. Auto can choose a different action during that wait. Keep direct bag actions, explicit review and receipt tracking available. [#1193](https://github.com/felipebarbosa4/whatnow/issues/1193)

A current visible quest ID and matched objectives can establish the source of an item without establishing weekly recurrence. Use a separate transient observation. If rows or names are missing, require explicit stock counts including the bank and agreement with available quantities. Never use this path to grant credit, save a reset, approve a group or time a run. The active quest, clocks and shortcut must be checked again on click.

When an active listing covers outstanding weekly objectives, reuse that button for **Browse LFG**. Match current native activity IDs to the incomplete dungeons. A click may filter the visible group browser to this intersection. Preserve the post, leave group choice to the player and discard a click if the action or search targets changed. A post alone grants no party readiness, entry or completion. [#1097](https://github.com/felipebarbosa4/whatnow/issues/1097)

When a readable active post covers none of the confirmed outstanding weekly dungeons, retain the mapped meeting direction and offer **Open LFG**. Where the weekly leads without a mapped direction, point to the button. Do not browse unrelated groups. Check both the remaining items and the posted activities again on click. Preserve hidden edits, ambiguous matches and unrelated current actions. [#1170](https://github.com/felipebarbosa4/whatnow/issues/1170)

For the selected weekly in an outdoor party, show the dungeon and point to a single confirmation. Keep agreement to a wing separate from the ability to open its gate. Scope button confirmation to the named outstanding target and current party. A change in objectives, roster, loadout or reset invalidates the corresponding agreement. A timed run can remain deferred after confirmation. [#1099](https://github.com/felipebarbosa4/whatnow/issues/1099)

When only the duration of the visit is missing, the party can still meet at the confirmed entrance. After party and access checks, use the local approach within 250 yards. Require the approach estimate to leave time before both session end and weekly reset. Keep the visit deferred and its completion independent of arrival. [#1102](https://github.com/felipebarbosa4/whatnow/issues/1102)

Farther away, give a compass direction to the agreed meeting point only with a common coordinate frame. For the other continent, guide to the departure side of the reviewed Booty Bay / Ratchet crossing. A nearby learned flight path may supply a departure when funds are available. The flight remains unbooked. Apply the same clocks to the straight-line estimate and distinguish it from actual travel time. A meeting landmark is display evidence only. Preserve the existing gates for measured visits and do not infer party access or instance entry. [#1105](https://github.com/felipebarbosa4/whatnow/issues/1105)

For an agreed weekly meeting with an unmeasured dungeon visit, opening the flight map can replace the departure arrow with **Flight available**. Highlight the matching learned stop only for a unique live offer within the remaining fare allowance. Check the direct approach from the landing and any observed flight duration against both clocks. Show an unknown ride time explicitly in Details. The player chooses the flight. A changed party or invalid quote withdraws the offer. [#1155](https://github.com/felipebarbosa4/whatnow/issues/1155)

For an accepted weekly ready for hand-in, prefer the matching quest marker and ordinary travel plan. If no route qualifies, reuse the weekly compass for the next outdoor leg within the session and reset limits. A conflicting map suspends guidance. Keep the hand-in point and occurrence separate from the compass target. Only the real reward event confirms delivery. [#1109](https://github.com/felipebarbosa4/whatnow/issues/1109)

When solo pickup is eligible, an unreadable price for another quest cannot veto a weekly visit. Outdoor non-raid parties may receive the pickup as a last choice. Only a solo player can open the weekly listing. An independently confirmed reset can support a visit without saving a game mode. Use native map rectangles only in a confirmed common continent when conversion is missing. Explain a blocked pickup in idle Auto. Inside a confirmed wing, reuse Party ready and follow a native quest marker only on the current floor with one outstanding objective on that instance map. [#1113](https://github.com/felipebarbosa4/whatnow/issues/1113) · [#1112](https://github.com/felipebarbosa4/whatnow/issues/1112)

For a visible, active dungeon weekly with explicit weekly frequency, a stable reset start and a countdown outside the reset margin can also support item lookup, LFG and party preparation when game mode is unavailable. Use this evidence only for the current snapshot and limit meeting directions to the shorter of the play window and reset countdown. Keep the calendar, timing and completion rules unchanged. If native access or a posted match fails, explain that instead of asking the player to estimate the run. [#1116](https://github.com/felipebarbosa4/whatnow/issues/1116)

### Welcome at the level cap

The character must be at the supported level cap before WhatNow starts. On first use at the cap, let the character finish combat or travel and offer **Start WhatNow** with the saved preferences or the **Auto** and **Both** defaults. Offer alternate focus and PvE/PvP scope through the optional Preferences button. Save the selection per character, then start planning. Completed setup stays saved. At the first safe point of each character login, offer to continue an unfinished session or ask how long the player plans to play. [Login and session resume #607](https://github.com/felipebarbosa4/whatnow/issues/607)

The default policy selects a small stable queue of qualified, non-committing progress or verification steps, with the bounded ordinary-flight allowance below. It keeps current professions, protected loadouts and accepted commitments and uses solo-eligible work unless relevant group readiness is confirmed. It does not infer permission for a profession switch, respec or exclusive reward. Missing observations still block the affected action rather than becoming convenient defaults.

In timed and open Auto, a journal entry or point alone cannot justify an ordinary solo objective. Require an actionable step and a reason such as verified progress on a single kill objective, a confirmed collection requirement, a reward, recurrence or progression. Skip unresolved journal checks even for a previous automatic choice. Respect explicit focus, pins and commitments. Explain the evidence in Details and re-evaluate on updates. [#832](https://github.com/felipebarbosa4/whatnow/issues/832)

Auto uses the current client's trivial quest classification for ordinary accepted quests. A known prerequisite, confirmed recurrence, relevant reward, valid pin or ongoing commitment can still qualify. A hand-in within arrival range with zero coin cost can take priority when the quest log shows a positive coin reward or WhatNow confirms a useful equipment reward. Details explains the available benefit. Auto shows **No verified task** when no covered action qualifies.

A unique nearby QuestieDB turn-in already eligible in timed solo Auto can enter the coin comparison for one direct walk. Require a nontrivial, one-time, free delivery with completed kill counts and a positive native payout. Exclude item rewards, choices, spells, currencies, ambiguous or shared stops and unknown costs. The listing supplies a destination only. Keep native waypoint priority, shared-stop evidence, farm comparisons and receipt rules intact. [#924](https://github.com/felipebarbosa4/whatnow/issues/924)

For the same eligible independent walk, evaluate a single fixed item or a single possible choice separately from coin-only deliveries. Require confirmed payment (including zero), no fee, no other reward types and a verified role gain under the existing equipment checks. Compare the upgrade against a free coin delivery, an empty walk or an upgrade for the same slot without sacrificing payout or running time. Keep stats separate from coin. Show the listed source, gain and estimated run in Details. [#927](https://github.com/felipebarbosa4/whatnow/issues/927)

An incomplete unlock history alone cannot qualify a step for Auto, even if it was the last selection. Keep deliberate inspection available. If timed Auto has no eligible work, at least five minutes remain and there is no conflicting commitment, it may point to an eligible [quest start on the current map](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L548) within the existing 250-yard limit. Five minutes is a product cutoff for checking an offer. Completion time remains unconfirmed. Recheck on arrival, marker loss and expiry. [#615](https://github.com/felipebarbosa4/whatnow/issues/615)

Choose a preset or enter a whole number of minutes from 1 to 600. Skipping keeps the current window or leaves time **unknown**. Reloading the UI keeps the confirmed deadline and stays quiet. Session length stays **unknown** until supplied. Auto can choose useful local work without asserting that a complete route fits an invented time budget. Purchases, material-consuming crafts, profession changes and paid transport outside ordinary flights still need their applicable policy; a supported inspection or non-consuming alternative can remain useful. Preserve a known return commitment and compare travel options with their actual constraints.

At an orderly logout, record the time left on the character's confirmed session. At the next safe login, **Continue** starts the saved remainder at acceptance and **New session** opens the duration chooser. Offline time and the wait for that answer stay outside the resumed window. An ordinary reload keeps the existing deadline. An unavailable exit clock leaves the existing window under its previous timing rules.

In a finite window, an ordinary quest without a confirmed destination stays available in the game's log and does not become the recommended step. Auto prioritizes relevant ready rewards and active commitments, then favors work with a supported time estimate over an untimed candidate in the same planning context. When duration is unknown, Details describes the confirmed next action and the missing timing. The comparison uses the available covered options and current observations. [#615](https://github.com/felipebarbosa4/whatnow/issues/615)

With a known time limit in Auto, a native map pin alone does not qualify an unmeasured ordinary solo objective beyond 250 yards as a walk. A saved automatic selection alone does not qualify a farther walk. Exact quest waypoints, separate maps and verified crossings use their existing checks. A paid or active commitment, a pin, a deliberate focus or a verified progression or reward path keeps its applicable guidance. Details explains when the planner has neither a confirmed nearby objective nor a time estimate. [#803](https://github.com/felipebarbosa4/whatnow/issues/803)

When Auto is idle with a readable position, retain eligible out-of-range native objective pins in timed play and eligible listed stops on the same outdoor map for the current plan only. While moving, use the existing movement sample to detect entry within 250 yards. Replan from current evidence before suggesting work. Recheck on leaving the radius of a range-limited action. Preserve explicit choices, travel commitments, other navigation and the ordinary stop-event refresh. [#930](https://github.com/felipebarbosa4/whatnow/issues/930)

During continuous movement in timed Auto, compare the selected ordinary quest's direct run with the remaining play window. Replan when the estimate uses all remaining time. While idle, recheck previously overlong runs when an estimate falls below the current time left. Share one speed reading per movement sample, respect the original local radius and require a fresh plan before showing a cue. Movement alone grants no credit or reservation. [#980](https://github.com/felipebarbosa4/whatnow/issues/980)

While comparing free coin stops, keep the qualified alternatives in the current plan. Check all their rates during movement with the same speed sample, remaining time and local range rules. A strict improvement triggers a fresh plan before changing the destination. Retain the current cue on ties. Refresh the return estimates when opening Details while moving. [#986](https://github.com/felipebarbosa4/whatnow/issues/986)

In timed solo Auto, recheck ready role upgrades when the run to a competing hand-in becomes equally short or a time advantage is lost. Include an otherwise eligible delivery that starts outside the remaining time. Use the same movement sample for all points. Require a fresh plan with the existing role, payout, bag, cost and route rules before changing the cue. A longer upgrade route can explain a trade-off without overriding a current coin stop. [#989](https://github.com/felipebarbosa4/whatnow/issues/989)

Timed Auto gives confirmed equipment gains that fit the current window priority over ordinary unmeasured work. Carried upgrades use the current equipment and supported role comparison. A clearly stronger local gold opportunity can also displace ordinary work when both sources have fresh comparable solo runs, verified access and bag space. Compare the low observed vendor outcome with the highest upper estimate among the comparable local alternatives over the same remaining time, capped by the shortest qualifying run and ten minutes. Auto's initial product threshold is a positive baseline and at least 50 percent more return from the conservative estimate. Include observed wallet expenses. On site, no travel fare applies. For measured travel, use the strongest local upper estimate, deduct the longest supported one-way travel and required approach from the comparison interval, then subtract the live fare once from the remote lower estimate. A ready measured Hearthstone wins a tie with a paid flight. Require more than one minute of work time after travel. Compare eligible journeys by conservative net return per second if observation lengths differ. Recheck when the premium expires or the quote changes. Details distinguishes possible vendor proceeds from actual income and identifies unknown return costs, supplies and auction outcomes. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)

When multiple local upgrades beat a measured trip or farm and tie for the highest payout per running second, compare the complete stops. Prefer a clear same-slot role gain only if it preserves the other stats and total payout with no additional running time against every tied alternative. Keep the existing order on uncertainty. Recheck when the leading rate or its tied stops change. [#1125](https://github.com/felipebarbosa4/whatnow/issues/1125)

When a measured cash trip stays ahead of a single qualifying local farm, still evaluate complete nearby rewards in timed solo Auto. A walk must meet the trip's fastest time and net payout, improve time, money or gear, and fit strictly inside the farm comparison window. Require more than the upper farm estimate unless a verified role upgrade breaks the tie. Keep other commitments and higher priorities intact. Recheck movement against both time limits. Explain both alternatives in Details whichever comparison ran first. [#1084](https://github.com/felipebarbosa4/whatnow/issues/1084)

When the selected measured farm competes with ready one-time solo rewards, give the farm the benefit of the highest recent vendor rate and the shortest measured trip, including the required approach. Deduct the current fare once. A free stop on the same map may take priority if the direct run fits inside that observation window and the payout exceeds this estimate. A verified role gain can break an equal-money tie. No amount of coin is assigned to a stat. Compare qualifying deliveries by payout per estimated running second. Leave the journey unreserved and reconsider the options after the receipt. This comparison is separate from the conservative test for recommending travel in the first place. [#913](https://github.com/felipebarbosa4/whatnow/issues/913)

During movement, compare the direct run with the shorter of the measured farm period and remaining session. Replan when a qualifying hand-in crosses the strict time boundary in either direction or another complete stop overtakes the leader. Revisit gear ties when the rates become equal or diverge. Require fresh quest, farm and fare evidence before changing the cue or an unbooked reservation. [#992](https://github.com/felipebarbosa4/whatnow/issues/992)

While following a local hand-in, recheck eligible free rewards when a previously excluded walk becomes shorter than the remaining session. A walk with no known benefit can also set a separate upper bound. Compare that walk with each reward as the player moves, allowing equal running time. Use current quest and cost evidence before switching. Keep a single confirmed coin benefit visible even when the comparison drops to one eligible delivery. [#995](https://github.com/felipebarbosa4/whatnow/issues/995)

Count the walk only once for compatible, ready coin deliveries at exactly the same native point. Require complete reward and cost evidence for every included hand-in. Lead with a confirmed gear improvement or the largest individual payout, keep one follow-up and check each receipt separately. Do not treat equal rounded times as equal destinations. At departure, withdraw a superseded Auto farm destination while retaining the trip identity and fare ledger. An independent visit can qualify on its own local evidence. [#917](https://github.com/felipebarbosa4/whatnow/issues/917) · [#918](https://github.com/felipebarbosa4/whatnow/issues/918)

For a shared walking stop, count multiple verified role upgrades only when each replaces a different worn piece in an independent equipment slot and all rewards fit in general bags at once. Keep protected gear, unresolved effects and interacting slots out of this comparison. Compare the full confirmed payout against a measured farm, a cash trip or another coin stop. Do not treat a set of different upgrades as a single same-slot stat comparison. Offer the next upgrade at the same point first and recheck the remaining rewards after each receipt. [#1161](https://github.com/felipebarbosa4/whatnow/issues/1161)

When an active play window ends, offer more time once the expired-session cue can safely appear. Closing the prompt leaves the cue available to reopen it. A reload of an already expired window keeps the cue. Chosen minutes start at the current server time. Auto rechecks the current activity and alternatives while preserving quest progress, pins and the flight ledger. [#792](https://github.com/felipebarbosa4/whatnow/issues/792)

In timed and open Auto sessions, a blocked quest offer is a fallback. A full or unreadable log, a missing mail prerequisite or an unconfirmed weekly window cannot hold the current slot ahead of a usable objective or take the follow-up slot. Preserve explicit pins and recheck the offer when conditions change. [#615](https://github.com/felipebarbosa4/whatnow/issues/615)

A measured recurring hand-in participates in timed selection when the recorded start and destination match and the reset is readable. The measured allowance must fit before both deadlines. When a compatible hand-in is current or next, its allowance counts in the combined forecast. A pinned step and a committed route keep their guidance while Details explains a timing conflict. [#652](https://github.com/felipebarbosa4/whatnow/issues/652)

When two free solo hand-ins share the same imminent reset and otherwise tie, timed Auto prefers the one within arrival range over one requiring measured travel. Details explains that there may only be time for one. After the local reward, check the remaining window and route again. Earlier deadlines, explicit choices and paid travel keep their priority. [#763](https://github.com/felipebarbosa4/whatnow/issues/763)

**Initial ordinary-flight policy:** Auto may suggest an ordinary paid flight when its fare, current liquid gold and existing reservations are readable and verified, and the active plan's total planned ordinary-flight fares fit within **10% of currently unreserved liquid gold captured at that plan's initial commit**. This is a configurable product default, not a sourced game fact, an optimality claim or a guessed player preference. Keep spent evidence and remaining allowance through replans and reloads for the active plan; do not reset the allowance on each route change. Revalidate lower live cash before each leg, exclude future sales, and let explicit user budgets/reserves override the default. This permits bounded ordinary travel without setup while keeping purchases/crafting/profession changes under their own policies. The player performs every flight interaction; fare/budget explanations appear only in deliberate details.

Keep the reason for travelling when a flight check cannot confirm a route. With a known departure and one learned destination in the zone records, distinguish an omitted stop from a stop marked unreachable. Explain spending limits from the same decision that checks the fare. An ambiguous match gives no stop-specific explanation. Keep the short cue and restrict the diagnostic to current categories. [#983](https://github.com/felipebarbosa4/whatnow/issues/983)

This is a **finite-intent allowance, not a daily or session cap**. At initial commit, Auto records a bounded goal bundle, its evidence-backed completion predicate and a stable budget-intent identity; the rolling queue is only a window into that intent. Capture the cash baseline before adding its new reservations and enforce **confirmed flight spending + outstanding flight reservations ≤ initial allowance** at every plan commit and before each leg. Check live affordability separately without subtracting historical spending from current cash a second time. A new allowance requires confirmed completion of that finite intent followed by a genuinely new intent, or an explicit user budget replacement; the latter preserves actual expense history. Empty queues, deferral, cancellation, blocked/expired work, goal/route substitution, logout/reload and source changes carry the remaining allowance and history forward. Do not split an intent or create filler solely to renew credit. The canonical lifecycle and accounting are in [TRAVEL_AND_MAPS.md](TRAVEL_AND_MAPS.md#flight-allowance-lifetime).

Optional settings expose these choices without requiring them all:

| Choice | Examples |
| --- | --- |
| Goal override | Gear, Gold, Professions, Unlocks, Reputation, PvP, Explore |
| Secondary goal | Save toward a mount while preparing a dungeon |
| Session budget | A player-selected duration; otherwise unknown |
| Group intent | Solo, Looking for group, Group ready |
| Spending policy | Session cap, minimum liquid-gold reserve, protected materials |
| Profession policy | Keep current, compare alternatives, or a selected target |
| Return preference | Finish near a chosen hub; reserve a Hearthstone use when useful |
| Navigation preference | WhatNow, an optional waypoint provider, or another guide |
| Resume preference | Quiet automatic resume by default, with manual pause preserved |

Do not ask for facts already readable and fresh. If a missing input blocks a step, seek another qualified step or bounded verification. A manual confirmation remains labeled and correctable. Detailed reasons are opt-in; they do not expand the normal HUD.

### Every login

1. Restore character-specific preferences and the saved checkpoint.
2. Identify the supported client/ruleset and data-pack revision.
3. Refresh accessible observations; preserve unknown/partial data honestly.
4. Reconcile completion, occurrence boundaries and resource reservations.
5. Revalidate destination, transport, budget and cooldown assumptions.
6. Offer the optional play-time prompt when safe. [Skip timer](https://github.com/felipebarbosa4/whatnow/issues/1202) removes the session deadline and replans immediately. With no window, compare free, directly reachable upgrades for the same slot by verified role gain and accompanying coin even without a speed sample. Genuine resets, resources, preferences and commitments still apply.
7. Resume valid guidance subject to saved preferences, manual pause and navigation ownership.
8. Repair an invalid step with a qualified alternative/verification, or use a short neutral status if none is available.

The login path is incremental. It must not scan the whole world, demand setup or open the planning dashboard. On confirmed completion, advance to the next feasible step without a continue prompt. Arriving at a destination ends only the travel leg; the requested interaction needs its own evidence.

## 5. Goal selection and what “best” means

An explicit goal limits recommendations to actions that advance it and
verified prerequisites. A quest in the current journal can qualify through
its observed benefit. The same goal scope applies to the current cue and
Next. Explicit return commitments retain their own checks and accounting.

There is no unconditional best profession, item or farm. On-demand comparison details must state the objective used for a comparison: fastest accessible improvement, lowest cost, reliable liquid gold, long-term income, self-sufficiency, group readiness, PvP utility or exploration.

Use the existing explainable ordering among feasible actions:

1. Hard applicability, evidence, access, budget and safety constraints.
2. Player-pinned priority, provided it is still feasible.
3. A relevant confirmed deadline that can actually be met.
4. Prerequisites that unlock the chosen goals.
5. Progress toward the ordered goals and useful overlap between them.
6. Time, money, risk, travel and resource opportunity cost.
7. Stable identifiers for deterministic ties.

In Auto, break a tie between free solo quest hand-ins at the same confirmed nearby stop by the larger known coin reward. Compare only matching priorities, reset windows and timing allowances. Keep protected travel, gear and progression decisions separate. Lead with the nearby payout in Details. Show the difference from the second highest comparable payout only for a unique winner. Keep exact copper values for accounting. [#710](https://github.com/felipebarbosa4/whatnow/issues/710)

In timed Auto, compare ordinary ready solo deliveries at distinct local waypoints outside arrival range when the leading choice and its alternatives have equal task priority. Require a positive coin reward, zero fee, confirmed empty item, currency and spell reward lists, and an estimated direct run shorter than the remaining window. Divide copper by the estimated running seconds rounded up. Keep the existing order on a rate tie. Show the two leading payouts and travel times in Details. This is a comparison of walking legs. It excludes terrain, time at the NPC and potential reputation or chain benefits. Preserve higher priorities, shared stops, pins, paid or reserved travel and measured work. [#878](https://github.com/felipebarbosa4/whatnow/issues/878)

For multiple eligible deliveries with identical native coordinates in the same map frame, add the listed coin and count the direct run once. Retain ordinary ordering when a shared delivery has an uncertain payout or a competing reward. Compare distinct stops only. At a winning shared stop, present the largest individual reward first and keep the next compatible hand-in in the plan. Show the total and the current quest's share in Details. Confirm each receipt independently. A shared marker does not establish a common NPC or time to complete the interactions. [#892](https://github.com/felipebarbosa4/whatnow/issues/892)

For an ordinary stop with one verified role upgrade and compatible coin rewards, include the money attached to the item. Compare the full amount with the best complete coin-only stop by return per estimated running second. Prefer the upgrade only when its stop pays at least as much and the direct run takes no longer. Never compare the upgrade with another quest at its own point. Keep the highest coin companion ready after the lead item. Require separate receipts and recheck after changes. Listed-only stops remain independent. [#933](https://github.com/felipebarbosa4/whatnow/issues/933)

When different native stops offer comparable upgrades for the same worn slot and at least one includes a coin delivery, use the complete payout on each side. Require a strict role gain over each alternative with no lost stats, money or running time. Preserve the independent coin comparison. Show both stat gains and the amounts and running estimates for the two stops compared in Details. [#936](https://github.com/felipebarbosa4/whatnow/issues/936)

A single eligible local QuestieDB hand-in can compete with a separate native stop containing one same-slot upgrade and compatible coin deliveries. Use the same role, total payout and time comparison in either direction. Never pool a listed point with another delivery or use it to displace a measured farm. Identify the listed destination in Details and require each receipt independently. [#977](https://github.com/felipebarbosa4/whatnow/issues/977)

When a measured farm competes, first require the existing farm threshold for each complete stop. Among gear stops tied for the best coin rate, use the same role comparison for shared or individual deliveries. Equal rates can hide different amounts and travel times. Require a strict improvement over every tied upgrade with no loss of payout, running time or other stats. Preserve the existing order on a trade-off. [#949](https://github.com/felipebarbosa4/whatnow/issues/949)

For otherwise equivalent ordinary solo objectives, Auto prefers a stop within 30 yards, then one within 250 yards. Within each band, prefer two compatible quests with the same current waypoint, then the shorter straight-line map distance, then stable IDs. The client must report nontrivial, solo-eligible work with no required coin. Pairing also needs independent, consistent monster counts. Both tasks remain separate and each needs its own progress and reward evidence.

At the chosen stop, Auto breaks a tie between quests with one matching objective description and the same required count by choosing the one with less left. For example, it prefers 4/5 over 1/5 on a fresh choice. Keep the active local step stable as the counts change. Details shows the current objective and compares the remaining counts when the next task matches. Each quest still needs its own reward. Matching text gives no guarantee about enemy identity, shared credit or time to finish. [#729](https://github.com/felipebarbosa4/whatnow/issues/729)

Keep an active local choice stable. A timed session can replace a distant automatic choice with nearby work when there is no paid or reserved trip, pin, explicit goal or finish. The range bands are product choices. A shared [waypoint](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L237) and compatible [quest objectives](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L451) establish a common destination. Enemy identity, path length and completion time can still be unknown. [#721](https://github.com/felipebarbosa4/whatnow/issues/721)

Do not turn all rewards into an invented universal gold or DPS score. Where options trade off, on-demand details present a short comparison such as **Fastest**, **Cheapest** and **Most reliable**. An unsupported comparison is **Not enough data**, with an actionable way to improve it.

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
- Gold protects the sum of confirmed quest deliveries alongside explicit reserves and craft commitments. Use only the surplus for vendor values and whole-stack advice. Warn if a selected Auction House listing would consume protected quest stock. Native delivery terms belong to one accepted occurrence in the current world. Hidden terms prevent sale advice for previously identified materials until clarified. Keep quest costs in the shared action ledger so each hand-in can still use its own stock. [#858](https://github.com/felipebarbosa4/whatnow/issues/858)
- Small crafting batches followed by a state refresh when skill gain or yield is uncertain.

In Auto, compare the current trainer service against both learned primary professions. Require an available next-rank service, a matching English name and skill ID, a supported intermediate cap reached without modifiers, and a known quote. Exclude new profession slots. Keep training at review until an explicit budget and unreserved cash cover the quote. Never replace a committed flight, a craft target, a pin, a carried upgrade or a qualifying measured farm with this review. Keep it temporary and separate from actual skill gains and Legacy credit. [#1007](https://github.com/felipebarbosa4/whatnow/issues/1007)

In timed solo Auto, compare a single measured, cash-only one-time delivery with a complete local stop using native waypoints. Use the selected route's current fare and shortest measured travel time. A direct run can replace it only for at least the net coin in no more time and a strict improvement in time, coin or role gear. Preserve other protected priorities and confirmed travel. Recheck quotes, rewards and movement. Each actual turn-in still requires separate evidence. [#1010](https://github.com/felipebarbosa4/whatnow/issues/1010)

Secondary professions, class-specific tradeskills and progression systems are included only if supported by the ruleset and observed character. Profession slots, caps, recipe levels and bonuses come from the catalog, not assumed Classic constants. No profession is unlearned automatically.

## 7. Gear advisor and acquisition planner

Auto can review the current learned recipe when it previews a single
usable item for one slot and shows a clear gain for the active role.
Require a matching output link, usable bag space, enough unreserved
ingredients after quest protection and time for the cast plus two seconds
in a timed session. Prefer a ready free upgrade for that slot. Keep the
preview temporary. It cannot be pinned and creates no stock goal,
reservation or ownership record. Recheck the actual result independently.
[#974](https://github.com/felipebarbosa4/whatnow/issues/974)

Keep two separate questions: **Would this help my chosen loadout?** and **Is pursuing it worthwhile now?**

The gear module first checks use restrictions and slot combinations. It compares the resulting set, not just one item against the currently equipped icon. Two-hand/off-hand choices, unique restrictions, set bonuses, resistance sets, profession equipment, conditional effects and protected off-spec gear need explicit handling.

Ranking tiers:

- Verified comparable basic stats under a named profile.
- Conditional improvements requiring a known cap, set threshold or role assumption.
- Unmodeled effects/procs: qualitative advice with the gap shown.
- An editorial BiS tag, scoped to its guide/build, kept separate from a character-specific score.

The acquisition planner considers quest rewards, vendors, reputation, currency, crafting, auction listings and dungeon/raid drops when verified. Include prerequisites, availability, budget, grouping and time. Do not promise that a random drop will arrive within a particular session. A small guaranteed upgrade can be the right next step while a larger uncertain target remains a long-term goal.

In a timed solo Auto session, review a verified role upgrade in the bags before an ordinary nearby one-time quest hand-in with no confirmed coin, equipment or progression benefit. Require a free comparison against the worn item with clear tooltips, no enchant or set trade and no drop in reported stats. Keep explicit goals, open conversations, expiring rewards, group activities, travel commitments and other urgent actions ahead. The player decides whether to equip. Recheck the quest on an equipment change and wait for its own receipt. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)

Compare carried rings or trinkets only for the same occupied slot with the same retained item. Keep a single review. Prefer a stronger role gain when every other reported stat holds or improves and no effect, enchant or set trade remains unresolved. Keep the existing stable order for incomparable options. A verified role gain can qualify in PvP Auto while no match or queue commitment is active. [#835](https://github.com/felipebarbosa4/whatnow/issues/835)

For tied free solo hand-ins at the same nearby stop in timed Auto, compare single confirmed gear rewards against the same worn slot. Prefer the stronger role gain only when every other reported stat and the known coin reward hold or improve. Require the same time and reset conditions, room for the item, and no unresolved set, effect or enchantment trade. Keep the other quest available until its own receipt. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)

When a coin delivery leads in timed solo Auto, compare the first qualifying upgrade with other eligible independent upgrades for the same worn slot before changing the cue. Use the same criteria as when gear already leads. Across different destinations a stronger item must preserve every other reported stat, pay at least as much and take no longer than each comparable alternative. Keep the ordinary choice when those benefits conflict. Show the coin comparison and the role gain separately. [#958](https://github.com/felipebarbosa4/whatnow/issues/958)

When a free delivery with no listed reward or known benefit sets a maximum run time, compare complete eligible stops within that limit. Count each shared native point once. Keep existing protections for mixed benefits, unconfirmed rewards and commitments. Explain the winning upgrade, total payout and competing run in Details. [#967](https://github.com/felipebarbosa4/whatnow/issues/967)

Apply the same comparison before a measured trip for an ordinary gear hand-in. Prefer a clearly stronger piece in the bags and show the measured travel and any current fare. After equipping, reconsider the trip independently. In timed solo Auto, skip a remote trip for a single fixed reward only on a verified role loss with the same readable stats, no compensating gain, no other known benefit and no commitment. Preserve a shared stop, a local hand-in, a paid route or an explicit choice. Equipping never credits a quest. [#961](https://github.com/felipebarbosa4/whatnow/issues/961) · [#1013](https://github.com/felipebarbosa4/whatnow/issues/1013)

Before a measured, uncommitted trip for one ordinary personal hand-in, compare the same slot even when the equipment reward comes with known positive coin. Prefer the free, strictly stronger carried upgrade first. Reevaluate the open quest and its independent payout after equipping. Preserve the nearby mixed reward, pins, group commitments and existing travel costs. [#1167](https://github.com/felipebarbosa4/whatnow/issues/1167)

In timed personal Auto, a weaker fixed item can come with positive quest coin. When a measured flight consumes that payment, look for a measured route with a positive cash return first. If none fits, retain the proposed flight only when selling the exact piece could leave a gain. Explain the conditional sale separately. Skip a zero or negative combined return without crediting cash or completing the quest. This comparison requires a single ordinary free hand-in, proven role loss against worn gear, no other known benefit and a verified price. Preserve unknowns, protected items, shared destinations, explicit choices and committed travel. [#1164](https://github.com/felipebarbosa4/whatnow/issues/1164)

Checked December 21, 2026 against the Forever declarations for [71346](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L590-L619) · [71427](https://raw.githubusercontent.com/Gethe/wow-ui-source/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L590-L619) · [71542](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L590-L619). The eleventh result from `C_Item.GetItemInfo` supplies the vendor price only when the returned item reference matches the exact reward in this comparison. No sale is inferred.

For one ordinary cash-only delivery in timed solo Auto, compare net payout after the current fare with the conservative return at an exceptional farm already within reach. Use the shortest measured travel, capped at the supported farm window, with at least one minute of work. Stay if the low estimate is positive and at least 1.5 times the net payout. This is a decision threshold. It does not guarantee drops or credit unsold items. Preserve active commitments, shared stops, other or uncertain benefits and explicit choices. Recheck an unbooked quote and competing local rewards. [#1016](https://github.com/felipebarbosa4/whatnow/issues/1016)

When a measured farm journey competes with an ordinary cash delivery to a different map, compare both within the shorter of the farm observation window and the fastest observed delivery trip. Deduct the longest measured journey and required approach before valuing the farm. Require more than one minute of work. Subtract each current fare once. The low farm estimate must beat both the net delivery and the upper local farm estimate by at least 50 percent. Unsold goods remain estimates. A stronger nearby reward can still win. Reconsider unbooked offers and keep the active travel allowance. [#1158](https://github.com/felipebarbosa4/whatnow/issues/1158)

For an ordinary one-time hand-in in timed solo Auto, a measured flight must leave a positive net cash reward when there is no other known benefit and the reward checks are complete. Reconsider other measured landings and available free routes under the same time and spending limits. Show the current price and net effect in Details. Defer the trip if no route qualifies and recheck on new evidence. The quest remains open. Preserve shared stops, explicit choices, committed travel and other or uncertain rewards. [#1019](https://github.com/felipebarbosa4/whatnow/issues/1019)

When a timed solo Auto delivery has a native destination but no direction or transport from the current map, try eligible nearby work first. If nothing qualifies, show **No confirmed route** and keep the ordinary quest open. Explain any known benefit and unknown travel time in Details. Resume from new observations, including direct arrival. Keep specific flight master directions, crossing guidance, the open flight map, paid journeys, explicit choices, recurring work and progression intact. [#1021](https://github.com/felipebarbosa4/whatnow/issues/1021)

Before starting a measured journey for one ordinary cash-only delivery, timed solo Auto can review a free carried role upgrade for a worn or confirmed empty slot. Compare eligible bag items using the existing slot rules. Show measured travel time and net payout separately from stat changes. Keep the delivery open and recheck the quote before departure. Preserve explicit choices, urgent work, shared stops and paid travel. [#1025](https://github.com/felipebarbosa4/whatnow/issues/1025)

For two or more ordinary cash-only deliveries, extend the single-trip comparisons to the complete stop. Require distinct quests at the exact same native point with matching measured routes and time limits. Check every member for costs, other benefits and commitments before adding the rewards. Compare the combined payout less one current fare to local work. Preserve each quest's identity and require separate receipts. Recheck the whole stop if a destination, quote or reward changes. [#1028](https://github.com/felipebarbosa4/whatnow/issues/1028)

In outdoor groups with a readable position, when Auto has no eligible work and only an unknown ordinary quest charge to explain, show **Stay with group**. Keep the quest in the log, retain the bounded recheck and movement watches, and replace the cue when an eligible action appears. This gives no group consent or progress. If the ready quest's ID query returns no amount, accept two equal readable selected-quest charges only while the same quest remains selected. Never change the selection or fall back from failed, protected or malformed reads. Keep route, fee, reserve, conflict and receipt checks. [#1030](https://github.com/felipebarbosa4/whatnow/issues/1030)

When grouped outdoors, allow the player's own ready solo quest at an open NPC under the same hand-in checks as a solo player. Require a matching free active entry or an enabled progress panel with stable terms. A previously unreadable item list can recover with two matching empty reads in the open panel. Preserve earlier positive requirements, stock reservations and the travel ledger. Keep the player's interaction separate from confirmed completion. [#1034](https://github.com/felipebarbosa4/whatnow/issues/1034) · [#1035](https://github.com/felipebarbosa4/whatnow/issues/1035)

For timed Auto in a confirmed outdoor group, price ordinary solo cash deliveries using the player's own measured route, current fare and verified payouts at the exact stop. Review a qualifying free carried role gain before leaving. When a flight would consume the payout, reconsider eligible travel and other work before showing **Stay with group**. Recheck the offer on roster and reward changes. Solo farm and running comparisons remain separate. [#1038](https://github.com/felipebarbosa4/whatnow/issues/1038)

For an eligible personal cash stop, compare fitting measured routes by (verified payout minus the current fare) divided by the upper time allowance in seconds. Include the required approach and applicable hand-in margin. Count a shared fare once. Prefer a lower fare at equal rates. Keep the existing free return preference for overlapping travel ranges. Use the selected route when comparing local work or carried gear. A tram's measured range excludes the planning margin, which still counts toward the session limit. [#1041](https://github.com/felipebarbosa4/whatnow/issues/1041) · [#1042](https://github.com/felipebarbosa4/whatnow/issues/1042)

For ordinary cash deliveries at equal priority in timed Auto, compare complete measured stops at the head of the queue. Divide each stop's net reward by its upper time allowance and prefer the lower fare at equal rates. Compare the winner with eligible local work or carried gear. An unbooked personal quote tracks its selected delivery even if another quest opened the budget. Reconsider it on new evidence while preserving the original spending limit, booked fares and separate completion checks. [#1045](https://github.com/felipebarbosa4/whatnow/issues/1045) · [#1046](https://github.com/felipebarbosa4/whatnow/issues/1046)

In timed Auto, keep the outdoor group together when an ordinary personal hand-in has no confirmed transport and no stronger action qualifies. Keep solo detours out of group planning. While waiting for a route, solo and grouped characters can trigger a fresh plan by entering an eligible local radius or bringing a missed walk inside the remaining time. A crossing alone gives no credit or spending permission. [#1049](https://github.com/felipebarbosa4/whatnow/issues/1049) · [#1050](https://github.com/felipebarbosa4/whatnow/issues/1050)

Apply the same trip comparison to personal deliveries when the player is confirmed outdoors in a party. Use the player's direct run estimate and eligible role reward only. Solo farm projections remain restricted to solo play. While a trip is proposed, replan when a previously excluded walk fits or a competing personal stop comes into reach. Movement alone grants no credit. [#1053](https://github.com/felipebarbosa4/whatnow/issues/1053) · [#1054](https://github.com/felipebarbosa4/whatnow/issues/1054)

In a confirmed outdoor party with a visible log and no confirmed group task, extend the timed solo comparisons below to personal walking alternatives and carried or equipped gear. Compare known payouts for each complete stop, direct travel estimates and same-slot role gains separately. Each hand-in requires its own receipt. Preserve the existing solo restriction for farming. [#1057](https://github.com/felipebarbosa4/whatnow/issues/1057) · [#1058](https://github.com/felipebarbosa4/whatnow/issues/1058)

For the four covered In Demand quests, a matching acceptance event or an explicit weekly log row can corroborate an omitted frequency while that exact quest remains active. Require the same build, game mode and current reset period. Drop this evidence on a conflicting or restricted value, lost scope, removal, receipt or world exit. Never write it to the character save. Check the current objectives, group, costs, waypoint and reward independently. [#1081](https://github.com/felipebarbosa4/whatnow/issues/1081)

Auto excludes unverified weekly eligibility prompts, including stale reset windows. Retain the quest and wait for current occurrence evidence. Keep the player's exact receipt and any paid travel separate from this display decision. A verified bearing uses the floating arrow. A local instruction has a small pointer inside the cue. Missing transport, timing and fare information are statuses. [#1061](https://github.com/felipebarbosa4/whatnow/issues/1061) · [#1062](https://github.com/felipebarbosa4/whatnow/issues/1062)

For a reserved flight, follow the exact visible landing on the open flight map. Never select a node. Recheck the fare and the control as the map changes. Separate missing prices, missing balances, insufficient cash, protected funds and plan limits. A blocked direct flight has no action pointer. [#1065](https://github.com/felipebarbosa4/whatnow/issues/1065) · [#1066](https://github.com/felipebarbosa4/whatnow/issues/1066)

When the player arrives at a mapped NPC, point the local action arrow down at its uniquely verified plate. Return it to the cue if the target disappears or changes. An attachment never proves interaction, quest credit or payment. [#1069](https://github.com/felipebarbosa4/whatnow/issues/1069) · [#1070](https://github.com/felipebarbosa4/whatnow/issues/1070)

During a timed equipment walk, recheck which eligible gold stop offers the best payout per second of running. A rate change can matter even when all of the gold stops remain farther away than the item. Reuse the movement sample, preserve the original order on equal rates and refresh the decision before changing advice. A selected, verified role gain keeps its benefit label when alone or when another stop pays more. Show the trade-off in Details without claiming a comparison win or assigning a coin value to equipment. [#1073](https://github.com/felipebarbosa4/whatnow/issues/1073) · [#1074](https://github.com/felipebarbosa4/whatnow/issues/1074)

For comparable gear rewards at a shared stop, check the proposed winner against every other eligible item for that slot. Require a strict role gain without losing any compared stat or individual coin payment. A spell, currency or unreadable reward list keeps the ordinary order. Reuse the same stat evidence for the initial and final comparisons. [#1077](https://github.com/felipebarbosa4/whatnow/issues/1077) · [#1078](https://github.com/felipebarbosa4/whatnow/issues/1078)

In timed solo Auto, review a confirmed carried upgrade before a single nearby free one-time turn-in when it replaces the same worn piece and strictly improves the role gain without losing another stat. Require readable effects, no set or enchant conflict, zero coin and no other observed benefit or urgent work. In timed Auto keep a competing single gear reward and bag replacement out of each other's follow-up slot. Reconsider both on a bag, equipment or quest change. A hand-in alone cannot establish ownership. Equipping an item cannot confirm a hand-in. [#961](https://github.com/felipebarbosa4/whatnow/issues/961)

A reward review may highlight an option, but the player chooses the quest reward or purchase. The planner protects equipment the user has pinned for another role and does not sell, disenchant or equip it automatically.

For a vacant slot, require [an explicit absence result for the equipment location](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L123) before treating its contribution as zero. A missing link alone is inconclusive. Auto can prioritize a carried item with a confirmed role gain for this slot under the same routine hand-in rules. Check the exact variant, known nonnegative stats, current usability, item limits, set membership, saved equipment, effects, enchants and reserves. Keep the other accessory or hand in place when the layout calls for it. Compare listed weapon DPS only for a supported attack and matching layouts and weapon families. The player equips the item. Recheck the slot and outstanding hand-in independently. [#847](https://github.com/felipebarbosa4/whatnow/issues/847)

In Auto, a carried upgrade that improves stats for the chosen or supported inferred role can also serve PvP between matches. A live queue, invitation or match takes precedence in PvP. Compare alternatives against the same equipped variant and show only one replacement for that slot. Prefer the stronger role gain only when the other reported stats match or improve and the comparisons have no unresolved effect or enchantment tradeoff. Keep protected occupied slots out of fallback suggestions. [#713](https://github.com/felipebarbosa4/whatnow/issues/713) · [#428](https://github.com/felipebarbosa4/whatnow/issues/428) · [#190](https://github.com/felipebarbosa4/whatnow/issues/190)

## 8. Quest, reputation and unlock planner

Represent progression as dependencies with alternatives, not a flat checklist. Each activity distinguishes pickup, objectives, ready-to-turn-in, reward/credit and later unlocks. Include class/faction variants, minimum/maximum applicability, mutually exclusive branches, timed/escort constraints, quest-log capacity and required item possession.

On a returning character, use confirmed history to skip completed work and recover only the missing prerequisites. An earlier quest can still offer a verified reward or unlock an endgame chain.

Bundle work when it shares a destination or objective and fits the plan. For a dungeon, prepare relevant quests, access requirements, role/loadout, consumables and post-run hand-ins before recommending travel. Do not assume a queued or advertised group is ready.

A daily or weekly is optional eligible work, not a superior category by itself. Use the verified reset/variant/subject identity. Unknown resets do not create timers. A repeatable turn-in is not automatically a daily. Quest and progression visibility can remain useful even when complete automated detection is unavailable.

## 9. Gold and farm planner

In timed solo Auto, a clear carried upgrade still comes first among routine hand-ins and local farms. An exceptional farm already at the player can also precede ordinary one-time hand-ins without known progression, costs, deadlines, measured time or listed coin, item, currency or spell rewards. Preserve explicit selections, conversations, other commitments and travel. If a reward read is incomplete, keep the usual order. See [#844](https://github.com/felipebarbosa4/whatnow/issues/844) and [#805](https://github.com/felipebarbosa4/whatnow/issues/805).

Require at least two compatible recent runs per source. Compare the lower estimate against the strongest other positive upper estimate over the same period, capped at ten minutes, the shortest run in the pair and the remaining session. Require at least a 50% advantage after rounding and recheck when less time could reverse it. In a simulated two-minute run, a 10 copper wallet gain plus 490 copper of unsold drops at vendor prices yields a 500 copper estimate. Show both amounts and flag unknown supply use. The comparison makes no claim about unlisted rewards or market prices.

For build 71542, consult the [reward visibility check](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Vanilla/QuestInfo.lua#L430), [quest currencies](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua) and [quest spells](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestInfoSystemDocumentation.lua). The spell query may return nothing. Require an explicitly empty table for each list.

For remote farms in timed Auto, first check each departure against the local upper estimate over the period supported by that pair. Only routes that meet the 50% threshold, travel and affordability requirements can shorten the comparison. Rank those routes over the shortest qualifying period, checking the threshold again. Deduct the measured trip and approach from working time and the current fare from proceeds once. Leave more than a minute for gathering. Use conservative whole copper amounts for qualification and display. Compare the underlying estimates before rounding, favoring the cheaper route on an exact tie. Recheck when a competing observation expires or the shrinking session changes the winner. Reserve only the selected flight. [#850](https://github.com/felipebarbosa4/whatnow/issues/850)

Scale measured units and copper to the comparison period before dividing by elapsed time. Preserve exact whole amounts and round fractional bounds conservatively. For a rejected local source or available trip, recheck at the first shorter window that can satisfy the rounded premium. Account for any interval before the remaining session falls below the observation limit. A rejected option cannot reserve a fare or constrain the other routes. [#970](https://github.com/felipebarbosa4/whatnow/issues/970) · [#971](https://github.com/felipebarbosa4/whatnow/issues/971)

An excluded route can become competitive when a weak yield or slow journey drops out of the history. In timed Auto, schedule a fresh comparison at the earliest relevant expiry if two measurements could remain and more than a minute of work could still fit. Do not let an excluded option limit the comparison period or reserve a fare. Rebuild the choice from current offers and measurements at that time. [#955](https://github.com/felipebarbosa4/whatnow/issues/955)

In a simulated five-minute session, a flight with 110 seconds of travel, a 10 copper fare and an estimated 120 copper per ten minutes would yield 28 copper over 300 seconds. A second farm has only 180 seconds of comparable history. Over those 180 seconds the flight yields 4 copper. A free 80-second Hearthstone trip to the second farm at 90 copper per ten minutes yields 15 copper, compared with up to 9 locally. These are vendor estimates from fixtures.

In on-demand economy details, show at least three distinct quantities where evidence supports them:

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
| Ready, bound destination verified, use improves the feasible plan | **Use Hearthstone** with the destination; reason stays in details |
| Ready now, but a later committed return benefits more | Reserve Hearthstone internally and guide the next alternative leg; **Save Hearthstone** is available in details |
| Cooling down, useful work fits nearby | Complete that work, then recheck readiness |
| Waiting would cost more than an available route | Use the alternative; no idle wait solely because Hearthstone exists |
| Bind or cooldown unreadable | Ask for the smallest useful verification; no fabricated destination/timer |
| A learned class travel spell is cheaper/better | Recommend it only when its current requirements are confirmed |
| Changing the inn would benefit the repeated route | Propose **Set hearth here**, explain the lost return option, and confirm the actual new bind afterward |
| Group activity or user-reserved return would be disrupted | Preserve the commitment unless the player changes it |

Readiness predictions are provisional. Combat, loading, an interrupted cast, missing reagents, a changed bind and use by the player outside the plan invalidate relevant assumptions. Arriving somewhere is not enough to mark the intended action complete. Confirm the expected destination and action evidence separately.

## 12. Compact English UI

### One minimal guidance cue

The default HUD contains a direction/action cue, the current destination and **one benefit/action phrase of at most three English words**. Intended labels include **Earn gold**, **Learn recipe**, **Seek upgrade**, **Gain reputation**, **Unlock dungeon**, **Use Hearthstone** and **Turn in quest**. Select the label only for an applicable step; it describes intent rather than guaranteeing a random reward.

The destination is a separate proper-name field. Preserve enough identity to reach the correct NPC/place instead of abbreviating it into ambiguity. The phrase must be authored short; do not truncate meaning or join words with punctuation to evade the limit. A proposed icon size remains approximately 48 UI pixels, adjustable and subject to client review.

After the one-time welcome, keep Next, explanations and the task list available on request. At a verified arrival, change the cue to the current action and advance after the action's own completion evidence. Repeated evidence must not skip multiple steps.

A blocked state replaces the phrase with a short cue such as **Needs check**, **Route unavailable**, **Map marker active**, **Other guide selected** or **Paused**, and suppresses a misleading arrow. Prefer an already qualified alternative where useful. Color is never the only status signal. Numeric time/distance/progress and detected key bindings are optional and off by default. Any displayed value needs its own valid evidence.

### Details only on request

A deliberate click or accessible keyboard action opens the current step's explanation. A context menu provides pause/resume, later, change goal and details. Closing the panel restores the minimal HUD. Ordinary login, hovering, travel and task advancement never open it automatically.

| Optional view | Purpose |
| --- | --- |
| Today | Bounded plan and hidden next step, nearby bundles, progress and return |
| Goals | Ordered long-term targets, prerequisites and alternatives |
| Gear | Current/loadout comparison and acquisition paths |
| Professions | Skills, recipe plan, materials, reservations and keep/switch comparison |
| Gold | Quantity goals, liquid gold vs inventory value, farm observations and uncertainty |
| Quests | Chain progress, prerequisites, optional tasks and turn-ins |
| Travel | Itinerary, mode choices, fare/time estimates, saved return and access gaps |
| Sources | Pack version, scope, reviewed sources, uncertainty and correction links |
| Settings | Auto policy, overrides, size, navigation ownership, preferences and diagnostics |

A **Why this?** panel contains the served goal, prerequisite status, estimated costs, source scope, reason for the alternative and what could change it. It opens on request. Raw API errors and identifiers stay in explicitly requested diagnostics. The underlying evidence distinctions remain intact even when the normal screen is small.

### Interruption behavior

Manual pause stays paused through combat, reload and logout. A previous user resume preference overrides the default. Temporary suspension uses a separate cause. Preserve another guide's route ownership; Auto does not erase or take over its waypoints. Do not reorder transport instructions during a flight or loading transition.

After death, wrong arrival, missed transport or a group change, reconcile the affected route and resume a qualified step quietly. Recovery must not erase completed objectives or duplicate reservations. If the necessary evidence cannot be read, the on-demand manual confirmation remains an available fallback rather than a fabricated automatic success.

## 13. Learning from play without inventing facts

Allow local measurement of actual travel duration, farm yield and user completion. Each sample records scope, start/end conditions, interruptions and confidence. An interrupted flight measurement must not become a normal duration. A single profitable run is not a population average. Other characters' inaccessible inventory or guide anecdotes do not become observed stock.

Details shows the character's observed average, range and sample count for comparable recent visits. For the covered activities, a timed recommendation for new work needs three matching runs and room for the longest run plus two minutes. Battleground totals include the queue and the match. Covered dungeon visits run from the selected gate to the selected objective and back. Confirmed solo recurring quest runs include the time from acceptance to turn-in. The last seven days can inform daily quests, and the last four weeks can inform weekly quests. Prior work to reach the quest giver and later travel have separate timing. For attunements, show observed quest or dungeon segments and identify unfinished quests without an estimate. An unmeasured stage or handoff leaves the full attunement duration unknown. [#608](https://github.com/felipebarbosa4/whatnow/issues/608)

For a covered active solo kill quest, a rewarded occurrence can retain its first and recent incomplete counts with the observed location and remaining time. Each comparable visit contributes once to the duration at the current count. An unobserved count has unknown remaining time. [#608](https://github.com/felipebarbosa4/whatnow/issues/608)

For an agreed dungeon visit with three comparable samples, include a direct approach within the local service radius when the destination is the measured gate. Use the current running speed and round up to whole seconds. Require the samples to stay fresh through arrival and the total with margin to finish strictly before both the session deadline and any required weekly reset. Recheck movement in both directions. Measure the visit only from the gate, without the estimated run. Preserve separate evidence for group agreement, entry, loot and quest credit. [#1004](https://github.com/felipebarbosa4/whatnow/issues/1004)

A single eligible dungeon objective at the verified gate can be measured while a ready task remains the current recommendation. Entry, the exact encounter and return with the same group govern the sample. A later play window can use that sample when enough comparable visits are available. [#285](https://github.com/felipebarbosa4/whatnow/issues/285)

When no guided or single-objective visit is armed, grouped Auto can measure an unplanned visit at one verified entrance. Match the actual encounter start and successful end to the covered map and wing. Require an exact listing for shared maps. On a return through the same gate with the same group, store one full-trip sample per distinct covered boss and a separate return interval where observed. Never add overlapping intervals together. Timing alone grants no readiness, loot, unlock or quest completion. [#921](https://github.com/felipebarbosa4/whatnow/issues/921)

Some bosses share their name and map with other versions of the encounter. For a scoped party visit require the selected difficulty, actual instance difficulty, listing and encounter events to agree with the pack. Recheck the same scope when using previous visits. [#938](https://github.com/felipebarbosa4/whatnow/issues/938)

For a paired fight, require the objective creature's witnessed final defeat and a successful encounter in the same visit. Measure the return from the later receipt. Keep personal kills and rewards independent. [#942](https://github.com/felipebarbosa4/whatnow/issues/942)

At a verified gate, a stationary party in timed Auto can consider an accessible, open Spelunker objective after three matching visits. Require more time than the longest visit plus two minutes. Prefer progress closest to a point, then a lower allowance and shorter mean. Keep confirmed work, measured gear and gold ahead of a proposal. Never infer agreement from presence at the gate. Drop an Auto proposal on movement, lost eligibility or insufficient time. [#946](https://github.com/felipebarbosa4/whatnow/issues/946)

An additive encounter update may retain recent measurements through a bounded sequence of consecutive reviewed packs. Verify every reconstructed timing digest and the prior declaration. Retain each sample's original tag and all current eligibility checks. [#943](https://github.com/felipebarbosa4/whatnow/issues/943)

New visits require a [readable count of zero completed encounters at entry](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L116-L125). The planner accepts up to three seconds of difference between local and server elapsed time, as for quest observations. A missing count or inconsistent clock invalidates timing while the party can continue its objective. Older full visits can still qualify under their recorded scope. Discard conflicting pack or wing evidence from estimates and require the exact listing for strict wing targets. [#702](https://github.com/felipebarbosa4/whatnow/issues/702)

Before a panel opens, timed solo Auto can compare local Battlemaster visits using currently eligible specific offers. Require three matching recent solo runs valid through the estimated approach. Add the direct run to the longest queue-through-completion time plus two minutes. Require strictly more time left. Preserve gear and Legacy targets. For an existing gear preference compare equal milestone scores only. Otherwise prefer Rank Point eligibility and then a confirmed holiday among fitting options. Break ties by lower total allowance, then lower approach plus mean. This recommends a visit only. A timed match review still needs the matching open local pane. [#998](https://github.com/felipebarbosa4/whatnow/issues/998)

During movement compare the local Battlemaster approaches again with one speed observation. Keep the current choice on an exact tie. A better visit, a lost fit or a newly feasible walk after a time shortfall triggers a fresh plan. Only current eligibility and progression evidence can change the cue. Show a measured shortfall separately from an unknown duration. Keep the comparison in Details and recheck the remaining time when it opens. [#1001](https://github.com/felipebarbosa4/whatnow/issues/1001)

During a confirmed solo queue, compare completed runs for that battleground whose recorded wait exceeded the current whole seconds in the queue. Subtract elapsed wait from each total to show the remaining wait and match together. Three matches support the longest remainder plus two minutes. Recheck when the earliest comparable invitation or sample expiry is reached. Timed Auto keeps nearby ready hand-ins available and protects the queue before starting another long activity. A measured follow-up must fit after the queue and match. [#233](https://github.com/felipebarbosa4/whatnow/issues/233)

When a current solo battleground invitation matches three recent completed visits, Details compares the recorded interval from invitation to match completion with the remaining play window. The interval includes the response, loading and preparation time. A measured follow-up needs room after this interval, and the game keeps control of the invitation. [#233](https://github.com/felipebarbosa4/whatnow/issues/233)

Without a qualifying invitation interval, keep the live cue and withhold any timed follow-up and its reservations. Partial history stays visible in Details until it expires. An invitation or active match with missing timing cannot use a previous queue duration as its remaining time. [#233](https://github.com/felipebarbosa4/whatnow/issues/233)

For a solo battleground whose start was observed, Details compares the remaining durations from compatible matches that were still active at the same elapsed time. Three matching visits can support a play-window allowance. A timed follow-up after the match needs a measured allowance and room to finish. [#233](https://github.com/felipebarbosa4/whatnow/issues/233)

When the current and follow-up activities both have a measured budget, the follow-up needs room for both activities. It must finish before its own known reset and its timing evidence must still apply at the forecast start. Details explains the recorded time fit. Travel and eligibility are checked again before the follow-up becomes current. [#618](https://github.com/felipebarbosa4/whatnow/issues/618)

During an observed dungeon visit, Details can estimate the remaining time through return to the original entrance from compatible visits that had yet to defeat the selected boss at the same elapsed time. After a confirmed defeat, the estimate uses matching returns from the observed defeat area while the character is stopped. The same current visit and group must still be confirmed. With three matching observations, the measured remainder also counts when checking a measured outside follow-up. [#285](https://github.com/felipebarbosa4/whatnow/issues/285) · [#690](https://github.com/felipebarbosa4/whatnow/issues/690)

The Attunements view sums recorded averages for known required solo quests that the character has yet to accept. It keeps unresolved alternatives, active quests and other unmatched work outside that subtotal. Quest timings cover acceptance through turn-in, including movement during that quest. Approach and handoff durations stay separate. A matched live acceptance can show observed elapsed time while remaining duration stays unknown. [#608](https://github.com/felipebarbosa4/whatnow/issues/608)

From a ready solo offer, the Attunements view can also show a connected forecast for required unstarted quests with matching turn-ins and nearby handoffs. It compares the allowance with the remaining play window when it reaches the last required quest. It rechecks later stages as they become current. [#608](https://github.com/felipebarbosa4/whatnow/issues/608)

After a solo attunement quest is ready to turn in, the forecast can start at a matching position in that ready phase. It uses observed time from readiness to the quest reward, then joins any supported later stages. The measured allowance for the current hand-in also counts when Auto chooses fitting work and checks a measured follow-up. A current hand-in with unavailable or incompatible timing keeps its remaining time unconfirmed. [#608](https://github.com/felipebarbosa4/whatnow/issues/608) · [#687](https://github.com/felipebarbosa4/whatnow/issues/687)

The Devout Mantle visit uses a live observation of Solakar Flamewreath followed by the native death event for the same creature. The entrance, wing, group and return requirements apply to the visit. Item acquisition uses the observed inventory receipt. [#285](https://github.com/felipebarbosa4/whatnow/issues/285)

The player can report **Wrong location**, **Cannot access**, **Already done**, **Bad estimate** or **Not interested**. The [report commands](../INSTALL.md) capture only fixed categories for the original cue and selected reason. The player reviews the text and decides whether to share it. Corrections belong in linked GitHub Issues. Feedback never changes progress, timing samples, route data or preferences. [#752](https://github.com/felipebarbosa4/whatnow/issues/752)

## 14. Data acquisition and updates

Keep three layers:

1. **Reviewed catalog:** rules, identities, sources, recipes, requirements, rewards and map transitions; versioned outside the game.
2. **Local observations:** character progress, usable routes, inventory, cooldowns, market evidence and preferences.
3. **Derived plan:** decisions, reservations and explanations tied to the first two layers.

Source-check cadence is policy, not a running service. Follow [UPDATE_POLICY.md](../design/UPDATE_POLICY.md): stage changes, compare, review, validate and publish. A future addon receives bundled compatible data; it does not scrape the web while the player logs in. Pack updates preserve local progress. No live LLM, mandatory backend or external paid service is required by the planned v1.

New data must state supported ruleset/build, actual coverage, source date and reuse rights. Sources are chosen by the field being established: an official hotfix for availability, an actual public observation for readiness, a guide for a strategy candidate, and local market evidence for a price. Publication date alone does not settle conflicts.

## 15. Finite first release and honest coverage

The planned v1 is a practical advisor with a bounded verified content pack. Its engine and GUI must handle every supported class, while specialist advice is enabled only where its data is verified.

The first useful vertical slice is: **login → select/resume one verified goal → complete/verify a prerequisite → choose a valid travel leg → confirm the outcome → advance automatically → reload and resume safely**. Include the single-cue UI with internal Next, one bounded route corridor, a verified bind/cooldown observation, a partial flight observation and a material reservation example. All unknown paths must work before expanding content volume.

This slice is an implementation checkpoint, not permission to stop and call the requested project finished. Codex continues through M0–M5 and the release criteria in [AUTONOMOUS_DELIVERY.md](AUTONOMOUS_DELIVERY.md), researching and implementing the remaining scoped domains without a routine approval prompt between milestones.

Before calling a release all-class, publish a coverage matrix by class/role, faction, level band, map region, domain and client build. Test every supported class's context/fallback and at least one applicable goal. Do not claim best-item or best-profession completeness for uncovered profiles.

Full world navigation, every quest, all item effects, a full 1–60 speedrun route, predictive prices, live group-member state and unattended gameplay are not prerequisites for that first useful release. They are either explicit later content work or outside the intended product. No filler activities are generated to hide missing coverage.

## 16. Implementation and completion

Use [CODEX_HANDOFF.md](CODEX_HANDOFF.md) for build order and linked Issues, and [AUTONOMOUS_DELIVERY.md](AUTONOMOUS_DELIVERY.md) for autonomous end-to-end delivery. The initial design was delivered under #15; #21 records this changed interface and delivery contract. Neither documentation delivery closes the implementation features.

Codex proceeds through research, implementation, verification, fixes and packaging until the scoped release gates are met or a concrete external blocker prevents a required check. Keep working on independent deliverables while blocked. Record actual limitations and ask only for indispensable information/access that cannot be obtained through available authorized means. A passing catalog test, simulated UI or isolated pilot does not establish a ready addon.

Success is demonstrated by correct decisions and clear limitations: no wrong-character completion, no invented flight access, no duplicate spending, no falsely ready cooldown, no inappropriate item recommendation and no lost state after a reload. Performance and travel-saving claims require measurement in the supported client and comparison with a defined baseline.
