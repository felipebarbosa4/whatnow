# WhatNow — Recommendation systems

**Status:** implementation specification, not implemented behavior. **Language:** English. **Research reviewed:** 2026-12-08. **Tracking:** [design handoff #15](https://github.com/felipebarbosa4/whatnow/issues/15), [all-class profiles #16](https://github.com/felipebarbosa4/whatnow/issues/16), [gear/acquisition #17](https://github.com/felipebarbosa4/whatnow/issues/17), [quest/unlocks #18](https://github.com/felipebarbosa4/whatnow/issues/18), [planner #5](https://github.com/felipebarbosa4/whatnow/issues/5), [professions/economy #6](https://github.com/felipebarbosa4/whatnow/issues/6), [catalog #4](https://github.com/felipebarbosa4/whatnow/issues/4), [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11).

This document extends, rather than replaces, [PLANNER_SPEC.md](../design/PLANNER_SPEC.md). It defines what future Codex implementation must decide, what inputs it needs, and what it must say when evidence is missing. Names below are proposed application contracts, not claims that similarly named WoW APIs exist. The current catalog, GUI fixture and schema checks do not implement these systems.

## 1. Product promise and definition of “best”

The planner should answer **“What is the next worthwhile action for this character, this goal and this session?”** It must also offer alternatives: a cheap upgrade, a shorter route, a solo option, or a plan that keeps an existing profession.

A recommendation is contextual. There is no single best profession, item, quest or farm for every player. Eligibility, current equipment, role, available time, accessible resources, market evidence, group preference and risk tolerance change the answer. A best-in-slot list is a reference for one profile and content scope; it is not proof that its first item is the best purchase today.

The initial supported class roster comes from the official Forever class matrix; it names Druid, Hunter, Mage, Paladin, Priest, Rogue, Shaman, Warlock and Warrior. Store this roster in a versioned ruleset pack rather than embedding a permanent nine-class assumption in the planner. Source: [REC-S01](RECOMMENDATION_SOURCES.md#rec-s01--official-class-roster).

“Supports every class” requires all supported classes to use the same core progression, quest, profession, currency, travel and history machinery. Class-specific extras use validated capability profiles. An incomplete specialized profile must fall back to useful class-independent planning and disclose its gap, rather than pretending to know optimized equipment weights.

## 2. Character, build, role and goals are different inputs

### Identity and context contract

| Input | Meaning and evidence rule |
| --- | --- |
| Ruleset identity | Game edition/flavour, client build, content revision, region and realm scope; no inference from computer timezone. |
| Character identity | Stable local identity, faction, race and level; names are display data, not primary keys. |
| Class | Current publicly readable class identity or a user-confirmed value. Never infer it from an equipped item. |
| Build | Learned talents, active configuration, learned abilities/ranks and completeness of the observation. Preserve hybrid builds. |
| Active role | The player's intended role for this activity: solo, damage, tank, healer, support, PvP or another verified role. It is not automatically the tree with the most points. |
| Loadout | Current equipment plus explicitly saved target/off-role sets. Ownership, equipability and current equipment are distinct. |
| Capabilities | Verified usable travel, gathering, crafting, survival and access abilities, each with prerequisites and current availability. |
| Progress | Quest states, access flags, reputations, currency, profession skills, recipes, Legacy selections and cooldowns, only where supported. |
| Session | Goal order, available time, solo/group status, return destination, spending ceiling, reserve, accessibility preferences and risk tolerance. |
| Observation quality | Value, origin, character/context, observed time, freshness, coverage and readable/unknown/hidden/stale/partial state. |

Automatic recognition may propose a profile but must expose its basis. For example, `Detected class: Priest; build information incomplete; active role: Healing (chosen)` is legitimate. `Holy healer confirmed` from a class label alone is not. A saved role preference survives a login but does not overwrite a newly observed build; disagreement prompts a small review, not a silent respec recommendation.

Changes to class data, active build, equipment, profession, faction, group role or content version invalidate only dependent recommendations. Existing completion history is preserved. A user-selected future build may drive a separate preparation plan; it cannot authorize a current-only action that requires talents the character has not learned.

### Required class coverage matrix

The following are **profile test dimensions**, not assertions that every listed capability is currently available in Forever. Each candidate capability needs the current ruleset's evidence and the character's learned/usable state. No combat rotation is part of WhatNow.

| Class | Profile dimensions to test | Planning consequence when verified |
| --- | --- | --- |
| Druid | Different forms and role loadouts; class quests; learned movement/utility | Evaluate the chosen role's equipment separately; use only available form/travel benefits; do not treat all forms as equivalent. |
| Hunter | Ranged/melee/pet-dependent builds; pet training/access needs | Maintain independent weapon and pet goals; pet capability does not prove safe solo access to an elite farm. |
| Mage | Spell profile, resource recovery, learned travel destinations | Include verified teleport alternatives and their costs; do not require a purchased consumable when an available equivalent already meets the task. |
| Paladin | Role-specific sets, class unlocks and verified movement/access options | Compare tank, healing or damage goals in the selected context; prioritize only relevant class chains. |
| Priest | Healing/damage profiles, resource needs, class-specific content | Avoid substituting damage weights into a healing purchase; evaluate dual-role ownership explicitly. |
| Rogue | Weapon requirements, learned access/utility and solo constraints | Gate any utility-dependent farm on the actual capability and risk; do not assume stealth makes a route safe. |
| Shaman | Different weapon/spell/healing profiles, utility and travel choices | Respect current build and learned utility; do not charge for a requirement that a verified available capability satisfies. |
| Warlock | Build, pet/utility dependencies, class chains and resources | Model a summon or group-dependent utility only with its actual requirements; class alone does not create a free route edge. |
| Warrior | Damage/tank loadouts, weapon requirements and access readiness | Preserve role-specific weapon/defensive choices; evaluate sustain and downtime as observed farm constraints. |

Unknown or newly added classes receive a neutral fallback: applicable quests, observed profession goals, gold reserve planning, verified travel and manual equipment goals. Show `Specialized gear advice unavailable for this profile`. A data-pack update, not a hard-coded class switch throughout the program, adds specialized support.

### Onboarding and reconfiguration

At the supported level cap, introduce the guide and confirm the character's default focus and content scope once. Start with Auto and Both for a new character. Keep further choices in optional controls:

1. Primary goal and optional secondary goal for endgame work such as gear, professions, gold, unlocks, reputation or PvP.
2. Current role and optional target role if the inferred build does not establish them.
3. Session length, group preference and whether a return trip is required.
4. Gold reserve and spending ceiling; current professions are kept by default.
5. Optional risk and effort preference; optional excluded activities.

Do not ask every question every login. A player may choose `Plan with what is known`; verification cards then replace only the actions blocked by missing information. No account data, old screenshot or guide sample fills an unknown character field.

## 3. Shared recommendation contract

Every subsystem produces candidates through one interface. These are conceptual fields for later implementation:

- `candidate_id`, concrete `activity_instance_id`, subject bindings and catalog revision.
- `kind`: verification, preparation, acquisition, quest, profession, farm, service, travel or other explicitly defined activity.
- `goal_contributions`: goal identifiers, result types and units. A reputation value and a gold value are never directly added without an explicit player policy.
- `requirements`: evaluated true/false/unknown predicates and evidence references.
- `costs`: money, consumables, materials, currency, time range, group requirements and relevant opportunity costs.
- `outcomes`: guaranteed versus possible rewards, completion predicates, exclusivity and expected uncertainty.
- `destination`: verified travel subject or no destination; route quality and travel estimate are supplied by the travel planner.
- `reasons`, `blocking_reasons`, `alternatives`, `confidence`, `source_refs` and expiry/invalidation conditions.
- `player_decision_required`: purchase, profession switch, costly training, reward choice, abandon/delete or other consequential action.

The default HUD communicates the direction/current destination and one English action or benefit phrase of at most three words, such as `Gather materials` or `Check reward`. Keep the reason, requirements, alternatives, source revision and uncertainty in deliberately opened details. The following longer English examples are detail-view copy only; never show them on the default HUD:

- `Keep your current professions — changing now exceeds your setup budget.`
- `Quest upgrade available — no purchase needed; verify the chain first.`
- `Farm materials nearby — market value is unknown; quantities remain useful.`
- `Review this reward — your healing and damage sets prefer different options.`
- `Return to town — remaining bag space cannot support the planned collection.`

### Decision order

1. Reject an incompatible ruleset, wrong character context, known access failure or retired activity.
2. Separate unresolved requirements into bounded verification steps. Unknown is never promoted to eligible.
3. Apply hard budgets, reserve, user exclusions, role, accessibility, group and risk constraints.
4. Expand prerequisites and compute the complete acquisition route, including travel and preparation.
5. Compare nondominated alternatives: an option that is no better on any relevant measure and worse on at least one can be deprioritized.
6. Rank remaining choices by explicit player goals, or by the recorded conservative Auto system policy when none are selected. Preserve uncertainty about unchosen role, budget and session length. Keep the decisive tradeoff in on-demand detail.
7. Commit only a short current/next queue with reservations. Keep longer plans inspectable without pretending future availability is already confirmed.

Do not blend uncertain inputs into an impressive-looking universal score. If optional estimates or weights are later added, label them as versioned design policy, expose assumptions and run sensitivity checks. A small uncertain estimated improvement cannot justify an expensive profession replacement by itself.

### Auto priorities on Forever build 71346

Auto compares the activities it can verify for the current character. Active play and deliberate commitments stay protected. The planner can favor an approaching reset on a ready reward, measured work that fits the play window, or a tangible improvement from carried gear. It filters candidates against the selected PvE/PvP scope. It ranks a check with no usable action behind eligible work and keeps such checks out of the automatic follow-up. For an ordinary quest or an attunement that requires travel, a place name alone provides no usable route. A verified marker, an already active encounter or a live interaction can provide the next action. These rules apply across quest chains. Questie exposes objective and quest-giver markers. Attune exposes the next chain stage and its location. WhatNow uses the same action-and-place principle in its single-cue flow. [Questie](https://github.com/Questie/Questie) · [Attune](https://www.curseforge.com/wow/addons/attune)

For a covered PvE dungeon or raid, actual party, entrance and access evidence define what the character can do now. PvP uses current queue, invitation or match evidence and the applicable reward. Blizzard documents Honor and Rank Points as distinct rewards and the Forever raid launch lists encounter-specific group requirements. Recent official changes affect class abilities and encounters, so a static class tier list cannot establish today's activity priority. [PvP progression](https://worldofwarcraft.blizzard.com/en-us/news/24303316) · [Raid launch and group sizes](https://worldofwarcraft.blizzard.com/en-gb/news/24320506/world-of-warcraft-forever-raids-go-live-december-9) · [Forever update notes](https://worldofwarcraft.blizzard.com/en-us/news/24315281)

For two otherwise comparable safe carried upgrades, Auto can prefer a verified stat gain that fits the dominant committed talent group. The user-selected gear role takes precedence. Here a role is a limited gear comparison profile. Live group role, required access, enchantments, set bonuses, item effects and protected gear have their own checks. Use the following mappings only after the client confirms a single dominant group with build-scoped IDs. The neutral cases continue to use the other available item evidence. [Forever talent group data, build 71346](https://wago.tools/db2/TraitNodeGroupDisplayInfo/csv?build=1.60.1.71346)

For a neutral profile, Auto can break a tie between two already eligible
bag reviews for the same occupied armor slot and exact worn variant.
All three pieces must report the same known stat fields. The chosen
piece must improve at least one value without losing another. This
comparison cannot qualify an item for PvP, reorder a trip or estimate
combat performance. [#1227](https://github.com/felipebarbosa4/whatnow/issues/1227)

| Class | Comparison for a verified dominant tree | Forever class overview |
| --- | --- | --- |
| Druid | Balance caster, Restoration healer, Feral neutral | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24301515) |
| Hunter | Marksmanship ranged, Beast Mastery and Survival neutral | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24301515) |
| Mage | Arcane, Fire and Frost caster | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24302097/world-of-warcraft-forever-class-deep-dives-mage-and-shaman) |
| Paladin | Protection tank, Retribution melee, Holy neutral | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24302099) |
| Priest | Holy healer, Shadow caster, Discipline neutral | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24301514) |
| Rogue | Assassination, Combat and Subtlety melee | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24310968) |
| Shaman | Elemental caster, Enhancement melee, Restoration healer | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24302097/world-of-warcraft-forever-class-deep-dives-mage-and-shaman) |
| Warlock | Affliction, Demonology and Destruction caster | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24310968) |
| Warrior | Arms and Fury melee, Protection tank | [Blizzard](https://worldofwarcraft.blizzard.com/en-us/news/24301514) |

## 4. Professions: keep, improve, complement or switch

### Supported profession model

The official starter/camping material describes two primary professions and three secondary professions for the documented ruleset. Treat those as sourced, versioned constraints, not constants that silently carry into another edition. Secondary profession goals should not be evaluated as consuming a primary slot. See [REC-S02](RECOMMENDATION_SOURCES.md#rec-s02--official-profession-model).

The engine needs profession identity, learned rank/skill, applicable cap, specialization, known recipes, discoverable recipes, training requirements, recipe source/access, materials, tools, facilities, yields, skill-up uncertainty, cooldown and reuse restrictions. Unknown cap or recipe state blocks only dependent claims.

Compare **four decision types**:

| Decision | Trigger | What must be compared |
| --- | --- | --- |
| Keep | Current setup already serves the goals or alternatives are uncertain | Useful known recipes, training left, complementary routes, current access and retained flexibility. |
| Improve | A bounded next rank/recipe unlock has worthwhile benefit | Skill path, trainer and recipe access, material cost, expected craft count range and resulting benefit. |
| Complement | A primary slot is actually free, or a secondary profession is missing | Goal fit, overlap with ordinary activities, acquisition burden and foreseeable use. |
| Switch | The player explicitly wants a comparison that could replace a profession | Incremental future benefit against retraining, lost recipe access, specialization changes, travel, materials, time and reversal difficulty. |

Historical spending is not a debt that a profession must earn back. For a keep/switch decision, compare **future marginal costs and benefits**. Nevertheless, current valuable recipes and hard-to-recover access are real assets that can be lost and reacquired at a future cost. Keep those separate from irrecoverable past spending. Do not double-count them.

### Goal-dependent recommendation dimensions

- **Short-session gold:** available gathering/crafting opportunities, travel overhead, local buyers, storage and cash needed now.
- **PvE or PvP preparation:** verified consumables, profession-restricted equipment/utility, role and encounter needs, and the player's intended participation.
- **Self-sufficiency:** recipes that reduce repeated shopping or support the player's preferred activity; compare input cost rather than treating self-made goods as free.
- **Crafting business:** accessible profitable recipes, capital tied in stock, turnover, price competition and seller effort. Demand must be evidenced.
- **Casual exploration:** convenient collection along existing routes, flexible session exit and low maintenance.
- **Legacy/account progression:** verified account earning rules and this character's selected perks, kept separate from profession skill or another character's accessible inventory. The official Legacy article documents account points and character-specific allocation; actual selections still need observation. See [REC-S03](RECOMMENDATION_SOURCES.md#rec-s03--official-legacy-system).

Offer a compact comparison such as `Best fit for your current goal`, `Cheaper to start` and `Keep your investment`. Names are appropriate only after the relevant data pack is verified. Do not ship a universal “Hunter = profession X” mapping or a promise that one pair always earns the most gold.

### Recipe and skill-path planning

Represent crafting and acquisition as an **AND/OR dependency graph**:

- A recipe requires all compulsory materials, skill, tool/facility and access predicates.
- Each material may have alternative sources: current accessible stock, vendor, market, direct gathering, another craft or a user-confirmed transfer.
- Quantities and output yields are separate fields. Treat uncertain yields and skill gains as ranges or unknowns.
- A bounded craft batch is proposed, then observed progress determines the next batch. Never assume every craft gives one skill point.
- A recipe A observation cannot authorize recipe B, even if both produce the same item family.
- Cooldown scope may belong to a recipe or a verified shared group; it is independent from daily reset until proven otherwise.
- Facilities and profession-specific camp utility are explicit, current requirements. Being in a zone with a camp once does not prove a usable facility is present now.
- Materials are reserved once for the selected queue; speculative outputs are not treated as present inventory.
- Vendor stock, recipe stock, market listings and bank accessibility are rechecked at the action boundary.

The path planner should compare buy/farm/craft alternatives at each dependency, then reassess shared inputs. It must not recommend a circular chain, duplicate one stack across two goals, or fund an immediate purchase with an uncertain future sale.

### Worked example: profession switching

**Synthetic fixture only; these numbers are not game prices or earnings forecasts.** Suppose a keep option has no setup expense. A switch has a verified hypothetical future setup cost of 80 gold plus 120 minutes of retraining. The player values planning time at a chosen 10 gold/hour for comparison, so setup-equivalent cost is `80 + (120 / 60 × 10) = 100 gold`. A hypothetical incremental net earning advantage of 8 gold/hour would recover that cost after `100 / 8 = 12.5 productive hours`, **if** that advantage persists.

If the intended horizon is five productive hours, the illustrative benefit is `5 × 8 = 40 gold`, below the 100-gold setup-equivalent cost. Prefer keeping the current setup for that horizon. If sale demand or output rates are unknown, do not calculate a break-even time at all: show the known setup costs and request a sample or a player choice. Never require a player to adopt a monetary value for their leisure time; without it, keep gold and time as separate dimensions.

## 5. Equipment and upgrades

### Three separate questions

1. **Can this character use it?** Level, class/race restrictions, proficiency, slot, unique/equipped rules, profession/reputation, expansion/content availability and other source-supported requirements.
2. **Is it useful for the selected role/loadout?** Compare the current full loadout and the appropriate verified model, not a generic item-level rule.
3. **Is acquiring it worthwhile now?** Compare access, travel, currency/gold, group time, likely replacement horizon and alternatives.

A desirable item that cannot be acquired in the current session is a long-term goal, not automatically Current step.

### Required item records

Store item identity and variant, equip slot, requirements, bind/trade rules, source references, stats and effects with their current scope; acquisition sources and costs; unique/set relationships; consumable/enchant interactions; loadout ownership; and evidence for any model weights. Item names are not stable keys. The same display name cannot collapse different variants or acquisition requirements.

A profile may use a verified stat model with supported caps/breakpoints and explicit assumptions. Do not reuse Retail values, Vanilla caps, another patch's proc behavior or a spec's weights merely because the spell names match. Hybrid builds can use a player-selected model or qualitative comparison until a supported model exists.

The comparison must consider full-loadout interactions where modeled:

- Two-handed versus main-hand/off-hand configurations.
- Replacing one of two equivalent slots, uniqueness and equip conflicts.
- Set thresholds lost or gained.
- Required hit/defense/resource constraints where the current ruleset and model establish them.
- Enchants, weapon requirements and usable effects.
- Different PvE/PvP and tank/healing/damage goals.

A profile score improvement is **not a DPS/healing/survival percentage**. Complex procs or unmodeled bonuses stay explicit. When a credible model is absent, show facts, eligibility and acquisition choices with `Performance comparison unavailable`; retain manually selected item goals.

### Acquisition alternatives

Generate pathways through quest rewards, vendors/currencies, crafting, reputation, dungeon/raid loot, PvP, market or other verified sources. Each path includes its full prerequisites and alternatives. A chain or dungeon can contribute to several goals, but its reward must not be counted twice in the same score or budget.

Use separate labels:

- `Guaranteed reward if completed` when the reward and choice are verified.
- `Possible drop` when acquisition depends on loot.
- `Affordable option` when complete current costs fit budget/reserve.
- `Target upgrade` for a selected long-term objective.
- `Guide recommendation` with profile/source date when importing editorial advice as a reference.

Do not promise a drop after a specific number of runs. If a validated probability model is ever used, assumptions about independent trials, eligibility, loot distribution and sample uncertainty must be visible. The initial implementation should use qualitative uncertainty and available run opportunities rather than misleading precision.

A dungeon's boss completion, currency eligibility, loot eligibility and item ownership are different state predicates. Current official hotfixes demonstrate that loot/access rules can change; profile data must be invalidated narrowly after relevant changes. See [REC-S04](RECOMMENDATION_SOURCES.md#rec-s04--official-hotfixes).

### Reward and disposal protection

Never auto-select a quest reward, equip an item, sell, disenchant, destroy or spend currency. When a reward is relevant to different chosen loadouts, show both options and their acquisition alternatives. Protect saved/off-role sets, unknown quest items, reserved materials, unreadable bind rules and player favorites from disposal suggestions.

Do not recommend the highest vendor-value quest reward unless relevant upgrade and future-goal checks are resolved. Receiving a reward is not the same as equipping it, and looting an item is not the same as selling it.

### Worked example: accessible upgrade versus expensive target

**Synthetic fixture only.** A verified hypothetical quest path takes 25–40 minutes and has a useful selectable item with no purchase cost. A hypothetical market alternative costs 120 gold; the player has 150 gold and reserves 50 gold. The market option would leave `150 − 120 = 30 gold`, below the 50-gold reserve, so it is blocked even if its profile score is higher. If the session is 30 minutes, the quest is not guaranteed to fit because its estimated upper range is 40 minutes. Offer a bounded first step or a different short activity. Do not collapse either condition into “best item, buy now.”

## 6. Quests, unlocks and progress

### Quest lifecycle

Use separate states for `unknown`, `unavailable`, `available`, `accepted`, `objectives_in_progress`, `objectives_complete`, `ready_to_turn_in`, `turned_in`, `failed`, and `expired` where the supported client can establish them. State names are product contracts, not API constants. Lack of a quest in the current log does not prove it has never been completed.

A map arrival, NPC interaction, objective credit, quest completion and chosen reward are separate checkpoints. Objective tracking must preserve exact quest/variant/objective identity, quantities, collection possession and credit rules. A shared party objective may need different completion evidence from a solo objective; membership alone does not establish credit.

### Dependency and exclusivity model

- Support compulsory prerequisites, alternative prerequisites, breadcrumbs, mutually exclusive quests, faction/class variants and access items.
- A breadcrumb already skipped by normal play should not force restarting a completed chain when the ruleset supports a direct entry.
- Separate account unlock claims from this character's completion and item possession.
- Expand only the dependency subgraph relevant to selected goals; reject required cycles and explain incomplete graph data.
- Model item-start quests, escort/event phases, timed objectives, group requirements, reputation and required dialogue stages when verified.
- Recurring quests require the active variant and occurrence identity; do not predict a weekly rotation from a small observed list.
- A previously completed access chain with a missing key/item should generate a recovery check, not reset the entire history.

### Route grouping

Batch nearby compatible objectives, pickups and turn-ins to reduce unnecessary travel. Include class/profession prerequisites that unlock the route, but do not insert unrelated errands only because they are nearby. A quest route is one candidate acquisition/progression path; it does not override the player's time, budget, group or risk choices.

Inspect the future path before choosing an apparently efficient local quest. A small detour can be worthwhile when it unlocks a chosen dungeon, gathers a reserved material, discovers a useful flight route or prevents a second visit. A task can also be omitted if its reward is superseded by a near-complete higher-priority goal. Use the travel engine's verified route, not straight-line distance alone.

RestedXP's author documentation provides useful design patterns for conditionally visible steps, class/race filters, objective states and dependencies. Its Forever changelog also shows why quest capacity, current access and class-specific routing need scope-aware updates. WhatNow adopts these concepts through its own contracts; it does not copy paid guide routes or activate the documented automation. See [REC-S05](RECOMMENDATION_SOURCES.md#rec-s05--restedxp-custom-guide-model) and [REC-S06](RECOMMENDATION_SOURCES.md#rec-s06--restedxp-forever-changelog).

### Full log and interruptions

Quest capacity is ruleset data, not a hard-coded Classic constant. When the log is full, suggest reviewing low-priority unrelated quests with their chain/reward implications. Never automatically abandon or delete quest items. A player's refusal to abandon must produce a different plan or an honest blocked state.

Respect failed escorts, timed events, logout, death, queue invitations, manual route changes and activity completed outside WhatNow. Completion evidence updates the corresponding instance; mere passage of time does not. Avoid repeated instructions to visit the same NPC when the observation remains inaccessible: present the exact verification need once and allow deferral.

At the level cap, qualify quest rewards and unlocks from the supported ruleset and current character evidence. An unfinished earlier quest can advance a verified endgame goal.

## 7. Gold and farming

### Four amounts that must not be merged

| Amount | Meaning |
| --- | --- |
| Cash now | Money actually available to this character, with scope and freshness. |
| Realized proceeds | Confirmed sale or vendor receipts, with gross/net basis and already included selling costs recorded. Acquisition and activity costs remain separately attributed. |
| Unsold inventory value | Estimated disposal alternatives for items still owned; not spendable cash. |
| Projected activity yield | A scenario derived from sample rates, plausible prices and costs; not a guarantee. |

TSM's own price-source documentation distinguishes market listings from sale-accounting data and explains that quotes can be delayed. WhatNow must preserve the source's semantics instead of renaming a listing statistic “what this will sell for.” See [REC-S07](RECOMMENDATION_SOURCES.md#rec-s07--tsm-price-semantics). TSM announced Forever support, but a working WhatNow provider/API adapter remains unverified and optional. See [REC-S08](RECOMMENDATION_SOURCES.md#rec-s08--tsm-forever-support-announcement).

### Farm eligibility and measurement

A farm candidate requires verified location/access, item sources, gathering skill/tool where relevant, enemy/environment risks, role/build suitability, group restrictions, recurrence/instance limits and storage capacity. Consider current bag space, repairs, consumables, reagents and required return route. Do not infer safe mass pulling from class identity or an old player's demonstration.

Prefer measured character-specific samples when the player opts to record a session. Record activity and route version, start/stop, active time, travel, pauses, kills/nodes when readable, actual loot, costs, deaths and sample conditions. Keep sessions local. A manually entered result is marked manual. One unusually good sample does not establish a stable rate.

Samples must separate competing explanations: changed build, path, server population, event, profession rank, item price, loot luck and player technique. A player-reported crowded area is an observation with time/context; absence of nearby visible players does not prove there is no competition elsewhere. Spawn locations are candidates, not promises of currently available mobs or nodes.

Gold Details keeps an observed result from a run shorter than 60 seconds and
explains the comparison minimum. Two recent comparable solo runs can show
the local range even when another site has insufficient evidence. The range
uses active farming time and includes zero yield when observed. Any vendor
estimate applies to the unreserved gains recorded in those runs. Future drops
and proceeds vary. [Farm sampling #560](https://github.com/felipebarbosa4/whatnow/issues/560)

Pause ends a manual farm measurement and saves the result when the closing
data is readable. Resume restores guidance. Start a new measurement to
include any later changes in stock and purse. [Farm pause #562](https://github.com/felipebarbosa4/whatnow/issues/562)

### Economic comparison

Normalize each input before comparing activities. A quote/accounting record must state whether its amount is **gross sale revenue** or **net sale proceeds**, which selling costs it already includes, the quantity, currency, market scope and time horizon. Preserve a stable transaction/cost identity and an allocation reference so the same charge cannot enter two categories.

- **Gross market revenue** is sale quantity multiplied by gross sale price for the chosen realized or projected scenario. An asking-price listing is not evidence that this revenue will occur.
- **Market selling costs** include the applicable sale commission and other verified selling charges, plus attributable forfeited deposits when not already included. Each is deducted once.
- **Normalized market net** is gross market revenue minus those selling costs. If a provider already supplies net proceeds, start from that amount and subtract only verified costs explicitly excluded by its definition. Never charge the included commission or lost deposit again. An unknown gross/net basis cannot support confident net comparison.
- **Refundable deposits** are a liquidity lock while outstanding, not a permanent expense. A returned deposit is release of existing money, not profit. A forfeited deposit becomes an expense once. Forecast refunds remain unavailable cash until their timing and receipt are established.
- **Incremental cash outlays** are nonoverlapping future payments for materials/consumables/reagents, repairs, transport and other activity costs. Exclude selling costs already used to normalize market proceeds. A purchased consumable's price must not also appear as a second generic “consumables” charge.

For a fully scoped hypothetical activity, keep two views:

`projected cash surplus at settlement = cash drops + vendor cash receipts + normalized market net − incremental cash outlays`

`projected economic surplus = cash drops + vendor cash receipts + normalized market net − attributable resource and service costs`

The economic view assigns **one valuation basis per consumed resource**. An already-owned input can carry a foregone-use or sale opportunity cost despite no new cash payment. For a newly purchased input, use its acquisition cost or an explicitly chosen alternative opportunity-cost valuation; do not add both for the same consumption. Activity fees, repairs and transport are likewise allocated once. Historical spending is not deducted again from current liquid cash. Time may be presented separately or valued only under an explicit player-selected comparison policy.

Neither projected surplus is money available now. Cash-flow feasibility also accounts for payment timing and outstanding deposits; future sale receipts or deposit returns cannot finance an immediate purchase. If one output can be vendored, sold or retained for crafting, choose one disposition for that scenario and do not count all three.

`projected economic surplus per hour = projected economic surplus / total committed hours`

Use a separate label for a cash-surplus rate. The denominator includes travel and routine liquidation/service overhead when comparing complete options. If only active-farming time is known, label the rate `Active farming sample` and do not compare it directly with a door-to-door route. A farming timer pauses or ends explicitly; AFK time and user breaks must not secretly inflate or deflate the chosen metric.

For projected sales, keep expected sale quantity, realized price evidence, market scope, fee basis, sale horizon and confidence explicit. A region-wide sale-rate statistic is not automatically the probability this character's auction sells within one hour. Do not multiply arbitrary listing value by a provider sale rate without a validated interpretation. Missing fees, price, gross/net semantics or liquidity makes confident profit ranking unavailable; quantity-based material planning remains useful.

Ready profession skill crafts rank by the observed skill tier and usable
inputs. Auctionator's cached estimates remain in the optional comparison.
Their original market is unconfirmed, so those estimates cannot promote a
weaker ready craft. The explicit recipe choice remains available.
[Ready craft priority #576](https://github.com/felipebarbosa4/whatnow/issues/576)

For ordinary learned recipes that need materials, Auto ranks the eligible
options by observed skill tier, then cast time and stable identity. An outlay
estimate over the budget prompts a price check for the same recipe. The
player can review estimated outlays and sale spreads in Details or choose
another recipe. Current stock, spending and checkout checks still apply.
Mining smelting uses its explicit material budget and live profession
eligibility.
[Advisory craft shopping #588](https://github.com/felipebarbosa4/whatnow/issues/588)

For an automatic paid change between measured sources of the same material,
compare the upper local vendor estimate with the lower remote vendor estimate
over the same remaining play window. The remote calculation deducts the
current fare and allows for the measured time to reach the farm. It must
improve the local estimate by at least one copper, or improve on zero when the
local estimate is negative. The estimates include observed wallet changes
and unreserved stock gained in the samples. Unverified return costs, supplies
from stock and auction proceeds and fees remain outside this comparison. The
current fare still needs available coin and a valid allowance. Without the
inputs for comparison, Details retains the source and fare information.

A timed switch to a measured farm with no fare also uses that comparison
when both vendor outcomes are available. Travel still consumes the measured
part of the window. Quantity-based checks remain available with missing
vendor estimates, and the player's explicit travel choice remains in force.
[Free travel time #578](https://github.com/felipebarbosa4/whatnow/issues/578)

When both a ready Hearthstone and an affordable live flight qualify for the
same measured farm, use the route with the higher conservative vendor
outcome in the remaining window. A tie favors the fare-free option. An
expired timing can change the comparison even when it belonged to the route
that lost. [Measured route choice #581](https://github.com/felipebarbosa4/whatnow/issues/581)

Gold can preview one farm settlement from a readable seller invoice and the
most recent comparable sample of that material. The player explicitly links
the invoice to the sample and enters outlays the sample did not already
record. Cash surplus applies at collection. Economic surplus also deducts the
value of the already-owned supplies consumed. A recovered deposit returns
existing coin, and measured units outside the chosen sale are excluded from
proceeds. The preview is limited to the current invoice and stays outside
automatic rankings and spending. [Farm settlement #574](https://github.com/felipebarbosa4/whatnow/issues/574)

### Cash reserves and safe alternatives

Reserve player-selected gold for repairs, required travel, training and planned purchases before a recommended spend. Currency reservations and money reservations use separate units. A forecast sale cannot finance an immediate action; a bank/alt balance does not count as accessible funds without a verified transfer path.

For a cash-now goal, prefer predictable eligible quest/vendor outcomes over an uncertain premium auction when the player chooses liquidity over upside. For a material goal, acquiring the needed material may be more useful than maximizing sale value. Do not switch between those goals without explaining the tradeoff.

Stop or offer a change when the player reaches the target, fills bags, loses required access, exceeds the chosen risk or reaches the time/return boundary. Offer another location or another activity when competition is reported. Do not make every reset an obligation or continually extend a session to chase an estimated drop.

### Worked example: listing value is not profit

**Synthetic fixture only; quantities, prices and costs are invented test inputs.** A 45-minute complete loop produces 20 hypothetical units. A fresh-looking auction listing asks 3 gold/unit, so gross listing value is `20 × 3 = 60 gold`; that alone is not earnings.

If a separately justified scenario assumes that 12 units can actually sell in the chosen horizon at 2.5 gold each, gross market revenue is `12 × 2.5 = 30 gold`. A hypothetical 5% sale commission is `30 × 0.05 = 1.5 gold`, so normalized market net is `30 − 1.5 = 28.5 gold`. If a provider already reports those 28.5 gold as net of that commission, do not subtract the 1.5 gold again. With 8 gold of distinct incremental loop/consumable outlays, projected cash surplus at settlement is `28.5 − 8 = 20.5 gold`. Dividing by 0.75 hours gives a projected cash-surplus rate of about `27.3 gold/hour` for that scenario. The economic-surplus result is the same only under this fixture's additional assumption that those 8 gold already represent the complete resource/service valuation; no extra already-owned inputs are consumed. Eight output units remain unsold and are not counted again as cash. Listing/deposit losses are assumed zero only in this explicitly defined fixture; if unknown in live data, they remain unknown.

Without evidence supporting those sold units, price and fee assumptions, WhatNow must display `20 units collected; sale value unknown` instead of the calculated rate. No source in this plan establishes a real Forever gold/hour benchmark.

## 8. Other routine systems and cross-domain decisions

### Character services

Include repair, bag-space review, training, supplies, bank visits, mailbox collection and vendor errands only when relevant and supported. Mail money is not collected cash until observed. Unknown inventory should open a review, not a “sell all junk” action. Service stops may be batched with travel to chosen goals.

### Reputation, currencies, dungeons, raids and PvP

Tie each goal to specific rewards or player preference. Confirm relevant unlocks, group/access status and occurrence identity. Show preparation tasks while a group is unavailable and maintain a solo fallback. A ready group can change the plan after the player accepts the destination; the planner does not automatically join, message or reserve other people's time.

Reputation advice should explain the intended reward and the estimated effort uncertainty. Currency cap, per-boss eligibility and vendor stock are separate data. PvP recommendations respect the player's chosen participation, role and risk; no forced PvP detour for a nominal gear score improvement.

The publisher's level-60 guide describes several overlapping endgame goals and budget alternatives. That supports offering a portfolio of routes rather than a single mandatory checklist. Its preferences remain editorial and require current game evidence before individual actions become executable. See [REC-S09](RECOMMENDATION_SOURCES.md#rec-s09--mobalytics-level-60-priorities).

### Collections and exploration

Allow manual item/location/achievement goals with the same identity, access and evidence gates. A collector's chosen objective can outrank an efficiency goal, but cannot bypass unknown access or teleport availability. Excluded zones, accessibility settings and a preference for familiar routes are valid planner inputs, not mistakes to optimize away.

### Alternate characters and account benefits

The first implementation works for the currently loaded character without a cloud account. Optional alt snapshots are explicitly last-observed and are never treated as live bags, current flight access or immediate funds. Shared account rewards require verified sharing semantics and current eligibility. The product must remain useful for a player with only one character.

## 9. Interactions with travel and session planning

The recommendation engine asks the [travel planner](TRAVEL_AND_MAPS.md) for feasible alternatives, including complete travel cost, cooldown implications, return options and evidence quality. It does not choose a farm from Euclidean distance and then bolt on a Hearthstone afterward.

Examples of required decisions:

- A nearby profession material can be collected on the existing quest route without consuming another goal's reserved time or materials.
- A useful dungeon can advance a selected gear goal, access chain and currency objective in one eligible run; compare the whole route, not three duplicate task rewards.
- A city purchase may be deferred until a planned training/repair visit instead of spending the return cooldown immediately.
- A destination with an unlearned or unknown flight path is not assigned the known-path travel time.
- A cheap recipe may be expensive after its access chain, required facility and travel are included.
- A quest upgrade may make a planned market purchase obsolete; release its reservation only after the new acquisition or deliberate plan change is confirmed.

Returning to town, using a cooldown or selecting an alternative remains player-driven. During combat, suspend routine presentation and defer consequential UI changes. No combat rotation, healing, interrupt or enemy-control logic is added by this document.

## 10. Source and update responsibilities

The official/news, curated-data and editorial review cadence remains in [UPDATE_POLICY.md](../design/UPDATE_POLICY.md). Apply field-level invalidation:

| Change | Reevaluate |
| --- | --- |
| Class/talent/effect change | Affected capabilities, gear models and farm feasibility; preserve unrelated quest history. |
| Item/stat/drop/vendor change | Item variants, acquisition paths, gear comparisons and cost reservations. |
| Quest requirement/reward/availability change | Relevant dependency subgraph and current plans. |
| Profession recipe/cap/cooldown change | Skill paths, material reservations and profit scenarios using it. |
| Market update | Scope-matched quote-dependent comparisons; do not reprice confirmed historical cash. |
| Character build/equipment/profession change | Dependent recommendations, not the entire catalog. |
| Goal/session/group change | Current viable checkpoint and future queue; preserve manual pause and real completion. |

Do not overwrite a verified fact with an author's preference. Do not erase a user-observed result because a guide omits it. Conflicts retain both evidence records and block only the affected confident claim. External services, source watchers and automatic catalog downloading are not running in this phase.

## 11. Acceptance scenarios for implementation

These are required test specifications, **not completed tests**. All values in fixtures are explicitly synthetic unless a checked source or approved in-client diagnostic supplies them. Existing database regressions remain necessary but do not satisfy these engine/UI scenarios by themselves.

| ID | Scenario | Required outcome |
| --- | --- | --- |
| REC-01 | Each supported class has the same valid neutral quest/profession goal | Core plan works without a Hunter-specific branch or a specialized gear pack. |
| REC-02 | A new class is unknown to the specialized profile registry | Neutral planning remains available; unsupported gear optimization is disclosed. |
| REC-03 | Talent data is partial or a build is hybrid | No false confirmed specialization; role selection/fallback remains possible. |
| REC-04 | Chosen healing role conflicts with detected damage build | Explain the conflict and distinguish current capabilities from future-build preparation. |
| REC-05 | Spec/loadout changes during a plan | Dependent advice updates; completion history and unrelated reservations remain intact. |
| REC-06 | Profession slots or cap are unknown | Do not propose an eligible slot-consuming learn action or a fabricated skill target. |
| REC-07 | The player already owns rare recipes | Switching comparison includes future loss/reacquisition consequences, without treating past spending as recoverable money. |
| REC-08 | No market data exists | Useful material/quest plans remain; no most-profitable or gold/hour claim appears. |
| REC-09 | Craft yield and skill gains are uncertain | Propose a bounded batch; observe the result before committing further inputs. |
| REC-10 | Two selected goals need the same material stack | One reservation ledger prevents double spending. |
| REC-11 | A material is only in a stale bank/alt snapshot | Display last observed stock; do not authorize an immediate craft. |
| REC-12 | A cheap recipe needs an inaccessible facility | Include the facility prerequisite or block the action. |
| REC-13 | A recipe cooldown is unknown or shared scope is unverified | No readiness prediction based on a guessed daily reset. |
| REC-14 | An owned ingredient has market value, or a purchased input is also assigned an opportunity value | Keep cash and economic views separate; use one resource valuation per consumption, never acquisition cost plus opportunity cost for the same input. |
| REC-15 | Item model lacks an effect or breakpoint | Show partial/unknown comparison rather than invented performance gain. |
| REC-16 | An offhand upgrade conflicts with a two-handed weapon | Compare a valid full loadout, not an impossible set of slots. |
| REC-17 | A single replacement breaks a valued set threshold | Include the modeled loss or explicitly withhold an exact ranking. |
| REC-18 | Higher-scored gear breaks the gold reserve | Offer a feasible alternative or defer; no budget bypass. |
| REC-19 | One quest reward helps damage and another helps healing | Present the choice in both selected loadouts; do not auto-select. |
| REC-20 | Dungeon cleared but target item not received | Dungeon history updates; acquisition goal remains open. |
| REC-21 | Guide suggests a farm retracted by a newer applicable hotfix | Reject that action and preserve the correction/source trace. |
| REC-22 | A quest is absent from the log with history unreadable | Completion and never-accepted state both remain unresolved. |
| REC-23 | Objectives complete but reward not turned in | Route to the verified turn-in; do not mark the acquisition complete. |
| REC-24 | Breadcrumb skipped but direct prerequisite is satisfied | Use the supported entry; do not force repeating a completed chain. |
| REC-25 | Full quest log and player refuses abandonment | Preserve the log and produce a feasible alternative or blocked state. |
| REC-26 | Timed/escort objective fails | Preserve failure evidence, recalculate restart/access conditions and do not claim success. |
| REC-27 | Group member completed an objective without this character's credit | Do not inherit completion from party membership alone. |
| REC-28 | Player reaches the supported level cap mid-session | Present the first-use welcome when safe and start planning after the player confirms preferences. |
| REC-29 | One loot item has several disposal alternatives and providers report different gross/net bases | Count one disposition; equivalent gross and net providers produce the same result after every sale fee, forfeited deposit and activity cost is allocated exactly once. Refundable deposits affect liquidity, not profit. |
| REC-30 | Market listing value is high but sales evidence is absent | Keep inventory and cash separate; profitability remains unknown. |
| REC-31 | Regional sale-rate statistic lacks a time/quantity interpretation | Do not treat it as this player's per-auction sale probability. |
| REC-32 | Farm sample omits travel or includes a lucky rare drop | Label scope and uncertainty; do not advertise stable door-to-door earnings. |
| REC-33 | Prices belong to another market or are stale | Exclude from confident local cost/profit ranking. |
| REC-34 | User reports crowding, bags fill, or risk rises | Offer a bounded alternative/service stop; avoid infinite farm extension. |
| REC-35 | Several goals share one dungeon run | Consolidate the run while keeping independent completion/reward evidence. |
| REC-36 | Predicted sale would fund an immediate purchase | Purchase stays blocked until funds are observed or another verified funding path exists. |
| REC-37 | Return trip or training cost consumes the remaining reserve | Replan before committing to the farm/upgrade. |
| REC-38 | Optional daily conflicts with a preferred long-term objective | Honor the player's priorities; daily status alone does not override them. |
| REC-39 | Manual completion conflicts with reliable later evidence | Preserve the audit trail and request review; do not silently invent reconciliation. |
| REC-40 | No relevant feasible action exists | Explain the missing constraint and allow finish/pause, without filler chores. |

## 12. Finite delivery slices

This is implementation sequencing, not a second issue backlog; the linked GitHub Issues hold live status and acceptance ownership.

1. **Neutral all-class core:** character/context contract, conservative Auto defaults with optional explicit goals, verified quest/service tasks, explicit unknowns and current/next continuity behind one minimal current cue.
2. **Profession/material planning:** existing professions first, bounded skill/recipe paths, reservation ledger and buy/farm alternatives without requiring market data.
3. **Gear acquisition:** manual item goals plus verified usability/acquisition paths; add each class/role performance model only after its own evidence and fixtures exist.
4. **Measured economy:** local samples, market-provider capability checks, cash/inventory distinction and conservative complete-route comparisons.
5. **Broader content profiles:** additional verified class/role options, advanced group/Legacy/reputation goals and optional provider integrations.

A release can claim universal core support while clearly identifying which specialized profiles are validated. It cannot claim optimized coverage for every class simply because all class names appear in a dropdown. The Codex handoff must make these acceptance distinctions explicit.
