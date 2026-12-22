# WhatNow: maps, travel and Hearthstone planning

**Planning issue:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15)  
**Related implementation scope:** [#10 navigation](https://github.com/felipebarbosa4/whatnow/issues/10), [#8 client capabilities](https://github.com/felipebarbosa4/whatnow/issues/8), [#5 planning](https://github.com/felipebarbosa4/whatnow/issues/5), [#4 verified catalog](https://github.com/felipebarbosa4/whatnow/issues/4), [#16 character capabilities](https://github.com/felipebarbosa4/whatnow/issues/16), [#19 runtime](https://github.com/felipebarbosa4/whatnow/issues/19)  
**Research date:** 2026-12-08. **Status:** proposed implementation contract, not a functioning navigation system.

This design is original project logic. The author documentation in [TRAVEL_SOURCES.md](TRAVEL_SOURCES.md) informs its presentation patterns and explicit limitations. It does not supply a licensed world route database or prove that an API works on the user's current Forever client. Existing guarantees in [PLANNER_SPEC.md](../design/PLANNER_SPEC.md) still apply.

## 1. What the player should experience

The default HUD gives one direction/current-destination cue and one English benefit or action phrase of at most three words, such as **Take flight**, **Use Hearthstone**, **Board boat** or **Check flight**. Destination identity stays separate from that phrase. If Hearthstone should be saved, guide the next alternative leg and retain the save reason in details. The following step remains in the planner and is available only in an optional view. No second card or automatic explanation panel is part of normal play.

A click opens a route with travel legs, estimated time range, known costs, requirements and alternatives. A route to another continent first points to its local departure point. A destination inside a cave first points to the verified entrance and then to the appropriate interior step. Reaching an inn does not mean the Hearthstone was bound there. Reaching a dungeon does not mean an item was obtained.

A route can be **Verified for this context**, **Estimated**, **Needs verification**, **Blocked**, **Paused**, **In transit**, or **Arrived**. Arrival is a navigation observation; the associated quest, purchase, training or interaction has its own completion predicate.

The product never moves the character, casts a travel ability, selects a flight, changes a bind point, accepts a summon or spends money automatically. A future action button may present an allowed user-triggered action only after its client contract is verified. Advice remains useful without such a button.

## 2. Learn presentation patterns without copying guide content

RestedXP's author documentation separates guide conditions, prerequisites, binding, using a Hearthstone, flying and discovering flight points. WhatNow adopts separate typed tasks for these events. Zygor's manual describes multi-method routes and travel preferences; WhatNow similarly exposes alternatives and a full itinerary. Guidelime's author wiki documents permissive completion in some travel steps; WhatNow requires the intended destination or bind to be confirmed. These are design lessons, not an import of their guides. See [source records T1–T4](TRAVEL_SOURCES.md).

## 3. Four different kinds of map knowledge

| Layer | Meaning | What it cannot establish by itself |
| --- | --- | --- |
| Map identity | Verified ruleset/build, UI map ID, parent/floor, instance or world context | That coordinates from another edition are equivalent |
| Position | A coordinate in its explicitly identified map frame, with evidence and freshness | That a straight line is walkable or safe |
| Topology | Directed connections between entrances, roads, hubs, floors and transports | That this character has unlocked or can currently use a connection |
| Character access | Learned destinations, current fare, usable transport, prerequisites and present location | That every destination absent from a partial observation is locked |

Use the supported mapping library or native conversion only after verifying the installed client and dependency version. HereBeDragons' source illustrates map/instance-aware conversion and unavailable results; that is a technical reference, not a guarantee of Forever coverage. See [T6](TRAVEL_SOURCES.md).

### Coordinate contract

A proposed `MapPoint` record contains `point_id`, `ruleset_id`, `map_id`, `map_frame_revision`, nullable `instance_id` and `floor_id`, normalized `x` and `y`, `coordinate_kind`, `source_ref`, `verified_at`, and evidence status. The names are WhatNow-owned contract names, not WoW API calls. A third dimension is optional only when its coordinate system is established.

World, continent, zone, city, dungeon and floor coordinates remain different frames. A waypoint is accepted only when its coordinate range is valid for that frame. Do not clamp an invalid point to the edge of a map and treat it as repaired. Do not infer yard distance from a percentage coordinate without a verified transformation and compatible world context.

A place name is display text, not identity. Multiple locations can share a translated name. NPC spawn locations, moving NPC areas, dungeon entrances, interior objectives and flight nodes are distinct records. A moving target requires an area or current observation, not a fabricated fixed point.

### Minimum useful topology

The first implementation should use a small, manually reviewed network of hubs, entrances and connectors. It may draw a direction arrow between verified nearby points while labeling that leg as directional guidance. It must not advertise terrain-aware turn-by-turn pathfinding until a verified graph actually supports the route.

Mountains, water, bridges, lifts, caves, closed gates, floors, faction territory and instance entrances create explicit transitions or exclusions. Matching `x/y` on different floors does not mean arrival. Unknown topology can yield **Go to the verified entrance; local route unavailable**, never a line confidently routed through solid terrain.

## 4. Proposed graph records

These are additions to design contracts, not tables already implemented by the current 25-table foundation. A later migration must preserve existing catalog identifiers and runtime history.

| Record | Required information |
| --- | --- |
| Travel node | Stable node ID; kind; `MapPoint`; faction/ruleset/phase scope; access prerequisites; evidence |
| Travel edge | Stable edge ID; directed origin/destination; method; required capabilities; money/items; duration range; wait model; confidence; validity |
| Character transport observation | Character/context; exact observed subject; known/locked/unknown access; observation origin and coverage; observed time and expiry |
| Cooldown observation | Concrete ability/item or verified shared group; availability; normalized remaining duration; clock identity; observation time; source |
| Bind observation | Character; verified bind identity or ambiguous name; map point if established; observation time; invalidation conditions |
| Route proposal | Catalog revision; observation snapshot; ordered typed legs; alternatives; reservations; explanations; uncertainty; return policy |
| Active travel checkpoint | Current leg; expected arrival and preconditions; last confirmed transition; navigation owner; pause causes; invalidation reason |

An edge may depend on a quest, reputation, learned spell, item, currency, current group, phase or facility. Unknown hard requirements prevent its immediate recommendation. The planner can propose the corresponding verification or unlock action if appropriate.

Do not create a reverse edge merely because a forward edge exists. One-way portals, transport routes and restricted exits require independent evidence. A flight available from one origin is not proof of the reverse or of a direct destination from every hub.

## 5. Flight paths: discovered, reachable and usable are separate

For each character and applicable context, represent:

- **Discovery:** known, explicitly locked, or unknown.
- **Connection:** available from this origin, explicitly unavailable, or unknown.
- **Fare:** current observed amount, valid scoped estimate, or unknown.
- **Use:** usable now, temporarily blocked, or unknown.
- **Observation coverage:** which origin/map/network the observation actually covered.

When the player opens a flight master's interface, the future adapter may capture the destinations and connections that the verified public API exposes. It must not invent a global discovery API if the client only reveals part of the network. No record of a destination means **Unknown** unless an authoritative observation explicitly says locked.

Persistent discovery can be retained with character and ruleset scope, while current fares and temporary access need fresher evidence. A changed build or source correction invalidates affected facts. Learning one node does not imply its entire network is unlocked. Another character's discoveries do not establish this character's access unless verified sharing rules apply.

### Flight decision

Compare complete journeys, not just the airborne segment:

`walk to departure + interaction/boarding + flight + walk from arrival + any verified waiting or transfer`

Include current usable fare, gold reserve, destination access, travel preferences and session time. A flight can be slower than walking when the flight master is far away. Conversely, discovering a nearby flight point can be a worthwhile prerequisite for planned future trips; make that future benefit explicit instead of making every undiscovered node mandatory.

**Initial Auto spending policy:** when no explicit budget overrides it, ordinary public flights may be suggested if their fares, liquid gold and existing reservations are readable and verified, and the active plan's total ordinary-flight fares fit within **10% of unreserved liquid gold captured at its initial commit**. This percentage is a configurable product default, not a game fact, an optimality claim or an inferred player preference. Purchases, crafts and profession changes keep their separate policies. All flight interactions remain player actions.

Persist the initial allowance, confirmed spending and remaining allowance with the active plan through replans and reloads; never reset it per leg or route change. Reserve planned fares once. Only observed payment moves a reservation into spent cost; cancellation releases its unused reservation but does not erase money already spent. Check both the remaining allowance and current cash minus other protected reservations before each leg, revalidating when cash falls. Do not count future sales as funding. Unknown fares/funds or an exceeded allowance select a verified non-paying alternative or a short check state, not a mandatory budget wizard. Explicit user budgets and reserves override this default. The detailed fare and allowance explanation stays off the normal HUD.

### Flight allowance lifetime

At initial commit, record a finite goal bundle with an explicit evidence-backed completion predicate and a stable budget-intent identity. The rolling queue and route revisions are windows into that intent; they do not create new budgets. This policy limits spending per finite intent, **not per day or assumed session duration**. Capture the initial unreserved cash before this intent's new reservations. At every commit and before each leg enforce:

`confirmed flight spending + outstanding flight reservations <= initial allowance`

Current affordability is a separate check against observed current cash and other protected/outstanding reservations. Historical spending is already reflected in current cash; never deduct it there again. Do not reserve a current fare twice while checking its own affordability.

Auto may issue a new allowance only after supported completion of the finite intent and adoption of a genuinely new bounded intent. An explicit user budget replacement may change the allowance, but must preserve actual expense history. An empty queue, skip, deferral, cancellation, expired/blocked work, goal/route substitution, login/reload or source revision carries the ledger forward rather than renewing it. Do not shorten/split an intent or generate filler tasks solely to replenish credit. If completion is unknown, retain that uncertainty and offer qualified work within the remaining allowance or a non-paying alternative. Manual completion retains its provenance and cannot be silently manufactured by Auto.

For a standalone Insignia trip, positive ownership of the exact faction item completes that travel intent. Any pending fare still needs its own resolution. A later independent intent may open a fresh allowance with the cumulative expense preserved. An existing quest allowance keeps its own completion rule during an Insignia detour. [Insignia travel completion](https://github.com/felipebarbosa4/whatnow/issues/458)

Choosing **Auto** in Spending restores the saved automatic allowance for the active intent. Older manual caps may lack that baseline. After an explicit return to Auto, the first observation with readable unreserved coin establishes the baseline. The same rule applies when the purse was unreadable at the initial commit. Confirmed expenses and pending fares stay attached to the intent. [Budget-mode recovery](https://github.com/felipebarbosa4/whatnow/issues/449)

If discovery is unknown, offer **Check flight** at a verified nearby node or a known alternative; details explain the flight-master interaction. Do not route halfway across the map based on a guessed connection. A plan that relies on a connection is rechecked at its departure interface.

With the flight map closed, a recent confirmed paid trip can guide the player
to its departure. Both exact nodes need current discovery evidence in the
player's map and destination map. Between recorded choices, compare the sum
of the straight-line distances to the departure and from the landing. An
explicit unavailable result from the last checked origin withdraws that
remembered connection within its scope. The current flight map supplies
the offer and fare.

A reviewed directed connection can guide a departure check on a character
with no previous trip. A wider approach needs current readable departure
and landing nodes and discovery along the connection. With a finite play
window or uncertain intermediate discovery, the check stays within the
local range. A reviewed boarding zone can be the first destination for a
boat or zeppelin journey. The open flight map confirms the offer, and the
existing time, fare and return gates govern the flight recommendation.

During a flight, keep **In transit** and the expected destination. A failure, early exit, unexpected arrival or manual change invalidates the next-leg assumptions. Starting any flight is not sufficient evidence of arriving at the requested node.

## 6. Hearthstone identity and cooldown

Treat the Hearthstone as a constrained travel resource tied to a destination. A recommendation needs:

1. Confirmed access to the relevant usable item or ability.
2. A known intended bind destination, not merely an ambiguous localized string.
3. A readable readiness/cooldown state, or an explicit unknown state.
4. Current restrictions and an appropriate safe use context.
5. A route from the bind destination to the next required objective.
6. An evaluation of later trips that might need the same resource.

Do not assume a fixed cooldown duration from Vanilla, another Classic flavor or an old guide. Read the actual applicable state through a verified adapter. Modifiers, charges, temporary disablement and shared cooldowns are applied only when verified. Two travel items share a cooldown only if the catalog or client evidence establishes that relationship.

### Clock discipline

The adapter returns normalized remaining time plus the clock and context used to derive it. The planner does not mix session-monotonic values with wall-clock timestamps. A local monotonic value from one login cannot be reused after another login as if it were an absolute deadline.

A persisted snapshot can say **Last observed: on cooldown**, but a fresh read is required before promoting **Use now**. A countdown may be shown from a valid snapshot in the same confirmed clock domain; after reload, clock reset or unavailable reads, resynchronize. If a runtime API applies a rate modifier or uses a duration object, normalize according to its verified semantics; do not guess arithmetic from field names.

For future legs, calculate forecast availability from the observed remaining time and each candidate itinerary's elapsed time. Mark it **Expected ready on arrival**, then recheck when that leg becomes current. A forecast is never an observation that the cooldown has already ended.

### Bind discipline

A stored home name is insufficient if it cannot be resolved uniquely. The interface should ask for a small confirmation, such as **Confirm your Hearthstone destination**, rather than silently mapping a familiar name to the wrong place.

Rebinding is a distinct proposed interaction with an innkeeper. Explain the future route benefit and impact on the existing plan. Do not mark it complete merely on entering the inn, talking to an innkeeper or casting Hearthstone. Require the expected new bind observation or explicit scoped confirmation. A bind change invalidates all pending Hearthstone legs that used the old bind.

Successful activation is also distinct from successful arrival. An interrupted cast or teleport that fails leaves travel incomplete. Preserve cooldown observations separately if they changed. Unexpected destination arrival prompts a route correction, not automatic completion of a remotely located objective.

When a successful player cast reaches an independently matched destination but the item cooldown has yet to appear, retain that landing for at most three seconds. Check after one second and at the deadline, or earlier on a game update. The original cast window still applies. Movement, a changed point or bind, another cast or another world transition invalidates that pending observation. Only a cooldown that began between the cast start and that first landing can confirm the delayed case. Count any wait through confirmation in the observed duration. [#881](https://github.com/felipebarbosa4/whatnow/issues/881)

## 7. When to use Hearthstone and when to keep it

The planner compares complete candidate itineraries with and without consuming the resource. It evaluates a bounded lookahead containing the next committed steps and the chosen return destination. It does not claim a globally optimal route over every possible future activity.

The decision order is:

1. Enforce context, safety/access rules, player transport preferences, session deadline and resource reserves.
2. Preserve required group rendezvous, pending hand-ins and material dependencies.
3. Compare total estimated travel/wait cost through the relevant horizon.
4. Include the opportunity cost of making the resource unavailable later.
5. Prefer the existing valid route when differences are smaller than uncertainty or the configured switching threshold.
6. Show the reason, estimate range and a manual alternative.

A cooldown becoming ready does not by itself justify using it. Saving it forever also defeats its purpose. If the planned horizon has no plausible later use and the present use materially reduces travel, recommend using it. If future plans are unknown, explain that the comparison covers the current session rather than claiming an optimal all-day decision.

When a verified Feralas hand-in and the chosen bind finish are on opposite reviewed shores, a matching observed Hearthstone return can count as a later leg. Classify the hand-in from its own coordinates. Two ready hand-ins can share an arrival when the verified landing is within the arrival range of both. Travel, the current cooldown and applicable deadlines still have separate checks. [#679](https://github.com/felipebarbosa4/whatnow/issues/679)

For a single ready quest in a timed solo session without a requested finish, Auto checks the expected arrival point after a measured flight, Hearthstone trip or tram ride and any measured final walk. If three compatible ready-to-reward observations remain fresh on arrival, include the hand-in allowance once. The combined time must end before both the session boundary and any applicable reset. With insufficient evidence, only the travel estimate is available. Arrival never confirms a reward. [#693](https://github.com/felipebarbosa4/whatnow/issues/693)

A timed quest can lose the initial comparison while Hearthstone is cooling down. Keep the winning task and use the existing refresh timer to reconsider the other trip at cooldown expiry. Round the remaining cooldown up for the fit check. The wait, measured return and any measured final walk or work allowance must finish before the play and reset deadlines. Check sample freshness at the point of use. Never reserve the return or spend a fare on a forecast. Read the item, bind, character position and quest again when the timer fires. [#1241](https://github.com/felipebarbosa4/whatnow/issues/1241)

The synthetic build 71346 replay compares a local hand-in with a daily trip and with an attunement pickup. On .523 the next checks were 143 and 360 seconds away for a 20-second cooldown. The regression checks a changed bind, expiring samples, arrival exactly at reset, a saved return, pause, delayed readiness and a second cooldown reading. Native follow-up on build 71542 is tracked in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

| Situation | Result |
| --- | --- |
| Ready, correct bind, saves a meaningful amount over the entire plan | **Use Hearthstone** |
| Saves a little now but removes a substantially better return later | **Keep Hearthstone for the return** |
| On cooldown, short useful local task available | Offer that task while preserving the later travel check; avoid forcing idle waiting |
| Cooldown ready before a future departure | Forecast the option; recheck before use |
| Bind unknown or ambiguous | **Confirm bind location**; retain a known travel alternative |
| Current bind leads away from required goals | Reject this travel edge for the current route |
| Group remains elsewhere or rendezvous would be missed | Preserve group plan unless the player changes it |
| Player disabled Hearthstone use | Exclude it from recommendations without forgetting its state |
| Player reserved it for another purpose | Treat the reservation as a constraint; offer an explicit release choice |
| No reliable alternate route or timing | Show uncertainty; do not promise a saving |
| Combat or another temporary restriction | Suspend the use instruction; do not cast or repeatedly prompt |

### Synthetic example: save it

All times below are invented acceptance-fixture values, not Forever cooldowns or measured routes. The verified fixture bind is hub H, the current place is S, and the plan must visit H, complete work at F, then finish at H. Assume the resource is ready; activation plus loading costs 0.5 minutes; this fixture's cooldown becomes ready 40 minutes after that activation completes. Walking S→H costs 6 minutes, H→F and F→H each cost 14 minutes, and work at F costs 10 minutes.

- **Use now:** 0.5 to H + 14 to F + 10 working = 24.5 minutes at F. The next readiness is at minute 40.5, so waiting 16 minutes is slower than walking back for 14. Total: **38.5 minutes**.
- **Save for return:** 6 to H + 14 to F + 10 working + 0.5 to H = **30.5 minutes**.
- Saving the resource shortens the entire fixture plan by **8 minutes**, although using it immediately would save **5.5 minutes** on the first leg.

The default cue guides the next alternative leg. Details can say **Save Hearthstone** and explain the later return using the synthetic comparison. Production values need current observations and an estimated range.

### Synthetic example: use it

A separate fixture ends at the existing bind H with no further committed trip. Walking takes 12 minutes and the available Hearthstone takes 0.5 minutes. With no conflicting reservation, deadline or group requirement, using it saves **11.5 minutes** within that fixture horizon. The decision is **Use Hearthstone**; it does not assume the same saving in the game.

## 8. Every class uses a capability model

The travel engine must not contain a blanket rule such as “all Mages can teleport here” or “all Druids have this form.” A class is one input. Actual capabilities depend on learned ability, current level, specialization/talent requirements, destination knowledge, charges/cooldown, reagents, equipment, resource, form, location and client restrictions.

A ruleset-scoped capability record can represent teleport, return, portal access, movement form, mount access, swim capability or a temporary movement effect. Only observed or verified available capabilities create usable edges. An unknown/new class uses ordinary confirmed travel and setup verification; it does not crash or borrow another class's travel spell.

A portal offered by another player is a contingent opportunity, not a permanently available edge. A summon needs explicit group conditions and availability evidence; do not assume another player will supply it. Player messages, requests, tips and acceptance remain manual.

A transport with a verified failure or misfire outcome needs an outcome/risk model and a recovery alternative. It must not be ranked as guaranteed arrival merely because its nominal destination is attractive. Unknown failure rates cannot support a precise expected-cost calculation.

Mount ownership, riding permission, indoor restrictions and current usability remain independent. Do not assume a faster mount or movement buff is active from a class name. Current movement samples can improve estimates, but standing still must not cause infinite arrival estimates; separate transient speed from a valid expected travel mode. Optional profession transport requires the exact learned recipe/device and its costs/restrictions.

## 9. Boats, zeppelins, portals, lifts and instances

Each method has a typed departure and arrival. A cross-continent route should show the verified dock, platform or portal entrance first. Where a transport has multiple platforms, its specific node matters.

A boat or lift may require waiting. Use a wait range only when its bounds are supported by an applicable schedule, a current observation or recorded measurements, and disclose their uncertainty and source. If no such evidence exists, waiting remains **Unknown**: do not invent bounds or a precise countdown, and do not claim that the trip fits the session budget. A schedule from another server, old patch or different route is not evidence for this departure. Seeing a vehicle nearby does not prove the player boarded it.

Instance access includes the appropriate entrance, phase, attunement/key and any group requirement. Entering an instance does not necessarily preserve world coordinates. Re-read the location context on transition. A destination is not reachable merely because its floor map exists.

Death is an interruption state, not a free teleport method. The initial product does not recommend intentional death skips. A later user-selected mode would require separate rules, risk policy and validation; ordinary corpse recovery must not consume a normal activity's completion evidence.

## 10. Join travel to the session plan

Travel is evaluated together with activity choice. A marginal upgrade far away may be less useful this session than two nearby unlocks and a material objective. Cluster compatible errands around a hub when prerequisite order and time windows permit it.

Possible bundles include trainer, vendor, repairs, bank access, profession facility, quest hand-ins, flight discovery and binding. Proximity does not make an unnecessary purchase or training mandatory. Compare the actual service and user goal; preserve a minimum gold reserve and required return fare.

Bag capacity and access affect the route. A full bag can create a service stop, but WhatNow must not decide that a reserved quest/crafting item should be sold. A bank snapshot does not prove its materials are usable from a remote field. Mail, auction posting, collection and a sale are separate events and location requirements.

In optional session settings, allow **Finish near my bind**, **Finish near the next dungeon**, **No return constraint**, or a chosen verified hub. An unset preference is not an inferred user commitment; default Auto uses a bounded rolling route and preserves the verified current bind and explicit reservations. Missing session duration cannot support a session-fit promise. Unknown future destinations remain unknown. Group travel should keep one shared rendezvous target and account for each member's independently confirmed capabilities only if those members consent to supply that information; the initial solo planner must not infer other players' flight maps.

## 11. Routing algorithm and performance contract

Start with deterministic routing over the reviewed finite graph. Do not attempt terrain reconstruction or navigation-mesh generation from screen pixels. A compact verified corridor graph is enough for the first useful route.

The search state must include more than the node when transitions consume resources: location, elapsed planning time, relevant cooldown availability, remaining money/items, bind context and required itinerary progress. Two paths arriving at the same node are not interchangeable if one has consumed Hearthstone or the return fare.

Use bounded candidate generation and keep nondominated alternatives where one is faster but another preserves a needed resource. Static nonnegative edges can use ordinary shortest-path techniques. Waiting schedules, cooldown resources and prerequisite state require time/resource-aware expansion rather than blindly running the static algorithm on nominal durations. Set an explicit computation budget and return a valid conservative alternative or **Route unavailable** when it is exceeded. Never label an approximation “the optimal route.”

The first implementation can compare a small explicit set: walking/ground route, usable taxi connection, valid Hearthstone branch, and verified class transport. Expand boat/portal paths through the same contract once their data is validated. Cache by catalog revision, origin/context, destination, access snapshot and relevant availability; invalidate only affected results.

Document estimates as ranges with their source. Do not substitute zero for unknown flight/wait/loading time. A risk preference may exclude known hazardous legs; it cannot claim a road is safe without supporting evidence. Unknown risk remains visible.

## 12. Replanning and arrival verification

Recompute after a material event: bind change, transport discovery, cooldown update affecting a planned leg, movement to another map, manual detour beyond the corridor, confirmed completion, unexpected arrival, group change, money/resource change, session deadline change or catalog correction.

Ordinary movement updates the bearing of an active same-frame approach with a position sample every 0.4 seconds while moving. Quest, budget and route decisions still use the event-driven planner. Entering or leaving the arrival range of a local goal revalidates the action. A movement stop, unsafe state, other navigation owner or lost approach ends sampling. Validate timing and responsiveness in the target client.

For a nearby point on another outdoor zone map, the client can project the destination into the player's current map. Require matching world instances, valid in-map coordinates and agreement with the original world position when converted back. Use the existing 250-yard local approach range after checking the applicable transport choices. Crossing that range or switching maps revalidates the bearing. Follow local paths, and keep travel estimates and objective completion tied to their own evidence. [Build-pinned map conversion API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L359)

The leg state machine is:

```mermaid
stateDiagram-v2
    [*] --> Proposed
    Proposed --> NeedsVerification: Required evidence missing
    NeedsVerification --> Proposed: Evidence refreshed
    Proposed --> Ready: Preconditions satisfied
    Ready --> InTransit: Departure observed
    InTransit --> Arrived: Expected arrival confirmed
    InTransit --> Invalidated: Unexpected transition
    Ready --> Invalidated: Requirement changed
    Invalidated --> Proposed: Replan
    Arrived --> [*]
```

Pause is an independent set of causes, such as user pause and combat suspension. A state diagram transition must not erase a separate user pause. The next current leg is selected only while no blocking pause cause remains.

Use spatial proximity only for arrival at a matching map/floor/context with a task-appropriate threshold. When a named destination can be reached by an alternate method, permit arrival through valid location evidence instead of demanding that the original travel method occurred. Keep the original-method completion history distinct.

## 13. Navigation ownership and external addons

The initial UI may provide its own limited directional cue or an optional provider adapter. TomTom's author page documents waypoints and an arrow; its listed Forever package is a useful integration candidate, not a tested WhatNow dependency. See [T5](TRAVEL_SOURCES.md).

Keep one active navigation owner. If another guide is driving the arrow, suppress competing WhatNow guidance and expose **Follow WhatNow** or **Keep current guide** only through deliberate details/settings. Never clear every waypoint or mutate another addon's progress. Track handles only for WhatNow-owned points and remove only those handles. If provider access is unavailable, retain a concise neutral cue such as **Route unavailable** and put the copyable destination and explanation in deliberately opened details. When a feasible verified alternative exists, Auto may use it without changing explicit player goals or taking another guide's navigation ownership. All default benefit/action labels follow the three-word limit; Next, comparisons and diagnostic explanations stay off the default HUD.

A future guide bridge may receive a destination or a user-approved itinerary through a verified public contract. It must not parse private licensed guide data, bypass access controls or assume undocumented addon internals are stable. Phase/version mismatch disables the bridge while leaving the core planner usable.

## 14. Data upkeep and local observations

World nodes, graph edges, coordinates and access rules live in reviewed versioned catalog packs. Character discoveries, cooldowns, current binding, current money and travel history remain local character observations. Never publish them in the shared source repository.

A source update changes only the affected nodes/edges/rules. Revalidate dependent routes and explain invalidation. Preserve progress and old evidence for audit. User reports of a wrong floor, inaccessible connector or changed flight become Issues linked to exact catalog and client versions.

Actual travel duration measurements may refine local estimates. Record mode, origin/destination, sample count, observation conditions and interruption flags. An interrupted trip must not become the normal estimate. Do not upload travel traces automatically. Catalog publication uses the review/rollback process in [UPDATE_POLICY.md](../design/UPDATE_POLICY.md); no polling service exists yet.

## 15. Travel acceptance fixtures

These cases are a required design/test contract, **not tests already implemented or passed**. They supplement the existing 31 planner scenarios. Each future executable fixture must declare synthetic versus source-verified input.

| ID | Scenario | Expected result |
| --- | --- | --- |
| TR-01 | Same percentage point, different map frames | No direct distance or arrival assertion |
| TR-02 | Same horizontal point, wrong floor | Route through the verified connector; no false arrival |
| TR-03 | Mountain or closed gate blocks a direct line | Use a verified corridor or disclose route unavailability |
| TR-04 | Destination coordinates missing | Text/verification step; no fabricated arrow |
| TR-05 | Partial taxi observation omits a destination | Access remains unknown, not locked |
| TR-06 | Node discovered but no connection from this origin | Do not offer an unsupported direct flight |
| TR-07 | Flight is available but exceeds gold reserve | Offer a feasible alternative or defer |
| TR-08 | Walking including endpoints beats a flight | Prefer walking under matching preferences |
| TR-09 | Hearthstone ready with a wrong or ambiguous bind | Withhold use and verify the bind |
| TR-10 | Current cooldown unreadable | No ready claim or invented countdown |
| TR-11 | Session clock changed after reload | Discard derived monotonic deadline and resynchronize |
| TR-12 | Use-now and save-return synthetic example | Choose 30.5-minute save itinerary over 38.5-minute use-now itinerary |
| TR-13 | Final trip synthetic example | Choose 0.5-minute Hearthstone over 12-minute walking, absent other constraints |
| TR-14 | Cooldown forecast expires during prior task | Mark future readiness estimated; recheck before recommending use |
| TR-15 | Bind changes while a route is active | Invalidate only affected return legs; recompute |
| TR-16 | Hearthstone cast interrupted | Travel stays incomplete; respect any actual cooldown change |
| TR-17 | Player lands at an unexpected flight node | Re-read origin and rebuild remaining legs |
| TR-18 | Unverified shared cooldown relationship | No shared-resource inference; affected option needs verification |
| TR-19 | Class exists but travel ability not learned | Use normal feasible transport, not class-name shortcuts |
| TR-20 | Another player could theoretically portal/summon | Do not include it as guaranteed access |
| TR-21 | Boat schedule and applicable wait measurements unavailable | Waiting remains unknown; no fabricated range/countdown or proven session fit. An evidence-backed range may be used only with provenance and uncertainty |
| TR-22 | Wrong platform or instance entrance | No destination completion until expected context is confirmed |
| TR-23 | Manual pause followed by combat and flight arrival | User pause persists; facts may update without advancing UI |
| TR-24 | External guide owns navigation | Do not replace its arrow or clear its waypoints without selection |
| TR-25 | Same node reached with different cooldown/resource state | Keep distinct feasible search labels where future choices differ |
| TR-26 | Return fare or deadline becomes infeasible | Explain the new constraint and propose a valid smaller plan |
| TR-27 | Destination reached by another valid method | Accept location arrival; do not fabricate original-method usage |
| TR-28 | Graph update retracts a connector | Stop recommending it and preserve history |
| TR-29 | Search budget exceeded or graph disconnected | Return bounded fallback or unavailable state; no fake optimal path |
| TR-30 | Item/capability absent on an unfamiliar class | Generic planner remains usable with explicit capability gaps |

## 16. Later implementation sequence

1. Establish the public-client capability report and map/cooldown/flight observation fixtures under #8.
2. Add reviewed typed nodes, edges and transport evidence under #4/#10, with a migration rather than ad hoc schema edits.
3. Implement a deterministic offline route model and TR fixtures through #5/#10 before attaching it to the client.
4. Integrate the limited user-driven navigation presentation and ownership rules; validate compact UI and pause behavior under #3.
5. Perform supervised live validation of a finite route set for each supported travel capability. Record build, data revision and actual outcomes under #11.
6. Expand graph coverage only through reviewed data updates under #9. Do not equate more nodes with proven route quality.

These are dependency contracts for the finite first route, not a requirement to finish every catalog record before testing anything. A small reviewed corridor and the observations it needs can satisfy the first slice while broader coverage remains open.

The current delivery ends at this specification. API selection, runtime module creation, world coverage and in-game verification remain future Codex work governed by the linked Issues and explicit implementation authorization.
