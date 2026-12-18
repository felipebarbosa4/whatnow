# Forever 1.60.1 (71346) source and runtime evidence

### Progress at a shared quest stop

Reviewed 2026-12-14 for [#729](https://github.com/felipebarbosa4/whatnow/issues/729).
The build-specific [quest log API](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L451)
can return no objectives. Its [objective structure](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1512)
supplies text, type, completion and fulfilled and required counts. Auto uses the existing
objective scan. For the ordinary solo comparison, require one incomplete monster row,
consistent counters and identical descriptions after removing a matching count.
Keep native text in Details only. If a supported visible counter conflicts with the
numeric fields, withhold the comparison. Neither a map arrival nor a count is a receipt.
The packaged nine-class scenario uses synthetic inputs. Check the native word order,
the short cue and separate receipts in-game under [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

### Current-map quest markers

Reviewed 2026-12-14 for [#724](https://github.com/felipebarbosa4/whatnow/issues/724).
The [quest API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L254)
accepts a quest ID and map ID for `GetNextWaypointForMap`. The
[map provider](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedMapDataProviders/QuestDataProvider.lua#L135)
uses this as a waypoint for a tracked quest. Neither establishes the final NPC or a completion time.

Auto uses a local bearing only when the primary query returns no waypoint,
the current map has no in-progress pin for the quest and a safe solo check
is available outdoors. With a timed session, a walk requires five minutes
left and at most 250 yards. These are planner limits. At the marker, check
the quest again. Never award progress from coordinates. Verify the cue,
the redacted diagnostic and the actual hand-in separately on the live
client under [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

### Auto refresh cost

Alpha.354 keeps fresh numeric counts and descriptions from the current scan.
It parses text when the planner compares matching objectives or the selected
step needs its cue or Details. The result lasts only for that candidate.
The replay replaces a readable description with a restricted one, then a
different description and count. [#718](https://github.com/felipebarbosa4/whatnow/issues/718)

Run `python tests/benchmark_auto.py --objectives <alpha.353.zip> <alpha.354.zip>`
with the trusted packages. The additional workload uses 34 monster objectives
behind a ready hand-in in the 30-minute Hunter simulation. On 2026-12-14,
four median batches per package in A B B A B A A B order gave the following results.

| Package | Median refresh (ms) | Batch medians (ms) | Heap growth per refresh (KiB) |
| --- | ---: | --- | ---: |
| A · alpha.353 | 3.832 | 3.714, 3.942, 4.391, 3.722 | 230.93 |
| B · alpha.354 | 3.347 | 3.466, 3.402, 3.292, 3.157 | 223.70 |

Both runs retained the hand-in cue, 34 waypoint reads and 34 objective reads per
refresh. Heap growth was measured with garbage collection suspended during each
batch. The simulation does not establish client frame time or retained memory.

Alpha.349 reads each quest's [waypoint](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L237)
and [turn-in readiness](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1113)
on every log scan. Confirmed names and positive dimensions are shared only within
that scan by map ID. A fresh point holds each quest's coordinates. Single-result
reads keep the protected call and secret-value filter. Ranking uses each eligible
step's tier once the current plan has its final deadlines and travel evidence.
The packaged replay changes the map and ready reward, withholds a restricted
size and readiness, then restores usable data across two maps.

For [#718](https://github.com/felipebarbosa4/whatnow/issues/718), run
`python tests/benchmark_auto.py <trusted-previous.zip> <trusted-candidate.zip>`
with the Lua 5.1 replay dependencies. The synthetic Hunter selects 30 minutes
with 34 quests on one map. The benchmark verifies the same hand-in cue and
34 waypoint reads. Each batch times 20 refreshes with collection suspended
and measures temporary Lua heap growth. These local Windows results use the
median of seven batches after warmup.

| Package | Map names | Map sizes | Time per refresh | Heap growth per refresh |
| --- | ---: | ---: | ---: | ---: |
| alpha.348 | 34 | 36 | 4.087 ms | 208.41 KiB |
| alpha.349 | 1 | 3 | 2.544 ms | 207.99 KiB |

Timing depends on host load. The map totals include the rest of character capture.
The [signed-in alpha.347 measurement](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7703881575)
has a different workload and memory scope. Use a fresh in-game sample to assess
the effect on the client.

### Paired equipment comparisons

Alpha.273 gives a retained-item check when the item link is readable and
its one-item category is unclear. A confirmed empty companion slot or
disjoint category keeps the comparison available. The replay covers
restricted reads, known matching and different categories, recovery
through the item identity API, and a retained off-hand setup.
[Issue #528](https://github.com/felipebarbosa4/whatnow/issues/528)

Alpha.272 keeps a candidate's one-item-category checks on that comparison.
An unrelated usable ring can still appear for its own eligible slot when
both rings are in carried bags. The packaged replay reverses their bag
order, opens the limited ring's deliberate comparison, and removes the
ordinary ring to confirm the restricted setup stays out of Auto.
[Issue #526](https://github.com/felipebarbosa4/whatnow/issues/526)

### Timed flight landing evidence

Alpha.271 uses flight observations for a timed recommendation only when they
match the ordered node pair and the current landing's map frame and position.
For an onward leg in a paired itinerary, the discovered landing supplies that
point. The current offer still supplies the fare before travel. A saved ride
without matching landing coordinates can help identify an untimed connection to
check. It does not contribute to the time range or a forecast fare. The
packaged replay covers the mismatched gathering route, missing coordinates, and
the later leg of a paired itinerary. [Issue #524](https://github.com/felipebarbosa4/whatnow/issues/524) ·
[Build 71346 taxi map declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua#L10)

### Profession pattern purchase offers

Pack `.146` adds 26 coin-priced learning items at 12 reviewed suppliers for
Alchemy, Blacksmithing, Cooking, Enchanting, Engineering and Tailoring. Thirteen
of the items bind when picked up and enter the review through their vendor.
The extractor matches each item to its learning effect, profession, skill band
and fixed tradable output in the build-71346 tables. Supplier locations and
factions are tied to the pinned NPC spawns and UI map assignments. Base prices
are estimates until the shop opens. The replay checks both faction sellers for
Fire Protection Potion and the separate vendor and auction choices for Wizard
Oil. Other sources need their own evidence for currency, reputation or
specialization. [Supplier examples](https://foreverdb.net/item/6049-fire-protection-potion) ·
[Enchanting inventory](https://foreverdb.net/npc/15419-kania) ·
[Pinned base prices and bindings](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) ·
[Issue #397](https://github.com/felipebarbosa4/whatnow/issues/397)

Alpha.235 reads the visible shop for exact reviewed Leatherworking pattern
routes and the reviewed vendor options in the recipe comparison. A single
matching item link establishes a coin quote when stock and terms are readable.
The comparison refreshes from that quote and the current purchase limits.
Explicit zero stock has its own cue. An absent or ambiguous listing has an
unknown price while the shop is open. The same route separates arriving,
observing a pattern in the bags and confirming learning. The packaged replay
uses synthetic price and stock changes. Signed-in stock and affordability
remain part of [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Native merchant declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MerchantFrameDocumentation.lua) ·
[Issue #463](https://github.com/felipebarbosa4/whatnow/issues/463)

### NPC approach and nearby highlight

Alpha.248 remembers a native nameplate removal until the unit token is
added again. A movement update or a deferred lookup cannot restore the
marker on a frame that is still being recycled. Ambient nameplate events
share a single deferred scan, and an unchanged match keeps its existing
anchor. The packaged replay includes a sparse plate list, delayed setup,
token reuse, visibility, restricted and duplicate matches, pause, and the
one-yard NPC approach. The arrow and actual interaction remain separate.
Live placement remains in QA. [Nameplate lifecycle #479](https://github.com/felipebarbosa4/whatnow/issues/479) ·
[Native removal and creation](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_NamePlates/Blizzard_NamePlates.lua#L154-L165)

Pack `.145` associates the 65 departure nodes in the scoped ordinary-flight
network with flight-master creature IDs and local points. For 61 nodes, the
single flight-master spawn of the right faction was matched to the native
taxi node within 12 yards. The build's area assignments put each spawn and
taxi node in the same world coordinate system. The remaining four use the
published Riverglades and Hyjal flight-master names, IDs and locations, all
checked against the pinned taxi nodes. [Forever NPC spawns](https://github.com/Questie/QuestieDB/blob/cfa65cc5606b00f8f407e8b70feede901771b7b5/data/Forever/foreverNpcDB.lua) ·
[Flight master guide](https://www.wowhead.com/forever/guide/flight-points-zeppelins-and-ships) ·
[Taxi nodes](https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71346) ·
[Map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346)

The local approach only uses the mapped NPC when the current taxi node ID,
faction and UI map agree and the two points are within 15 yards. The replay
checks Alliance, Horde and neutral NPCs, nameplate matching and the fallback
to the native map point when locations disagree. The flight menu still supplies
the current connection and price. Exact nameplate placement and the last yard
need a signed-in check. [NPC approach](https://github.com/felipebarbosa4/whatnow/issues/442) ·
[Flight network](https://github.com/felipebarbosa4/whatnow/issues/314)

Pack `.144` carries the reviewed creature IDs and map points for Leonard Porter,
Werg Thickblade and Jase Farlane into both the Leatherworking milestone and the
chosen pattern purchase route. Choosing the Cooking vendor reuses Dirge
Quikcleave's existing identity. Arrival shows the stock check. Receiving the
pattern in the bags is a separate observation. The points come from matching
the [Forever NPC rows](https://github.com/Questie/QuestieDB/blob/cfa65cc5606b00f8f407e8b70feede901771b7b5/data/Forever/foreverNpcDB.lua#L8180-L8182)
to the [71346 map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346).
[Issue #442](https://github.com/felipebarbosa4/whatnow/issues/442)

Pack `.143` supplies the exact creature IDs and single-spawn points for 26 more
outdoor rank trainer stops, the two capital Fishing trainers and Old Man Heming.
The reviewed Forever NPC data was matched by name, faction and area to the
existing routes and checked against the build-71346 UI map assignments. The
Uldaman approach still ends at its rear entrance. Current trainer offers and
prices require native evidence. [Forever NPC facts](https://github.com/Questie/QuestieDB/blob/cfa65cc5606b00f8f407e8b70feede901771b7b5/data/Forever/foreverNpcDB.lua) ·
[71346 map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346) ·
[Issue #442](https://github.com/felipebarbosa4/whatnow/issues/442)

Alpha.228 carries the reviewed creature IDs through the local Argent Dawn,
Timbermaw, Unstable Magic, Silithus Twilight and fishing NPC approaches. A
Timbermaw pickup uses the reviewed giver position when the native quest marker
agrees within 30 yards. Unidentified markers and collection areas keep their
existing map guidance. The replay checks the correct Argent officer's nameplate
at two yards and the separate arrival and quest states. [Issue #442](https://github.com/felipebarbosa4/whatnow/issues/442)

Alpha.224 keeps the arrow through the final mapped yard. The existing NPC identity
also follows a validated outdoor map projection, the reviewed Loren and Undermine
vendor routes, and a native Wizzik hand-in point close to his reviewed location.
A far or different-map native hand-in keeps its own guidance. The one-yard threshold
measures the map point. Placement above the live NPC needs a readable nameplate.

Alpha.222 uses a four-yard final radius for NPC points carrying exact reviewed
creature IDs. A current approach within 35 yards can mark a visible matching
nameplate. The build-pinned UI exposes native plate events and the current unit
token on each permitted plate. A reused, restricted or ambiguous plate clears
the marker. The directional cue still uses the verified map point when no plate
is readable. No raid marker or target changes are involved. Pack `.142` adds
identities for the six Leatherworking rank trainers, both Triage doctors and
Dirge Quikcleave. Coordinates and training availability have separate evidence.
[Client plate list](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/NamePlateDocumentation.lua) ·
[Native frame and unit lifecycle](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_NamePlates/Blizzard_NamePlateBase.lua) ·
[QA #11](https://github.com/felipebarbosa4/whatnow/issues/11) · [Issue #442](https://github.com/felipebarbosa4/whatnow/issues/442)

The Battle.net installation metadata identifies product `wowf` and version
`1.60.1.71346`. The development machine has the `_forever_` client and an AddOns
directory. This establishes an installation target and build identity.

On 2026-12-08, the public [Forever UI source at
`733304ddcbc8d5253be566457fd2e95f59985d76`](https://github.com/Gethe/wow-ui-source/tree/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns)
was downloaded from GitHub and relevant generated declarations reviewed.
Blizzard's [class overview](https://news.blizzard.com/en-us/article/24304075/create-the-hero-you-want-to-be-in-world-of-warcraft-forever)
was retrieved over HTTPS and lists the same nine class families used by the
generic profiles. The pack distributes interface and applicability facts.

### Local solo daily offers

The native map and gossip data can identify a current daily start or offer. The
adapter checks exact quest identity, solo group size, the native quest tag,
character scope and the current reset before recommending acceptance. The
visible details also require the current Accept control. The detail can use the
client's daily flag or the exact current daily start where that flag is unavailable.
The synthetic pin, reset, acceptance and reward checks are tracked in [#451](https://github.com/felipebarbosa4/whatnow/issues/451).
Signed-in validation remains in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Build-pinned map and gossip evidence](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestInfoSharedDocumentation.lua) ·
[Gossip frequency](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua) ·
[Solo eligibility](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua) ·
[Daily detail flag](https://warcraft.wiki.gg/wiki/API_QuestIsDaily).

### Local solo weekly offers

Alpha.253 can review a solo PvE weekly from a readable native gossip list.
The offer needs explicit weekly frequency and a unique quest ID. Acceptance
guidance checks the matching detail from the same NPC and conversation, the
current weekly window, the native Accept button, quest-log space and remaining
session time. The duration of the quest stays unknown without separate evidence.
An old menu cannot qualify a new week. Acceptance, objectives and rewards retain
their separate native observations. This coverage starts with opening the NPC's
gossip list. The packaged replay and pending signed-in validation are tracked in
[#488](https://github.com/felipebarbosa4/whatnow/issues/488) and
[#11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Gossip frequency and interaction-close event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua) ·
[Weekly reset evidence](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua).

### Gear acquisition planner

Journal > Gear uses the existing verified candidate sources. The two faction Insignia
profiles apply to Druid, Hunter, Mage, Paladin, Priest, Rogue, Shaman, Warlock and Warrior.
The native item spell declaration in the pinned `ItemDocumentation.lua` supplies the
activation spell identity for an exact-equivalence check. A positive matching equipment,
bag or personal bank observation establishes possession. Unavailable storage stays unknown.
The faction trinket's published baseline was reviewed on 2026-12-11. A current matching
merchant quote takes precedence before buying guidance. [Forever PvP reward offers](https://forever-tavern.com/pvp/)

Dungeon Set sources cover the original class set for each of the nine classes. Tier 1
review uses the existing class variants and observed token and exchange requirements.
The selected role weights only readable stat comparisons within covered opportunities.
Set thresholds use readable worn pieces and cached item data. Specialization-specific
procs, arbitrary custom sets, account-wide storage and a comprehensive gear catalog
remain outside this coverage. The game-client acceptance stays open under [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

The weapon comparison uses the exact worn and candidate variant, compatible
hand layout and learned weapon family. The packaged replay covers Priest in a
Healer profile, Warrior melee, Hunter ranged and Hybrid, and Druid form changes
in Melee and Tank profiles. Blizzard documents equipped weapon DPS scaling for
Cat and Bear forms in Forever. Cat, Bear and Dire Bear form IDs come from the
pinned Forever DB2 definitions. Same-hand comparisons show the two listed
values. Per-build stat caps, attack cadence, effect strength and simulated output
remain unmodeled. [Blizzard class mechanics](https://worldofwarcraft.blizzard.com/en-gb/news/24301515) · [Pinned Forever form identifiers](https://pkg.go.dev/github.com/wowsims/forever@v1.0.26/sim/core/dbcenums)

The copyable TomTom waypoint uses the explicit map ID and coordinates. The command was
checked against the local Forever version's slash parser on 2026-12-11. The player can
paste it into the game. [TomTom command documentation](https://wowinterface.com/downloads/info7032-tomtom.html)

A current ordinary quest can defer a same-slot coin or Real purchase when
the observed turn-in is nearby, has room for the reward items, and reports
zero coin with completed monster objectives and no outstanding item costs.
The comparison uses the exact same reward variant or verifies each paid
stat against the reward and checks the set, enchant and readable effects.
The Journal retains the offer and allows a deliberate pin. Replay covers
the unnecessary reservation on alpha.217, both currencies, unsafe comparisons and
independent quest receipts. Signed-in confirmation remains in #11.

Gear Journal's Group dungeons focus uses the same observed encounter and
loot lifecycle as the original set route. A checked corpse advances the
eligible wing while an exact player item observation can close the active
role's gear pin. Optional details combine confirmed same-wing entrances at
the same gate. The replay separates shared-map wings and confirms reload,
deferred loot and independently verified inventory. [Native encounter event payloads](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua)

An eligible class set boss can inform the same visit's Real opportunity
when its reviewed current character-day flag is clear and a confirmed
holding cap leaves room. The planner reuses the existing gear and timing
gates and compares only scoped candidates. Replay separates recorded and
restricted flags, wallet room, exact loot checks and chosen Pix funding.
[Native quest flags](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua) · [Native currency fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/CurrencyInfoDocumentation.lua)

Alpha.211 lists live coin and Tarnished Undermine Real alternatives in Journal > Gear.
Each row keeps its quoted currency and current purchase gate. The queue reserves only
one alternative for the same slot, including mixed currencies. A currently carried
usable upgrade can keep purchases for that slot in review. Gear focus can also review
ordinary coin replacements for occupied single slots when readable stat comparisons
show a gain and the item limit, set and enchant checks allow it. The tooltip remains
the place to compare effects outside the reported stats. Merchant data was checked
against the pinned interface on 2026-12-11. [Native merchant declarations](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MerchantFrameDocumentation.lua)

Alpha.212 saves a Gear Journal Pix Xizzix pin with its current item variant and
quoted price in the selected talent loadout and role. Gear focus follows the saved
goal when that role is active in PvE. Current wallet, loot and quest observations
guide funding. A return uses the verified vendor approach and rechecks the live offer.
Only the exact carried or equipped variant records acquisition. Legacy Details pins
retain their original character-wide scope. A Journal pin saved without a quote in an
earlier version can be set again at the open merchant. [Currency event contract](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/CurrencyInfoDocumentation.lua)

Alpha.269 retains the exact coin offer and last quote for a Gear Journal pin.
Each new buy recommendation uses the current offer and the spending gates.
Character-bank counts prompt a check. The visible personal bank supplies the
matching item version and tab. An exact unlocked bag row or matching worn
item confirms possession. The replay covers a closed and reopened shop, a
different version with the same ID, changed prices, old pins, personal bank,
account tab, item locks, equipment changes, reload and rollback. Signed-in
acceptance stays in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Issue #518](https://github.com/felipebarbosa4/whatnow/issues/518) · [Pinned item storage API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)

Alpha.275 uses the base class for class-dependent guidance. Camelot's
class spell menu uses the same player API. A missing or restricted class
read leaves class-neutral guidance available. A readable token outside
the Forever manifest has the same fallback. The deliberate diagnostic
shows a supported token, `unknown` or `outside coverage` so a signed-in
observation can be indexed by class without exporting the character name.
[Build-pinned class declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L859-L891) · [Camelot class spell menu](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GamepadActionBars/Camelot/ClassSpellFlyout.lua#L59) · [Acceptance #532](https://github.com/felipebarbosa4/whatnow/issues/532)

| Input | Source and implementation | Availability boundary |
| --- | --- | --- |
| Client, class, level, faction, ruleset | `GetBuildInfo`, `UnitClassBase`, `UnitLevel`, `UnitFactionGroup`, `C_GameRules.GetActiveGameMode` | Exact build and interface gate. The observed base class must match a token in the pack manifest. Role, specialization and character preferences are independent. |
| Active talent loadout | Camelot's talent frame reads `C_SpecializationInfo.GetActiveSpecGroup` and `GetCombatConfigIDForSpecGroup`. `C_Traits.GetConfigInfo` confirms the config identity. | A readable group can have an unavailable config. The player's intended role is a separate preference. Active config edits and swaps recheck current group confirmation. |
| Committed talent points | The Camelot class talent headers pair `C_Traits.GetGroupDisplayInfoByTreeID` with `GetGroupCurrencyInfo`. WhatNow checks the reviewed tree, group, skill line and native order. | Auto reads the split for carried equipment. Deliberate views and raid gear also use it. A staged edit, incomplete group, mismatched identity or unreadable currency leaves the split unavailable. The chosen group role remains independent. |
| Quest presence and status | `C_QuestLog.GetNumQuestLogEntries`, `GetInfo`, `IsOnQuest`, `IsFailed`, `IsEliteQuest`, `ReadyForTurnIn` in `QuestLogDocumentation.lua` | Partial or collapsed logs do not prove absence. Unreadable hard gates withhold execution. |
| Level-cap activation | `UnitLevel("player")`, `PLAYER_LEVEL_UP` and `UNIT_LEVEL` in the [pinned build declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua), and the [Forever level cap](https://news.blizzard.com/en-us/article/24315821/wow-foreverwhats-new-and-what-feels-familiar) | A readable player level at the pack's cap permits setup. The welcome waits for a safe state and saves an additive per-character completion flag before guidance starts. The event is a trigger to read the current player level. |
| Shared quest destination | `GetNextWaypoint`, `GetQuestObjectives` and `GetRequiredMoney` | Two comparable solo quests can share Next when their current native waypoint and phase match, the objectives are monster counts, and the client reports zero required money. |
| Remaining solo quest time | `GetNextWaypoint`, `GetQuestObjectives` and the confirmed quest reward | A character-local sample records the time from the last readable incomplete kill count through the reward for the exact accepted occurrence. Three fresh samples that match the quest, count, location, class and build scope qualify the longest measured interval plus the planning margin. The live-client check remains open. [Objective API structure](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1512) |
| Quest hand-in charge | [`C_QuestLog.GetRequiredMoney(questID)`](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L595) and the [Vanilla quest money panel](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Vanilla/QuestInfo.lua#L282) | A verified positive coin charge for a ready hand-in uses the same cash balance as the reserve, outstanding fare and queued expenses. An unreadable charge or insufficient unreserved coin pauses that hand-in. Gold focus requires a visible reward greater than the verified charge. |
| Quest completion | `QUEST_TURNED_IN` payload in `QuestLogDocumentation.lua` | Requires a matching observed acceptance occurrence. Removal, waypoint arrival and readiness leave rewards unconfirmed. |
| Map and native destination | `C_Map.GetBestMapForUnit`, `GetPlayerMapPosition`, `GetMapInfo` and `C_QuestLog.GetNextWaypoint` | A quest log destination is guidance; topology and traversability require separate evidence. |
| Navigation handoff | Native `C_Map.HasUserWaypoint` and `USER_WAYPOINT_UPDATED` | Auto yields to a readable active game waypoint. The saved Other guide preference has its own status. Details provides a deliberate WhatNow handoff and the copyable diagnostic records mode and waypoint availability. |
| Direction arrow | Verified map coordinates and world size, [`GetPlayerFacing`](https://warcraft.wiki.gg/wiki/API%3AGetPlayerFacing) and [native line regions](https://warcraft.wiki.gg/wiki/API_Frame_CreateLine) | Updates the relative bearing during turns and the map bearing during movement. Unreadable facing uses the map bearing and compass direction. Native rendering and heading require signed-in verification. |
| Super Sticky route | [Reviewed quest and collection area](https://efficient.games/wowf/quests/id4504), [road approaches](https://utils.im/en/wowforever/quests/4504) and [71346 map IDs](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346) | The authored fallback checks the actual accepted item objective or ready hand-in. The two approach points identify the road between Tanaris and Un’Goro Crater. The client must confirm progress separately. The points do not establish path duration or drops. |
| Ordinary quest pickup | `C_QuestLog.GetQuestsOnMap`, character quest flags and tags, `C_GossipInfo.GetAvailableQuests` and the current `QuestFrameAcceptButton` | A nearby exact start marker supports a visit. The open native quest details, ready Accept control and a readable free log slot support acceptance guidance. Open-ended Solo Auto can offer that local visit while the saved quest's route is unresolved and no accepted local quest qualifies. The saved focus and flight budget remain available. |
| Current quest tracker item | [`GetQuestLogSpecialItemInfo(index)`](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerShared.lua#L106) and [`C_QuestLog.GetLogIndexForQuestID`](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L206) | A valid item link at the same visible ordinary quest index supplies the icon and tooltip. Generic objective text carries no exact item ID. Authored requirements and selected reward items keep their existing priority. |
| Currency and bind | `GetMoney`, `GetBindLocation` in `PlayerScriptDocumentation.lua` | Cash is observed in copper. The bind name alone cannot authorize a transport leg. |
| Repairs | [Forever paper doll and durability event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/PaperDollInfoDocumentation.lua), [native merchant repair controls](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Vanilla/MerchantFrame.lua) and the pack's sourced merchant points | A worn weapon or armor piece at zero durability can trigger a local Auto repair step. A visible repair-capable merchant supplies the Repair All quote for gear and bags. The candidate reserves an actionable quote within the available coin and equipment cap. A confirmed durability observation returns to the saved routine. Native vendor and quote behavior requires signed-in verification. |
| Taxi offers | `C_TaxiMap.GetAllTaxiNodes`, `TAXIMAP_OPENED` and `TAXIMAP_CLOSED` in `TaxiMapDocumentation.lua`. `GetTaxiMapID` and `TaxiNodeCost` are used by the pinned Blizzard Flight Map UI. | Only the opened flight network and current node are observed. Special fares, map-layer transitions, absent nodes, and missing positions remain ineligible. Testing so far uses synthetic flight-map returns and receipts. |
| Flight timing | Current selected native node, `UnitOnTaxi`, matching map arrival, observed fare, `GetTime` and `GetServerTime` | Completed trips provide character-local timing and fare forecasts for the same directed nodes when current endpoints qualify. Each new leg still needs a live offer. Quest completion needs separate evidence. |
| Flight approaches | `C_TaxiMap.GetTaxiNodesForMap` returns node identities, faction, map-specific positions and discovery. | The published corridors use matching discovery for approach guidance. Exact discovered nodes can also establish a missing landing point for an ordinary open offer. The open taxi map supplies the slot, reachable state and current fare. |
| Hearthstone | `C_Item.GetItemCount`, `GetItemCooldown`, `IsUsableItem`, and the synchronous [`HEARTHSTONE_BOUND` event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L3607). The item identifier comes from the pinned `Blizzard_FrameXMLBase/Constants.lua`. | The event uses the bind name and safe map position read at notification. A confirmed different bind retires the prior point. The next bind may be learned from a fresh event, a successful scoped Hearthstone arrival or a deliberate mark in the current session. |
| Hearthstone timing and position | `C_Item.GetItemSpell`, matching player cast start and success, current item cooldown, `GetSubZoneText` and the first readable position on another map | A successful cast and fresh cooldown can confirm the bind position when the arrival subzone matches the current bind name. A duration sample additionally needs readable server time. |
| Astral Recall | `C_SpellBook.IsSpellKnown`, `IsSpellInSpellBook`, `GetShapeshiftForm`, `C_Spell.IsSpellUsable` and `GetSpellCooldown` | The Shaman must know the actual player-book spell and have readable current availability. The active bind and return reservation apply to this option. No fixed cooldown is used. |
| Mage capital teleports | Player spellbook and flyout, `C_Spell.IsSpellUsable`, `GetSpellCastCount`, `GetSpellCooldown`, `UnitCastingInfo` and current carried item count | Match a supported city and faction. An unprotected rune and a ready player spell can support a new leg. Actual map observation determines whether to continue locally. |
| Druid Teleport: Moonglade | Player spellbook, `GetShapeshiftForm`, current spell usability and cooldown, matching `UnitCastingInfo` and observed UI map | Requires the learned spell and a verified Moonglade goal. The current caster form gates a new cast cue. Observed position and the quest receipt drive separate transitions. |
| Recurrence | Blizzard's Pix Xizzix weekly reset notice, native `QuestInfo.frequency` and `C_DateAndTime.GetWeeklyResetStartTime` | Each verified In Demand variant uses its current quest occurrence. Group confirmation and the native reward receipt are scoped to that occurrence. |
| Weekly dungeon stops | Current `C_GossipInfo.GetAvailableQuests`, visible quest detail, `C_QuestLog.GetQuestObjectives` and `C_Item.GetItemNameByID` | Current offer or accepted quest establishes availability. The named dungeon requires matched objective rows. The UI withholds direction when the relevant point is unavailable. |
| Weekly dungeon entry | `C_Item.GetItemCount` with bank and account-bank options disabled, or explicit group access confirmation | A current carried item or confirmation for the current entrance covers the access check if the group is ready for the same weekly occurrence. |
| Nearby chain offers | `C_GossipInfo.GetAvailableQuests`, character-scoped `C_QuestLog.IsQuestFlaggedCompleted`, and the client's log capacity | The Hyjal mail chain uses exact quest IDs. Only the currently offered step can be suggested for pickup. |
| Attunement progression | Character quest flags, `IsOnQuest`, `GetQuestsOnMap`, `QUEST_DETAIL`, `GetQuestID`, and `C_Item.GetItemCount` | A named pickup may come from the reviewed quest record. A compass point requires a matching current-map start marker. An acceptance cue requires a current offer and confirmed log space. |
| Crescent Key acquisition | `GetInstanceInfo` party map and optional dungeon ID, `UnitGUID`, `UnitIsDeadOrGhost` and `C_Item.GetItemCount` | The shared Dire Maul map prompts a wing check. The East listing or exact current Pusillin target can refine that step. The defeated target prompts a loot check. The key needs a current carried count. |
| Trade progression | Character quest flags and reward events, `GetQuestObjectives`, `C_Reputation.GetFactionDataByID`, and `C_CurrencyInfo.GetCurrencyInfo` | Trade quest and item identities are faction-scoped. Client objective counts, current standing and current Favor are independent reads. Account-wide and restricted fields stay unknown. |
| Timbermaw Hold | Character quest flags, repeatability, current faction reaction, carried item counts and matching native progress pane | Local routes in Felwood, Winterspring and Azshara apply to both factions. Ekkal's two pouch quests use separate quest IDs and readiness. An observed cap stops new batches. |
| Blackmaw pouch source | Scoped group confirmation, current journal-matched map entrance and exact party instance | A shortage in the accepted first quest or an eligible repeat can guide group preparation. Only the matched current-map entrance can give a local bearing. Bag stock and quest rewards advance on their own evidence. |
| Professions and materials | Camelot's Professions Frame reads `GetProfessions` and `GetProfessionInfo`. The recipe adapter uses `C_TradeSkillUI.GetRecipeInfo`, `GetRecipeSchematic`, `IsRecipeInSkillLine` and the profession view events. | An open, own profession view must confirm the learned recipe and exact simple schematic. Only carried bags supply a craft. The current character bank can support a separate retrieval cue. |
| Merchant materials | `C_MerchantFrame.GetItemInfo`, `GetMerchantItemLink`, `GetMerchantItemMaxStack` and `CanAffordMerchantItem` | An open merchant can supply an exact reagent for a stock goal with a verified recipe this session. Complete bundles must fit the current stock, transaction and bag limits. The cap, reserve and unpaid fare constrain the current purchase. [Merchant declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MerchantFrameDocumentation.lua#L125) · [Native bundle pricing and purchase limits](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L714) · [Item stack declaration](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L626) |
| Profession choice and training | Camelot's Professions Book identifies the primary and First Aid slots. `GetTrainerServiceStepIndex`, service info, skill line, price and trainer events are read while the trainer is open. | Tailoring and First Aid choices match English trainer records. Unknown slots, mismatched or unavailable offers, unknown cash and missing spending capacity keep the step at review. |
| Equipment | `C_Container.GetContainerNumSlots`, `GetContainerNumFreeSlots`, `GetContainerItemID`, `GetContainerItemLink`, native quest reward fields, `C_MerchantFrame.GetItemInfo` and `C_Item.GetItemStats` | Bag acquisition uses ordinary capacity. Equipment comparisons use exact item links, current use requirements, and independent worn slot reads. Paired rings and trinkets keep both comparisons separate. |
| Dungeon set thresholds | Exact `C_Item.GetItemInfo` set ID and current inventory item links across the eight applicable armor slots | The 36 sourced set records keep their individual thresholds. A restricted or missing observation withholds a precise crossing. Worn and prospective items are compared for the same current slot. |
| Artisan Tier 1 | Each published pattern resolves through `ItemXItemEffect`, `ItemEffect` and the creation effect to its own output. The build's recipe reagents, item slot, native icon and three-second base craft time cover 72 pieces across 18 variants. | The optional Tier 1 Journal shows separate crafted ownership and the shared equipment limit. Following a piece requires the matching learned recipe in the player's own open profession pane. The stock planner checks the observed tools, materials, output room and play window. [Source and signed-in QA](https://github.com/felipebarbosa4/whatnow/issues/330) |
| Mining and Heavy Thorium | Forever vein observations identify possible sources of Thorium Ore and Arcane Crystal in Mount Hyjal and Winterspring, and Heavy Thorium Ore in Mount Hyjal. Build 71346 recipe 1306126 uses spell focus 2259, Molten Foundry. | Current outdoor map, Mining rank and carried Mining Pick qualify a search approach. Bag stock, vendor value and purse changes are separate tracker inputs. A ready smelt requires the player's own exact learned recipe, current station, usable stock and output room. [Sources and signed-in QA](https://github.com/felipebarbosa4/whatnow/issues/332) |
| Barkskin Burrow and satchel | Forever quests 93952, 92111 and 93925, faction 2747 and the unique 18-slot bag 262801. The repeatable exchange takes eight beads for 150 base reputation, and the satchel listing takes fifteen at Honored. | The route uses outdoor Mount Hyjal, current offers and accepted quests. The bag goal holds its purchase stock in addition to explicit reserves. Current standing and an exact live merchant offer qualify purchase guidance. A quest receipt and possession of the satchel have separate evidence. [Sources and signed-in QA](https://github.com/felipebarbosa4/whatnow/issues/334) |
| Saved equipment sets | `C_EquipmentSet.CanUseEquipmentSets`, `GetEquipmentSetIDs`, `GetItemIDs` and `EQUIPMENT_SETS_CHANGED` | Readable membership identifies a type of item to retain when comparing a currently equipped slot. The player chooses the exact copy. An explicit keep preference still applies when set evidence is unavailable. |
| Auto carried stat gains | Exact carried item and worn links, `C_Item.GetItemStats`, current item set identities and readable saved sets | A supported occupied slot can prompt a temporary review when the compared base stats show a gain and the worn item's reported stats have no observed decrease or missing counterpart. Saved sets and explicit keeps retain priority over this review. The tooltip and Details provide the exact variant and reported changes. Enhancements, effects and role-specific value remain for the player to assess. |
| Carried hand layout | Exact bag and equipped links, current weapon proficiency, `CanDualWield`, item use, item limits and reported stats | Gear Journal can compare two distinct carried items against a confirmed worn two-handed setup. Missing contributions remain unknown and listed DPS stays outside the total. Only a verified caster or healer role with supported gains and the equipment protections cleared can receive the compact review cue. Signed-in acceptance remains open. [Build-pinned item declarations](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L949) |
| Quest equipment | The quest log's fixed and choice rows, `C_QuestLog.ShouldShowQuestRewards` and `C_TooltipInfo.GetQuestLogItem` | The quest ID scopes the native read. A readable item tooltip and link must agree with the row's item ID before the same equipment checks apply. |
| Weapon layouts | Camelot's Paper Doll reads `GetItemInfoInstant` and the associated `C_SkillInfo.GetSkillLineInfoByID`. Slot checks use `GetInventoryItemLink`, `C_Item.DoesItemExist`, `CanDualWield` and `C_PaperDollInfo.IsRangedSlotShown`. | The comparison uses observed proficiency and readable worn slots. It checks the retained hand for one-handed combinations and observed one-item category conflicts. |
| Gold | `GetQuestLogRewardMoney` in the authored QuestUtils consumer, `QUEST_TURNED_IN` cash, `PLAYER_MONEY` and guarded purse reads | Expected quest rewards, quest cash, observed wallet movements, and unsold value have separate evidence. |
| Endgame Auto relevance | `C_QuestLog.IsQuestTrivial`, current quest readiness, coin requirement, same-frame position and `GetQuestLogRewardMoney` | A journal entry marked trivial needs a supported reason to enter Auto. Ready, free rewards in arrival range can take priority. Explicit goals, pins and confirmed work use their own gates. |
| Auction materials | The selected native commodity, item-specific result events, current confirmation item and quantity, `COMMODITY_PRICE_UPDATED` and `GetQuoteDurationRemaining` | The current stock goal can review a commodity for a verified shortage. Only the matching ready confirmation can establish a purchase cost. |
| Auction seller mail | `GetInboxInvoiceInfo` and attached money in the build-pinned Mail Frame, with `C_Mail.HasInboxMoney` and command state | Only the open seller invoice is observed. A final invoice needs matching attached money before the collection cue can appear. |
| Commodity listing deposit | The open [native sell form](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseCommoditiesSellFrame.lua#L98) and [deposit query](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua#L10) | The selected covered commodity supplies current quantity, duration and asking price. A readable deposit is an up-front cash requirement. Sale fees and liquidation remain unresolved until separately observed. Signed-in behavior remains open. [Deposit review #572](https://github.com/felipebarbosa4/whatnow/issues/572) |
| Restricted context | `issecretvalue` in `FrameScriptDocumentation.lua`, `InCombatLockdown`, `UnitIsDeadOrGhost`, `UnitOnTaxi` | Unreadable values remain unknown. Combat, death, taxi and loading suspend ordinary recommendations. |
| Identity and persistence | TOC `SavedVariablesPerCharacter`, scoped installation and save schema 1 | The diagnostic shows capability categories and omits raw character names, IDs, positions and money. |

The packaged TOC and Lua chunks run in the [synthetic replay](../../tests/replay.lua).
The replay covers all nine generic class tokens, one-cue rendering, default
hidden details, repeated turn-in events, manual provenance, reload/pause,
native waypoint ownership, unsupported builds, stale observations and
resource conservation. Actual UI rendering, native runtime availability and
controlled route behavior require live-client evidence. Track those gates in
[#8](https://github.com/felipebarbosa4/whatnow/issues/8) and
[#11](https://github.com/felipebarbosa4/whatnow/issues/11).

The route replay also covers map-frame mismatch, optional transport, an open
flight map losing scope, duplicate payment observations, wrong arrival and
budget carryover. A compass cue expresses direction within a single observed
map frame. Travel time remains unknown without a measurement. An isolated
read of cash is insufficient to identify a flight payment. The native selection
uses the most recent observed flight map and a unique reachable ordinary offer.
A new map or a node-status change withdraws the old offer before the next
refresh. The post-hook can still match the last offer when the same action
closes the original map. Its slot, node and quoted fare must agree with the plan
reservation. A matched selection with an unresolved departure or debit stays
pending for further observation or player reconciliation.
[Native offer fields and lifecycle](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua) · [Native flight selection](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FlightMap/FM_FlightPathDataProvider.lua#L233)

A recognized taxi refusal can release an unused reservation after a matching
native selection, observed ground state and unchanged readable purse. WhatNow
looks up the native error name and keeps the pending selection association in
memory. An unrelated or ambiguous error, another selection, a changed offer
scope or an uncertain debit leaves the pending fare for reconciliation. A
later trip's debit cannot settle an earlier fare after its landing observation.
A still-active attempt with observed departure can settle during same-session
world entry. Reload requires the preserved evidence in the saved ledger.
[Native error consumer](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.lua) · [Native error lookup](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/GameErrorDocumentation.lua) · [Build 71346 taxi error names](https://wago.tools/db2/GlobalStrings?build=1.60.1.71346)

The character save can retain the last 24 confirmed flight durations. A
sample starts at the observed native selection and includes the elapsed time
to the matching landing. Current departure and observed payment must agree.
Death, leaving the world, invalid time and wrong landings prevent a sample.
The duration, observed fare, server observation date, build, faction, mode
and public node IDs survive reload. Matching observations within seven days can
inform a new flight. The high end of at least two observations can be compared
with an explicit time cap if the planned destination is near the landing.
Conditions can change, and the full work or return horizon remains unknown.
Alpha.278 schedules a fresh plan when an observation used by the current
estimate reaches its age limit. The check also applies to a separate
Hearthstone return and measured future legs in a paired itinerary. It can
withdraw a timed fare reservation without changing the travel history or
the live offer. The existing reset, play window, and readiness checks
remain independent. [Travel expiry #537](https://github.com/felipebarbosa4/whatnow/issues/537)
Starting with alpha.107, a matching recorded trip can also supply a bearing
to its departure before the player opens the flight map. The exact departure
and landing must both be currently readable and discovered in their own map
frames. A current menu that explicitly reports the landing as unavailable
withdraws the remembered connection in the current map. A new departure check
can qualify a current offer and fare. [Packaged checks and native scope](https://github.com/felipebarbosa4/whatnow/issues/209)
[Native clocks](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua) · [Taxi state](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2570)

The published candidate connections pair **Stormwind City and Sentinel
Hill** for Alliance and **Orgrimmar and the Crossroads** for Horde. Each
direction is sourced independently from the previous Forever client
snapshot. Current native discovery and the map frame determine whether
the cue can guide the player to check the flight or learn its departure
point. The arrow is a local bearing. [Map frames](https://foreverwowmap.com/flight-paths/) · [Stormwind](https://metabot.gg/en/wow-forever/zones/stormwind-city) · [Westfall](https://metabot.gg/en/wow-forever/zones/westfall) · [Orgrimmar](https://metabot.gg/en/wow-forever/zones/orgrimmar) · [The Barrens](https://metabot.gg/en/wow-forever/zones/the-barrens)

An ordinary current offer can recover an unreadable landing point through
an exact discovered destination node in the goal map. The current departure
must also match a discovered node in the player's map. Both zone records
must be unique and available to the player's faction. A different landing
map from the open offer prevents recovery even if its position is unreadable.
The live reachable slot and fare within the active allowance remain required.
[Pinned flight map API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua) · [Map node provider](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedMapDataProviders/FlightPointDataProvider.lua) · [Open flight map provider](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FlightMap/FM_FlightPathDataProvider.lua)

### Final approach to a timed quest hand-in

Alpha.265 measures the ground approach when a confirmed flight or
Hearthstone trip lands on the hand-in map and guidance still follows the
same ready quest. It records arrival at the current hand-in point, within
one yard when the NPC is known. Leaving the route, a combat interruption
or losing the ready state discards the unfinished measurement. A
measurement is separate from interacting with the NPC or receiving a reward.

Two fresh matching samples of each leg can qualify a direct trip where
the landing is 30 to 250 yards from the hand-in. The planner adds the
longest observed times for transit and the final approach. The play
window, reset, current transport and remaining flight allowance still
apply. The estimate leaves interaction time to the player and expires
when either part loses the required evidence. No new waypoints or
transport links are added.

The packaged replay exercises paid flight arrival, Hearthstone arrival,
approach interruption, matching points and quest, time limits, expiry,
reload and separate rewards. Signed-in checks are in
[QA #11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Native quest readiness](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1113)
[Issue #511](https://github.com/felipebarbosa4/whatnow/issues/511)

Alpha.266 keeps the ready hand-in in focus when the player takes the
matching measured flight or Hearthstone trip. The current arrival point
must agree with the planned landing. A nearby incidental quest waits
while the final approach is still within its measured duration and the
current deadline. After reaching the NPC, the hand-in remains selected
while the character is nearby and the game still reports it ready.
Settings, explicit pins, more urgent resets and current match activity
retain their priority. The verified approach can resume across reload.
The Lua replay verifies both transport types, an additional nearby quest,
movement, an offset landing, a changed endpoint, expiry and the separate
turn-in receipt. [Issue #513](https://github.com/felipebarbosa4/whatnow/issues/513)

### First-time flight checks

Pack `forever-71346.93` contains 65 public flight stops and 286 directed
connections in the Eastern Kingdoms and Kalimdor. The stop filter uses
ordinary faction-map membership, a character discovery bit and valid
mount slots. An ordinary connection has eligible endpoints and route
waypoints in the same world. The two reviewed zero-cost Auberdine and
Rut'theran links belong to the Alliance graph. The pack stores identities,
faction and topology. The current game supplies coordinates and fares.
[Issue #314](https://github.com/felipebarbosa4/whatnow/issues/314) ·
[Build-pinned stops](https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71346) ·
[Directed paths](https://wago.tools/db2/TaxiPath/csv?build=1.60.1.71346) ·
[Path waypoints](https://wago.tools/db2/TaxiPathNode/csv?build=1.60.1.71346) ·
[Free Rut'theran link](https://metabot.gg/en/wow-forever/zones/teldrassil)

With the flight map closed, compatible live departure and landing rows can
guide a check without a previous trip. The wider approach requires current
discovery at both endpoints and along a matching connection. A short play
window, an unknown connection through intermediate stops or a nearby new
departure uses the existing local check range. The rank uses discovery
confidence and the combined departure and landing approach distances.
An explicit unavailable row withdraws that pair during the current map
scope. Other applicable departures remain eligible.

The check can lead to the flight master for a reviewed boarding zone. An
open current ordinary offer still governs the fare reservation. The next
cue at the port follows the observed location. The replay covers both
continents and factions, first-time, connected and restricted discovery,
time and actual fares, unavailable flights, the next boarding cue and
rollback. Native map reads, current flight menu and arrival remain open in
#11. [Native taxi interfaces](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua)

The three verified mainland services support a named boarding check for both
directions. Current origin and quest destination must match their exact UI
map IDs, and faction must be readable. A supported available return or
offered flight still takes priority. With readable same-zone position and
map dimensions, the cue gives a straight-line bearing to the boarding area.
Within 30 yards of the reference or when position is unavailable in the
confirmed zone, it shows the name alone. The planner keeps walkable access,
current vessel, wait and whole-trip time unknown. Ordinary map observations
restore local guidance after crossing. A quest receipt still governs reward
progression.

| Departure | Zone UI map | Path / stop | Map assignment | Zone percentage x, y | Faction |
| --- | --- | --- | --- | --- | --- |
| Ratchet | 1413 | 241 / 5047 | 46723 | 63.8, 38.8 | Both |
| Booty Bay | 1434 | 241 / 5065 | 46744 | 25.7, 73.1 | Both |
| Menethil Harbor | 1437 | 292 / 6492 | 46747 | 4.7, 63.8 | Alliance |
| Theramore | 1445 | 292 / 6505 | 46755 | 71.7, 56.7 | Alliance |
| Durotar tower | 1411 | 302 / 6747 | 46721 | 51.0, 13.9 | Horde |
| Tirisfal tower | 1420 | 302 / 6768 | 46730 | 60.6, 58.9 | Horde |

The six stops match the continent of the corresponding zone assignment,
each with full-zone UI bounds. For these rectangles, normalize x with
`(Region_4 - Loc_1) / (Region_4 - Region_1)` and y with
`(Region_3 - Loc_0) / (Region_3 - Region_0)`. Rounded to one decimal place
as percentages, all six match the published boarding references. The
conversion supports a reference for the area around each station.
[Build-pinned UI maps](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346) · [Build-pinned path records](https://wago.tools/db2/TaxiPathNode/csv?build=1.60.1.71346) · [Build-pinned map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346) · [Directed boarding places](https://foreverwowmap.com/transport/)

The passenger routes connect only shared stops and reviewed transfers at the
same port. Details can trace Stormwind Harbor through Auberdine and
Rut'theran Village to Darnassus. The loop ship proceeds from Auberdine to
Menethil Harbor, then Southshore and back to Auberdine. Details show when
to stay aboard for a later stop. Horde gets the distinct
Grom'gol and Tirisfal berths, and each faction gets its own Valanaar
skycutter and mainland dock.

The Rut'theran departures require the current localized subzone to match
the name for native area 702. This identifies the shore within the shared
Teldrassil map. The Temple Gardens portal serves an onward Rut'theran
connection. The exact map and current readable position govern the current
arrow. The path and trigger records establish approaches and direction.
Availability, waiting and total travel time require current evidence.
[Route and transfer issue](https://github.com/felipebarbosa4/whatnow/issues/318) · [Forever stop order](https://www.method.gg/wow-forever/all-travel-routes-in-wow-forever-boats-zeppelins) · [Build-pinned portal triggers](https://wago.tools/db2/AreaTrigger/csv?build=1.60.1.71346)

Alpha.254 shows **Check travel time** when a reviewed passenger crossing
has unknown duration and a session limit or hand-in deadline applies.
The berth and onward stops remain in Details. Auto can use a verified
nearby quest action while the original route is unconfirmed. Without a
deadline, the reviewed departure still supplies the arrow and map pins.
The replay covers Alliance and Horde, a daily reset in an open-ended
session, preserved quest and fare state, and resumption after a confirmed
position change. Signed-in validation remains in #11.
[Issue #490](https://github.com/felipebarbosa4/whatnow/issues/490)

Pack `forever-71346.121` covers the Alliance ferry between the reviewed
parts of Sardor Isle and the Feralas mainland. Both docks use UI map 1444
and assignment 46754. Path 303 supplies stops 6817 and 6822 at normalized
points `(0.3100774, 0.3951023)` and `(0.4312656, 0.4275857)`. Several
conservative inland rectangles and the dock areas distinguish the shores.
The player's localized subzone can corroborate a nearby dock. The Isle of
Dread and unreviewed shoreline are outside the shore classification.

The arrow and markers point to the departure dock when both shores are
established and a qualifying direct flight or return is unavailable. A
current position in the Feralas part of the Veiled Sea near the passenger
loop can show the landing, without a steering arrow or a boarding claim.
When the position places the player on the destination shore, the cue
returns to the original objective. A finite session or reset requires
measured time before starting the crossing. A quest receipt remains a
separate event. Native boarding and shore recognition remain in QA #11.
[Issue #377](https://github.com/felipebarbosa4/whatnow/issues/377) · [Feralas geography](https://classicwowforever.com/zones/feralas/) · [Dock corroboration](https://www.wowhead.com/forever/guide/flight-points-zeppelins-and-ships) · [Path stops](https://wago.tools/db2/TaxiPathNode/csv?build=1.60.1.71346) · [Map assignment](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346)

Pack `forever-71346.120` covers the Alliance Deeprun Tram between Stormwind
and Ironforge. For a verified goal in the other capital, the city approach
uses entrance trigger 2173 in the Dwarven District or trigger 2175 in
Tinker Town. The existing arrow, world map and minimap use that approach
when the current map frame matches. An available qualified flight or bind
return keeps its existing priority. The tram uses no fare. Its unmeasured
wait and ride cannot satisfy a timed outbound journey.

Inside map 369, the current task determines the destination. The exit
bearing uses trigger 2171 for Stormwind or 2166 for Ironforge. It requires
a matching native position on the destination platform within 80 yards
and 12 yards vertically of the exit. The indoor cue uses a floating arrow
and yards without plotting an outdoor pin. An unreadable interior position
leaves **Check tram platform**. The guide resumes the original task when
the player exits in the destination city. Arrival leaves quest completion
pending. Signed-in platform and map behavior remains in QA.
[Issue #375](https://github.com/felipebarbosa4/whatnow/issues/375) ·
[Forever tram route](https://foreverwowmap.com/routes/stormwind-to-ironforge/) ·
[Build-pinned town and exit triggers](https://wago.tools/db2/AreaTrigger/csv?build=1.60.1.71346) ·
[Build-pinned city map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346)

Alpha.327 measures complete entrance-to-exit trips through the two reviewed
platforms. Three recent observations in the same direction and at matching
exit points qualify the longest interval plus two minutes when the character
is near the entrance. For a more distant supported quest stop, the planner
requires a timed local approach from that exit. Details presents the measured
range and allowance. The underlying catalog and signed-in acceptance remain
unchanged. [Tram scope and QA #375](https://github.com/felipebarbosa4/whatnow/issues/375) ·
[Build-pinned interior position fields](https://raw.githubusercontent.com/Gethe/wow-ui-source/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2567)

The current plan can guide a first flight into a covered ferry departure
from another map. A reachable normal offer must match the terminal node,
faction, landing map and fare limits. The terminal's native zone listing
can confirm the landing frame when the open map omits it. A conflicting
frame prevents the connection. Supported terminal IDs include Ratchet
`80` for both factions, Booty Bay `19` for Alliance and `18` for Horde,
and Menethil Harbor `7` and Theramore `32` for Alliance.

When a suitable direct route or offered feeder is unavailable, a solo
player's observed ready return can reach a confirmed bind in a crossing
departure zone. Save preferences, the selected finish and live readiness
govern that return. Unknown approach or service time withholds a first
leg under an explicit time cap. One flight ledger stays attached to the
quest through the transfer. At the port the cue asks the player to check
the crossing. Native position governs the next move and the actual reward
receipt confirms the quest.
[Build-pinned taxi node records](https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71346) · [Build-pinned open and zone taxi observations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua)

Auto can recommend the observed ready return for the current destination
even when another quest is closer to that bind. An explicit save choice
continues to reserve it. The return and flight branches require supported
current access and keep unmeasured travel times unknown. Arrival and the
quest reward remain independent.

For a current cross-map goal in the confirmed bind frame, a readable active
Hearthstone cooldown schedules one native item recheck. The due time stays in
the current client session. The normal cue stays on the current route until
the game reports readiness and usability. Changed evidence, an explicit time
limit with unknown fit, a reserved return, a pause or leaving the world can
retire that check. No itinerary duration or future arrival is inferred.
[Build-pinned item cooldown declaration](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L434) · [Native cancellable timer usage](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseBuyDialog.lua#L267)

The Hearthstone range uses the same seven-day policy as flights. Samples need
the same build, mode, faction, origin map, native item spell and confirmed bind.
A matching successful cast, current cooldown and first position at the bind
are separate inputs. When no bind position is confirmed yet, the first
readable position on another map can establish it if the current subzone
matches the unchanged native bind name and the item's cooldown has started.
The confirmed position lasts for the current session and scope. Rebinding or
a different readable bind, build, faction or game mode drops that evidence.
An unavailable server timestamp withholds the stored timing sample. WhatNow
retires incomplete attempts after two minutes and discards observations on
cancellation, a different transfer destination
or reload. The comparison only covers the currently proposed destination. A
paid flight needs a clearly shorter matched range to displace an otherwise
usable free return when both fit the current limit.
[Build-pinned item spell](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L970) · [Player spellcast events](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4622) · [Current bind name](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua#L253) · [Current subzone](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ZoneScriptDocumentation.lua#L41)

An explicit finish request uses the active finite goal's native receipt
before guiding to the confirmed bind or an outdoor point the player marked.
Arrival needs a current matching map frame and a position within 30 yards.
Marking the goal done manually leaves the finish pending. A deliberate early
return preserves the original goal and the flight ledger.

When a single ready hand-in provides the final location, the prospective
travel cap includes zero extra travel for a finish near that hand-in, or
the upper measured Hearthstone duration from that map. A mark within the
arrival range of the current confirmed bind uses the same observations as
a bind finish. A distant mark, unconfirmed or changed bind, or explicit
Hearthstone reservation withholds that forecast. The marked point still
governs the arrival check. The combined time
uses the greater of the outward flight's high estimate and the current
remaining cooldown, then adds the measured return. If readiness is the
only time blocker for a current offer, WhatNow schedules a fresh check
and evaluates the route and fare again. The return still needs its own
item check. Activity time, unrelated routes and unreadable or incompatible
positions stay unknown.

A paired bind finish commits the current and next ready solo hand-ins with
distinct native quest occurrences. Reward receipts move the sequence forward.
The same fare ledger covers both hand-ins and the final return. A server
observation at selection anchors the optional time cap through reload.
The older saved-state reader can preserve the paired request. The bundle
confirmation is written only after both client receipts are recorded.

A ready ordinary quest selected for a finish can recover its hand-in from
character history after a missed event. When the finish is chosen, the addon
records the exact accepted occurrence after a readable incomplete character
flag, ordinary quest frequency, active membership and explicit non-account
and non-repeatable reads. The same build and game mode must later report the
quest inactive and its character flag completed. Missing log rows, recurring
quests and changed occurrences leave the hand-in pending. A history-based
confirmation records no cash award. A later turn-in event can supply the
actual amount. Each paired receipt and final arrival remains independent.
[Build-pinned quest log declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L916)

Automatic guidance uses the same history check for the current accepted
ordinary quest. It can record the initial incomplete evidence during
objectives or turn-in. If another quest becomes current, the original
flight allowance retains its checked occurrence. A confirmed reward
can then renew that allowance for the new quest from current unreserved
cash while carrying forward total observed spending. The persisted
checks match the exact accepted occurrence, client build and game mode
after reload. A new acceptance has its own receipt.

For other accepted quests with a readable Daily or Weekly designation,
the planner checks the current window. A weekly occurrence uses the
native reset start. A daily occurrence uses the native remaining seconds
sampled between matching whole-second server timestamps. A two-second
margin preserves uncertainty near the boundary and tolerates rounded
reads of the same window. The planner keeps the window in the
character-local save with its build and game mode. It checks the next
boundary from the client and only advances with a fresh accepted quest
and distinct period evidence. A matching actual turn-in records the
reward. Unreadable or conflicting evidence yields one short check.
Existing In Demand timing and rolling recipe cooldowns retain their
independent evidence.
[Build-pinned quest frequencies and event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua) · [Build-pinned date and time API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua) · [Build-pinned server clock](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua) · [Official Forever hotfixes](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-december-8-2026)

When the first hand-in is near the confirmed bind, WhatNow can compare
the live flight and Hearthstone through the same later hand-in and finish.
Recent character-local observations can supply more than one directed
onward or return flight. Both exact nodes need current discovery and map
positions. Each fare forecast requires at least two confirmed fares for
that direction in the current build, mode and faction. Matched successful
casts retain the remaining cooldown at bound arrival. The comparison
includes possible cooldown waits, the fare allowance and current cash
reserves. Overlapping choices preserve Hearthstone. An elapsed cap needs
timing coverage for every proposed travel leg. Each departure needs its own
current offer and fare or a fresh readiness check. Hand-in duration and
unmeasured local approaches can add time.

A ready Hearthstone can start this itinerary when its measured path through
both hand-ins and the finish meets the travel limit and fare allowance. The
comparison evaluates that path when the taxi map is closed, the current
flight is too expensive or its timing is unverified. Preserving Hearthstone
remains the choice when two qualified ranges overlap or the player has
explicitly saved it.
[Pinned flight-map interface](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua) · [Pinned item cooldown](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L434)

A cross-map daily or weekly hand-in requires measured arrival before its
current reset, including when pinned or paired with a finish. An explicit
return uses the play window, so the return can occur after the quest reset.
Two hand-ins in an itinerary each have their own arrival limit. The planner
rechecks at the earliest point when the measured route would reach a reset
or exceed the play window. It withdraws the route and prospective fare and
keeps the quest and finish requests. The player's interaction time remains
additional. [Native reset clocks](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua#L93) · [Live acceptance #223](https://github.com/felipebarbosa4/whatnow/issues/223)

Two accepted quests can share a stop when their current phase and native
waypoint agree. The planner keeps the selected action and groups a comparable
quest in the on-demand Next view. It follows through only after the client
confirms objective completion or a quest reward and the player remains
near the shared point. It checks the companion again before advancing.
Item objectives, required money, missing values and incompatible map frames
preserve separate guidance. [Quest log interfaces](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua)

Auto and Quest focus can use a nearby ordinary start when the client
reports an empty quest log. The current-map position must be comparable,
with an unambiguous start marker within 250 yards. The distance bound is a
planning choice. The marker leads to checking the giver. It leaves quest
progress and the travel ledger untouched. An open eligible offer in gossip
or quest details can prompt review. An ordinary untagged detail can prompt
acceptance once its native button is visible and enabled and the log has
space. PvP, auto-accept and restricted observations keep the details at
review. The button and pane changes recheck the cue. A matching accepted
quest can carry the player's pickup pin into the current objective.
[Start marker fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestInfoSharedDocumentation.lua#L27) ·
[Current gossip rows](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua#L33) ·
[Accept control and PvP confirmation](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua#L622)

The current visible ordinary quest can show its tracker item when the exact
link matches the current journal entry. A native visibility flag can keep the
icon after objective completion. A stale or restricted link returns the cue
to its quest icon. This item is informational. Item loss, tooltips and icon
clicks leave readiness and the reward ledger to their own observations.
[Tracker item visibility](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FrameXMLUtil/Mainline/QuestUtils.lua#L366)

The current accepted quest can show a reviewed collection item when each
required item matches a unique journal entry by name, type and quantity.
Readable progress determines the first missing item in journal order.
Known tracker, attunement and upgrade cues keep their priority. The
quest log still governs readiness and the turn-in event records completion.
The reviewed quests cover Westfall Stew, Red Leather Bandanas, Plainstrider
Menace, Raptor Thieves and both first A Plague Upon Thee quests. The Empty
Termite Jar is supplied by the quest and the collection cue uses the termites.
[Collection issue and sources](https://github.com/felipebarbosa4/whatnow/issues/159)

Other ordinary accepted quests can use exact item links from the visible
quest giver progress pane. The adapter checks the current quest ID before
and after reading the required items and respects the native visibility
flags. The journal must confirm each linked item by name and quantity.
The link stays scoped to that acceptance in the current world session.
A new acceptance, hidden requirements or an inconsistent journal prevents
the old link from giving collection guidance.
[Native collection issue and sources](https://github.com/felipebarbosa4/whatnow/issues/163)

A confirmed quest occurrence, deliberate stock target or recognized Onyxia
preparation can anchor the ordinary-flight allowance. A passive cue leaves
the current ledger in place. Foreground changes carry the allowance until the
bounded goal has matching completion evidence. Legacy pickup or verification
keys can move to a scoped intent with their original balance and expense history.

The [Hyjal mail route report](https://www.method.gg/wow-forever/get-a-free-18-slot-bag-and-running-speed-trinket-in-wow-forever-hyjal-quest-chain)
and [quest-ID cross-reference](https://pd.zroot.it/forever/quests/93406)
cover the level-56 chain for Alliance and Horde.

The dungeon planner supports Blackrock Legal Records, Ancient Elven
Curiosities, Plague Records and Titan Relics when the client shows a current
offer or accepted occurrence. The pack lists three boss items per variant.
An accepted quest needs a matching weekly frequency and a readable reset
start before the planner identifies its occurrence. The next named dungeon
uses current item objectives. When the character and party are already in an
identified instance or wing, its missing item takes precedence over the pack
order. Group confirmation belongs to that one occurrence. A ready turn-in identifies
Booty Bay and uses the native quest waypoint when it matches that map frame.
A receipt can complete only the occurrence in the observed current window.

The supported entry checks cover the Seal of Ascension for Upper Blackrock
Spire, the Skeleton Key for Scholomance and the Crescent Key for Dire Maul
North and West. The addon checks the player's current carried item for the
pending stop. If the player has confirmed the group and the item is
unreadable or absent, **Check dungeon entry** asks the group to confirm who
can open that gate. An explicit access confirmation applies to that stop
and occurrence. A changed group, role or loadout requires new confirmation.
The gate interaction remains a live-client acceptance case.
[Upper Blackrock Spire entry](https://www.method.gg/wow-forever/how-to-get-the-seal-of-ascension-for-upper-blackrock-spire-in-wow-forever) ·
[Scholomance entry](https://wowfwiki.com/index.php?title=Scholomance&oldid=131978) ·
[Dire Maul wing doors](https://www.warcrafttavern.com/forever/guides/dire-maul)

### Dire Maul class-book trinkets

Pack `forever-71346.115` follows the nine distinct Royal Seal of Eldre'Thalas
quests. The game supplies the carried starter, available log slot, active
quest and readiness. A confirmed empty trinket slot can prioritize the book
in Auto. The exact class trinket in inventory or equipment and personal
completion evidence prevent duplicate guidance. Each class uses its own item
icon and named Lorekeeper. The player opens the book and accepts the quest.
[Pinned starter items](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) ·
[All nine Forever rewards and recipients](https://dailyrespawn.com/article/how-to-get-the-royal-seal-of-eldrethalas-in-wow-forever-dire-maul-class-books-fo)

A carried Crescent Key qualifies the reviewed North entrance. A set play
window permits the nearby outdoor approach. While inside the confirmed
wing, the game must supply both a matching indoor map position and a quest
point on that map to draw the bearing. The named Lorekeeper and the North
library shortcut remain available when indoor map geometry is unavailable.
The native quest receipt confirms the hand-in. The packaged replay covers all
nine classes, both factions and the exact predecessor. Signed-in quest and
navigation checks remain open.
[Forever library access](https://www.icy-veins.com/wow-forever/news/behind-on-gear-in-wow-forever-dire-maul-has-a-trinket-for-your-class/) ·
[Pinned map interfaces](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua) ·
[Issue #358](https://github.com/felipebarbosa4/whatnow/issues/358)

### Equipment from Pix Xizzix

In PvE or Both, Auto and Gear can point to nearby Pix Xizzix when the
character's native Tarnished Undermine Real balance reaches its holding
limit. The visit uses the reviewed Stranglethorn Vale approach. At the open
matching merchant the addon uses current single-item offers payable entirely
in Reals. Auto reviews an affordable stat gain for supported armor and
accessory slots with readable gear, current stock and general bag space.
Occupied slots require comparable stats and readable equipment sets. Shared
item limit categories and unverified comparisons stay available for manual
inspection in the merchant window. The player controls purchases and equips.

Details show the price, wallet and observed gain for the selected item.
The saved offer follows the exact observed item variant in a carried bag
through vendor closure and reload. An equipped match retires the suggestion.
The Lua replay covers the shared path for all nine classes. Signed-in QA
tracks the native window, exact link behavior and transaction events.
[Currency record](https://wago.tools/db2/CurrencyTypes/csv?build=1.60.1.71346) ·
[Pix Xizzix scope](https://github.com/ATTWoWAddon/AllTheThings/blob/f9f3fc6516e06bde81b2ad5e588af28fa4f318e6/.contrib/.db/forever/expansion%20features/undermine%20trader.lua#L186) ·
[Acceptance](https://github.com/felipebarbosa4/whatnow/issues/241)

Pack `forever-71346.82` continues an exact Pix equipment quote when the
player pins it. The saved goal survives leaving the vendor and reloading.
While short of Reals, the planner can follow a suitable ready In Demand
reward or an already confirmed, covered boss route. The existing group,
entry and session limits apply. An unlocked Real slot in the current loot
window can supply the next action. Wallet reads determine what the player
can afford, and the merchant supplies a fresh comparison and price.
The exact carried or equipped variant establishes item acquisition.
[Issue #291](https://github.com/felipebarbosa4/whatnow/issues/291) ·
[Forever Real sources](https://www.method.gg/wow-forever/tarnished-undermine-reals-in-wow-forever-how-to-farm-them-and-all-items) ·
[Native loot pane](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/LootFrame.lua)

Pack `forever-71346.113` adds 30 reviewed daily Real flags across Blackrock
Depths, Blackrock Spire, Dire Maul, Scholomance, Stratholme, Sunken Temple,
Blackmaw Hold and The Shaper's Terrace. Each match uses the build-pinned
encounter and quest records. Spell-effect rows corroborate 27 matches. The
other three have matching quest records and documented Forever observations.
[Forever flag associations](https://github.com/ATTWoWAddon/AllTheThings/blob/c12d641/.contrib/.db/forever/expansion%20features/undermine%20trader.lua) ·
[Pinned quests](https://wago.tools/db2/QuestV2/csv?build=1.60.1.71346) ·
[Pinned effects](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71346)

**Journal → Reals** shows confirmed personal flag status for the native daily
window. For funding a pinned item, a suitable boss visit can take priority
while its flag reads clear and any measured visit fits the current reset.
The existing session and access checks still apply. Some flags change on a
kill while loot is still unclaimed. A currently unlocked Real slot in the
native non-item loot window can show **Loot Reals** independently. The wallet,
weekly reward receipt and exact equipment acquisition keep their own evidence.
The packaged replay covers changes of daily window, unknown and account flags,
funding limits, actual loot-slot state, PvP isolation and rollback. Signed-in
coverage for this slice remains in #11.
[Flag timing](https://github.com/ATTWoWAddon/AllTheThings/releases/tag/5.5.2) ·
[Native loot events](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/LootDocumentation.lua) ·
[Issue #354](https://github.com/felipebarbosa4/whatnow/issues/354)

### Weekly entrances and in-progress objectives

The In Demand weekly has a reviewed approach to Pix Xizzix in Booty Bay.
When a solo player is nearby and the current weekly window and quest-log
space are readable, Auto can suggest checking the offer. The matching
native offer establishes acceptance. A Pix pane with no weekly offer or a
recorded reward in the current week suppresses the visit until the next
known window. A ready hand-in prefers the native mark and can use the
reviewed approach when the mark is unavailable. The cue shows the
Undermine Satchel for the offer and hand-in. The dungeon objectives keep
their own group and session checks. [Pinned giver, approach and reward](https://github.com/ATTWoWAddon/AllTheThings/blob/f9f3fc6516e06bde81b2ad5e588af28fa4f318e6/.contrib/.db/forever/expansion%20features/undermine%20trader.lua#L90) · [Blizzard reset note](https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-december-4-2026) · [Issue #239](https://github.com/felipebarbosa4/whatnow/issues/239)

Pack `forever-71346.53` associates all twelve items with their game maps
and group listings. A confirmed group can get a local arrow to a single
matching native entrance. Upper and Lower Blackrock Spire share one portal.
Dire Maul and Stratholme use reviewed outdoor approaches to their public
main gates. These approaches lead to a named wing check at the gate. The
public Stratholme approach leaves access to the internal gates for the
group to confirm.

Starting with alpha.104, the two public gates can also be destinations while
the confirmed group is in another zone. The destination map needs readable
dimensions. The travel planner can guide the player to a discovered nearby
flight master, recommend a current flight within budget, and show the gate bearing
once the player reaches the destination map. A fare reservation is separate
from payment and a gate arrival is separate from dungeon progress. Packaged
replays exercise these transitions. Signed-in checks are tracked in
[#202](https://github.com/felipebarbosa4/whatnow/issues/202) and
[#11](https://github.com/felipebarbosa4/whatnow/issues/11).

The current party instance must match the item. A separate wing listing
or a matching current boss can identify a target on a shared map. The
generic Stratholme listing needs the boss to identify its wing. A timed
session can continue a confirmed objective from inside the appropriate
instance. Planning a new run still requires feasible timing. The client
must report the collected item and the later quest receipt independently.

Alpha.105 uses the same distinction for the selected Blackstone Ring,
Beaststalker's Tunic and Crescent Key goals. Maraudon uses the current
party map. Upper Blackrock Spire and Dire Maul East also need a matching
wing or current objective evidence. While time remains, a current group
can keep the in-place objective visible. An ambiguous wing can prompt a
check. Time to finish and random item drops remain unknown. A finite window
also defers new Blackmaw Pouches runs. The current instance, sufficient
unprotected stock, and a ready exchange can each support an appropriate
action. [Equipment and key checks](https://github.com/felipebarbosa4/whatnow/issues/204) ·
[Blackmaw checks](https://github.com/felipebarbosa4/whatnow/issues/205)

[Build-pinned game maps](https://wago.tools/db2/Map/csv?build=1.60.1.71346) ·
[Build-pinned group listings](https://wago.tools/db2/LFGDungeons/csv?build=1.60.1.71346) ·
[Current instance data](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L103) ·
[Native entrance records](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterJournalDocumentation.lua#L26) ·
[Spire portal](https://wowcalc.net/en/forever/wiki/dungeons/blackrock-spire) ·
[Dire Maul approach](https://azeroth.wiki/forever/dungeons/dire-maul) ·
[Stratholme main gate](https://wowbocho.com/forever/dungeon/strat-main/)

The written sources disagree on faction assignment for Blackrock Legal
Records. The current character's offer and accepted quest determine
applicability. Current lockout status, reward value, drop odds and future
rotation remain unresolved in this pack.
[Blizzard's November 13 reset entry](https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-december-8-2026) ·
[Pinned Forever quest and item records](https://github.com/ATTWoWAddon/AllTheThings/blob/f9f3fc6516e06bde81b2ad5e588af28fa4f318e6/.contrib/.db/forever/expansion%20features/undermine%20trader.lua) ·
[Forever dungeon and wing references](https://wofwforever.com/en/guides/wow-forever-weekly-dungeon-quest/) ·
[Stranglethorn Vale map frame](https://pullwise.gg/forever/zones/stranglethorn-vale)

The Upper Spire key chain covers Seal of Ascension quests 4742 and 4743
for both factions starting at level 57. The current offer, accepted log and
previous quest receipt determine pickup and progression. The Lower Spire
hand-in checks the three carried gemstones and the Unadorned Seal. A
carried Vaelan's Gift can prompt the player to open it. The Wyrmbog objective
needs current forging supplies and group readiness. The second hand-in
checks the forged seal. Possession of the finished ring completes the
access preparation intent. The player performs every group and quest action.
[Part one](https://db.icy-veins.com/wow-forever/quests/4742) ·
[Part two](https://db.icy-veins.com/wow-forever/quests/4743) ·
[Forging supplies and stops](https://www.method.gg/wow-forever/how-to-get-the-seal-of-ascension-for-upper-blackrock-spire-in-wow-forever)

The Scholomance key tracks use eight distinct quests per faction. Alliance
starts with 5092 and 5097 at Chillwind Camp. Horde starts with 5096 and 5098
at the Bulwark. The level-50 opening leads to the level-55 key quests, ending
with 5505 or 5511. The fragment and forge checks use 15 Skeletal Fragments,
one mold and two Thorium Bars in carried inventory. The live fee and current
budget govern the mold hand-in. The Araj objective keeps group preparation
separate from the scarab hand-in. The final quest receipt and current
Skeleton Key possession remain separately visible.
[Forever quest and entrance reference](https://www.wowhead.com/forever/guide/scholomance-dungeon-overview-location-rewards#the-key-to-scholomance-questline) ·
[Pinned quest identities](https://wago.tools/db2/QuestV2/csv?build=1.60.1.71346) ·
[Alliance forge requirements](https://db.icy-veins.com/wow-forever/quests/5801) ·
[Horde forge requirements](https://db.icy-veins.com/wow-forever/quests/5802)

The Crescent Key track covers both factions. Enter Dire Maul East from the
Maul arena in Feralas, find Pusillin and follow the encounter. North and West
can use the key. The route planning level is 54. On the shared party map
429, a readable dungeon ID of 33 establishes East. If the wing ID is
unavailable, the exact Pusillin target on that map can still support the
encounter cue. A conflicting wing withholds the target cue. No in-dungeon
bearing is authored. The book quest has its own receipt. The key goal checks
current carried count and preserves saved progress and weekly access.
[Forever East route](https://www.wowhead.com/forever/guide/dire-maul-warpwood-quarter-east-dungeon-overview-location-rewards) ·
[Pusillin and the key](https://db.icy-veins.com/wow-forever/npcs/14354) ·
[Party map](https://wago.tools/db2/Map/csv?build=1.60.1.71346) ·
[Dungeon listings](https://wago.tools/db2/LFGDungeons/csv?build=1.60.1.71346) ·
[Level tuning](https://wago.tools/db2/ContentTuning/csv?build=1.60.1.71346) ·
[Instance API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L103) ·
[Creature GUID format](https://warcraft.wiki.gg/wiki/GUID#Creature)

Blizzard's [Forever raid announcement](https://news.blizzard.com/en-us/article/24320506/world-of-warcraft-forever-raids-go-live-december-9)
lists the two Onyxia preparation routes and requires each player to carry a
Drakefire Amulet. The [Forever quest chain guide](https://playermanual.com/games/world-of-warcraft/forever/dungeons-raids/raid-access/)
and [march variants](https://wowfwiki.com/wiki/The_Great_Masquerade) identify the
alternative Alliance march and the three parallel Horde skull quests. Current
character history, active quest state, visible offers and available slots drive
the next pickup. Possession completes the amulet preparation goal. A rewarded
final quest with unreadable or absent possession calls for an inventory check
when the user focuses on unlocks or Onyxia. Blood and Thunder begins the
Horde chain at Warlord Goretooth. The actual Warlord's Command starter,
accepted quest or prior reward can establish that the character has reached
the next stage. The introduction keeps its own receipt.
[Forever introduction record](https://zephras.com/forever/enUS/quest/98325/)

Raid focus checks the announced December 9, 23:00 UTC opening against
current server time for The Barrow Deeps, Hyjal Summit and Onyxia's Lair.
For saved-instance guidance, the native response is scoped to the selected
instance map and expires after two minutes or at the observed lockout
expiry, whichever comes first. Missing response fields keep the associated
state unknown. An empty readable list describes the player's own saves.
Group compatibility and actual entry require current game evidence. For a
formed group within the raid size limit and a fresh personal save read,
guidance can offer a local entrance check after the opening. Details include
Mount Hyjal, Winterspring and Blackmaw Hold for Barrow Deeps, Nordrassil for
Hyjal Summit and Dustwallow Marsh for Onyxia. The outdoor direction requires
a unique current map marker linked to the exact raid through its game-map
and journal IDs. A confirmed Blackmaw Hold party instance supplies a named
approach. The group verifies passage and access. Only observing the selected
raid instance advances to encounter review.
[Blizzard's raid announcement](https://news.blizzard.com/en-us/article/24320506/world-of-warcraft-forever-raids-go-live-december-9) · [Build 71346 game maps](https://wago.tools/db2/Map/csv?build=1.60.1.71346) · [Build 71346 UI maps](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346) · [Native entrance provider](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedMapDataProviders/DungeonEntranceDataProvider.lua) · [Native saved-instance lookup](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua#L214)

Alpha.196 also recognizes an already active instance of each of these
three raids in Auto with PvE or Both. The raid cue keeps the saved
routine available for return after leaving. A raid roster outdoors or an
unmatched instance is insufficient evidence. Details shows a readable
personal save and its observed reset. More lists named encounter states
when the optional saved encounter API supplies a complete, consistent
list for a unique current save. This covers personal saved encounters.
The group and the game determine the group's actual lockout and next
encounter. A successful event from the matching instance and difficulty
invalidates older data and requests a new native report. The report
supplies personal credit. The lockout remains ephemeral across resets.

The release and instance mappings reuse the build 71346 evidence above.
The packaged replay covers the current instance, personal save, reset,
unreadable and duplicate data, and successful-event refresh. The
optional per-encounter method uses the public signature documented for
WoW. Authenticated Forever exposure remains in QA.
[Native raid frame](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_RaidFrame/Mainline/RaidFrame.lua)
· [Encounter event signature](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua)
· [Saved encounter API](https://warcraft.wiki.gg/wiki/API:GetSavedInstanceEncounterInfo)
· [Issue #391](https://github.com/felipebarbosa4/whatnow/issues/391)

Pack `forever-71346.98` covers Brooch of the Wardens preparation for both
factions. The party checks its personal saves and the outer raid entrance.
The prison goal checks the five carried shard items against their
shared native item effect. The item cue needs unprotected stock and a
current usable item read. The two Secret of the Barrow Deeps quests use
character history, the verified Thera camp, current quest readiness and
shared item reservations. An eligible Filigree inspection can show a quote
from the matching quartermaster's merchant pane. The carried Brooch
confirms key possession. The group still confirms the door in the raid.

The Unsullied Owl Statuette has a separate current quest and reward. Auto
can offer it near the camp, and Reputation or Barrow Deeps focus can use
the normal travel planner. The current client rank remains authoritative
after the delivery. Native item use, merchant, route and door checks
remain in QA. [Brooch item](https://db.icy-veins.com/wow-forever/items/277136) ·
[First quest](https://db.icy-veins.com/wow-forever/quests/96265) ·
[Materials quest](https://db.icy-veins.com/wow-forever/quests/96266) ·
[Statuette quest](https://db.icy-veins.com/wow-forever/quests/97267) ·
[Issue #324](https://github.com/felipebarbosa4/whatnow/issues/324)

When the current Hearthstone is unavailable, a Shaman with a readable and
usable Astral Recall can use the same verified bind as a return option. The
planner rechecks readiness after spell, cooldown or form changes and respects
the existing return reservation. It leaves future cooldown interactions
unmodeled. Spell identity and destination semantics come from the [Forever
client-table record for Astral Recall](https://bindonforever.com/spell/556).

The Mage travel option covers Stormwind, Ironforge and Darnassus for
Alliance, and Orgrimmar, Thunder Bluff and Undercity for Horde. The current
step must already have a matching city map. The player needs the applicable
level, a learned spell in the active player spellbook or flyout, readable
usability and cooldown, and one carried Rune of Teleportation after protected
stock and existing plan reservations. A matching cast can temporarily replace
the action cue with **Teleporting**. Arrival guidance reads the actual map and
position. Quest completion still needs its own receipt.

A ready Hearthstone at a confirmed bind suitable for the same goal takes
precedence over the teleport when the player has left it available. A ready
teleport can serve that same destination after the player saves Hearthstone.
Full journey time remains unknown, and the diagnostic reports readiness
without the city or reagent count. Dalaran's landing remains unverified.
[Capital UI maps](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346) ·
[Spell names](https://wago.tools/db2/SpellName/csv?build=1.60.1.71346) ·
[Rune requirements](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71346) ·
[Build-pinned spellbook](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellBookDocumentation.lua)

Both factions can receive a Teleport: Moonglade cue for a current point on
UI map 1450. WhatNow requires a Druid of at least level 10 with the exact
learned spell. A readable caster form, sufficient native power and clear
cooldown gate the next cast. A matching player cast changes the cue while
it is underway. Verified arrival allows local direction and the separate
quest receipt still governs progress. Total travel time remains unknown.
[Forever spell record](https://zephras.com/forever/enUS/spell/18960/) · [Build-pinned UI maps](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346)

The pack identifies local linen sources in Westfall and Loch Modan for
Alliance and in the Barrens and Tirisfal Glades for Horde. It matches the
current English map name and faction, then applies a conservative character
level floor. Named destinations use drop observations recorded by Efficient
Games EG Link (CC BY 4.0). [Linen Cloth records](https://efficient.games/wowf/items/id2589)

A measured session records elapsed time, net carried linen and actual purse
change. A readable stream of wallet updates shows cash added and removed
when it reconciles with the final balance. Repairs or other costs charged to
the wallet in the interval are included in the purse change. The separate
vendor outcome adds only the estimated value of unreserved unsold added
cloth. Travel outside the interval and supplies used from stock remain
unpriced. Mail or quest activity can leave the purse change unattributed.
A same-site sample with no net cloth gain or a wallet loss beyond the
observed vendor estimate can prompt a check of another eligible source.
Older map-only samples remain available as history. A confirmed Auction
House purchase interrupts the farm sample.

Alpha.270 keeps the last verified stock and purse measurement when the
closing callback is late. Alpha.276 also retains that measurement when a
required input is unreadable at the deadline or the farm timer becomes
unavailable. Details leaves the final target result unconfirmed, so the
sample cannot trigger a missed-target reroute. Changing the play window
checks the existing run before applying the new setting. The packaged
replay covers each clock, exact and delayed deadlines, transient and
terminal unreadable inputs, and confirmed scope changes. Signed-in coverage
stays in
[#11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Issue #178](https://github.com/felipebarbosa4/whatnow/issues/178)

Gold focus can read Linen Cloth, Felcloth and Runecloth asking prices from the open native
commodity buy view. For an exact quantity, the estimate needs enough
eligible stock in the first 32 returned tiers, with self-owned units excluded.
Unreadable tiers end the estimate where coverage becomes uncertain. Use is
scoped to the current connection and view. WhatNow expires a listing 30 seconds
after an item-specific result and keeps observations in memory. Gold focus
keeps its current quest or local farm when an asking price changes. The
current price or its absence appears in details while the matching buy view is
open and no timed farm measurement is active. If there is no stronger Gold
step, that view can serve as a review cue with the current item's icon and
native tooltip. Details can show the client vendor price multiplied by current
unreserved carried stock. Realized proceeds and sale time remain unknown from
listings.
[Auction interfaces](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua) ·
[Native commodity view](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseCommoditiesBuyFrame.lua) ·
[Native commodity aggregation](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseUtil.lua#L193) ·
[Felcloth commodity classification](https://azerite.exchange/forever/items/14256?group=123&region=us)

In Gold focus, the mailbox can use the native seller invoice currently open.
The sale amount less the invoice commission gives net sale proceeds. The
returned deposit increases the mail settlement separately. An open pending
invoice stays in Details while another Gold activity is available. With no
other verified work, **Review pending sale** can fill the cue. **Collect auction
mail** needs a matching money attachment and respects a valid pin. The current
purse remains the source for spending. The adapter keeps
no seller or buyer identities, message content or invoice records.
[Native invoice arithmetic](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L790) ·
[Build-pinned mail declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua)

At an open merchant in Gold focus, **Review vendor value** can show the
current value of unreserved Linen Cloth, Felcloth and Runecloth. Only readable,
sellable stacks in carried bags qualify. Protected stock and the materials
for a saved stock recipe remain available for the recipe.

The addon confirms a supported merchant sale or buyback when the native
buyback rows, carried stock and copper movement agree in one current
merchant visit. The short observation window lets the separate native
events arrive without carrying an unfinished receipt across visits. A
full unchanged buyback list leaves the sale unconfirmed. The most recent
confirmed transaction is available in Details alongside the current purse.
The player controls the sale and buyback. Signed-in behavior remains in QA.
[Native buyback display](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L416) ·
[Native carried item fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L769) ·
[Acceptance](https://github.com/felipebarbosa4/whatnow/issues/247)

Pack `forever-71346.110` connects full regular bags to a nearby merchant in
Gold focus. **Find merchant** uses the reviewed point and readable faction
standing. The approach is local and a finite play window restricts it to
arrival range. The current carry must include an unlocked, unbound,
positively valued whole stack in a regular bag that can be spared after
material reserves and the saved recipe. **Review vendor stack** shows the
current stack value at an open merchant. A confirmed free slot clears the
bag-space step and normal Gold planning resumes. The ended measurement and
its receipt remain separate. Initial directions cover Everlook, Light's Hope
Chapel and three previously reviewed capital or Gadgetzan vendors.
[Issue #348](https://github.com/felipebarbosa4/whatnow/issues/348) · [Wixxrak](https://azeroth.wiki/forever/map/winterspring/wixxrak) · [Jessica Chambers](https://kovarel.com/wow-forever/npcs/16256-jessica-chambers)

An item ID can refer to more than one carried variant. An explicit item link
can select the wanted variant as long as it stays in an ordinary bag. The
comparison shows observed changes and readable single-sided values for
primary attributes, armor, bonus armor, block value, school resistances and
directly reported attack, ranged attack, spell damage and healing bonuses.
Spell Power and individual school values keep their reported identities.
Known losses and incomplete observed combat bonuses withhold a passive gain.
The same observations are available when inspecting current quest rewards.
It compares a carried two-handed weapon with the original main and off hand
together. Combined deltas require readable values for both slots, with zero
contribution only for a confirmed empty slot. A readable combat or defensive
bonus on one hand can still appear when the combined total is incomplete.
One-hand layouts require a supported retained hand and dual wield where applicable. A
ranged comparison requires the character's current ranged slot.
Paired choices retain separate results and surface a confirmed conflict in
the same one-item category. Item effects, role-specific performance and
limits involving other slots remain outside this scope.
[Camelot Paper Doll](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua) · [Item interfaces](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua) · [Build 71346 stat names](https://wago.tools/db2/GlobalStrings/csv?build=1.60.1.71346)
[Earlier Forever spell-key observations](https://www.curseforge.com/wow/addons/gearmatic/files/9673823/additional-files)

The Dungeon Set 1 and 2 threshold data covers 36 build records across all
nine classes. A comparison matches the numeric set ID from the exact
client item row. Sets with the same name may have different thresholds.
Relevant comparisons count the eight worn armor slots once per snapshot.
The count requires a known empty slot or readable item identity and set
metadata in each slot. A change across a covered threshold appears in
details. An affected worn set with unreadable counts or an unmodeled bonus
needs review. A definite or unresolved loss keeps the replacement from
being promoted as a gear gain. Saved player loadouts still provide their
own retention advice. The model leaves effect strength open for the player.
[Native set ID](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L626) ·
[Set identity and membership](https://wago.tools/db2/ItemSet/csv?build=1.60.1.71346) ·
[Thresholds](https://wago.tools/db2/ItemSetSpell/csv?build=1.60.1.71346) ·
[Armor slots](https://wago.tools/db2/Item/csv?build=1.60.1.71346)

Auto and Gear focus can favor an accepted quest with a readable equipment
reward. The slice requires a native destination, solo monster objectives and
a confirmed zero quest-money requirement. The reward must meet the current
level and slot checks. The cue favors a positive comparison when the observed
stats show a gain without a loss and the relevant defensive values can be
compared. Qualifying fixed and choice rewards can supply the exact item icon.
When several choices show qualifying gains and no fixed item qualifies, the
current quest or required objective supplies the cue icon. The on-demand
**Rewards** view shows each comparable native row and its exact tooltip, with
fixed rewards and choose-one alternatives grouped separately. The same slot
comparison can show a mixed change, a retained item and a set threshold.
Other effects and role-specific performance stay open for review. The usual
reward event records the quest turn-in independently.
The player chooses the reward and any equipment changes. The diagnostic reports
whether a quest equipment comparison was observed and omits quest and item
identities.
[Quest reward lookups](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FrameXMLUtil/Mainline/QuestUtils.lua#L922) ·
[Native fixed and choice display](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Vanilla/QuestInfo.lua) ·
[Quest tooltip API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoDocumentation.lua#L751) ·
[Item tooltip data](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedXMLGame/Tooltip/TooltipUtil.lua#L7)

Auto and Gear can review a usable exact item from the normal carried bags.
An unlocked item can fill a known empty single slot. An occupied slot needs
readable comparable reported stats and a gain without a known loss. An item
that fills an empty slot takes precedence over purchase and unplanned craft
options for that slot. Explicit comparisons, selected crafts and unrelated
reservations retain their own behavior. The carried item and worn slot are
rechecked as the character's state changes. A cue requests review. Effects
and role-specific performance remain unmodeled.
[Pinned container and item lock interface](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua) · [Pinned equipment checks](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)

Alpha.184 adds passive reviews for an exact carried weapon, shield or caster
off-hand in PvE and Both. Current proficiency, usability, item limits and the
equipped layout qualify an empty slot. A one-handed weapon can fit the off hand
when the client confirms dual wield and a compatible main hand. An occupied
weapon slot needs equivalent placement, the same weapon family and comparable
listed DPS and stats. A two-handed item only uses this path when the off hand is
confirmed empty. Explicit comparison remains available for broader trade-offs.

Listed DPS uses the exact item-stats token for both items where available, or
the matched build's English tooltip line for both. A duplicate, restricted or
different variant does not establish a value. The recommendation preserves
known stat losses, saved sets and explicitly kept items as comparison gates.
One cue identifies the exact carried variant. Details shows the slot, reported
changes and listed damage when it is readable. Effects, weapon speed trade-offs
and build-specific performance remain for the player to assess. Native weapon
review, slot and proficiency acceptance stays open.
[Issue #367](https://github.com/felipebarbosa4/whatnow/issues/367) ·
[Build-pinned item stats](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua) ·
[Tooltip interface](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoDocumentation.lua) ·
[Listed DPS format](https://wago.tools/db2/GlobalStrings/csv?build=1.60.1.71346)

Alpha.185 adds exact carried ring and trinket reviews to Gear and Auto with
PvE or Both. Both slots must be readable. The review identifies an empty slot
or an occupied slot with an observed stat gain, no observed loss and no saved
equipment or explicit keep conflict. An empty trinket slot can use a passive
effect review when the item has a readable spell and its stats are unavailable.
Item effects and role fit remain for the player to assess. A shared or unknown
item limit, a unique copy in the retained slot or a known quest hand-in item
withholds the suggestion. Bag and equipment changes retire stale reviews.
Native item and slot acceptance stays open.
[Issue #369](https://github.com/felipebarbosa4/whatnow/issues/369) ·
[Build-pinned item spell, stats and limits](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L918)

Gear focus can offer the 10-slot Large Rucksack when it would improve a
general-purpose bag slot and the player has targeted the living, attackable
Foe Reaper 4000 in Westfall. The client must report that the target's tap is
available, and the character must be level 20 or higher. This level floor is a planning
policy. The gear recommendation uses a current vendor offer inside the
player's budget, a supported learned craft or an attainable quest reward
ahead of the drop. Drop probability, respawn time, location and combat costs
remain unknown. A matching item link in an ordinary carried bag can prompt a
bag upgrade review. Current bag capacity controls the following recommendation.
[Westfall creature observations](https://foreverdb.net/rare/573) ·
[Forever loot and capacity](https://foreverdb.net/item/933-large-rucksack) ·
[Build-pinned unit APIs](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua)

An open merchant can supply an ordinary single-slot equipment option. The
adapter joins the current row to its item link and verifies a one-item coin
offer, readable stock, current usability and a confirmed empty slot. It
considers the first 80 rows and prefers an eligible lower-price choice.
A suggested purchase also needs ordinary bag space, native affordability,
the player-set gear cap and cash after reserves. The whole queue respects
the same protected cash and unpaid fare. The gear cue remembers the advised
item ID. After closing or reloading, it can suggest reviewing a suitable
variant once the game shows it in your bags. Its effects and fit for a
specific role need separate review.
[Pinned merchant declarations](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MerchantFrameDocumentation.lua) · [Pinned structured merchant use](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L278) · [Forever API scope](https://warcraft.wiki.gg/wiki/API%3AC_MerchantFrame.GetItemInfo)

The 71346 client tables identify Woolen Cape recipe `2402`, output `2584`
and its back slot. One craft uses one Bolt of Woolen Cloth and one Fine
Thread. Auto or Gear can show a craft option from the player's own open
recipe, matching live schematic and exact usable output link. The option
checks the current empty slot, accessible bags and protected stock.
An explicit one-item request can keep Gear focus and reserve the materials
for the craft while excluding spending on a merchant item for that slot.
When a known usable merchant alternative is already carried, WhatNow
reviews it before recommending the craft. Carried or equipped cape evidence
confirms acquisition independently of opening or closing the recipe view.
The player chooses whether to craft or equip. Role weight, price and
unmodeled effects stay outside this comparison.
[71346 reagent table](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71346) · [71346 spell effect table](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71346) · [71346 item table](https://wago.tools/db2/Item/csv?build=1.60.1.71346) · [Pinned recipe output interface](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua#L687)

The optional Blackstone Ring goal uses the observed Princess Theradras
source in Maraudon and the item level requirement. A matching current
instance, difficulty and successful encounter event can update the cue to
check loot. The acquisition stays open until a carried or equipped copy
is readable. The last observed defeat can be retained across reload, while
the current encounter status is checked independently for each visit.
Drop chance and encounter time remain unknown.
[Forever item and drop source](https://foreverdb.net/item/17713-blackstone-ring) · [Maraudon map and bosses](https://zephras.com/forever/enUS/dungeon/349/) · [Encounter record](https://wow-forever.gg/dungeons/maraudon/princess-theradras/) · [Native encounter payload](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L40)

Pack `forever-71346.54` covers both factions' Shipping Label, You're Hired!
and Special Deliveries. A ready hand-in or a known next trade pickup can
use the reviewed approach to Marcy Baker at Three Corners or to Dokimi near
the Crossroads. Current readiness and actual offers govern interaction.
Same-map native hand-in coordinates take priority. A conflicting native
map leaves the named camp. A bearing requires readable map geometry.

The Horde Special Deliveries quest uses the sourced ID `100363` with the
confirmed You're Hired! prerequisite and current character-scoped one-time
state. It can resume in the current journal away from the camp. An offer
requires the current Dokimi dialog and exact ID. Writ counts, readiness and
receipt remain separate, including when a player received earlier writ
credit. The introduction, follow-up and flight accounting keep their
existing identities. Packaged replays cover upgrade and rollback. Signed-in
checks are tracked in [#207](https://github.com/felipebarbosa4/whatnow/issues/207)
and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Blizzard's trade changes](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-9-2026/2403040) ·
[Forever 71346 quest record](https://zephras.com/forever/enUS/quest/100363/) ·
[Reviewed faction camps](https://classic.goldgoblin.net/en/wow-forever-merchant-favor-guide/) ·
[Build-pinned quest log](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua)

Pack `forever-71346.97` joins 150 Forever Craftsman's Writ starter items to
their exact quest IDs using the build's StartQuestID field and QuestV2.
Carried suggestions use the character's quest state, carried items and a free log slot.
Auto requires a live outstanding Special Deliveries objective for the
current faction. Reputation can guide an eligible carried writ directly.
A ready hand-in uses the native quest waypoint and shares the carried-item
reservation. The on-demand Journal reads character-scoped history and
native delivery receipts. Account-only or conflicting observations withhold
completion. The follow-up advances when its own client counter updates.
Signed-in offer, map and completion checks are tracked in #322 and #11.
[Starter item identities](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) ·
[Quest IDs](https://wago.tools/db2/QuestV2/csv?build=1.60.1.71346) ·
[Blizzard's one-time rule](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-9-2026/2403040) ·
[Issue #322](https://github.com/felipebarbosa4/whatnow/issues/322)

Pack `forever-71346.119` covers the two writs for Field Repair Bot 74A and
Greater Fire Protection Potion. The matching accepted objective and current
bag stock identify a missing item. An open learned recipe can surface
**Craft writ goods** after checking its inputs, tools, any station, bag
space and the remaining play window. The craft reserves the exact inputs
for one item. The player's selected stock goal keeps its own scope.

Native readiness and a usable waypoint still govern **Deliver writ**.
For these two writs the delivery reserves the writ and the requested item.
Other recognized writs can show the requested item's exact link and progress
when the current quest dialog and journal corroborate it. Arrival, carrying
the item and a crafted-result event leave the delivery unconfirmed. The
native turn-in records the writ. Special Deliveries has its own progress.
Signed-in item, craft and delivery acceptance stays open.
[Issue #373](https://github.com/felipebarbosa4/whatnow/issues/373) ·
[Repair bot writ](https://www.wowhead.com/forever/quest=94339/craftsmans-writ-field-repair-bot-74a) ·
[Potion writ](https://www.wowhead.com/forever/quest=94318/craftsmans-writ-greater-fire-protection-potion)

The profession comparison uses observed ranks and caps. It preserves both
learned primary skills while evaluating the cost of adding Tailoring to a
full roster. First Aid can complement the same roster when its secondary slot
is observed empty. The candidate offers an advance for a learned skill at
its observed cap only when the open trainer confirms the matching rank step.
Paid advice needs a training cap and current cash after reserves and an
outstanding fare. The player decides whether to train. The on-demand
comparison keeps future recipe costs and availability explicit when unknown.
[Blizzard's profession rules](https://news.blizzard.com/en-us/article/24301516/gather-around-the-campfire-in-world-of-warcraft-forever) ·
[Camelot profession book](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ProfessionsBook/Camelot/Blizzard_ProfessionsBook.lua) ·
[Build-pinned trainer](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.lua)

The Mooncloth stock goal uses the current learned Tailoring recipe,
verified output and two-Felcloth schematic, and the native crafting
requirements including spell focus. Readable craftability and a fresh
cooldown observation allow guidance for one craft. A conflicting daily
flag, unreadable cooldown, uncertain focus, linked recipe book or protected
stock withholds it. A current expiry within five minutes can schedule a
fresh read. A daily reset cannot clear that cooldown. Recipe readiness
stays in the open player context, and the observed bag count advances the
stock target. The player identifies a moonwell in the game, and the native
recipe supplies its current timing.
[Forever recipe and reagent records](https://zephras.com/forever/enUS/spell/18560/) · [Build-pinned recipe requirements](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua) · [Pinned recipe cooldown usage](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_ProfessionsRecipeSchematicForm.lua#L568)

Pack `forever-71346.89` supports Arcanite and Legionite in the character's own
Alchemy window. Both make one bar from two reagents, require a tool in
category 12 and use a 25-second base cast. The two spells belong to cooldown
category 310. Each starts a 47-hour cooldown in the pinned build. The
current recipe view supplies the remaining time, including a cooldown
triggered by another transmute. An observed lock on one recipe withholds a
conflicting ready reading on the other. A daily reset leaves the lock in place.
Auto can review one learned, ready recipe when the available ingredients,
output room and remaining play time support it. The selected native recipe
can take priority among those options. The review uses no material reservation.
Settings → Stock lets the player plan one bar per cooldown toward a chosen
target. A matching bag count advances that goal. Signed-in tool, cooldown
and craft observations remain in QA.
[Issue #306](https://github.com/felipebarbosa4/whatnow/issues/306) ·
[Cooldown category](https://wago.tools/db2/SpellCategories/csv?build=1.60.1.71346) ·
[Cooldown durations](https://wago.tools/db2/SpellCooldowns/csv?build=1.60.1.71346) ·
[Cast index](https://wago.tools/db2/SpellMisc/csv?build=1.60.1.71346) ·
[Cast durations](https://wago.tools/db2/SpellCastTimes/csv?build=1.60.1.71346) ·
[Required tools](https://wago.tools/db2/SpellTotems/csv?build=1.60.1.71346) ·
[Native recipe requirement read](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua#L738)

Felcloth guidance uses current UI map 1448 for the Jadefire at Ruins of
Constellas and 1447 for Legashi Soulstealers at Legashi Stronghold. Level 55
is the guidance floor for both factions. A readable shortage can guide
collection before the final moonwell check. An actual Felcloth sample
requires the matching English subzone, build, mode and faction. A change of
scope interrupts the sample. Its measured purse change and accessible cloth
gain remain separate. An unsold vendor estimate respects the pending craft
and the player's stock reserve. A current cash quest keeps priority over the
optional farm.
[Forever loot observations](https://wowgoldscout.com/item/14256) · [Felwood subzone observations](https://zephras.com/forever/enUS/zone/361/) · [Azshara subzone observations](https://zephras.com/forever/enUS/zone/16/) · [Pinned native subzone read](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FrameXML/Mainline/ZoneText.lua#L96)

Pack `forever-71346.73` covers two level-60 Runecloth sources for both
factions. Deadwind Brutes are in The Vice on UI map 1430. Winterfall Ursas
are in Winterfall Village on UI map 1452. Gold focus and an applicable
First Aid shortage can use a nearby approach on the current outdoor map.
The coordinates identify area landmarks. Current mobs, travel time and
yield remain unknown. Starting a manual or timed run requires the exact
named English subzone and readable stock and purse. Timed targets keep
the existing solo, bag room, reserve and session gates.
[Build-pinned maps](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346) ·
[Runecloth drop observations](https://www.wowhead.com/forever/item=14047/runecloth) ·
[The Vice sightings](https://bindonforever.com/npc/7369) ·
[Winterfall Ursa observations](https://ahledger.com/wow-forever/npcs/7438-winterfall-ursa) ·
[Reviewed Forever landmarks](https://www.wowhead.com/forever/guide/explore-azeroth-legacy-challenge-coordinates-and-tomtom-commands-wow-forever-35397)

Pack `forever-71346.96` adds two level-60 Skinning sources for both factions.
Fungal Rock uses the recorded Stompers and Thunderers up to level 53.
Eastwall Tower uses Noxious Plaguebats up to level 56. The advisor requires
the current Skinning rank and a carried knife in the reviewed tool category.
The arrow marks an approach on the current map. A measurement starts inside
the matching localized client area, uses net carried stock and purse change,
and keeps reserved stock outside the unsold vendor estimate. A learned Cured
Rugged Hide stock goal can also guide collection for a current shortage.
Live Skinning, acquisition and navigation remain in QA.
[Fungal Rock sightings](https://zephras.com/forever/enUS/zone/490/) ·
[Eastwall Tower sightings](https://zephras.com/forever/enUS/zone/139/) ·
[Skinning rules](https://www.wowhead.com/forever/guide/professions/skinning/overview-leveling) ·
[Tool category](https://wago.tools/db2/SpellTotems/csv?build=1.60.1.71346) ·
[Issue #320](https://github.com/felipebarbosa4/whatnow/issues/320)

Gold focus compares the two known Runecloth sites, the two known Felcloth
sites, two Skinning sites for a selected material and two Linen Cloth sites
for the current faction. Each case needs at least two qualifying
observations per site from the past seven days. The game
session clock measures each visit and the server clock dates it. Each run
needs at least one minute of elapsed time, matching current level, build,
game mode and faction, a readable solo group count and reconciled purse
observations. Observed group, equipment, quest or outside transaction
changes keep the visit out of the comparison. Scoped historical samples
still supply local measurement details. Linen records with only wider zone
coverage remain available as history. Only exact-site observations qualify
for the measured Linen Cloth and Runecloth comparisons. The Runecloth
archive is preserved during rollback. Signed-in loot, navigation and
merchant checks remain in QA. [Issue #268](https://github.com/felipebarbosa4/whatnow/issues/268)

| Linen Cloth site | Current UI map |
| --- | --- |
| Jangolode Mine | Westfall (`1436`) |
| Stonesplinter Valley | Loch Modan (`1432`) |
| The Merchant Coast | The Barrens (`1413`) |
| Garren's Haunt | Tirisfal Glades (`1420`) |

The known map supports ordinary quantity guidance across client languages.
For comparison, the adapter requires the map and a current native subzone
name that matches the sourced English area record. [71346 UI maps](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346) · [71346 AreaTable](https://wago.tools/db2/AreaTable/csv?build=1.60.1.71346)

The comparison scales net carried cloth and observed purse changes to
ten minutes. A stronger site's lower cloth bound must exceed the current
site's upper bound, with a purse range at least as strong. Its cue asks the
player to check the site. A player pin or time cap keeps that detour out of
automatic guidance. Travel to the site, supplies from stock and future sale
proceeds require separate evidence. Unsold cloth keeps its own vendor estimate.
[Pinned native clocks](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemTimeDocumentation.lua) · [Pinned trade events](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeInfoDocumentation.lua) · [Group-count use](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Vanilla/QuestLogFrame.lua#L80)

Material planning can use the most recent verified own recipe schematic in the
current world session, until profession skill lines change. Crafting guidance
still requires the open, ready recipe view and current carried quantities.
An open commodity view can show the listing estimate for a current direct or
intermediate shortage of the selected stock goal. A buy cue needs a ready
native confirmation for the exact item and quantity. Changing the item
invalidates the quote even when the same dialog and quantity are reused. The
larger of the displayed and reported totals must fit the material cap and
current cash after the reserve and any outstanding fare. The player searches,
confirms and collects the ingredient. The next craft decision uses the new
carried counts. The output target needs its own stock observation.
[Selected commodity view](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseCommoditiesBuyFrame.lua) ·
[Native checkout](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseBuyDialog.lua)

A final Linen Bag goal can queue up to 10 intermediate Bolts of Linen Cloth
per batch while other ingredients are missing. A ready final or intermediate
recipe can use a smaller covered batch. The intermediate excludes shared
ingredients needed by the current final batch. Its reservation covers only
the items used by the current craft.
[Verified Linen Bag inputs](https://wow-forever.gg/db/spells/3755-linen-bag/) ·
[Verified bolt input](https://zephras.com/forever/enUS/spell/2963/)

An own ready recipe uses the current carried-stock check in the
keep-current profession review, without reserving items for the review.
For that reviewed craft, a selected final recipe or a bounded
intermediate batch, the optional details show the value of the
ingredients used at the client's vendor sell price. The total requires
readable prices for all inputs and only uses the quantity in the current
batch. This value stays separate from an actual purse change, the cash
spent to acquire ingredients and auction checkout. Item data completion
can refresh the estimate without changing the cue or cash reservations.
[Build-pinned item vendor value](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L626)

A requested stock recipe or its verified intermediate can prompt a
manual ingredient transfer while the character bank is open. The
adapter reads the active bank type, current use permission, purchased
character tabs and unlocked matching stacks. A post-hook rechecks
selection changes and bank, slot and lock events refresh the evidence.
The suggested quantity fits one unlocked source stack and one general
bag slot or matching carried stack. A partial stack requires readable
unbound items with the exact item reference. Opening another bank scope
or losing current evidence withdraws the cue. The player moves the
ingredients. Current carried counts control the material reservation,
and an open, ready own recipe is still required to suggest crafting.
A rolling cooldown and a station requirement retain their own evidence.
Bank observations expire at reload.
[Native bank view and tab selection](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/BankFrameTemplates.lua#L52) · [Camelot bank](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/BankFrame.lua#L215) · [Build-pinned bank access, tabs and events](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/BankDocumentation.lua) · [Build-pinned stack and available bag data](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua)

### Equipment in the open personal bank

Alpha.183 compares exact single-slot equipment variants in a usable personal
bank for Auto and Gear. It checks native class and level usability, slot and
uniqueness data, readable stats, saved sets and protection rules. A qualifying
item already carried takes priority for the same slot. The cue identifies the
item, while Details names the current bank tab and slot when available.

The guide requires general bag room for the withdrawal cue. The player moves
the item using the game. A later carried item observation feeds the existing
carried-gear guidance. A changed row or closed pane withdraws the current bank
cue. Bank evidence stays in the current snapshot and provides no completion,
spending or travel credit. The scan covers at most 512 purchased character-bank
slots per refresh. The packaged replay covers unreadable and locked entries,
item variants, carried precedence, protected sets, the account-tab switch,
general bag space, manual transfer and rollback. Signed-in bank behavior remains
open. [Issue #365](https://github.com/felipebarbosa4/whatnow/issues/365)

#### Pinned Pix Xizzix gear

Alpha.242 checks the selected offer against the character's equipment,
carried variants and open personal bank. A current exact bank row replaces
the funding or merchant cue with the item's bank tab and slot in Details.
The withdrawal cue requires general bag room. A bank-inclusive item count
alone prompts a bank check because it does not identify the variant. A
confirmed carried or equipped match still supplies the acquisition receipt.

The packaged replay distinguishes an exact variant, a different variant, a
locked row, the account tab, a full bag and a live merchant quote. Native
client acceptance is tracked separately. [Gear Issue #291](https://github.com/felipebarbosa4/whatnow/issues/291)

A merchant proposal that depends on a carried stack fits whole bundles
into its observed room, within the current offer, budget and purse. The
adapter compares the exact offered and carried references and stack limits.
An unreadable binding, count, lock or capacity calls for a bag check when
no free general slot is visible. The player chooses the purchase.
[Container item fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L766) · [Item metadata](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L626) · [Binding enum](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemConstantsDocumentation.lua)

The ordinary bank view also affects local farming measurements. A
measurement starts after the displayed bank closes. An observed
character or account bank opening invalidates an ongoing measurement,
preserving earlier samples. The measurement path uses the bank view
and opening event only, without reading stored items.
[Build-pinned banker interaction types](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerInteractionManagerConstantsDocumentation.lua)

Pack `forever-71346.32` adds Major Healing Potion (First Aid),
Greater Fire Protection Potion (Alchemy), and Smoked Desert Dumplings
(Cooking). The recipe tables identify one output per craft and the
exact input quantities. The dumplings require an Iron Oven. The
current character's own recipe view supplies the learned, schematic,
station and craftable checks. The current trainer step and profession
slots support the optional Alchemy and Cooking comparisons. Current
trainer costs and actual changes in carried output remain distinct
evidence.
[Recipe reagents](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71346) · [Created items](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71346) · [Profession assignment](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71346) · [Iron Oven requirement](https://wago.tools/db2/SpellCastingRequirements/csv?build=1.60.1.71346) · [Blizzard's profession slots](https://news.blizzard.com/en-us/article/24301516/gather-around-the-campfire-in-world-of-warcraft-forever)

Pack `forever-71346.118` adds Engineering in **Settings → Goals** and the
learned Field Repair Bot 74A recipe in **Stock**. The Engineering comparison
checks both primary slots, the open trainer and the player's spending cap.
If both slots are occupied, Details explains the Engineering 300 deployment
requirement and the option of having an engineer in the group deploy a bot.

For stock planning, the current schematic must match the one-item yield and
five ingredients. A current anvil and two distinct, readable and satisfied
tool requirements are needed before **Craft repair bot** can reserve a batch.
The craft fits known bag space, materials outside the player's reserves and
any active play window, using the 60-second base cast plus the planner margin.
The carried output reaches the stock goal. The matching craftsman's writ
still advances from its own quest evidence. Native trainer, tool display and
craft acceptance remain open.
[Issue #371](https://github.com/felipebarbosa4/whatnow/issues/371) ·
[Forever spell and named tools](https://www.wowhead.com/forever/spell=22704/field-repair-bot-74a) ·
[Build-pinned recipe requirements](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua#L738)

Pack `forever-71346.52` adds Runecloth Bandage (spell 18629, item 14529) and
Heavy Runecloth Bandage (spell 18630, item 14530). The build's recipe tables
associate both with First Aid and give one and two Runecloth per craft,
respectively. Use **Settings → Stock** while your own profession window is
open to choose a recipe and a quantity. The game must confirm the learned
recipe and matching schematic when you choose it. WhatNow plans the next
step after protected materials are accounted for. Carried output confirms
progress toward the stock target.
[Spell names](https://wago.tools/db2/SpellName/csv?build=1.60.1.71346) · [Inputs](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71346) · [Outputs](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71346) · [First Aid assignment](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71346)

A new stock request stores the recipe spell and the exact output item.
Display-name changes keep the same request. Changed materials require
a fresh matching schematic. When the recipe or the saved output is
unavailable, the cue indicates a goal check and details give the
recovery options. The stored request, completion history and spent
fare survive rollback and re-upgrade.

Alpha.110 can also plan stock from an ordinary learned item recipe selected
in the character's own crafting window. The build-pinned form reports the
selected recipe and recraft mode. The live recipe API must confirm the
profession, one fixed output and each required item slot with a single fixed
input. Current requirements and any remaining charges govern craft readiness.
[Crafting selection](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_Professions/Blizzard_ProfessionsCrafting.lua#L436) · [Recipe form](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_ProfessionsRecipeSchematicForm.lua#L419) · [Recipe types and requirements](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua#L243)

Alpha.274 fits stock crafts, intermediate materials and writ goods to a
bounded play window. The current recipe's matching spell record supplies
cast time in milliseconds when readable. Covered recipes can use a
reviewed duration in the pack. The planner reserves inputs only for the
count that fits with a two-second margin and checks again as the window
shrinks. A confirmed instant recipe permits one craft under the same
margin. Missing timing shows `Check play time`. Open-ended planning
continues to use readiness, cooldown, materials and bag space.
[Build-pinned SpellInfo record](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellDocumentation.lua#L1102) · [Cast duration units](https://warcraft.wiki.gg/wiki/API_C_Spell.GetSpellInfo) · [Acceptance #530](https://github.com/felipebarbosa4/whatnow/issues/530)

A confirmed same-session material list can support sourcing after the player
closes the profession window. Readiness requires a current recipe view.
After reload, reopen and select that recipe to verify sources again. The saved
material requirements continue to protect stock, and a fresh carried count
of the exact output can confirm the target. The packaged replay covers these
transitions. The signed-in check is tracked in [#215](https://github.com/felipebarbosa4/whatnow/issues/215).

## Field of Honor PvP quests

Pack `forever-71346.55` identifies the ten distinct Field of Honor quests
from PvP Season Journey line 6293. The planner keeps these quests in PvP
and Both, even when the client supplies an ordinary quest tag. A nearby
native start marker supports checking the giver. Current offers, an enabled
Accept control and a free quest log slot govern acceptance guidance.
Seasonal progression can award Honor and Rank Points.
[Blizzard's PvP progression](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) · [Build-pinned quest line](https://wago.tools/db2/QuestLine/csv?build=1.60.1.71346) · [Quest membership](https://wago.tools/db2/QuestLineXQuest/csv?build=1.60.1.71346)

The accepted quest supplies its current unfinished objective. The pack maps
weeks two through seven and week nine to four battlegrounds. A matched queue
needs current solo eligibility. A matched active battleground can continue
an objective within the play window. Pack `forever-71346.72` also gives the
accepted objective the same measured queue check as a general battleground
step. The exact open local queue, three recent complete personal observations
and sufficient time for the longest observation plus two minutes qualify
one match. Details shows the current quest objective and the scope of the
estimate. The client still determines quest progress and readiness. A closed
or conflicting queue and expired observations withhold the measured start.
The other stages use current quest observations and a native destination when
available. [Issue #266](https://github.com/felipebarbosa4/whatnow/issues/266)
[Battleground identities](https://wago.tools/db2/BattleMasterList/csv?build=1.60.1.71346) · [Native objective read](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L477) · [Native match state](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/PvpInfoDocumentation.lua#L978)

Pack `forever-71346.76` shows Field of Honor progress in a Details card. It uses
the client objective's fulfilled and required counts and its finished flag.
The four mapped battlegrounds reference their own achievement icons and
loading screen art. The duel stage uses the client duel achievement icon.
These texture references are visual only. Replay covers zero, partial,
finished and unreadable counts, icon hover and stage changes. Native texture
rendering and the live meter refresh are pending signed-in QA.
[Issue #274](https://github.com/felipebarbosa4/whatnow/issues/274) · [Objective fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1580) · [Achievement icons](https://wago.tools/db2/Achievement/csv?build=1.60.1.71346) · [Loading screen artwork](https://wago.tools/db2/LoadingScreens/csv?build=1.60.1.71346)

A ready nearby hand-in can take priority. The client supplies the actual
quest frequency and readiness. The numbered stages carry separate quest
identities and the quest turn-in confirms completion. The signed-in
check is tracked in [#217](https://github.com/felipebarbosa4/whatnow/issues/217).

Pack `forever-71346.80` keeps a completed Field of Honor objective in Auto
and uses the reviewed Wizzik Dustfizz return for the first six stages when
the client has no usable hand-in waypoint. A single consistent finished
objective can support checking the turn-in while readiness is pending. The
game must confirm readiness and report the reward separately. Finite
sessions still favor reachable work when a remote route is unmeasured.
Concerted Efforts, Remember Alterac Valley and their Horde counterparts
are battleground mark exchanges. They are available for optional review
under Quests, with current requirements left to the game.
[Issue #286](https://github.com/felipebarbosa4/whatnow/issues/286) · [Field of Honor Week 2](https://foreverdb.net/quest/96913-field-of-honor-week-2)

Pack `forever-71346.81` guides a Gadgetzan hand-in through the eligible
boarding point, then checks the current onward flight from the observed
arrival. It covers the Ratchet, Theramore and Auberdine connections, the
Horde zeppelins that land near Orgrimmar and the direct Powderfuse Port
boat to Tanaris. Local bearings use points derived from the pinned build.
The game still determines flight discovery and offers. The boarding point
guides the approach while the actual departure and wait remain unknown.
[Issue #288](https://github.com/felipebarbosa4/whatnow/issues/288) · [Official route additions](https://news.blizzard.com/en-us/article/24304071/world-of-warcraft-forever-found-photos-panel-recap) · [Build-pinned stops](https://wago.tools/db2/TaxiPathNode/csv?build=1.60.1.71346)

Details can preview the next reviewed Field of Honor stage, its objective
and published rewards before a native offer. PvP Auto gives the evidenced
stage priority over incidental journal work. The verified Claiming and
Conquering Arathi Basin quests are eligible for deliberate mark review.
The quest pane and native events still govern acceptance and rewards.
[Issue #289](https://github.com/felipebarbosa4/whatnow/issues/289) · [Season journey objectives and rewards](https://www.wowhead.com/forever/guide/pvp-overview-ranking-rewards)

Pack `forever-71346.107` previews the reviewed sequence through Week 10.
Weeks 7 and 9 use the Darkspear Islands and Alterac Valley associations.
The Week 8 quest description places its activity in Gurubashi Arena.
The addon can show the Ratchet boarding leg to Booty Bay and then the
outdoor bearing after arrival. A finite play window needs known time
before starting that trip. Week 10's objective destination depends on
the active quest's location data. The published Week 4, 7 and 10 Legacy
challenges are shown as opportunities. The game tracks whether the
account has earned each point.

The mirror's Tanaris start and end markers for Weeks 7–10 match the
published campaign giver's position. These stages stay in the preview
until the game supplies a current offer or accepted quest. The native quest
pane, accepted quest progress and actual quest reward receipt determine
what can advance. Current reward rows use the exact quest and currency IDs.
Rank Points display requires
a native display amount, since the source mirror reports raw values.

[Issue #342](https://github.com/felipebarbosa4/whatnow/issues/342) ·
[Week 7](https://forever-tool.com/de/quests/96918/) · [Week 8](https://forever-tool.com/de/quests/96919/) ·
[Week 9](https://forever-tool.com/de/quests/96920/) · [Week 10](https://forever-tool.com/de/quests/96921/) ·
[Gurubashi approach](https://games.gg/world-of-warcraft/guides/wow-forever-stranglethorn-vale-leveling-guide/) ·
[Official Legacy challenges](https://news.blizzard.com/en-us/article/24307383/get-to-know-the-world-of-warcraft-forever-legacy-system)

In alpha.148, PvP Auto can point to Wizzik for the reviewed successor after
the preceding stage is confirmed by a reward receipt or character history.
Details names the stage, gives its objective and lists published rewards.
The cue switches to acceptance guidance when the current quest pane confirms
the offer and its Accept control is ready. The visit requires a verified
approach and quest log space. Timed guidance uses the nearby or measured
travel rules. A readable empty offer stops repeat checks during that visit.
Current invites, matches and explicit pins take priority.

Alpha.244 remembers a confirmed Wizzik check across reload. A readable list
and matching native offer count, current game mode and weekly boundary bind
the observation to the character, client build and NPC. A current offer or
a confirmed later reset restores the normal pickup checks. The conversation
leaves quest acceptance and receipts independent. The replay covers a
lingering marker, a partial list, a reload, an unavailable reset, a game
mode change and later offer. The signed-in check stays in
[#11](https://github.com/felipebarbosa4/whatnow/issues/11).

Alpha.250 keeps map-only pickups outside the reviewed release range off the
route. Auto can select an eligible battleground after the last available
stage. An exact offer at Wizzik permits the matching local map marker for
the current session and observed weekly window. A readable empty menu or
a changed scope withdraws it. Existing hand-ins and reward receipts retain
their own evidence. The Week 7 screenshot reports the unwanted trip and
the packaged replay isolates a map marker with no native offer. Signed-in
verification of the new cue and fallback is tracked in #11.
[Issue #289](https://github.com/felipebarbosa4/whatnow/issues/289) · [Blizzard's weekly journey](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) · [Reviewed release through Week 6](https://wowforeverclasses.com/articles/field-of-honor-pvp-quests-wow-forever)

Pack `forever-71346.90` can route an accepted, readable battleground objective
to a matching faction Battlemaster. From Tanaris, the Alliance can check
the boat to Powderfuse Port, then the Stormwind flight from Farholde Keep.
The published network connects nodes 3276, 5 and 2. The Horde can check the
Gadgetzan flight from node 40 to Orgrimmar node 23. The Theramore crossing
also has an Ironforge option via Menethil Harbor nodes 7 and 6. A current
eligible flight offer or a usable matching capital bind can qualify an
approach from another zone. Boarding, discovery, flight availability and
fare remain current client checks.

The cue follows the observed map through each stop. In the capital the
matching local NPC and native queue take over. The cross-zone check stays
out of finite sessions with unmeasured travel. A matching open queue pane
can take priority over routing. Current invites, queues and matches retain
priority. The quest log still controls objective progress.
Signed-in navigation and queue acceptance remain open.
[Issue #308](https://github.com/felipebarbosa4/whatnow/issues/308) ·
[Blizzard's crossing](https://news.blizzard.com/en-us/article/24304071/world-of-warcraft-forever-found-photos-panel-recap) ·
[Directed flight connections](https://wago.tools/db2/TaxiPath/csv?build=1.60.1.71346) ·
[Flight nodes and faction scope](https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71346) ·
[Battlemaster venues](https://www.wowhead.com/forever/guide/pvp-overview-ranking-rewards)

PvP Details directs the player to a capital-city Battlemaster when the game
has supplied no eligible queue or quest. The native Rank pane shows Rank
Points and available rewards. [Blizzard's PvP overview](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) · [Battlemaster queue path](https://www.wowhead.com/forever/guide/pvp-overview-ranking-rewards)

Pack `forever-71346.57` adds local bearings in Stormwind, Ironforge,
Darnassus, Orgrimmar, Thunder Bluff and Undercity. PvP Auto can choose a
nearby Warsong Gulch or Arathi Basin Battlemaster to check the queue. A
current matched quest can also use an Alterac Valley Battlemaster. Each
point needs a readable position in the same capital, the matching faction,
a solo character and the confirmed non-Hardcore ruleset. Arrival prompts a
queue check. The native Battlefield panel and queue events refresh existing
eligibility and invite checks. Pack `forever-71346.64` adds Darkspear Islands
approaches for the same six capitals, using the same faction, map, solo and
native queue checks. This also lets the matching open local queue use a
recent Darkspear Islands timing estimate.
[Warsong Gulch locations](https://www.wowhead.com/forever/guide/pvp/warsong-gulch-overview-guide) · [Arathi Basin locations](https://www.wowhead.com/forever/guide/pvp/arathi-basin-overview-guide) · [Alterac Valley locations](https://www.wowhead.com/forever/guide/pvp/alterac-valley-overview-guide) · [Build-pinned map identities](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346)

Darkspear Islands approach points come from reported Forever locations for
James Battlewing in Stormwind, Sean Guardoff in Ironforge, Pherry Leftee in
Darnassus, Gruga Bloodblade in Orgrimmar, Borook Gallfist in Thunder Bluff
and Rugbul Boomfirst in Undercity.
[Blizzard's queue path](https://news.blizzard.com/en-us/article/24307308/battle-for-the-darkspear-islands-in-world-of-warcraft-forever) ·
[Stormwind](https://foreverquestlog.com/npcs/263349/) · [Ironforge](https://foreverquestlog.com/npcs/263643/) · [Darnassus](https://foreverquestlog.com/npcs/263644/) ·
[Orgrimmar](https://foreverquestlog.com/npcs/263645/) · [Thunder Bluff](https://foreverquestlog.com/npcs/263647/) · [Undercity](https://foreverquestlog.com/npcs/263646/)

An active match uses its own native map identity for the accepted objective.
The map read leaves outdoor position and bearings unavailable inside the
instance. Queue readiness and match duration keep their existing gates.
The packaged replay exercises native-shaped instance, eligibility, invite,
reach and scope transitions. Signed-in navigation remains tracked in
[#221](https://github.com/felipebarbosa4/whatnow/issues/221).
[Native Battlefield events](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/PvpInfoDocumentation.lua#L1246)

Pack `forever-71346.59` locates the neutral Field of Honor quest giver and
receiver for the first four stages. In Tanaris, PvP Auto can point to Wizzik
Dustfizz when personal history shows an unfinished covered stage, the
current log has room and the player has no accepted seasonal stage. A
finite play window keeps the offer check nearby. Current markers and the
native offer panel govern actual availability. After an empty offer panel
at Wizzik, a new visit or observed weekly reset can qualify another check.
[Wizzik's quest relationships](https://azeroth.wiki/forever/creatures/wizzik-dustfizz) · [Player-sighting sources](https://wowfah.com/npc/wizzik-dustfizz-267525) · [Blizzard's season journey](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works)

Pack `forever-71346.72` extends the same reviewed giver and hand-in
fallback to Week 5 in Arathi Basin and Week 6 in Darkspear Islands. The
matching quest panel still establishes availability. The reviewed giver
fallback covers the first six stages. The remaining journey identities
continue to use their applicable native quest data.
[Current Wizzik quest relationships](https://www.wowhead.com/forever/npc=267525/wizzik-dustfizz) ·
[Week 5](https://www.wowhead.com/forever/quest=96916/field-of-honor-week-5) ·
[Week 6](https://www.wowhead.com/forever/quest=96917/field-of-honor-week-6) ·
[Issue #229](https://github.com/felipebarbosa4/whatnow/issues/229)

Pack `forever-71346.74` can guide a solo PvP Auto character from another
zone to check Wizzik given a readable idle queue, an unfinished stage and
a free log slot. An open flight map can establish the exact faction
Gadgetzan landing, node 39 for Alliance or 40 for Horde. The current slot,
landing, fare and budget qualify the paid leg. A usable Hearthstone or
Astral Recall to a confirmed nearby bind can cover the same approach.
Explicit Hearthstone and return preferences govern that option. A finite
play window needs a nearby landing and matching recent timings. Details
keeps the Field of Honor purpose visible through the travel cue.
[Build-pinned taxi nodes](https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71346) ·
[Current flight masters](https://www.wowhead.com/forever/guide/flight-points-zeppelins-and-ships)

After verified arrival, WhatNow checks the local approach and the current
quest offer. Queue invites and accepted activities retain their own
priority. The travel allowance used for the proactive approach belongs to
the covered Field of Honor stage. Its exact character quest reward or
confirmed completion can qualify renewal for a later intent. Signed-in
approaches, flight or return use and quest offer remain in QA.
[Issue #270](https://github.com/felipebarbosa4/whatnow/issues/270)

The accepted first stage can show its duel objective from the current
journal. The covered ready stages can use the reviewed Gadgetzan return
point when native route evidence is unavailable or it still identifies
the associated battleground. A usable current hand-in waypoint takes
precedence. The native reward receipt remains separate from the visit or
ready state. [First stage objective](https://azeroth.wiki/forever/quests/field-of-honor-week-1) · [Issue #229](https://github.com/felipebarbosa4/whatnow/issues/229)

## Greater Insignia in PvP Auto

Pack `forever-71346.58` adds the faction's Greater Insignia as an early PvP
Auto milestone when current carried and equipped reads establish that it
is missing. The Rank 2 trinket removes movement impairments and loss of
control effects. Both faction variants cover all nine supported classes.
[Blizzard's PvP rewards](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) · [Alliance Insignia](https://www.wowhead.com/forever/item=274445/greater-insignia-of-the-alliance) · [Horde Insignia](https://www.wowhead.com/forever/item=274444/greater-insignia-of-the-horde) · [Build-pinned item class masks](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346)

Details reads Rank Points and the current weekly cap from the native rank
track. The spendable Honor balance uses currency 1792. The icon can appear
on a verified contributing Field of Honor or battleground step. Alterac
Valley match rewards can advance the Honor requirement. Match duration,
queue continuity and explicit goals keep their existing priority checks.
[Native Rank pane](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PVPRankFrame.lua#L133) · [Build-pinned currencies](https://wago.tools/db2/CurrencyTypes/csv?build=1.60.1.71346) · [Battleground rewards](https://www.wowhead.com/forever/guide/pvp-overview-ranking-rewards)

Alpha.116 checks the currently eligible specific battlegrounds in PvP
Auto. While Rank Points can advance the Insignia, an eligible battleground
that awards them comes first. Among comparable options, a readable `isHoliday`
flag can favor the bonus Honor while Honor is short. The comparison keeps
current rank cap, active queue and accepted quest objectives separate.
Unavailable, restricted or conflicting eligibility cannot establish a
preference. A reviewed local Battlemaster can still support a queue check.
[Build-pinned battleground row](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/PvpInfoDocumentation.lua#L1688) · [Blizzard's holiday Honor bonus](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) · [Issue #227](https://github.com/felipebarbosa4/whatnow/issues/227)

Rank 2 and 5250 Honor can qualify a visit to Master Sergeant Biggins in
Stormwind or Brave Stonehide in Orgrimmar. The local bearing uses reviewed
vendor sightings and readable map geometry. A purchase cue requires the
matching open vendor, exact trinket, current Honor and coin offer,
confirmed stock and usability, general bag space and an equipment cap
that leaves the coin reserve and outstanding fare available. The player
buys the trinket. A current carried or equipped read withdraws the target.
[Biggins sighting](https://foreverdb.net/npc/12781-master-sergeant-biggins) · [Stonehide sighting](https://foreverdb.net/npc/12793-brave-stonehide) · [Native merchant cost display](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L497) · [Typed currency tooltip](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TooltipInfoDocumentation.lua#L585)

Packaged replay covers both factions and all supported classes. The
rank, Honor, vendor coordinates and native purchase window still need
signed-in verification. [Issue #225](https://github.com/felipebarbosa4/whatnow/issues/225)

Alpha.220 replays Rank 3 and 5443 Honor during Field of Honor Week 6.
The quest and the purchase can share the Steamwheedle ferry. A qualifying
purchase keeps the trinket name, vendor and base cost of 5250 Honor and
1g50s visible in Details during each leg, with 193 Honor left at that
price. The current merchant quote governs the purchase at the counter.
The previous quest occurrence remains pending and the visit earns no receipt.
Rank, currency, money, bag, equipment and personal-bank changes are
replayed with the panel open. The item ID identifies exact possession.
A different trinket can count when the game confirms the same activation
spell. Missing storage or wallet reads remain visible in the gear plan.
The player's screenshot establishes their displayed Rank and Honor.
Signed-in coin, storage, price and stock still require the current client.
[Issue #438](https://github.com/felipebarbosa4/whatnow/issues/438) ·
[Build-pinned item APIs](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)

Alpha.223 checks this purchase in the default **Both** scope without needing an
accepted PvP quest. It treats the affordable visit or the matching current offer
as the opportunity. A missing requirement can stay in the equipment review.
The ordinary PvP route still supplies rank or Honor guidance when PvP is the
player's focus. Replay covers the exact Honor threshold event, known and unknown
storage, a cheaper native-shaped quote, the two factions, a local short-session
visit and the active loadout's dismissal. Signed-in validation is tracked separately.
[Issue #444](https://github.com/felipebarbosa4/whatnow/issues/444)

Alpha.221 keeps the battleground of an unfinished Field of Honor objective
on its reviewed Battlemaster route. If current gear advice needs marks from
that same battleground, Details explains how the quest and item fit together.
The route does not establish queue eligibility, match duration or earned marks.
Replay covers the Darkspear Islands necklace approach on both factions, the
wrong battleground, a ready hand-in, unreadable marks and a short play window.
The package still needs signed-in verification for the live queue and mark receipt.
[Week 6 objective](https://www.wowhead.com/forever/quest=96917/field-of-honor-week-6) ·
[Issue #440](https://github.com/felipebarbosa4/whatnow/issues/440)

## Rank 3 PvP cloak and Cape

Pack `forever-71346.60` covers both faction versions of the balanced
Premier Sergeant's Cloak and the stamina and armor Premier Sergeant's
Cape. Once current possession confirms the faction Insignia, PvP Auto can
suggest one of these cloaks for an empty back slot or a positive reported
stat comparison. The comparison checks reported worn stat losses, set
identity and saved-gear protection. When both qualify, it shows the
balanced option and names the Cape in Details. The player reviews effects
and enhancements before buying or changing gear.
[Blizzard's Rank 3 unlock](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) · [Build-pinned cloak records](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) · [Alliance vendor sightings](https://foreverdb.net/npc/12781-master-sergeant-biggins) · [Horde vendor sightings](https://foreverdb.net/npc/12793-brave-stonehide)

The planning requirement uses Rank 3, 4500 Honor and ten Arathi Basin
marks. Current earned rank, spendable Honor and carried marks after any
reserve are separate. Missing marks can favor a currently eligible Arathi
Basin queue or a reviewed local Battlemaster check. A matching active
queue or invite and the play window retain their existing controls.
Purchase guidance needs the exact faction vendor and current item's coin,
Honor and mark offer, a readable current gear comparison, stock, general
bag space and equipment and reserve limits. Carried or equipped evidence
for either Premier cloak retires the acquisition.
[Build-pinned price terms](https://wago.tools/db2/ItemExtendedCost/csv?build=1.60.1.71346) · [Arathi Basin mark](https://www.wowhead.com/forever/item=20559/arathi-basin-mark-of-honor) · [Native merchant cost display](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua#L497) · [Issue #231](https://github.com/felipebarbosa4/whatnow/issues/231)

## Rank 4 PvP necklace

After the faction trinket and any justified Rank 3 cloak goal, PvP Auto can
review the faction necklace if the current neck slot is empty or the new
item improves readable stats without a reported worn loss. The comparison
checks saved sets, kept items and the current exact item before purchase.
The two faction versions both grant 16 Stamina and 7 Spirit. Carried or
equipped possession retires the corresponding target.
[Blizzard's Rank 4 unlock](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) ·
[Alliance necklace](https://www.wowhead.com/forever/item=274969/premier-master-sergeants-insignia) ·
[Horde necklace](https://www.wowhead.com/forever/item=274968/premier-senior-sergeants-insignia) ·
[Build-pinned item data](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346)

Details explains the remaining Rank Points, spendable Honor and available
Darkspear Islands marks. The planning terms are Rank 4, 7500 Honor and ten
marks. Missing marks can favor an eligible Darkspear Islands queue or a
matching capital Battlemaster check. Current invites, active matches and
the play window retain their existing rules.

At the faction accessory merchant, purchase guidance needs the current
necklace offer, readable stock and usability, the correct Honor and mark
terms, bag space and sufficient coin under the equipment cap and reserves.
The player buys the item in the game. The native comparison, route and quote
remain in signed-in QA.
[Recorded vendor terms](https://wowforevertalent.com/pvp/vendors/) · [Build-pinned extended costs](https://wago.tools/db2/ItemExtendedCost/csv?build=1.60.1.71346) ·
[Darkspear Islands Mark of Honor](https://www.wowhead.com/forever/item=274895/darkspear-islands-mark-of-honor) · [Issue #249](https://github.com/felipebarbosa4/whatnow/issues/249)

## Honor armor at the faction quartermaster

At a confirmed Honor holding limit, PvP guidance can point to Captain
Dirgehammer in Stormwind or Lady Palanseer in Orgrimmar when the character
is nearby. A finite play window restricts that check to the local approach.
An open and matching capital merchant supplies current armor options in
PvP and Both. The player can stay on an explicit item goal, active queue,
invitation or match.
[Blizzard's PvP gear system](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) ·
[Stormwind location and offers](https://foreverdb.net/npc/12777-captain-dirgehammer) ·
[Orgrimmar location and offers](https://foreverdb.net/npc/12792-lady-palanseer)

The visible merchant and the exact faction quartermaster identify a live
offer even when outdoor coordinates are unavailable inside the faction
hall. The outdoor coordinates still govern the approach cue.
[Build-pinned areas](https://wago.tools/db2/AreaTable/csv?build=1.60.1.71346) ·
[UI map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346) ·
[Issue #263](https://github.com/felipebarbosa4/whatnow/issues/263)

**Compare PvP armor** looks for a usable rare level-55 item in the eight
main armor slots. It compares a readable empty slot or an improvement that
preserves reported stats and applicable set and saved-gear protection.
Affordable candidates take priority. Details shows Honor, the exact mark
type and count, any coin price and the current comparison. The player's
mark reserves stay protected. Coin costs also respect the equipment cap and the
reserve for current travel. A large merchant list is indexed for the current
visit. Offer terms and eligibility are checked again as state changes.

The player makes any purchase. The supported pickup is confirmed by the
same item variant in ordinary bags. The addon can then suggest reviewing the
carried armor, including after reload. Observed equipment retires the
matching suggestion. Signed-in merchant, availability and equipment checks
remain open.
[Build-pinned item records](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) ·
[Current native merchant fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MerchantFrameDocumentation.lua) ·
[Issue #251](https://github.com/felipebarbosa4/whatnow/issues/251)

### Follow the missing Honor or battleground marks

PvP Auto can continue from the exact armor offer it reviewed. The item must
remain a useful, usable choice for the current gear. The prior terms are
scoped to the character's build, faction, game mode and native PvP season.
Current carried amounts and protected reserves determine the remaining
Honor and marks. Details names the item and where the terms were last checked.
[Native season read](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PVPRankFrame.lua#L97)

Missing marks lead to the matching eligible battleground or a reviewed
local Battlemaster check. Once the marks are covered, missing Honor can
favor a current bonus queue or a contributing Field of Honor action.
Existing invitations, matches, accepted quests and play-window rules remain
in effect. When current resources cover the earlier quote, the cue can
guide a return to the quartermaster. A short play window keeps this check
nearby. The current merchant supplies the actual terms before the player
can buy. Possession, an incompatible season and a new merchant review can
end or replace the remembered pursuit.
[Blizzard's Honor sources](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) ·
[Forever battleground rewards](https://www.wowhead.com/forever/guide/pvp-overview-ranking-rewards#battlegrounds-in-forever) ·
[Issue #253](https://github.com/felipebarbosa4/whatnow/issues/253)

### Upgrade equipped Premier armor

Pack `forever-71346.70` maps eight Emboldened Seals to their slots and
Rank 8, 9, 10, 12 or 13 unlocks. The build-pinned export supplies 239 visible
rare Premier armor identities in the matching item bonus tree. PvP Auto
uses the current equipped link, rare quality and current item level to find
a candidate. A saved equipment set, unreadable set protection or items
the player reserved with Keep withhold the upgrade advice.
[Blizzard's upgrade ranks](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) ·
[Armor identities](https://wago.tools/db2/ItemXBonusTree/csv?build=1.60.1.71346) ·
[Item records](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) ·
[Native item level read](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L354)

Details names the piece, the matching seal, the current rank and cap, and
the Honor needed. Eligible battlegrounds and Field of Honor steps can
advance remaining Rank Points or Honor within the play window. A local
visit uses the recorded planning cost. **Buy armor seal** needs the exact
current capital quartermaster, a matching single row, readable Honor and
coin terms, current eligibility and stock, and general bag space. Existing
equipment and fare limits govern any coin cost. A confirmed carried seal
can prompt **Review armor upgrade**. The player reviews and applies the seal
in the game. The planner retires advice for a piece when the current slot
no longer meets the rare Premier criteria. It records no upgrade completion
from the purchase, a changed balance or an item leaving the slot.
[Recorded quartermaster offers](https://conquestcapped.com/guides/wow-forever/wow-forever-pvp-gear-costs/) ·
[Build-pinned seal effects](https://wago.tools/db2/ItemXItemEffect/csv?build=1.60.1.71346) ·
[Issue #261](https://github.com/felipebarbosa4/whatnow/issues/261)

### Rank 14 weapons and off-hands

Pack `forever-71346.71` covers the 22 Premier offers each at Captain
O'Neal in Stormwind and Sergeant Thunderhorn in Orgrimmar. The respective
planning terms are 12,000 Honor and ten Darkspear Islands marks for weapons
other than two-handers, 10,500 Honor and ten Darkspear Islands marks for
shields and tomes, and 22,500 Honor and twenty Alterac Valley marks for
two-handers. The open weapons quartermaster supplies the actual quote.
A prior quote can guide progress during the same session, build, game mode
and PvP season. A purchase always needs the current offer.
[Blizzard's rank unlock](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works) ·
[Pinned item records](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) ·
[Alliance vendor and offers](https://foreverdb.net/npc/12782-captain-oneal) ·
[Horde vendor and offers](https://foreverdb.net/npc/14581-sergeant-thunderhorn)

Current proficiency, usability and equipped slots qualify the comparison.
It covers main hand, off hand, two-handed setups and the ranged slot.
Native dual-wield and retained-hand rules govern the alternative hand.
Saved loadouts and items marked to keep retain their protection. A proven
empty slot or a comparable improvement in native reported weapon DPS or
equipment stats can support purchase guidance. A higher item level or
different setup can support a review. Details uses the observed item and
reports the worn pieces, reported stats, and considerations such as speed,
enchants and effects. It gives no estimate of the change to combat damage.
[Native item reads](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua) ·
[Native weapon skill families](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua)

PvP Auto uses the current rank and weekly cap, Honor and available marks
after reserves. Earlier eligible PvP gear remains available. An eligible
match or Field of Honor objective can advance the target while the
existing invite and play-window rules apply. A local vendor approach needs
readable outdoor position. The exact visible merchant establishes price
and stock even inside the hall. A purchase cue requires Rank 14, a
comparable choice, current resources and general bag space. Carried
inventory supplies a separate review cue. The player makes each purchase
and equipment change. The signed-in checks remain in #11.
[Issue #264](https://github.com/felipebarbosa4/whatnow/issues/264)

## Observed solo battleground duration

The native queue slot supplies elapsed time while it is queued. WhatNow
associates that slot and the native specific queue with the same invite,
opening match state, active match and completion event. It keeps up to 24
complete queue-to-finish observations per character. An ambiguous queue,
late entry, interrupted run, mismatched map or unreadable clock leaves the
history unchanged. [Native queue display](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_QueueStatusFrame/Mainline/QueueStatusFrame.lua#L739-L748) · [Build-pinned match events](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/PvpInfoDocumentation.lua#L1422)

The build-pinned queue display reads the slot's wait in milliseconds and
checks suspension. The [queue menu](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_QueueStatusFrame/Mainline/QueueStatusFrame.lua#L1022)
also reads the group flag. Reviewed 2026-12-14. WhatNow requires readable
solo and unsuspended status for timing. The recorded wait is the difference
between the queue and invitation totals for the same completed match.
Only longer waits qualify for estimating the remaining time. A live check
of the wait, invite and match transitions is still open in [#233](https://github.com/felipebarbosa4/whatnow/issues/233).

A finite play window can suggest reviewing a currently eligible queue at
the matching open local Battlemaster. The estimate requires three or more
complete observations less than seven days old in the same build, game mode,
faction and battleground. Details shows the observed range. The remaining
window must exceed the longest sample plus two minutes. Current invites,
nearby ready work and chosen finishes retain priority. The player controls
joining. The next wait and match length can vary. [Issue #233](https://github.com/felipebarbosa4/whatnow/issues/233)

## Primary profession comparisons

Pack `forever-71346.69` reviews both occupied primary slots when the player
requests Tailoring or Alchemy. Details shows the current ranks, examples
verified in the player's own recipe window during this session, a matching
saved craft, and reviewed equipment worn at its required profession rank.
Skill changes or a new world session refresh the recipe observations.
[Blizzard's primary profession limit](https://news.blizzard.com/en-us/article/24301516/gather-around-the-campfire-in-world-of-warcraft-forever) ·
[Build-pinned recipe reads](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua) ·
[Build-pinned equipment requirements](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346)

An exact open trainer may supply the first rank price. The Greater Fire
Protection Potion recipe item supplies its Alchemy rank requirement. Later
training, recipe acquisition and prices require their own evidence. Carried
materials and available finished output account for material reserves. A
matching fresh native single-item or commodity listing can show the price
of one finished item as a way to keep both professions. Coin stays
available for the active plan during this review. Signed-in observations remain in
[#259](https://github.com/felipebarbosa4/whatnow/issues/259).
[Native single-item listing](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseItemBuyFrame.lua#L83) ·
[Greater Fire Protection Potion recipe](https://www.wowhead.com/forever/item=13494/recipe-greater-fire-protection-potion)

## Local Herbalism for stock goals

In PvE or Both, a learned stock recipe that needs Dreamfoil or Icecap can
guide a character with the required Herbalism rank to a nearby observed
approach in Azshara, Eastern Plaguelands or Winterspring. The current map and
coordinate frame, remaining play window and compatible bag or carried stack
govern the cue. Details identify the missing quantity after protected stock.
The marker identifies a search area. Current plants, collection time and
yield require observation.

The plan can use a verified learned recipe after its window closes.
After reload a curated recipe can revalidate from the native schematic.
A recipe with unavailable observations asks for the player's own recipe
window. Current bank, merchant and auction routes keep their own checks.
The included Major Mana Potion recipe has one fixed output and uses three
Dreamfoil, two Icecap and one Crystal Vial. Material counts and the final
carried output advance independently. Signed-in gathering and bag
verification remain in QA.
[Dreamfoil](https://zephras.com/forever/enUS/object/176584/) ·
[Icecap](https://zephras.com/forever/enUS/object/176588/) ·
[Major Mana Potion](https://zephras.com/forever/enUS/spell/17580/) ·
[Acceptance](https://github.com/felipebarbosa4/whatnow/issues/243)

## Local Herbalism in Gold

Pack `forever-71346.111` uses the same reviewed approaches for a solo
level-cap Herbalist in Gold focus. Dreamfoil requires 270 skill at the
covered Azshara or Eastern Plaguelands area. Icecap requires 290 in the
covered Winterspring area. A readable outdoor map frame, compatible bag
or matching stack, and PvE or Both govern the local cue. The arrow points
to a reviewed search area within the local service range. Live herb
availability and travel between search areas remain unknown.

Manual and timed measurements use the observed item count and purse in
one search area. Observed exits, scope changes and incoming external
transfers invalidate comparable measurements. Full compatible bags can
end a timed run even when a different bag family has space. Details
separates observed purse change, reserved stock, native vendor value and
current auction asking prices. A merchant receipt still needs matching
buyback, stock and purse changes. Signed-in verification remains open.
[Issue #350](https://github.com/felipebarbosa4/whatnow/issues/350) · [Herbalism requirements](https://www.wowhead.com/forever/guide/professions/herbalism/overview-leveling) · [Dreamfoil approaches](https://zephras.com/forever/enUS/object/176584/) · [Icecap approach](https://zephras.com/forever/enUS/object/176588/)

## Travel to Gold sources

Pack `forever-71346.112` can use Everlook for Winterfall Runecloth or Icecap
and Light's Hope Chapel for the covered Dreamfoil area. The same Gold routine
can use these trips when the current zone has no usable farm or a comparable
run on the same material falls short. **Check flight** uses a nearby discovered
departure and the reviewed directed network. **Take flight** needs the exact
current faction offer and live affordability. A ready Hearthstone to a
confirmed nearby bind is another option when it is available to this routine.
The last leg points to a reviewed local approach. Travel to other farm
locations requires separate route coverage.

An explicit play window needs matching measured travel to within arrival
range, with more than a minute left for gathering. The fare uses the existing
ledger. The allowance persists through arrival, a change of target and reload.
A comparable positive sample at the intended farm confirms
the work. Yield, future proceeds and unmeasured travel times stay unknown.
Signed-in flight, bind and farm arrival remain in QA.
[Issue #352](https://github.com/felipebarbosa4/whatnow/issues/352) · [Pinned flight nodes](https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71346) · [Pinned directed paths](https://wago.tools/db2/TaxiPath/csv?build=1.60.1.71346)

Pack `forever-71346.114` also uses these landings for Rich Thorium Veins.
Gold verifies Mining 275, a carried pick and room for the material. The
Eastern Plaguelands approach uses a rounded Forever report near 67,49 and
bounds the measurement to the surrounding search area. Winterspring retains
its existing measurement scope. Thorium Ore and Arcane Crystal samples remain
separate. An uninterrupted matching sample confirms the actual carried gain
independently of arrival, fare and future sale proceeds. Mount Hyjal gathering
retains its existing local checks. Signed-in mining travel remains in QA.
[Issue #356](https://github.com/felipebarbosa4/whatnow/issues/356) ·
[Forever approach report](https://guide.wow4ever.se/en/objects/175404) ·
[Mining requirements](https://www.wowhead.com/forever/guide/professions/mining/overview-leveling)

Pack `forever-71346.149` adds Gold travel for Skinning to Fungal Rock via
Marshal's Refuge and Eastwall Tower via Light's Hope Chapel. The reviewed
landings are roughly 574 to 805 yards from the named farm approaches using
the pinned map assignments. The guide allows a bounded 1,000-yard bearing
for these two sites with current skill, tool and material room. The bearing
gives the direction to the area. An unmeasured route does not qualify for a
finite play window. The existing fare ledger and a confirmed usable bind
apply. A matching measured gain confirms the farm separately from arrival.
Signed-in route and yield checks remain in QA.
[Gold travel #352](https://github.com/felipebarbosa4/whatnow/issues/352) ·
[Skinning sites #320](https://github.com/felipebarbosa4/whatnow/issues/320) ·
[Pinned map assignments](https://wago.tools/db2/UiMapAssignment/csv?build=1.60.1.71346)

Alpha.246 measures the longer local leg from a confirmed paid flight or
Hearthstone landing to the reviewed Gold work area. A finite play window
requires two current transit observations and two matching ground
observations. The forecast uses the longer measured time of each leg and
reserves a minute for work. Grounds for a sample include the matching
landing, eventual arrival within the work area, and unchanged character,
client, map and farm scope. Pausing, leaving the scoped area or reloading
breaks the current approach measurement. Arrival records elapsed time and
the measured farm gain remains the evidence of progress. The packaged
replay covers the observed arrival, insufficient time, stale and
wrong-scope evidence, continuation after landing, and retained evidence
through rollback. Signed-in approach timing remains in QA.
[Track approach timing #475](https://github.com/felipebarbosa4/whatnow/issues/475)

Alpha.247 keeps readable old, short and incompletely scoped samples in the
farm history. A sample needs a recent timestamp, at
least one minute, the exact current site and scope, and reconciled wallet
movement before a poor result can guide a different trip. Repeated
comparisons can direct travel only to the stronger measured destination.
Within a play window the local activity stays available until a qualified
trip fits. Turning off Hearthstone use, going over budget or losing a live
offer removes that option. The replay covers expiry, restoring a local
suggestion while still near the origin, a better site with an unrelated
reachable bind, and fits for two different play windows. Live checks
remain in QA.
[Gold comparison #477](https://github.com/felipebarbosa4/whatnow/issues/477)

## Legacy Points

Pack `forever-71346.56` checks the current non-Hardcore client's Legacy
challenges for valid achievements with exactly one Legacy Point and readable
account completion. Incomplete criteria can show observed progress. The
review panel reads the account reward track and the character's available
committed perk currency separately. An unreadable value remains unknown.
[Blizzard's Legacy system](https://news.blizzard.com/en-us/article/24307383/get-to-know-the-world-of-warcraft-forever-legacy-system) · [Native award read](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_LegacySystem/Blizzard_LegacyAchievementOverrides.lua#L21) · [Native balance reads](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_LegacySystem/Blizzard_LegacySystemUtil.lua#L39)

An eligible single-quest challenge can qualify a verified nearby start,
current offer or accepted quest. In Auto a ready local hand-in can take
priority. A profession recommendation needs a learned primary profession,
readable rank and enough trained capacity to reach the threshold. It is a
recipe review with the point benefit, subject to current focus and content.
The activity and account award are confirmed separately. Signed-in balance,
challenge progress and point award remain tracked in
[#219](https://github.com/felipebarbosa4/whatnow/issues/219).
[Build-pinned point sources](https://wago.tools/db2/TraitCurrencySource/csv?build=1.60.1.71346) · [Profession rank fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua#L361)

Alpha.256 lets a confirmed unfinished primary-profession challenge use a
reviewed training prerequisite when the learned cap is below the point
threshold. Recipe batches stop at the current cap. Legacy focus can show
the matching trainer approach and current offer, including the training
limit and coin reserve. Auto uses the prerequisite when the player's own
profession is open below its cap or the matching trainer offer is visible.
A directly reachable point has priority over an unpinned prerequisite.
The native rank change resumes the same challenge, and an award is read
separately. Signed-in validation remains in #11.
[Issue #494](https://github.com/felipebarbosa4/whatnow/issues/494)

Pack `forever-71346.67` adds the Rank 3, 7, 10, 13 and 14 challenges and the
four battleground reputation challenges. Current achievement validity and
eligible criteria identify the reward. The character's native PvP rank and
weekly cap establish reachable rank thresholds. The current faction's
character standing establishes unfinished reputation. An achieved rank or
Exalted standing waits for the separate account award.
[Blizzard's PvP Legacy challenges](https://news.blizzard.com/en-us/article/24307383/get-to-know-the-world-of-warcraft-forever-legacy-system) ·
[Build-pinned criteria](https://wago.tools/db2/CriteriaTree/csv?build=1.60.1.71346) ·
[Native character standing](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ReputationInfoDocumentation.lua#L341)

PvP Auto and Legacy focus can use a contributing eligible queue or a
reviewed local Battlemaster. An open local queue can qualify under the
existing play-window rule. Current equipment objectives, accepted
seasonal quests and match state keep their existing priority. Details
shows the challenge and observed progress. Signed-in verification is
tracked in [#255](https://github.com/felipebarbosa4/whatnow/issues/255).

Pack `forever-71346.68` can recommend one affordable next perk rank in the
optional Legacy view. The selected focus or current activity supplies a
purpose. Current visible node, entry, spell, rank, cost and eligibility
confirm the choice. The three configurations must have settled allocations.
The view reads the committed balance and keeps it separate from account
earnings. The game's Legacy Tree controls purchases and allocation.
[Blizzard's perk effects](https://news.blizzard.com/en-us/article/24307383/get-to-know-the-world-of-warcraft-forever-legacy-system) ·
[Build-pinned perk entry links](https://wago.tools/db2/TraitNodeXTraitNodeEntry/csv?build=1.60.1.71346) ·
[Native rank and currency reads](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SharedTraitsDocumentation.lua)

PvP and reputation can use the next rank of For Great Honor or Diplomat.
While their verified spending requirement is outstanding, a current
Reinforce rank can contribute if the three trees' committed spending leaves
capacity for the target. The native qualifier group supplies current
progress. The advice includes the immediate benefit and why it helps
reach the chosen perk. Signed-in rank, cost and refresh are tracked in
[#257](https://github.com/felipebarbosa4/whatnow/issues/257).
[Build-pinned spend condition](https://wago.tools/db2/TraitCond/csv?build=1.60.1.71346) ·
[Qualifying nodes](https://wago.tools/db2/TraitNodeGroupXTraitNode/csv?build=1.60.1.71346)

Pack `forever-71346.83` can offer learned Dedicated Study as a short outdoor
PvE action in Auto or Professions. The spellbook, current usability, trained
caps and current cast time qualify the cue. An unreadable or capped lowest
skill withholds the suggestion. The random essence option requires both
primary and all three secondary skills at 300, plus general bag space.
That option is also available in Gold focus as a way to acquire materials.
The rolling spell cooldown rechecks independently from quest resets. A
matching player cast and new cooldown record use in the Journal. Skill
changes and material gains still depend on their own observations.
[Issue #293](https://github.com/felipebarbosa4/whatnow/issues/293) ·
[Blizzard Legacy system](https://news.blizzard.com/en-us/article/24307383/get-to-know-the-world-of-warcraft-forever-legacy-system) ·
[Forever spell data](https://www.wowhead.com/forever/spell=1225469/dedicated-study) ·
[Native cooldown fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SpellSharedDocumentation.lua)

### Spelunker challenges

Pack `forever-71346.92` checks the three Spelunker challenges from both
build-71346 achievement sets. The current valid one-point achievement and
its exact criterion type and asset qualify an unfinished dungeon. The
optional Legacy view lists confirmed counts, remaining dungeons and credit
that needs checking. The first Novice criterion can use Durgen Dirgehammer
in the Hall of Thanes for Alliance or Bazzalan in Ragefire Chasm for Horde.
Stratholme Living recognizes the encounter or creature criterion in its
applicable achievement set. Dire Maul West uses Immol'thar for this goal.
[Issue #312](https://github.com/felipebarbosa4/whatnow/issues/312) ·
[Build-pinned criteria](https://wago.tools/db2/Criteria/csv?build=1.60.1.71346) ·
[Achievement membership](https://wago.tools/db2/CriteriaTree/csv?build=1.60.1.71346) ·
[Faction alternatives](https://wago.tools/db2/ModifierTree/csv?build=1.60.1.71346) ·
[Native criterion fields](https://warcraft.wiki.gg/wiki/API_GetAchievementCriteriaInfo)

PvE Auto and Both can follow a verified current dungeon or a previously
confirmed party for a matching objective. Legacy and Dungeons focus can
offer preparation before confirming the group. Where game maps are shared,
the active listing or a matching live creature confirms the wing. Exterior
direction uses a readable native pin or a reviewed approach. A confirmed
party and any applicable key gate new entry advice. A finite play window
needs comparable visits for the exact encounter and entrance. The recorded
longest visit plus two minutes is the current planning threshold.

Arriving and observing a boss defeat leave the criterion pending. The next
client criterion read can confirm the dungeon credit and update the Journal.
The account award is read independently. Exact packaged replay covers the
faction alternative, both achievement sets, group and access scope, a timed
approach, the correct Stratholme wing, credit and rollback. Native challenge
eligibility, revealed entrances and credit remain open in #11.
[Build-pinned instance maps](https://wago.tools/db2/Map/csv?build=1.60.1.71346) ·
[Build-pinned encounters](https://wago.tools/db2/DungeonEncounter/csv?build=1.60.1.71346) ·
[Blizzard's Forever dungeon overview](https://news.blizzard.com/en-us/article/24301455/explore-the-new-dungeons-of-world-of-warcraft-forever)

## Unstable Magic reputation

Pack `forever-71346.122` covers Unstable Magic and More Unstable Magic for
the Kirin Tor and Earthen Ring. Archmage Celindra in Alterac Mountains and
Nuara Tremorhoof in Mulgore are the first and repeatable givers. The first
delivery needs ten motes and has 500 base reputation. The exchange needs
five motes and has 150 base reputation below Honored. Its eligibility uses
character history and current standing, with a new native offer or exact
progress pane establishing what can be done.

The 71346 item-effect links for Arcane Censer and Elemental Attractor both
lead to Magical Awareness, spell 1297774. A matching ready carried tool,
current aura, exact quest objectives, protected stock and current quest
readiness are separate checks. Motes are soulbound. The outdoor approach
leads to the reviewed elite area in southwest Searing Gorge. A finite play
window defers a new unmeasured farm and can retain a current Blackmaw Hold
objective. The addon reserves only the matching hand-in quantity. A reward
event records the specific occurrence and any native cash amount. There is
no estimated profit, drop rate or quest credit from travel.

[Issue #379](https://github.com/felipebarbosa4/whatnow/issues/379) · [Official binding hotfix](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-7-2026/2403040/1) · [Kirin Tor chain](https://www.icy-veins.com/wow-forever/kirin-tor-reputation-guide) · [Earthen Ring chain](https://www.icy-veins.com/wow-forever/earthen-ring-reputation-guide) · [Build-pinned item effects](https://wago.tools/db2/ItemEffect/csv?build=1.60.1.71346) · [Searing Gorge approach](https://azeroth.wiki/forever/map/searing-gorge)

Pack `forever-71346.123` uses Southshore node 14 and Thunder Bluff node 22
as flight stops for the two giver visits. A check at a known master needs
scoped discovery and connectivity. Boarding advice uses an exact ordinary
offer and current affordable fare. A verified direct return and the
existing Valanaar passenger approaches still work. The same occurrence
retains the ordinary-flight allowance and a separately confirmed fare.

On the ground, the Alliance route uses the approach north of Hillsbrad
Fields, the south road and the Violet Gate landmark. The approximate road
turn on the Alterac map projects through assignments 46726 and 46734.
The Horde uses the north lift sign in Thunder Bluff and the Mulgore trail
near 40.3, 17.6. A readable localized Skywatcher Plateau subzone and a
position on the reviewed camp side qualify local guidance. The map and
minimap use the normal approach markers. A time limit can withhold an
unmeasured approach. Observing the intended map or terrain never awards the
quest. Actual use of the landmarks, lifts and routes remains in client QA.

[Issue #381](https://github.com/felipebarbosa4/whatnow/issues/381) · [Alliance stair route](https://raiddex.com/en/wow-forever/guides/city-of-dalaran) · [Violet Gate landmark](https://foreverquestlog.com/npcs/246797/) · [Horde trail](https://www.izoate.com/blog/how-to-get-back-to-zephras-isle-in-wow-forever-find-your-alliance-or-horde-skyboat-route/) · [North lift sign](https://outof.games/realms/forever/object/50506-elevator-to-mulgore/) · [Taxi nodes](https://wago.tools/db2/TaxiNodes/csv?build=1.60.1.71346)

## Cenarion Circle armor recipes

Pack `forever-71346.109` links 24 Friendly and Honored patterns and
plans to their exact crafted armor. **Cenarion gear** in Settings under
**Stock** lists pieces for currently learned Tailoring, Leatherworking
and Blacksmithing. The item icon opens its native tooltip. The route
names the required standing, profession rank, exact vendor and output.
An available Silithus reputation quest can advance the selected recipe's
standing requirement. The pack does not evaluate the armor as a general
upgrade.

A current, own profession read establishes whether this recipe is
learned. If that view closes, its recent result stays valid for five
minutes in the current session, with skill and recipe updates
invalidating it. A matching learning event can advance to the learned
recipe immediately. An exact merchant, a single in-stock pattern, regular
bag space and current coin within the explicit equipment cap and reserve
are required for the buy cue. When travel duration is unknown, a finite
session defers a distant vendor trip. A carried or stored pattern,
availability read, learned recipe and acquired armor are independent
observations. A matched native schematic delegates tools, recipe
requirements, protected materials and craft readiness to the existing
Stock workflow. The observed gear receipt completes the request.

[Issue #346](https://github.com/felipebarbosa4/whatnow/issues/346) ·
[Build-pinned patterns](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346) ·
[Build-pinned outputs](https://wago.tools/db2/SpellEffect/csv?build=1.60.1.71346) ·
[Build-pinned ingredients](https://wago.tools/db2/SpellReagents/csv?build=1.60.1.71346) ·
[Mishta](https://azeroth.wiki/forever/creatures/mishta) ·
[Aendel Windspear](https://kovarel.com/wow-forever/npcs/15293-aendel-windspear) ·
[Vargus](https://azeroth.wiki/forever/creatures/vargus)

## Silithus Twilight investigation

Pack `forever-71346.108` guides the level-60 path from The Twilight
Mystery through Larksbane's delivery, the three Twilight Lexicon chapters,
True Believers and Still Believing. Bor Wildmane's Secret Communication is
a separate, one-time Cenarion Circle quest. Blizzard restored text drops
for the three active text quests and explicitly disabled Bor's Classic
repeatable reputation exchange. Still Believing gives a chance at a
recipe in later mail. The hand-in receipt does not establish delivery or
a recipe drop.

The current character offer, matching objective rows and carried
requirements are checked separately. A short play window with unknown
collection time retains the time check. Nearby verified pickups take
priority in PvE Auto over history-based checks with no route. The exact
current hand-in reserves the needed items from accessible stock above the
player's protection. Repeat credit requires a new active occurrence or
a fresh matching turn-in pane. Completion and journal entries use the
individual quest receipt.

[Issue #344](https://github.com/felipebarbosa4/whatnow/issues/344) ·
[Blizzard's November 25 fix](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-9-2026/2403040) ·
[Forever quest sequence](https://www.ratchetreserve.com/quests/silithus-twilight-texts) ·
[Lexicon chapter approaches](https://pullcall.com/forever/db/quest/8279-the-twilight-lexicon)

## Local Timbermaw reputation

The pack covers Timbermaw Ally, Deadwood of the North and Winterfall
Activity. Within the current map, WhatNow can point to a qualified
introductory offer. A matching accepted quest remains under native journal
progression. The local exchange paths use five Deadwood Headdress Feathers
at Grazle or Nafien in Felwood and five Winterfall Spirit Beads at Salfa
in Winterspring. The current character must have confirmed the corresponding
introduction and a readable eligible repeat. Collection displays a named
source area and the exact item. A nearby giver can use a sourced local
bearing. [Forever reputation and route sources](https://www.icy-veins.com/wow-forever/timbermaw-hold-reputation-guide) · [Build-pinned map identities](https://wago.tools/db2/UiMap/csv?build=1.60.1.71346)

A hand-in needs enough carried stock after the player's reserve. The accepted
journal path requires readiness and zero coin charge for the Timbermaw cue.
At an open exchange, verify the NPC and quest IDs, current Continue control,
exact item link and count, and zero required coin and currency. A missing or
conflicting pane read calls for review. The plan reserves one verified
batch through the shared resource ledger. Changes in carried items and
character standing select subsequent guidance. A recorded quest reward
requires its own confirmation and remains attached to the accepted occurrence.
[Character reaction data](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ReputationInfoDocumentation.lua#L341) · [Native progress pane](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua#L205)

In Azshara, Ekkal's The Legashi Threat (86746) precedes the five-horn
exchange (86747). The first Blackmaw Pouches quest (97327) and its repeat
(96246) both require five pouches. The first quest gets its own scope and
evidence check. The repeat follows confirmed character completion or an
observed receipt for the first quest. A stale repeat entry keeps a passive
check and the confirmed first exchange retains its priority and stock.
[Ekkal's quest sequence](https://wowfwiki.com/wiki/Ekkal) · [First pouch quest](https://db.icy-veins.com/wow-forever/quests/97327) · [Repeatable pouch quest](https://db.icy-veins.com/wow-forever/quests/96246)

The horn cue identifies the outdoor Legashi source. For short pouch stock,
the cue identifies Blackmaw Hold and opens the item tooltip on hover.
Use **Prepare dungeon** for the accepted first pouch quest or a qualified
repeat. Deliberate confirmation is scoped to that step and the observed
party of two to five. Roster, size, role or loadout changes recheck the
confirmation. A nearby entrance uses the native journal ID for game
map 2974 and a unique matching pin on the current Azshara or Winterspring
UI map. An absent or ambiguous pin leaves **Check entrance**.
[Horn item and sources](https://db.icy-veins.com/wow-forever/items/235256) · [Pouch identity](https://db.icy-veins.com/wow-forever/items/273050) · [Blizzard's Blackmaw Hold announcement](https://news.blizzard.com/en-us/article/24301455/explore-the-new-dungeons-of-world-of-warcraft-forever)

The instance type and game map must confirm actual entry. Inside Blackmaw
Hold, **Collect pouches** follows the current carried shortage. A full
available batch changes the cue to **Return to giver** with Ekkal as the
destination. The turn-in then needs its own native quest or pane readiness.
[Native entrance identity](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterJournalDocumentation.lua#L26) · [Current instance identity](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L103)

## Argent Dawn commissions and Scourgestones

Pack `forever-71346.84` covers Argent Officer Pureheart at Chillwind Camp,
Argent Officer Garush at the Bulwark, and Duke Nicholas at Light's Hope
Chapel. The local map, player's faction and character standing qualify the
approach. The matching native quest offer, free quest slot and general bag
space support accepting the Commission. An accepted Commission and its
reward follow native quest readiness and completion.

An Argent Dawn Commission, Seal of the Dawn or Rune of the Dawn can act as
the collecting trinket. Reputation focus can point to the reviewed Sorrow
Hill area in an open-ended session. The duration and yield are unknown.
The three camp contacts take 20 Minion's, 10 Invader's or one Corruptor's
Scourgestone per matching exchange. One exact native reward pane reserves
the matching unprotected stock. An active Alliance Paladin's Dispelling Evil
protects its own 20 Minion's Scourgestones in addition to the player's reserve.
Valor Tokens can support shoulder enchant unlocks.

The packaged replay exercises all three contacts, unsuitable offers and
requirements, an equipped collector, independent class and user reserves,
an ordinary Auto routine, same-pane duplicate events, repeat turn-ins and
rollback. The actual native exchange and collection remain in signed-in QA.
[Issue #295](https://github.com/felipebarbosa4/whatnow/issues/295) ·
[Forever Argent Dawn data](https://www.icy-veins.com/wow-forever/argent-dawn-reputation-guide) ·
[Current-build class quest](https://bindonforever.com/quest/8414) ·
[Sorrow Hill and the three exchanges](https://playermanual.com/games/world-of-warcraft/forever/legacy-collections/argent-dawn-scourgestones-and-valor-tokens/)

## Objective icons and attunement view

The cue reads item art through `C_Item.GetItemIconByID`. Hovering the icon
uses `GameTooltip` with the exact observed variant link or the known item ID.
When the item tooltip is unavailable, it uses a readable name or item ID.
General quests and ready hand-ins use the client quest icons.
[Item API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua) ·
[Quest icons](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FrameXMLUtil/Mainline/QuestUtils.lua)

The attunement view shows the supported Upper Spire and Crescent keys and
faction-specific Onyxia and Scholomance chains on request. Quest log,
character quest flags and receipts determine quest row state. A carried key
confirms possession. Individual steps
still require their own evidence. The selected chain can request missing
titles from the client and update its rows as they arrive.
[Quest log API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua)

A listed attunement offer can prompt a review. Acceptance guidance and its
quest-slot reservation require the exact visible detail pane and a readable,
enabled native Accept button for manual acceptance. Changes to the button
or pane refresh guidance. Scoped historical timings can qualify a ready
solo stage for the play window. Accepted quests and rewards still use their
own native observations. Native verification remains open in #11.
[Issue #643](https://github.com/felipebarbosa4/whatnow/issues/643) ·
[Quest detail and its Accept control](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua#L566)

The optional Attunements view can forecast from an exact ready solo offer.
It links the current position to compatible accept-through-turn-in samples
and joins each turn-in to the next acceptance through a nearby same-frame
handoff. New quest samples record a readable native turn-in position, class
and current pack. Older samples still inform the historical subtotal.
Each forecast segment needs three compatible observations that remain
fresh at its projected start. The allowance adds the longest observed time
for each included segment and two minutes per quest. Finishing the chain is
estimated only when the connected forecast reaches its final turn-in.
Group work, unconfirmed branches, material requirements and unqualified
handoffs can leave a shorter forecast with the remainder unknown. Direct
deliveries can qualify with their combined requirements confirmed in
unprotected carried stock, including the two Barrow Deeps deliveries. Future
offers and requirements are checked as the character reaches them. Details
for a current offer and the Attunements view show the same forecast.
An open view refreshes when the allowance stops fitting or when a segment's
evidence reaches the limit for its projected start. Death discards the ongoing
quest timer while the quest's eventual receipt remains independent.
Signed-in validation remains open in #11.
[Timing #608](https://github.com/felipebarbosa4/whatnow/issues/608) ·
[Native quest receipt](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1326) ·
[Native map position](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L410)

Alpha.321 also records the interval from an observed ready state on the
exact accepted solo attunement quest to its native reward. This split
requires readable coordinates in the same map frame and remains scoped to
the build, ruleset, faction, class and pack. An observed interruption or
loss of readiness spoils the split. Acceptance-to-reward history and the
reward receipt retain their existing evidence requirements. Three recent
matching splits can start a forecast from the current position for a
stationary character with a confirmed, solo hand-in that costs no coin.
Later stages still need their own compatible samples and shared material
checks. The same readiness split also applies to supported solo daily and
weekly occurrences. Their Details compare a qualified allowance with the
play window and the verified reset. Older samples without the readiness
split remain historical.
[Timing #608](https://github.com/felipebarbosa4/whatnow/issues/608) ·
[Quest readiness](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1113)

Alpha.322 uses the matching ready-to-reward allowance when choosing timed
recurring work. Each contributing sample must match the current start and
the known turn-in point. A qualified hand-in needs time before both the play
window and reset, including when it follows another measured activity.
An incompatible endpoint or an unreadable reset leaves the timing decision
unconfirmed. An explicit pin and committed travel keep their guidance when a
measured hand-in has too little time, with the conflict shown in Details.
[Timed hand-in selection #652](https://github.com/felipebarbosa4/whatnow/issues/652)

The material row uses the existing quest and item identities. Current
carried counts drive the missing item icon. A restricted count appears as
unknown in the chain view. The read excludes bank and reagent-bank stock.
The weekly access cue shows the entrance key while the current wing
still needs confirmation. The quest receipt and the key's possession
support separate progression decisions.
[Seal of Ascension part one](https://db.icy-veins.com/wow-forever/quests/4742) ·
[Seal of Ascension part two](https://db.icy-veins.com/wow-forever/quests/4743) ·
[Item count arguments](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)

## Local direction while moving

The native movement events arm or stop a cancellable 0.4-second ticker for
an active same-frame approach. A readable speed can establish that the
player is already moving at world entry. The sample checks current safety,
waypoint ownership and the position in the verified map frame. A bearing
change updates the bearing and destination display. Position changes along
the same bearing update the distance. An arrival-range crossing or invalid
local frame revalidates the step through the regular planner.
Current approach evidence never supplies a quest receipt.
[Movement events and speed](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua) ·
[Timer API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UITimerDocumentation.lua)

Alpha.108 extends the local approach to a destination within 250 yards
whose outdoor zone map differs from the player's. The live map APIs
must report the same world instance for both points, place the target
inside the current map and reproduce its world position within one yard.
The arrow uses the converted point during movement. The native map-change
event triggers a fresh comparison even at rest. Range and arrival changes
also recheck the approach. Verified transport
choices, play-window qualification and quest receipts retain their own
checks. The signed-in overlap and orientation remain pending.
[Native map transforms](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L359) ·
[Player map-change event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L588) ·
[Native vector creation](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedXML/Vector2D.lua#L51)

The floating arrow shows the straight-line distance to the current
approach in whole yards when both positions share verified geometry.
Holding the pointer over either WhatNow marker shows the current stop,
its action and any distinct objective or item. The marker uses mouse
motion while the map keeps its click input. The packaged replay checks
same-bearing movement, restricted positions, hover ownership, map
closure, replacement and arrival. The browser preview uses simulated
distance. Signed-in distance and hover still require a client check.
[Native map size](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L420) ·
[Native mouse controls](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_MapCanvas/Blizzard_MapCanvas.lua#L316)

## Deliberate settings and login pause

The available preferences use native buttons and edit boxes and run the
existing command dispatcher. Currency and time fields display their units.
The optional dialog keeps a draft during ordinary refreshes, and closing
the dialog releases edit focus and discards the draft. Applying the saved
flight cap leaves the active allowance intact. The saved manual pause is
separate from the current session hold that follows a login with resume
disabled.
[Input box template](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.xml) ·
[Escape handling](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIParent/UIParent.lua)

## Stranglethorn Fishing Extravaganza

Pack `forever-71346.91` recognizes the tournament on the current realm day
through build 71346 holiday 301's unique icon and native calendar type. It
uses the current start and end times, including when the calendar is viewing
another month. Its occurrence follows that calendar window. The calendar
recheck uses a conservative minute bound.

In Stranglethorn, the Auto routine can locate the reviewed coast for a
character with learned Fishing and output room. Pools vary during the event.
The guide uses the current Tastyfish count after protected stock. A timed
session limits the guidance to nearby approaches. Forty available fish can lead to
Riggle Bassbait. A readable visit showing the winner offer is absent can
lead to Jang's five-fish exchange. The exact progress pane, item count,
charge and enabled completion control qualify a hand-in. An observed
carried winner token can lead to the current prize review.

The native hand-in receipt records the winner for that calendar occurrence.
An observed prize token and the player's choice in the vendor pane stay
independent. Duplicate consolation events against one observed turn-in
preserve a single entry. Signed-in calendar, coast and NPC checks remain open.
[Issue #310](https://github.com/felipebarbosa4/whatnow/issues/310) ·
[Pinned calendar identity](https://wago.tools/db2/Holidays/csv?build=1.60.1.71346) ·
[Native calendar fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/CalendarDocumentation.lua#L544) ·
[Coast and giver approaches](https://azeroth.wiki/forever/map/stranglethorn-vale) ·
[Blizzard's tournament updates](https://us.forums.blizzard.com/en/wow/t/wow-forever-hotfixes-december-8-2026/2403040/1)

## Darkmoon Faire bag upgrade

Pack `forever-71346.116` identifies the current Elwynn Forest or Mulgore Faire
window using native holiday artwork and timestamps. In PvE Auto or Gear, the
guide can point to the matching fairgrounds within 250 yards when the character
has a smaller general bag and can use the tickets or carried trophies. The
bearing is to a reviewed fairgrounds approach. The merchant and quest panes
identify the NPCs for each exchange.

The 14-slot Darkmoon Storage Box is unique. The guide checks existing ownership
including the personal bank, general bag space and a current Gelvas offer with
exactly 50 Darkmoon Prize Tickets and no additional cost. The nearby route can
also check Yebb's Evil Bat Eye or Glowing Scorpid Blood exchange if the carried
quantity remains sufficient after material reserves. The current quest progress
pane must report the matching ten items, no coin cost and an enabled completion
control to recommend turning them in. An exact native quest receipt records the
exchange. A separate carried or equipped item observation records the bag.

Packaged replay covers both venues, conflicting and expired calendar entries,
bag eligibility and space, protected trophies, duplicate or changed offers,
separate receipts and rollback. Calendar, wallet, merchant and reward details
await signed-in checks.
[Issue #360](https://github.com/felipebarbosa4/whatnow/issues/360) ·
[Build-pinned Holidays](https://wago.tools/db2/Holidays/csv?build=1.60.1.71346) ·
[Forever fairgrounds and rewards](https://www.wowhead.com/forever/guide/darkmoon-faire-event-overview-guide) ·
[Gelvas and Yebb currency entries](https://zephras.com/forever/enUS/currency/515/)

## Dark Iron Legacy and Shadowforge Key

Pack `forever-71346.117` adds both Dark Iron Legacy stages to Attunements.
Choose **Follow key** there or use `/whatnow key shadowforge`. The key opens the
East Garrison shortcut inside Blackrock Depths. The outdoor guidance identifies
Forgewright's Tomb and the optional explanation gives Franclorn's ghost condition.
Normal safety suspension applies while dead. Quest actions still come from the
game's current offer, conversation and accepted quest state.

Before a new dungeon run, the guide needs a confirmed party for the current quest.
A finite play window defers the new run when a suitable duration is unavailable.
In the confirmed Blackrock Depths party instance it distinguishes the route to
Fineous, his loot, carried Ironfel and the monument hand-in. Indoor bearings use
a current quest waypoint in the player's exact readable dungeon map. The room
and statue remain named when that waypoint is unavailable. The final quest receipt
and carried key are checked separately.

Packaged replay covers both factions, explicit selection, ghost suspension,
group and timing checks, exact instance and waypoint context, matched hand-in,
receipt, carried reward, reload and predecessor rollback. Signed-in tomb, party
and dungeon checks remain open.
[Issue #362](https://github.com/felipebarbosa4/whatnow/issues/362) ·
[Forever tomb observations](https://foreverdb.net/quest/3801-dark-iron-legacy) ·
[Forever dungeon objective](https://foreverdb.net/quest/3802-dark-iron-legacy) ·
[Forever key and dungeon guide](https://www.icy-veins.com/wow-forever/blackrock-depths-guide)

## Journal and daily refresh

Pack `forever-71346.77` presents the existing current and next planner steps in
an on-demand Journal. Its Today section uses the same native daily window as the
quest planner. A readable reset schedules a refresh through the existing timer.
The per-character History reads completion receipts and manual marks. Actual
turn-ins and manual marks can store the current server clock. Earlier and
undated receipts retain their original evidence. Saved completion, preferences
and flight accounting stay in their existing character fields.
[Journal](https://github.com/felipebarbosa4/whatnow/issues/276) · [Native daily reset](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua#L700)

The color palette covers the HUD, Journal, Details, Settings, Attunements,
welcome and diagnostic plus the objective card. Native artwork and tooltips
keep their game colors. Journal layout, text and contrast still need
signed-in checks after packaged replay. [Palette](https://github.com/felipebarbosa4/whatnow/issues/277)

## PvE quest evidence, shared stock and Details

Pack `forever-71346.78` treats the reviewed Eva Sarkhoff quests as Scholomance
group work. Readable native Dungeon and Heroic tags also gate ordinary solo
recommendations. PvE Auto leaves untargeted quest-log checks out of the queue
while keeping deliberate quest focus and active commitments.
[PvE Auto](https://github.com/felipebarbosa4/whatnow/issues/280) · [Doctor Theolen](https://db.icy-veins.com/wow-forever/quests/5382)

Alpha.182 applies the same Auto admission rules when content is set to Both,
the default, or PvP. An unroutable ordinary journal check or unprepared generic
group is left out of Auto unless it advances a confirmed plan. A current native
offer can still provide an acceptance cue after the quest button and log space
are confirmed. Choosing Quests or pinning a valid entry retains deliberate
review. A remembered destination for the active quest or an existing scoped
fare preserves the current check through a lost waypoint and reload. An unused
ledger from an incidental journal check does not qualify it. The replay covers
both factions and failure on the predecessor. Signed-in comparison remains open.
[Auto acceptance](https://github.com/felipebarbosa4/whatnow/issues/280)

Alpha.279 can resume a reaccepted quest when the planner missed the native
acceptance event. During the same addon session, the client must first
confirm that the removed quest is inactive. A visible active row can then
establish a new occurrence. Reload checks saved removed entries against
the current active log. Recurring quests still need verified reset scope.
The earlier occurrence, its history and any attached flight allowance
retain their identity. A later reward applies to the new occurrence.
[Reacceptance #539](https://github.com/felipebarbosa4/whatnow/issues/539) · [Native active and removal evidence](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua)

Reviewed hand-ins and exact required items from an accepted ordinary quest's
visible progress panel share the carried-stock reservation used by the craft
planner. The bag count excludes bank, reagent-bank and account-bank items. A
protected, restricted or insufficient quantity withholds the hand-in or the
second commitment. The native reward separately confirms the turn-in.
[Shared stock](https://github.com/felipebarbosa4/whatnow/issues/279) · [Native progress panel](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua#L215)

The compact Details summary retains the Field of Honor card, with current,
why and next in larger text. **More** shows the supporting evidence and reward
context on request. Native layout and text density remain a separate signed-in
check. [Details](https://github.com/felipebarbosa4/whatnow/issues/282)

## Dungeon Set 1 acquisition

Pack `forever-71346.79` links all 72 original pieces to the nine exact build
71346 base-set records and native armor slots. The reviewed acquisition rows
retain each named boss or the documented dungeon-enemy alternatives for that
piece. PvE Auto keeps an ordinary group quest's unconfirmed preparation out
of the routine unless it serves a qualified goal or an active commitment.
Explicit quest focus still offers the correct group route.
The four dungeon wings and Scholomance share their acquisition routes
between Alliance and Horde. Routes include the carried or equipped Seal of
Ascension, Skeleton Key or confirmed group access where required. The
Stratholme main gate supports a public approach. Choosing the Service Gate
and opening interior doors requires the applicable group access.
[Issue](https://github.com/felipebarbosa4/whatnow/issues/281) · [Build ItemSet](https://wago.tools/db2/ItemSet/csv?build=1.60.1.71346) · [Build Item](https://wago.tools/db2/Item/csv?build=1.60.1.71346) · [Forever loot routes](https://www.method.gg/wow-forever/dungeon-tier-sets-and-full-tier-dungeon-set-quest-chain-guide-in-wow-forever)

The checklist follows exact equipped links and native carried or personal
bank-inclusive counts. Its count represents confirmed pieces. Unreadable
stock leaves the corresponding goal unqualified. A selected piece needs
its own positive possession observation after pursuit. An encounter or
approach can refine guidance while the item is still outstanding.

The packaged replay opens the checklist across nine class profiles and
both factions, follows an exact Hunter item from the Journal, checks the
shared Stratholme wing, a defeated target without the item, acquisition,
time-limited weekly priority, access loss and compatible rollback. The
current slot and bank reads, geometry of the in-game panel and actual
entrance, encounter and loot sequence still need signed-in checks.

## Dungeon Set 2 wrist exchange

With pack `forever-71346.85`, the Dungeon Set Journal can follow **An
Earnest Proposition**. The pack binds the 18 reviewed Forever class and
faction variants and the 16 retained original aliases to the same first
exchange for each character. It includes Alliance Shaman and Horde Paladin.
Each alias needs current native evidence for offers, activity or completion.
Deliana in Ironforge and Mokvar in Orgrimmar use their reviewed approaches
and exact native NPC identities. The base piece reuses the Dungeon Set 1
source. The sample approaches use Frostsaber Rock in Winterspring and the
Stonelash Pincer area in Silithus. Current loot governs progress.
The Alliance route can use the reviewed Stormwind and Auberdine docks and
check the onward Everlook or Ironforge flight. The Horde route can check
Orgrimmar and Cenarion Hold flights. Discovery, availability and fare require
current client evidence. The boat wait remains unknown.

The native offer and enabled Accept control qualify acceptance guidance.
The turn-in requires a current matching progress pane, readable original
wrist and 15 sample requirements, the 20-gold charge, and protected carried
stock and finances. Current quest reward comparisons can appear in Details
when the native item data is readable. The reward is chosen in the game.
The quest receipt retires the exchange without assigning ownership of a
specific reward. Signed-in offerings, map cues, counts and exchange choices
are tracked in the QA Issue.
[Issue #298](https://github.com/felipebarbosa4/whatnow/issues/298) · [Forever wrist quest terms](https://www.wowhead.com/forever/guide/tier-05-dungeon-set-2-quest-locations-rewards) · [Alliance quest variants](https://www.foreverwiki.net/w/Deliana/) · [Horde quest variants](https://www.foreverwiki.net/w/Mokvar/) · [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

## Dungeon Set 2 belt and glove exchange

Pack `forever-71346.86` follows A Supernatural Device, The Ectoplasmic
Distiller, Hunting for Ectoplasm, A Portable Power Source, A Shifty
Merchant, the faction return, and Just Compensation. Both factions share
the Mux steps. The last exchange uses the character's exact belt and
gloves and the reviewed faction and class quest aliases.

A native receipt or scoped character history opens the next check. An
accepted later step can resume the route after reload. Current carried
counts and material reserves guide shortages. Reviewed areas cover Volcanic
Ash, three ectoplasm types and Magma Lord Bokk. The ectoplasm cue needs
the distiller and carried unreserved fuel, with placement and kills controlled
by the player. The rod purchase cue depends on Vi'el's current quote,
available bag space, cash and the player's explicit equipment budget.
Native acceptance and hand-in controls govern quest transitions, and
the final gear exchange protects both equipped and saved set items.
[Issue #300](https://github.com/felipebarbosa4/whatnow/issues/300) · [Mux quest data](https://azeroth.wiki/forever/quests/givers/mux-manascrambler) · [Tier 0.5 chain](https://www.wowhead.com/forever/guide/tier-05-dungeon-set-2-quest-locations-rewards) · [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

## Dungeon Set 2 boots, legs and shoulders

Pack `forever-71346.87` continues Just Compensation through In Search of
Anthion, the Stratholme rescue, Proof of Life, Anthion's material request,
Falrin's Dire Maul objectives, The Challenge and Anthion's Parting Words.
The exchange uses 18 current class and faction records with verified
legacy aliases. It requires the original boots, legs and shoulders. The
game confirms quest readiness, current turn-in terms and the actual reward.

The group routes cover the Stratholme service gate, Dire Maul North and
West approaches and Blackrock Mountain from Searing Gorge. They use a
scoped party confirmation and carried or confirmed key access before a
gated approach. Where the wing is distinguished by the native party
instance listing, the guide checks it. Inside dungeons it names the step
and location. The game supplies the rescue timer. Finite windows defer
unmeasured new dungeon work and can still select a verified nearby daily
or weekly hand-in. The original gear exchange protects equipped pieces,
saved sets and reserved stock.
[Issue #302](https://github.com/felipebarbosa4/whatnow/issues/302) · [Tier 0.5 walkthrough](https://www.wowhead.com/forever/guide/tier-05-dungeon-set-2-quest-locations-rewards) · [Anthion's quests](https://www.foreverwiki.net/w/Anthion_Harmon/) · [Stratholme service entrance](https://azeroth.wiki/forever/dungeons/stratholme-the-gauntlet) · [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

## Dungeon Set 2 helm and chest

Pack `forever-71346.88` continues the upgrade through Bodley, the Forever
version of Three Kings of Flame, the two component and two amulet choices,
Alcaz Island, Final Preparations, Lord Valthalak, and the faction return.
The initial and later component phases each have four native quests. Each
half of the amulet likewise has four distinct quest identities with the
exact summoning brazier, boss, room and group approach. Confirmed accepted
quests or native offers select the variant. Carried counts still govern
materials and the assembly uses the right piece with the other two pieces.

The Hallowed Brazier needs Honored with the Argent Dawn, a current
quartermaster quote, available bag space, the explicit equipment budget
and an adequate unreserved purse. Group routes cover sourced exterior
approaches, applicable keys and the observed instance or wing. Finite
windows defer unmeasured new group work. The Lord Valthalak corpse cue
requires the current target, the matching spire instance and the carried
amulet. The spirit, Bodley and the faction giver each supply their own
native hand-in evidence. Saving the Best for Last uses exact gear and quest
identities for all nine classes on both factions, including legacy aliases.

The build 71346 Legacy records associate one point with Lord Valthalak Laid
to Rest. The active supported achievement and a matching eligible native
criterion are required to recommend the set route in Legacy. The character
quest receipt advances the route. The account achievement and spendable
balance refresh through their existing native reads.
[Issue #304](https://github.com/felipebarbosa4/whatnow/issues/304) · [Bodley's quest variants](https://www.foreverwiki.net/w/Bodley/) · [Forever quest guide](https://www.wowhead.com/forever/guide/tier-05-dungeon-set-2-quest-locations-rewards) · [Build-pinned Legacy awards](https://wago.tools/db2/TraitCurrencySource/csv?build=1.60.1.71346) · [Blizzard's Legacy credit correction](https://news.blizzard.com/en-us/article/24315281/wow-forever-hotfixes-november-25-2026) · [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

## Timed PvE dungeon visits

Pack `forever-71346.80` binds 36 named Dungeon Set 1 and In Demand objectives
to 34 build-pinned encounter records. For a supported step, the existing
group and access checks qualify the approach. A complete observation uses the
verified gate on departure, the matching dungeon, same party, encounter start
and successful end, and a return to that exterior gate. Group identities
exist in memory during the visit. The saved sample holds scope and elapsed
time. A readable saved-instance defeat at entry rules out the observation.
[Issue](https://github.com/felipebarbosa4/whatnow/issues/285) · [DungeonEncounter](https://wago.tools/db2/DungeonEncounter/csv?build=1.60.1.71346) · [Encounter events](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L35)

At least three compatible observations from the last seven days can qualify
another visit at the same gate with a confirmed group. The longest elapsed
time plus 120 seconds must fit the remaining play window and any applicable
weekly reset. A chosen finish or committed trip keeps its own time. Current
item and quest receipts continue to govern loot and quest progression.

The packaged replay covers exact entry, wrong map and difficulty, a roster
change of the same size, unmatched and partial encounters, a different exit,
the measured range, timer and reset boundaries, and compatible rollback.

Alpha.320 records the split from a successful matching encounter end until
the observed return to the same exterior gate. The split includes the time
spent inside after the defeat. It requires native three-dimensional position
in the tracked instance map at defeat. A listing specified by the objective
must be confirmed. Any positively reported listing must stay the same across
the visit and must match the samples. Details uses comparable observations
from the same encounter, entrance, pack, difficulty, role and group size and type.
The character must be stationary within 30 yards of both recorded defeat
positions for a sample to apply. Three matching observations within seven
days qualify the longest return plus 120 seconds for comparison. A tie with
the remaining play window requires a longer session.
[Issue #285](https://github.com/felipebarbosa4/whatnow/issues/285) · [Forever 71346 UnitPosition](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L2567)

Pack `forever-71346.153` extends this evidence model to the Fineous Darkvire
visit for Ironfel and the Pusillin visit for the Crescent Key. The accepted
Dark Iron Legacy step needs its confirmed party and the actual Blackrock
Depths entrance. Dire Maul needs a unique nearby native entrance and positive
East listing evidence at entry, engagement, defeat and exit. A public
approach does not become a timing origin. Measured time covers the selected
boss and the return to the same portal. The loot, carried key and monument
hand-in are separate observations.

The 2026-12-13 retrieval of the [Forever 71346 encounter table](https://wago.tools/db2/DungeonEncounter/csv?build=1.60.1.71346)
had SHA-256 `94dc2cf194436b4c887d988933b8479dc1b167d76e2ee20ca6aa18f8aa84d03b`.
It identifies Fineous as encounter 234 on map 230 and Pusillin as encounter
2792 on map 429. The [Forever 71346 dungeon listings](https://wago.tools/db2/LFGDungeons/csv?build=1.60.1.71346)
name listing 33 as East and supply no entrance position. The
[Ironfel quest](https://foreverdb.net/quest/3802-dark-iron-legacy) and
[Pusillin creature entry](https://db.icy-veins.com/wow-forever/npcs/14354)
identify the respective objectives. Signed-in timing remains open in
[QA #11](https://github.com/felipebarbosa4/whatnow/issues/11).
Sign-in is required to confirm that the current client supplies these
observations during an actual party visit.

Pack `forever-71346.154` adds Solakar Flamewreath for the Priest's Devout
Mantle. The build's DungeonEncounter extract classifies timed encounter
IDs separately from this Rookery creature. Forever sources identify
creature 10264 and its Devout Mantle association. The build 71346 listings
name Upper Blackrock Spire as listing 43. The 2026-12-13 listing extract
had SHA-256 `5e41c3350d315d90059d99fac3b109c7fdde5c912dce2c5580b45d47eabb4611`.
[Creature and loot evidence](https://wowcensus.io/forever/npc/solakar-flamewreath) ·
[Build 71346 loot and encounter classification](https://theforeverera.com/en/dungeons/upper-blackrock-spire/) ·
[Dungeon listings](https://wago.tools/db2/LFGDungeons/csv?build=1.60.1.71346)

A timed Solakar visit requires a unique nearby native entrance, a confirmed
group and actual Upper Blackrock Spire listing. In the same visit, a living
target or nameplate identifies the reviewed creature. The GUID from the
native death event must match that observation. The death time can anchor
the return estimate when the client reports the native position. Returning
to the same gate produces the visit sample. Creature and party GUIDs stay
in memory during the visit. The saved sample contains the creature ID,
scope and measured duration. The Devout Mantle receipt uses independent
ownership evidence. Actual death-event availability in Forever remains part
of signed-in QA.
[Creature death event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4029) ·
[Creature alive/dead observation](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L1822) ·
[#285](https://github.com/felipebarbosa4/whatnow/issues/285)

Pack forever-71346.154 accepts measured data made on its immediate
predecessor, forever-71346.153. The compiler checks the digest of the
existing data after excluding only the explicitly added Solakar creature
record and release metadata. Verification against the previous ZIP checks
the same digest on the previous data, including any previously timed
creatures. A change to an established route or another runtime input fails
the declaration. Build, position, class, faction, mode, receipt and
freshness checks still apply to each observation.
[Compatible timing data #656](https://github.com/felipebarbosa4/whatnow/issues/656)

## Candidate evidence

Package `0.1.0-alpha.152`, game interface 16001, data pack `forever-71346.88`.
The [QA Issue](https://github.com/felipebarbosa4/whatnow/issues/11) identifies
the reviewed integration commit, CI runs and artifact checksums.

### Supported scope

All runtime guidance starts at the confirmed level cap after the first-use welcome. The scope below applies to cap-level characters.

The common packaged replay runs quiet startup, current quest guidance,
turn-in and automatic continuation, saved pause and reload, restricted class
data and an incompatible build for each class below. Tank, Healer and Damage
are player-selected group roles in every class. The current loadout can
invalidate group readiness. Gear uses observed slot, proficiency and item
stats, with role-specific performance left for the player to assess.

| Forever class | Common planner replay | Verified class-specific travel inputs |
| --- | --- | --- |
| Druid | Exercised | Learned Teleport to Moonglade with current form and usability checks |
| Mage | Exercised | Learned self-teleports to six faction-scoped capitals with an available rune |
| Shaman | Exercised | Learned Astral Recall with current usability, cooldown and confirmed bind |
| Hunter, Paladin, Priest, Rogue, Warlock, Warrior | Exercised for each class | Common native travel, including current flight offers and Hearthstone |

### Carried gear in Auto

The packaged bag replay for [#713](https://github.com/felipebarbosa4/whatnow/issues/713) exercises the following synthetic comparisons at level 60 in Both, PvE and PvP. Each uses the same worn cloak, two exact carried links, one variable role stat and the same Stamina gain. Reversing the bag order leaves the stronger choice first. The comparison uses no location or faction benefit. Signed-in results remain open in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

| Class | Committed group in replay | Comparison profile | Variable stat |
| --- | --- | --- | --- |
| Druid | Restoration | Healer | Spirit |
| Hunter | Marksmanship | Ranged | Ranged Attack Power |
| Mage | Frost | Caster | Intellect |
| Paladin | Protection | Tank | Defense |
| Priest | Holy | Healer | Spell Healing |
| Rogue | Combat | Melee | Melee Attack Power |
| Shaman | Elemental Combat | Caster | Spell Damage |
| Warlock | Affliction | Caster | Spell Damage |
| Warrior | Protection | Tank | Block Value |

These profiles are comparison policy. A saved loadout role takes precedence. Without one, a supported group needs at least 26 committed points and more than half the observed total. Mixed and staged builds retain generic guidance. This check does not predict throughput or establish a best-in-slot item. The Hunter replay also covers saved-set protection, a proc, mixed gains, unavailable stats, explicit role choices, queue and match transitions, and a Portuguese client.

Build 71346 declarations checked on 2026-12-14 include the [item link stat query](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L949) and [group currency query](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SharedTraitsDocumentation.lua#L264).

#### Carried weapons on build 71542

The [#841](https://github.com/felipebarbosa4/whatnow/issues/841) replay uses the nine comparison profiles above with synthetic weapons in Both, PvE and PvP. On the published alpha.392 package a Hunter with 20 listed DPS equipped saw the 26 DPS bow ahead of the 32 DPS bow in Both and PvE. PvP filtered out both bows. In a 30-minute Both window a routine hand-in came first.

Alpha.393 uses the same equipped slot, confirmed weapon family, learned proficiency and current role. It chooses the 32 DPS bow where the other reported stats match. A healer or caster can favor a weapon with lower listed DPS for its reported spell attributes. The replay also covers swapped bag order, competing stats, skill loss, protected items, staged talents, an explicit role, a match offer, paid and ordinary rewards, equipment changes and Portuguese Details. The player chooses whether to equip. Speed, procs and combat output still require judgment.

Checked the 71542 [item stat query](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L949) and [weapon families](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua#L22) on December 17. The existing [Forever form rules](https://worldofwarcraft.blizzard.com/en-gb/news/24301515) still apply. Signed-in evidence remains open in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

#### Timed comparison by talent group

The [#713 replay](https://github.com/felipebarbosa4/whatnow/issues/713) also
exercises all 27 skill lines in the build 71346 class manifest. A level-60
character has 35 committed points in one group and eight in each other
group. Each row uses a 30-minute window and the same synthetic cloak
comparison in PvE, PvP and Both. This test is independent of faction and
region. The table describes WhatNow comparison policy for these fixtures.

| Class | Skill line and expected comparison | Neutral skill lines |
| --- | --- | --- |
| Druid | 574 caster, 573 healer | 134 |
| Hunter | 163 ranged | 50, 51 |
| Mage | 237, 8, 6 caster | — |
| Paladin | 267 tank, 184 melee | 594 |
| Priest | 56 healer, 78 caster | 613 |
| Rogue | 253, 38, 39 melee | — |
| Shaman | 375 caster, 373 melee, 374 healer | — |
| Warlock | 355, 354, 593 caster | — |
| Warrior | 26, 256 melee, 257 tank | — |

The comparison varies spell damage for casters, spell healing for healers,
melee or ranged attack power for the corresponding damage profiles,
defense for the Paladin tank and block value for the Warrior tank.
Neutral cases use a ranged attack power gain to check for unintended
Hunter assumptions. They retain a generic comparison in PvE and Both
and withhold the unsupported PvP suggestion. Pending talent edits also
withhold that inference for every group. These checks cover a carried
upgrade, with no claim about best equipment, combat performance or live
class validation. Signed-in observations remain in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

### Coverage by domain

| Domain | Faction, level and geography | Packaged behavior |
| --- | --- | --- |
| Quests and routines | Both factions, current accepted quests with readable level and eligibility. Exact daily or weekly scope is needed for recurrent work. | Observed pickup, objectives, readiness and reward stay distinct. Native map points support local bearing. |
| PvP | Both factions at level 60. Battlemasters for four battlegrounds in six capitals, Wizzik Dustfizz in Gadgetzan for Field of Honor through Week 10, the Week 8 Gurubashi approach, and faction PvP vendors in Stormwind and Orgrimmar. | Current routes, eligible and measured queues, match and quest receipts use separate evidence. Accessory, armor, seal and weapon advice checks the applicable rank, resources and current gear. |
| Legacy Points | Build 71346 in non-Hardcore play at level 60. Current account achievements, perk balance, learned professions, PvP rank, battleground reputations and all three Spelunker bands. | Readable unfinished challenges and progress on request. Verified quest steps, learned skill milestones, contributing battlegrounds and matched dungeon objectives can advance points. The optional view can suggest an eligible perk rank with its current cost and purpose. |
| Progression and entry | Trade introductions in Redridge and the Barrens, Scholomance, Crescent Key, Upper Spire, the faction Onyxia chains, and covered raid and In Demand preparation. | Current faction, prerequisites, group access, carried items, lockout reads and the separate quest receipt govern the next step. |
| Gear | Both factions and all common profiles with readable use and slot requirements, including a Westfall bag drop, the matched Maraudon encounter for Blackstone Ring and both faction Honor armor quartermasters. | Carried gear, current quest rewards, a scoped learned craft, exact merchant offers and an observed random-drop goal provide different acquisition paths. The current armor vendor can use Honor and carried marks. Exact Dungeon Set 1 and 2 pieces can reveal a threshold change. |
| Professions | Both factions, based on current First Aid, Tailoring, Alchemy, Cooking, Engineering and Herbalism capability and covered own recipes. | Current recipes, stations, tools, stock, spend limits, material reserves and output receipts govern acquisition and craft cues. Use current native supplier evidence or a covered local herb approach. |
| Gold and materials | Linen Cloth sites in Westfall and Loch Modan for Alliance and the Barrens and Tirisfal for Horde. Felcloth in Felwood and Azshara. Runecloth in The Vice and Winterfall Village. Dreamfoil in Azshara and Eastern Plaguelands and Icecap in Winterspring for eligible Herbalists of both factions. | Local samples, unsold stock, the open commodity market, seller invoices and confirmed merchant transactions use separate current evidence. |
| Navigation | Both factions in readable native map frames, ordinary flight connections in both continents, eleven reviewed cross-map passenger services, the Darnassus portal, the Alliance Deeprun Tram and available return abilities. | Current positions select the boarding and transfer approaches. The live flight map, marked finish, confirmed bind, time and preserved fare ledger guide the next action. |

Packaged replay, installation and signed-in gameplay evidence are recorded by
version and scope.
[Live-client evidence](https://github.com/felipebarbosa4/whatnow/issues/11)

| Evidence | Exercised portions of the acceptance matrix | Scope |
| --- | --- | --- |
| Packaged Lua 5.1 replay | WN-P01–P02 | Below-cap and unreadable level stay inactive. The cap-level welcome waits for safe confirmation, prefills saved choices and commits only on Start. Preferences, completion and the flight ledger survive reload and rollback. |
| Packaged Lua 5.1 replay | WN-C01–C03, WN-C07, WN-C09, WN-P01, WN-P03, WN-P07–P10 | Exact TOC and generated data, generic inputs for all nine classes, secret-value fixture, known/unknown state, and deterministic plan commit |
| Packaged Lua 5.1 replay | WN-P01, WN-P07, WN-Q01–Q03, WN-S01–S03 | Ordinary starts use local map evidence, coherent coordinates and known history. A missing, duplicate, hidden or conflicting source withholds the related cue. Current offers use native control state, known log space and the untagged, non-PvP detail. Acceptance carries the pin and triggers continued guidance after reload. The reward remains independent. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q01–Q03, WN-Q05–Q07, WN-S01 and WN-S03 | An untagged Field of Honor stage stays in PvP. The replay covers a marked giver, open offer, fresh acceptance, exact available queue, wrong or inactive match, finite time, a native hand-in bearing and separate quest receipt. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q01–Q03, WN-S01 and WN-S03 | A reviewed Gadgetzan check uses current personal history and nearby time scope for both factions. It distinguishes empty gossip at the exact NPC, new visits and observed resets, a current duel objective, missing or stale hand-in routes and a separate native receipt. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q01–Q03, WN-T01–T06, WN-T12 and WN-S03 | Remote Field of Honor initiation uses an exact faction taxi row or usable confirmed bind. The fixture exercises changed and duplicate offers, fare limits, a current invite, sufficient measured time, arrival, empty gossip, the exact quest receipt and retained fare history through rollback. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q01–Q03, WN-S01 and WN-S03 | The accepted Field of Honor step can qualify one match with scoped history and its exact open nearby queue. The replay also covers late-stage previews, the current reward display, missing and duplicate Rank Points rows, the Gurubashi crossing and session gate, and a final objective without a location. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q03, WN-T01–T03 and WN-S03 | Capital Battlemaster cues need compatible faction, scope and position. Replays exercise arrival, native queue refresh, player-controlled invite and the exact active match map with outdoor position suppressed. |
| Packaged Lua 5.1 replay | WN-C03, WN-P01, WN-P05–P07, WN-G03, WN-G05 and WN-S03 | The Greater Insignia has faction-specific guidance, separate rank and Honor progress, and a current merchant quote. A new queue uses current rank cap, confirmed eligibility and bonus Honor. Stock, protected funds, bag space and possession use separate gates. |
| Packaged Lua 5.1 replay | WN-C03, WN-P05–P07, WN-G01–G05 and WN-S03 | The Rank 3 cloak path distinguishes both faction items, current worn losses, saved sets, Arathi Basin queue and required marks, changed live terms, reservations and acquired retirement. |
| Packaged Lua 5.1 replay | WN-C03, WN-P05–P07, WN-G01–G05, WN-T01–T03 and WN-S03 | The Rank 4 necklace path covers both faction items, the six Darkspear Islands approaches, equipped gear, a timing gate, mark reserves, exact merchant terms, possession and rollback. |
| Packaged Lua 5.1 replay | WN-C03, WN-P05–P07, WN-G01–G05 and WN-S03 | The current Honor armor review exercises the holding cap, both local vendors, all nine class tokens, large and changed offer lists, a prior set or protected item, mixed costs, current queue continuity and exact variant acquisition. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-G01–G05, WN-S01–S03 and WN-T01–T05 | An exact prior armor quote can lead to its mark queue, scoped timed review or contributing Honor queue. Kept marks, unknown eligibility, the current season, current equipment and the fresh vendor quote control advancement. |
| Packaged Lua 5.1 replay | WN-C03, WN-P05–P07, WN-G01–G05, WN-S01–S03 and WN-T01–T03 | Two faction seal vendors, early and late rank gates, live prices, ambiguous terms, stock, bag space, saved sets and item reserves. A carried seal and current matching equipped piece govern review. A current epic item retires that rare base. Match invitations and short play windows preserve queue rules. |
| Packaged Lua 5.1 replay | WN-C03, WN-P05–P07, WN-G01–G05, WN-S01–S03 and WN-T01–T03 | Rank 14 weapon comparison uses the exact faction vendor and current terms. Replays cover ranked and capped progress, protected resources and sets, ranged, main and off hand, two-handed swaps, stock, possession and short play windows. |
| Packaged Lua 5.1 replay | WN-C03, WN-C07, WN-P05–P07, WN-Q03, WN-Q10, WN-S01 and WN-S03 | Legacy view separates account earnings and available currency. A verified quest start, short local hand-in, existing skill threshold, native award, missing data and rollback retain their separate gates. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-S01–S03 and WN-Q10 | PvP Legacy guidance covers reachable and capped ranks, eligible faction reputation in both achievement sets, alternate queues, current invites, native award, measured play windows and preserved progress during rollback. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-S01–S03 and WN-Q10 | Optional perk advice covers visible and gated ranks, committed capacity across trees, staged and unknown changes, current cost, verified activities, scope, native allocation refresh and preserved progress during rollback. |
| Packaged Lua 5.1 replay | WN-P07, WN-P10, WN-G05 and WN-S01–S03 | Goal focus qualifies both queued steps and their reservations. An unrelated pinned quest stays outside Gold focus while a verified positive cash quest can qualify. A nonempty journal with free slots can show a scoped new quest start. Focus changes keep the active flight allowance and reward history. |
| Packaged Lua 5.1 replay | WN-Q03, WN-S01–S03 | The current ordinary quest shows the exact tracker item during travel and objectives. The fixture changes its variant, reorders the log, removes the native item and reloads. The native completion flag governs the icon during hand-in checks. Hover and click remain informational. |
| Packaged Lua 5.1 replay | WN-Q03 and WN-S01–S03 | The first missing collection item supplies the icon and tooltip from known identity and matching progress. Equal quantities in a multi-item quest, inconsistent or duplicate rows, supplied items, reload and native turn-in have separate outcomes. |
| Packaged Lua 5.1 replay | WN-Q03 and WN-S01–S03 | An ordinary quest outside the catalog uses the exact revealed item links. Equal-sized objectives and the item variant remain matched through travel and collection. Hidden rows, a replaced pane, an unrelated accepted quest, reacceptance and reload exercise the scope boundaries. |
| Packaged Lua 5.1 replay | WN-C02–C04, WN-C07, WN-Q03, WN-S01–S03 and WN-S10 | Each manifest base class starts with quiet local guidance under a display-class override, reports its supported token on request, and advances after a quest receipt. Restricted and out-of-pack reads keep generic guidance. The replay covers pause and reload and preserves progress on an incompatible client build. |
| Packaged Lua 5.1 replay | WN-S01 and WN-S11 | Alpha.277 fits the native cue to a 320-unit wide frame in the widget replay. The replay simulates four destination lines and a larger action, reflows after display and scale events, restores the chosen scale and keeps Details hidden. Native font metrics and input remain in signed-in acceptance. [Issue #535](https://github.com/felipebarbosa4/whatnow/issues/535) |
| Packaged Lua 5.1 replay | WN-P05, WN-T05–T06, WN-T08 and WN-T16 | Alpha.278 rechecks at the first supporting observation's expiry. Fixtures cover a current flight, Hearthstone, separately measured return and a later itinerary leg expiring before the first. A callback withdraws unsupported timing without adding fare spending or quest completion. [Issue #537](https://github.com/felipebarbosa4/whatnow/issues/537) |
| Packaged Lua 5.1 replay | WN-C03–C07, WN-Q08, WN-T07, WN-T08, WN-T12 | Active or unreadable loadouts, role choice and relevant group recheck, class/form/learned/cooldown gates for Astral Recall, current bind and preserved return choice |
| Packaged Lua 5.1 replay | WN-Q01–Q03, WN-Q05–Q08 | Current native-shaped offers, preceding completion, group confirmation, weekly occurrence, turn-in receipt and duplicate events |
| Packaged Lua 5.1 replay | WN-Q01–Q03, WN-Q05, WN-Q07–Q08 | Four weekly offers, log capacity, matched dungeon item counters, a scoped turn-in waypoint, unavailable and changed windows, occurrence-bound group confirmation and rewards |
| Packaged Lua 5.1 replay | WN-Q08–Q09 | Carried entrance keys and explicit access confirmation for locked weekly stops, hidden or lost keys, a changed wing, roster and role invalidation, and independent hand-in readiness |
| Packaged Lua 5.1 replay | WN-Q01–Q03, WN-Q08–Q09 | Both factions and level floor for Seal of Ascension, exact carried materials and gift, group readiness, resumed forging step, native-shaped hand-in and a separate carried-ring completion |
| Packaged Lua 5.1 replay | WN-Q01–Q03, WN-Q08–Q09, WN-S01–S03 | Both Scholomance faction tracks, the narrow tab layout and current item icons. Fourteen fragments and one bar remain short, restricted counts remain unknown, and an unreadable or unaffordable hand-in fee withholds the action. Reload, group preparation and the final quest and key receipts remain separate. |
| Packaged Lua 5.1 replay | WN-Q02–Q03, WN-Q08–Q09, WN-S01–S03 | Both factions can open the Crescent Key track and inspect its native-ID tooltip. The shared map, matching or conflicting wing, restricted counts, exact creature and current target state are exercised. The separate book and personal key goals survive reload and rollback. The weekly North and West access confirmation stays independent. |
| Packaged Lua 5.1 replay | WN-P04, WN-Q01–Q03, WN-Q08–Q10 | Both Onyxia branches, level and faction gates, item-started offers, one shared log slot, alternate and parallel prerequisites, and attunement item evidence. An active or unreadable competing branch prevents a second exclusive pickup. |
| Packaged Lua 5.1 replay | WN-P02, WN-P06, WN-Q01, WN-Q07–Q09 | Exact raid opening boundary, level and group size, fresh map-scoped personal lockout, independent entry and quest evidence, and the Horde introduction with valid downstream evidence |
| Packaged Lua 5.1 replay | WN-P06, WN-Q08–Q09, WN-T01, WN-S01, WN-S12 | The three opening raids use current entrance identity in their verified map frames. The checks cover the Blackmaw Hold approach, an absent or conflicting marker, an observed entry, group size, navigation ownership, personal saves and the Onyxia amulet. The deliberate diagnostic reports the exact addon version and entrance availability. |
| Packaged Lua 5.1 replay | WN-Q01–Q03, WN-Q09–Q10 | Both trade introductions, scoped currency and reputation, stale completion flags after a native-shaped reward, and observed retroactive objective counts |
| Packaged Lua 5.1 replay | WN-A03, WN-Q01–Q03, WN-Q09–Q10, WN-S01–S03 | Timbermaw introduction through receipt, both factions and collection items, the two Felwood givers, local proximity, protected stock, exact pane and charge, separate repeat occurrences and the observed standing cap. |
| Packaged Lua 5.1 replay | WN-A03, WN-Q01–Q03, WN-Q09–Q10, WN-S01–S03 | Ekkal's outdoor introduction and horn supply, the first and repeatable pouch IDs with the same title, level and giver gates, a premature repeat entry, protected pouch stock, a five-item reservation, separate receipts, reload and the retained flight intent. |
| Packaged Lua 5.1 replay | WN-Q03, WN-Q07–Q08, WN-T01, WN-S01–S03 | Blackmaw group confirmation, group size and roster changes, role and talent invalidation, same-frame and conflicting entrance pins, exact party instance entry, protected stock, return cue and separate quest reward. The eligible repeat rechecks group readiness after reload. |
| Packaged Lua 5.1 replay | WN-Q01–Q03, WN-Q09–Q10, WN-T01 | Both trade-camp approaches, current issuer and Horde quest ID, faction and recurrence rejection, full log, map conflicts, three-writ counter, live-shaped taxi fare, reload, one-time completion and retained expenses |
| Packaged Lua 5.1 replay | WN-Q03–Q04, WN-T01 | Comparable accepted quests at the same native-shaped point, independent reward receipts, item and money gates, unknown or mismatched frames, pinned intent and local continuation after confirmed progress |
| Packaged Lua 5.1 replay | WN-P05, WN-P07, WN-P10, WN-Q03, WN-T01, WN-T06, WN-S01 | An unpaid same-frame solo quest supplies a single cue during an unresolved cross-map Auto route. A targeted flight check, ready or scheduled return, explicit choices, unreadable inputs and payment commitments retain their gates. A local reward leaves the original objective and flight history intact across reload. |
| Packaged Lua 5.1 replay | WN-P07, WN-P10, WN-Q03, WN-Q08, WN-T06 and WN-S01–S03 | Unpinned Solo Auto keeps a verified local quest available when the active ordinary quest loses a destination or readable readiness, or when a confirmed party disperses. Details identify the original check. Resuming evidence, a pin, an unresolved paid hand-in, reload and a separate local reward retain their own behavior. |
| Packaged Lua 5.1 replay | WN-Q03–Q04, WN-G05, WN-T06 | Separate charges for two ready hand-ins, pin and independent continuation, unreadable charge and purse, explicit reserve, unpaid fare and changed flight quote, Auto allowance from unreserved cash, and separate reward confirmation |
| Packaged Lua 5.1 replay | WN-Q03, WN-Q07, WN-Q09–Q10, WN-T17 | Current character history recovers single or paired selected one-time quest hand-ins after reload. Partial logs, a different occurrence or mode, account-only history, uncertain reads and recurring frequencies preserve pending progress. An actual later event supplies cash and reaching the final bind requires a separate observation. |
| Packaged Lua 5.1 replay | WN-Q03, WN-Q07, WN-Q09–Q10, WN-T06, WN-S04 | Auto tracks an ordinary accepted quest during objectives and keeps the original flight intent through a plan change and reload. A matching positive character flag confirms the old reward and permits the allowance to renew once, keeping total spending. A replacement occurrence and a later actual cash event retain separate identity and evidence. |
| Packaged Lua 5.1 replay | WN-Q03, WN-Q05–Q07, WN-T06, WN-S03–S04 | Accepted native-shaped daily and weekly quests use their own confirmed windows. The replay covers boundary rounding, a shifted period length, a hidden recheck, reload, missing scope, a new one-time acceptance, repeated rewards and preserved flight spending. Rolling recipe cooldown coverage remains separate. |
| Packaged Lua 5.1 replay | WN-T01, WN-T04–T06, WN-T08, WN-T10–T12, WN-T15, WN-T17–T18 | Map frames, reachable offers and undiscovered nodes, bounded allowance and wrong arrival, cooldown-safe save model and native waypoint ownership |
| Publisher archive review and packaged Lua 5.1 replay | WN-T17 | TomTom v4.5.0-release declares interface 16001. The README documents the target and arrow-control queries and the callbacks for target and visibility changes. Reviewed the publisher ZIP on 2026-12-12. The fixture exercises Auto without a Blizzard map marker, idle and restricted reads, and deliberate handoff. Signed-in provider coverage remains open. [Publisher release](https://www.curseforge.com/wow/addons/tomtom/files/9964066) · [Archive and acceptance](https://github.com/felipebarbosa4/whatnow/issues/570) |
| Packaged Lua 5.1 replay | WN-T01, WN-T04–T08, WN-T11–T12 | Both faction flight approaches, node and map matching, current fare and arrival evidence, separate quest progress, and a usable return under the applicable preferences |
| Packaged Lua 5.1 replay | WN-T01, WN-T04–T06 | An ordinary open offer outside authored routes recovers its landing from exact current discoveries. Duplicate, wrong-faction, unreadable and conflicting records withhold the cue. Special offers, changed fares and taxi-map close recheck the reservation. |
| Packaged Lua 5.1 replay | WN-C06–C07, WN-P05, WN-T01, WN-T03, WN-T11, WN-T14 | Six capital spell and map pairs, current learned spell or flyout, faction and level, cooldown and reagent gates, competing fare and rune reservations, matching cast, interruption, wrong arrival and separate quest receipt |
| Packaged Lua 5.1 replay | WN-C06–C07, WN-P05, WN-T11, WN-T14 | Druid's Moonglade option, both factions, exact spell and destination, current caster form, unknown spell or cooldown, matching player cast, interruption and independently observed arrival |
| Packaged Lua 5.1 replay | WN-Q03, WN-T15, WN-T17–T18 | Shared attunement travel allowance, carried-amulet completion, passive cue handling, and preserved balances and receipts through legacy key migration |
| Packaged Lua 5.1 replay | WN-A01–A02, WN-G05 | Observed profession slots and rank changes, exact open trainer step, separate training cap and cash/fare reserve, missing data and compatible rollback |
| Packaged Lua 5.1 replay | WN-A02, WN-Q06 and REC-13 | Mooncloth's recipe cooldown survives a simulated daily boundary and triggers a fresh check. Current station requirements, craftability, stock protection and observed bag receipts gate progression. |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-G02, WN-G05–G07 | Scoped recipes and accessible material reservations, sourced bag alternatives, current reserve, and separate purse and unsold values |
| Packaged Lua 5.1 replay | WN-A05–A06 | Variable recipe output withholds a fixed craft cue. A skill refresh leaves the goal pending until stock is observed. A hypothetical ingredient checkout requires purse cash even with a pending or uncollected output sale. |
| Packaged Lua 5.1 replay | WN-C07–C08, WN-A02–A04, WN-G01–G02, WN-G05–G07 | Scoped and expiring Linen Cloth observations, verified listing depth and ownership, protected stock, quantity-matched checkout, pending fare, carried progress and saved cap rollback |
| Packaged Lua 5.1 replay | WN-C07–C08, WN-G02, WN-G05–G07 | The open Felcloth view supports a native item tooltip and a current asking-price review while preserving gold guidance. The fixture covers self-owned tiers, stock reserves, row freshness, item changes, and loss of the current pane. |
| Packaged Lua 5.1 replay | WN-C07–C08, WN-A02–A04, WN-G05–G07 | Two non-linen ingredient shortages select the current commodity and recheck item identity when the dialog is reused. The fixture checks protected stock, exact quantity, expiry, the cash cap, reserve and outstanding fare. An auction notification, an observed bag receipt and the final craft output advance separately. |
| Packaged Lua 5.1 replay | WN-A07, WN-A09 | Exact carried variant, paired ring and trinket slots, one-sided or restricted stat data, missing carried link and current equip requirements |
| Packaged Lua 5.1 replay | WN-A07–A09 | Observed proficiency and refresh, two-hand replacement, compatible retained hand, empty versus unreadable equipment, ranged slot and paired item limit |
| Packaged Lua 5.1 replay | WN-A07–A09, WN-Q03 | Exact quest equipment link, fixed and choice distinctions, scoped gains, unknown reward or cost handling, redacted diagnostics and independent quest progression |
| Packaged Lua 5.1 replay | WN-A07–A10, WN-Q03, WN-S01 and REC-19 | On-demand fixed and choose-one reward rows carry exact tooltips and observed slot tradeoffs. Multiple qualifying choices use one quest cue. Restricted or withdrawn rows clear hover, and a narrow widget fixture exercises the scrollable list and return to details. |
| Packaged Lua 5.1 replay | WN-A07–A10, WN-Q03 and REC-19 | Native-shaped attack, ranged attack, spell, healing and school bonuses stay separate in quest and carried-item comparisons. An observed loss or unreadable reported value holds a passive cue at review. A partial two-hand total and a confirmed empty weapon setup have separate outcomes. |
| Packaged Lua 5.1 replay | WN-A07–A09, WN-G05 | A current ordinary merchant offer fills a confirmed empty single slot. Equippability, base stats, quote, currency, live affordability, ordinary bag space, reserves and a per-purchase cap gate advice. A distinct carried variant can prompt review after reload. |
| Packaged Lua 5.1 replay | WN-A07, WN-A09–A10, WN-G05, WN-S01–S03 | An exact current usable carried variant takes precedence over same-slot spending. Locks, conflicting or stale identities, known limits, incomplete stat pairs and worn changes are rechecked. Explicit comparison, a chosen craft and an unrelated purchase remain available. |
| Packaged Lua 5.1 replay | WN-A07–A10, WN-Q03, WN-S01–S02 | A carried resistance loss or displaced shield armor calls for a deliberate comparison. The replay covers partial defense reads and the exact fixed or choice reward link across travel and ready turn-in. |
| Packaged Lua 5.1 replay | WN-A07–A10, WN-Q03, WN-S01 | A stronger wrist can drop below a known set threshold. Replacements within the set preserve the count. Two set IDs with the same name use separate threshold records. Restricted membership and unreadable worn slots keep the effect at review. A threshold gained when stats fall remains available to Gear focus. A valid quest reward alternative keeps its exact icon and the native quest turn-in records progression separately. |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-A07, WN-A09 | A matching own learned Woolen Cape recipe offers a passive alternative for the empty back slot. Selection reserves only accessible materials and excludes a competing purchase. Wrong output, linked recipes, missing space, protected stock and changed equipment recheck eligibility. Carried and equipped output each advance the request across reload or closed recipe view. |
| Packaged Lua 5.1 replay | WN-A01–A04, WN-G02, WN-G05, WN-S01, REC-14 | A ready own recipe can be reviewed with a current profession and protected stock. The selected batch and an intermediate batch have separate vendor quotes for only the used quantities. Missing price data stays unknown. Quotes remain in optional details and never become spendable cash or combine with a purchase price. |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-G05, WN-S01 | A Linen Bag request advances through a verified intermediate batch and local gathering while thread and bolts are both short. The fixture checks shared input capacity, a partial final batch with its exact reservation, and completion at the observed output target. |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-Q06, WN-S01, WN-S03, REC-11 | The exact open character bank supplies an unlocked stack for a direct or intermediate recipe shortage. Scope, locks, room, reserve, reload and actual bag counts are checked independently. The bank creates no reservation or completion, and rolling cooldown readiness still requires its own observation. |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-G05–G06, WN-S01, WN-S03 | An open merchant supplies a verified direct or intermediate ingredient shortage with complete bundles. Changed or unreadable stock, other currencies, linked recipes, space, cap, pending fare, a competing quest charge and pane closure govern the reservation. Updated bag stock, craft readiness and confirmed output advance separate steps. |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-G05, WN-S01 | A matching unlocked, unbound stack in a full general bag supports one manual bank transfer or a whole merchant bundle. Lock, binding, variant, size, budget and specialty bag checks restrict the quantity. A feasible bank ingredient for an intermediate can advance the goal when the direct ingredient has no room. |
| Packaged Lua 5.1 replay | WN-G03, WN-G04, WN-G07 | A native-shaped bank opening or currently visible bank prevents stock transfers from becoming measured farm yield. Earlier samples and later clean measurements keep their original carried-stock results. |
| Packaged Lua 5.1 replay | WN-A01–A05, WN-G05, WN-S01 | The three consumable goals use exact learned profession and material checks. An unavailable station, wrong profession window and unaffordable training remain separate. Confirmed output changes advance the requested target. An unrelated craft leaves the measured Linen Cloth vendor estimate available. |
| Packaged Lua 5.1 replay | WN-A01–A04, WN-P09, WN-S03 | Stock settings lists both verified Runecloth bandage recipes in a current own First Aid window and rechecks the selection before saving. A partial batch keeps the Runecloth reserve. The exact output target and fare history survive compatible rollback. |
| Packaged Lua 5.1 replay | WN-A01–A04, WN-G05, WN-S01–S03 | An ordinary learned recipe outside the catalog supports a fixed multi-item yield. Current selection, input slots, available charges, requirements, room for whole batches, source and purchase eligibility, and saved material protection are checked. The carried output target survives rollback and governs completion. |
| Packaged Lua 5.1 replay | WN-A01–A04, WN-G01–G05, WN-S01–S03 | The primary profession comparison checks both ranks, owned recipe examples, a retained craft and worn item requirements. It exercises matching trainer quotes, a ready commodity or single-item alternative, owned rows, price expiry, protected funds, current carried output and rollback. |
| Packaged Lua 5.1 replay | WN-S03, WN-S05, WN-T06 | A saved stock goal retains recipe and output identity, history and travel spending across withdrawal, renamed data, changed requirements, rollback and re-upgrade. A valid current schematic gates reservations and the matched output gates completion. |
| Packaged Lua 5.1 replay | WN-G05, WN-T06 | Two individually eligible purchases use one reservation ledger. The combined amount protects the cash floor and unpaid fare. Confirmed payments keep their expense history, and current affordability uses the observed purse. |
| Packaged Lua 5.1 replay | WN-A04, WN-A07 and world-drop behavior related to WN-A11 | Current Westfall target, level and loot restrictions, quest/craft/vendor priority, absent reward and observed carried upgrade and bag space |
| Packaged Lua 5.1 replay | WN-A11, WN-Q07 | Blackstone Ring goal keeps pending after a verified encounter without the item. Wrong instance, encounter and difficulty, reload and a carried or equipped acquisition receipt stay independent. |
| Packaged Lua 5.1 replay | WN-G04, WN-G06–G07 | Faction and level gates, local crafting deficits, low-yield alternatives, sample scope and interruption, and quest cash progress ahead of optional gathering |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-G04, WN-G06–G07 | Felcloth shortages, verified area and game mode, separate purse and stock, reservation protection, side trips and preservation of the Linen Cloth archive during rollback |
| Packaged Lua 5.1 replay | WN-G04, WN-G06–G08 | Repeated site samples compare matched solo Felcloth and purse ranges. Short, stale, grouped or trade-overlapped runs stay outside the ranking. Overlap, a weaker purse range, a pin or a travel limit keeps the local suggestion. |
| Packaged Lua 5.1 replay | WN-G04, WN-G06–G08, WN-S03 | Both faction pairs compare repeated Linen Cloth runs from exact maps and subzones. The replay exercises purse tradeoffs, smaller samples, legacy scope, stale or wrong-mode records, a group, a trade, a pin, a travel cap and history preservation after reload and rollback. |
| Packaged Lua 5.1 replay | WN-A02–A04, WN-G02–G08, WN-P05–P07, WN-T01–T03 and WN-S03 | Two nearby Runecloth approaches, PvP scope, a First Aid material shortage, a timed target, observed wallet movement and reserved cloth, and repeated exact-site comparisons. The open market and current merchant use their own quote and sale evidence. Runecloth observations survive reload and rollback. |
| Packaged Lua 5.1 replay | WN-G02, WN-G05–G07 and WN-S03 | A timed Runecloth run ends on full bags. Nearby merchant guidance checks local range, faction standing, locked stock, specialty bags and the saved recipe. A verified whole-stack merchant sale frees an ordinary slot, clears a pinned service step and leaves the measured run intact through rollback. |
| Packaged Lua 5.1 replay | WN-G01–G08, WN-T01 and WN-S03 | Gold finds reviewed Dreamfoil and Icecap approaches, checks rank, outdoor scope and compatible stacks, measures manual and timed runs, invalidates an observed search-area exit and keeps auction asks, protected stock, merchant proceeds and rollback receipts separate. |
| Packaged Lua 5.1 replay | WN-G03–G08, WN-T01–T06 and WN-S03 | Gold travel checks directed discovery, both Everlook faction offers, a scoped Light's Hope offer, unknown and measured time, last known unaffordable fares, live bag room, a ready or reserved Hearthstone, local arrival and the independent measured result. |
| Packaged Lua 5.1 replay | WN-G02–G05 | Final and pending seller invoices, exact cut and deposit arithmetic, fresh attachment state, separate wallet movements, and sampled vendor outcomes after observed cash decreases |
| Packaged Lua 5.1 replay | WN-G08 | Price updates and expiry preserve a current cash quest or farm, the current pane retains its review fallback, and expired checkout releases its reservation |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q01–Q03, WN-G05, WN-S03 | The Silithus investigation exercises both factions, a current offer and mismatched giver, wrong objective quantities, three distinct chapter approaches, a finite session, protected text stock, separate repeated receipt, reload and rollback. The disabled Classic exchange is excluded. |
| Packaged Lua 5.1 replay | WN-A01–A05, WN-A09, WN-G05, WN-S03 | Cenarion gear covers the filtered selector and tooltip, a skill deficit and standing quest, matched vendor and quote, wrong vendor/currency/duplicate, reserve, bag space, stored and carried patterns, changed recipe reagents, station readiness and observed acquisition. Reload and rollback preserve the target and receipt. |
| Packaged Lua 5.1 replay | WN-T01–T03, WN-T11, WN-T15, WN-S01 | Six exact cross-map boat and zeppelin checks, same-zone bearings while moving, named stops within range or after losing position, faction and current scope, unknown timing, actual arrival, and independent quest receipts |
| Packaged Lua 5.1 replay | WN-T01, WN-T03, WN-T05–T09, WN-T11, WN-T15–T16 | Current normal flights into four ferry departures use exact terminal and faction matches, observed landing frames, current fare and the same goal allowance. A ready solo bind return can reach a covered crossing. Changed offers, a conflicting landing, group or return constraints and an explicit time cap recheck the choice. Port and quest arrival, the onward service check and the quest reward remain distinct. |
| Packaged Lua 5.1 replay | WN-T09–T11 | A current bind route wakes for a fresh Hearthstone read, unreadable or unusable returns stay deferred, and changed intent, pause and world exit cancel the watch |
| Packaged Lua 5.1 replay | WN-T13 | Hearthstone and Astral Recall use current separate cooldown observations. A ready option grants no forecast for the other ability. |
| Packaged Lua 5.1 replay | WN-P05, WN-T05–T06, WN-T11 | Confirmed selection, fare and arrival produce recent directed flight timings. Insufficient or stale observations, farther destinations and wrong landings preserve uncertainty or withhold the cue. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q05–Q07, WN-T06 | A ready daily hand-in can use matching Hearthstone observations and a ready weekly hand-in can use the current measured taxi offer. Both need a nearby landing before the play window and reset. Missing observations, a changed departure, a farther landing and an unaffordable fare withdraw the timed preference. The expiry check runs before another trip can arrive at the reset. Arrival and the hand-in receipt stay separate. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-Q05–Q07, WN-T06 and WN-T16 | The deadline withdraws pinned travel in an open-ended session. Paired daily and weekly hand-ins allow a measured return after the resets when both arrivals and the play window fit. An arrival at the second reset rechecks and withdraws the itinerary while preserving the chosen requests and fare ledger. |
| Packaged Lua 5.1 replay | WN-P05–P07, WN-P10, WN-Q05, WN-T06 | Timed guidance can prefer a ready one-time hand-in or a confirmed recurring deadline in the chosen focus. The forecast protects the known hand-in fee and balances the current fare or usable Hearthstone. A short solo Auto window can also offer a local daily objective or current quest offer when the saved step needs a check. The local choice preserves the saved routine, and finished work remains unconfirmed until the game records it. |
| Packaged Lua 5.1 replay | WN-T05–T06, WN-T11, WN-T15 | A reopened flight map and node-status changes invalidate the old offer before the deferred refresh. The same-pane selection still matches after a synchronous close. Exact node and fare prevent stale bookings, with departure, debit, arrival and quest completion observed separately. |
| Packaged Lua 5.1 replay | WN-T05–T06, WN-T11, WN-S04 | Native-shaped refusal before or after the selection callback releases an unpaid fare on matching evidence and preserves the allowance. Generic or replaced-scope results, competing selections, an unreadable purse and a later trip's debit keep ambiguous older fares separate. |
| Packaged Lua 5.1 replay | WN-T08 and WN-T11 | A successful matched Hearthstone and bound arrival produce a trip observation. Repeated scoped taxi and return times compare the same current destination. Overlap, time, cash and the explicit return reservation affect the decision. |
| Synthetic bounded graph in the packaged Lua replay | Numerical WN-T08 | The travel contract's fixture spends one return on the more valuable later leg. With only the first stop committed, it uses the return now. The graph uses illustrative times. |
| Packaged Lua 5.1 replay | WN-P05 and WN-T16 | An explicit finish waits for game-confirmed goal progress. Measured flight time can overlap a return cooldown, with an automatic recheck of the current offer and native item readiness. Verified arrival, reload, early return and the original flight ledger are exercised. |
| Packaged Lua 5.1 replay | WN-C07, WN-Q03, WN-T07–T12, WN-T16, WN-S04 and WN-S10 | A matched Hearthstone cast, fresh item cooldown and matching cross-map arrival establish the current bind without setup. Unknown or changed scope, unrelated or interrupted casts, wrong arrival, combat and reload withhold the learned position. A stored duration requires server time. A return satisfies a finish independently of the quest. |
| Packaged Lua 5.1 replay | WN-T07, WN-T10–T11, WN-T16, WN-S04 | The synchronous bind event retains its own position when a zone transition precedes the refresh. A restricted event position stays unknown. A confirmed intervening name invalidates earlier observed and manual points, and a fresh event can establish the new return. Finishing and quest progress stay distinct through reload. |
| Packaged Lua 5.1 replay | WN-P05, WN-T08 and WN-T16 | A marked location at the current confirmed bind uses the measured return. A distinct mark, reservation, reload or changed bind withholds the forecast. The timed flight preserves the original ledger, and the marked point still needs its own observed arrival. |
| Packaged Lua 5.1 replay | WN-P05, WN-Q03, WN-T06, WN-T08–T11 and WN-T16 | Two committed hand-ins exercise current flight versus Hearthstone over the same future legs. Early use, preservation, cooldown overlap, the paid-return alternative, an elapsed cap, changed fare, scoped forecasts, per-quest rewards, prior-package rollback and verified finish are separate cases. |
| Packaged Lua 5.1 replay | WN-P05, WN-T01, WN-T05–T06, WN-T08, WN-T11 and WN-T16 | Additional measured connections qualify without authored corridors when both current native nodes match. The replay exercises alternative fares under one allowance, stale or reversed samples, wrong game mode and a current first-leg reservation. |
| Packaged Lua 5.1 replay | WN-P05, WN-T06, WN-T08–T09, WN-T11 and WN-T16 | A measured Hearthstone itinerary can start with the taxi map closed or with an unaffordable or unmeasured first flight. The fixture checks the usable return plan, time cap, current purse, partial later measurements, explicit save and unchanged reward history. |
| Packaged Lua 5.1 replay | WN-A08–A10, WN-A12 | Saved equipment and explicit keep evidence in current carried and quest reward comparisons, with removed items, restricted reads, paired slots and existing progress protected |
| Packaged Lua 5.1 replay | WN-P07, WN-A07–A10, WN-A12 | Auto offers a carried stat review for an occupied slot. Missing or restricted stats, a reported loss outside the display model, set changes and protected equipment withhold priority. The saved routine and flight intent persist through review, deferral and observed equipment changes. |
| Packaged Lua 5.1 replay | WN-S01–S06, WN-S10, WN-S12 | Synthetic widget visibility, deliberate controls, save migration, version rollback and redacted diagnostics |
| Packaged Lua 5.1 replay | WN-T06, WN-S01–S03, WN-S10–S12 | Settings opens on request. A 320-unit widget fixture exercises goal choices, flight budget entry, invalid and unchanged values, draft retention and dismissal, keyboard input, ownership, diagnosis, and independent login-hold and manual-pause behavior through reload. Native visual and keyboard tests remain open. |
| Packaged Lua 5.1 replay | WN-P07, WN-Q02, WN-S01 and WN-S11–S12 | Optional Details identify Upper Blackrock Spire as the access granted by the Seal, distinguish the current stage and display observed missing or unreadable bag counts. A different attunement stays out of the current Unlocks queue. The narrow Settings fixture checks visible spending guidance and preserves editable values. |
| Packaged Lua 5.1 replay | WN-Q02–Q03, WN-Q09, WN-A09, WN-S01–S02 | Departure from a hovered icon, exact carried link, unavailable art and changed objective, collapsed default, manual timeline opening and track switching, asynchronous titles, faction scope, alternate and parallel prerequisites, observed turn-in, and key possession with separate quest history. |
| Packaged Lua 5.1 replay | WN-Q02–Q03, WN-Q08–Q09, WN-S01–S02 | The Seal cue follows current missing items and the carried gift. Its timeline distinguishes zero stock, positive counts and restricted counts. The Onyxia row shows a carried starter. The weekly cue changes from the entrance key to the loot objective after current wing access is confirmed. |
| Packaged Lua 5.1 replay | WN-S01, WN-S10–S12 | The request opens a single redacted diagnostic window, focuses the full report for the player's copy shortcut, and closes with Escape or Close. Reopening refreshes the values. The replay checks chat and protected clipboard use, scope and restored selection. [Native EditBox selection](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleEditBoxAPIDocumentation.lua#L435) · [Native clipboard restriction](https://warcraft.wiki.gg/wiki/API_CopyToClipboard) |
| Packaged Lua 5.1 replay | WN-S08 | A 600-event burst performs one capped quest-log read. Superseded callbacks skip observation after immediate commands and world transitions, and current receipts survive |
| Packaged Lua 5.1 replay | WN-S08 and WN-S10 | The requested performance sample times ordinary refreshes with the client clock. The fixture covers aggregation, 24 refreshes, the 30-second window, missing reads, native addon timing and memory scope, reload and complete report selection. The timing and memory values in this replay are synthetic. [Signed-in measurement issue](https://github.com/felipebarbosa4/whatnow/issues/161) |
| Packaged Lua 5.1 replay | WN-T01, WN-S01–S02, WN-S04, WN-S08–S09 | A continuous detour updates the bearing, with no quest-log reads during 25 position samples. Entering or leaving arrival range rechecks the action. The replay covers a restricted position, current flight-master range, a game waypoint, combat, pause, world entry while moving, movement stop and a late cancelled callback. |
| Packaged Lua 5.1 replay | WN-T01, WN-T04, WN-T06, WN-S01 and WN-S08 | Synthetic overlapping outdoor maps project a current destination, with movement, arrival and map-change checks. Restricted, inconsistent, out-of-range, wrong-world and instance data withhold the projection. A simulated current flight offer, saved coin, a timed hand-in and a distinct quest receipt retain their scope. |
| Packaged Lua 5.1 replay | WN-P01, WN-P05–P07, WN-Q03 and WN-T06 | Alpha.109 selects a rewarding local hand-in in a crowded simulated journal. Known trivial quests without a qualifying benefit drop out of Auto while an explicit Quests focus and a valid pin can still select them. Restricted reads, a fee, distance and unfinished objectives withhold local reward priority. The replay checks an applicable gear reward, a reset deadline, a committed trip and an independent quest receipt. Signed-in validation remains open. [Trivial quest classification](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L969) · [Native reward tooltip](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_FrameXMLUtil/Mainline/QuestUtils.lua#L751) |
| Packaged Lua 5.1 replay | WN-S09 | Missing or restricted native waypoint reads preserve ordinary guidance and manual owner controls. A readable existing waypoint still suppresses competing guidance in Auto. No third-party adapter is claimed. |
| Packaged Lua 5.1 replay | WN-T17, WN-S01–S03, WN-S10 and WN-S12 | The two suspension causes have their own cues and explanations. A deliberate handoff through Details preserves the native marker, selected quest and saved state on rollback. Clearing the marker resumes Auto. Diagnostics reports the chosen mode and active, clear or unreadable waypoint state. |
| Chrome 158.0.8127.108 | Browser portions of WN-S01, WN-S11 and WN-S12 | Local simulated cue at a 320-pixel viewport, keyboard opening and dismissal, deliberate Next visibility, long destination and computed 200% text size |
| Authoring catalog | WN-C10, WN-P04, WN-S07 | Full Blizzard source review for the writ override, retired earlier rule, 26 schema/evidence regressions including dependency-cycle rejection, and zero runtime rows |
| Installed client | Build identity and verified AddOns target | Native HUD behavior, class/role matrix, player-controlled travel, current loot and bag acquisition, recipe and auction behavior and performance timings require an authenticated run |

### Artisan Leatherworking and Auctionator

Alpha.192 guides the active Artisan Leatherworker Legacy milestone from
235 to 300. The normal cue names one recipe or pattern stop. Details
shows the current rank, ingredients for one attempt, usable bag shortages,
and the estimated outlay. More shows the reviewed route and up to eight
learned alternatives from the player's own Leatherworking window. The
shopping guidance stays available when that window closes at the same
skill, while the cue to craft requires the open window. Each attempt is
followed by a fresh skill read. The player controls the craft,
pattern use and purchases.

The reviewed leads are Wicked Leather Gauntlets through 255, Wicked
Leather Bracers through 270 and Runic Leather Headband through 300.
Tooled Leather Bracers is a learned alternative. Forever build 71346
SkillLineAbility, SpellName, SpellReagents, SpellEffect, SpellMisc,
SpellCastTimes and ItemSparse establish the reviewed thresholds, outputs,
ingredient counts and cast times. Current native skill color and recipe
gates govern the actual selection. The source review covered both faction
vendors for the first pattern, Jase Farlane for the headband pattern and
the Azshara source for the bracers pattern.

With Auctionator available, WhatNow calls its read-only v1 price and age
methods. A complete comparison uses prices aged at most one day, with
reviewed base vendor prices as an ingredient reference for common thread
and dye. Material value includes items already in bags. Estimated outlay
counts only shortages after the player's reserves. The spread compares
estimated sale and full ingredient value before selling fees. A positive
spread can favor a yellow recipe over an orange expense. An incomplete
price skips the spread and leaves the color-based comparison available.
The checks used the published v359 API and synthetic prices, without
claiming market liquidity or a signed-in result.

[Pattern vendors](https://www.method.gg/wow-forever/leatherworking-in-wow-forever-leveling-guide-and-trainers)
· [Wicked Leather Bracers pattern](https://www.wowhead.com/forever/item=15728/pattern-wicked-leather-bracers)
· [Auctionator 359](https://www.curseforge.com/wow/addons/auctionator/files/10115300/additional-files)
· [Profession milestone #383](https://github.com/felipebarbosa4/whatnow/issues/383)
· [Price comparison #384](https://github.com/felipebarbosa4/whatnow/issues/384)

Alpha.195 adds a shopping estimate to **Details → More** for the current
learned Leatherworking recipe. It forecasts at most five attempts within
the current route band. The forecast checks known cast time, available
cash and the configured material cap. It deducts usable bag stock after
reserves and separates estimated outlay from full material value and sale
spread before fees. A price gap can leave just the per-craft comparison.
Craft guidance still requests one attempt and refreshes on observed skill
and inventory changes. The estimate does not measure auction depth,
material sourcing time or the number of skill points a batch will earn.

The automated replay uses synthetic quotes with the interface provided by
the locally installed Auctionator 359. Native price and craft verification
remains tracked in [#384](https://github.com/felipebarbosa4/whatnow/issues/384).

### Learned recipes for Legacy crafting milestones

Alpha.197 applies the skill-up recipe comparison to confirmed reachable
Legacy challenges in Alchemy, Blacksmithing, Enchanting, Engineering,
Leatherworking and Tailoring. The player's own open profession determines
the current choice when more than one learned profession has an eligible
challenge. The comparison checks the exact challenge skill line, native
skill-up indication, learned status, fixed item yield, current recipe
requirements and usable bag stock. Closing the window can preserve a
matching recipe estimate at the same rank. A craft cue still needs the
player's open recipe view and room for the result.

The reviewed Leatherworking 235–300 pattern route remains available.
The shared comparison shows short shopping estimates and recent cached
Auctionator prices when readable. Targeted enchants, variable output,
and daily or charged recipes fall outside this fixed-item comparison.
An unknown price leaves skill and material guidance available. All
crafts and purchases are player actions.

The packaged replay tests each of the six professions, all three Legacy
thresholds, current-pane selection, stale prices, missing materials,
spending limits, timers, blocked or incompatible recipes and rollback.
Authenticated recipe coverage remains in QA.
[Blizzard's Legacy challenge scope](https://worldofwarcraft.blizzard.com/en-us/news/24307383/get-to-know-the-world-of-warcraft-forever-legacy-system)
· [Build 71346 skill lines](https://wago.tools/db2/SkillLine/csv?build=1.60.1.71346)
· [Native skill-up display](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_ProfessionsRecipeList.lua#L285)
· [Documented recipe-list interface](https://warcraft.wiki.gg/wiki/API_C_TradeSkillUI.GetAllRecipeIDs)
· [Issue #393](https://github.com/felipebarbosa4/whatnow/issues/393)

### Recipe cards and local shopping guidance

Alpha.198 presents verified recipes as an output icon, a batch size and
icon rows with available and required quantities. The material counts
respect player reserves and include any amount needed to restore an
underfilled reserve. The six Legacy crafting professions share the
card with learned stock recipes, including Cooking and First Aid.
The native orange or yellow indication appears as a colored badge with
a tooltip. A usable recipe stays selected through ordinary gains. A
new recipe confirmed by the client can replace it when it compares
better. The next observed skill or inventory change triggers a recheck.

When a missing ingredient blocks the current craft, automatic local
shopping uses a verified approach in open-ended sessions. Use **Map**
to pick a specific stop. The offer distinguishes cached Auctionator pricing from a
reviewed local supplier. The catalog covers the six faction capital
auction houses and selected thread, dye and flux vendors. The route
tracks a shortfall, with purchasing and craft inputs under player
control. Other cities, unavailable prices and variants outside the
known catalog keep a qualified material count.

The packaged replay checks item tooltips, colored difficulty, budgeted
batches, First Aid and Cooking stock goals, and exact Ironforge auction
and reagent vendor routes with map, minimap and observed material
acquisition. Authenticated appearance and purchase guidance remain
in QA.
[Auction house locations](https://wow.gg/guides/wow-forever-auction-house-locations)
· [Capital NPC coordinates](https://github.com/Questie/QuestieDB/blob/cfa65cc5606b00f8f407e8b70feede901771b7b5/data/Forever/foreverNpcDB.lua)
· [Ironforge vendor](https://everlookdb.com/npc/5128/bombus-finespindle)
· [Issue #395](https://github.com/felipebarbosa4/whatnow/issues/395)

Alpha.245 uses a readable personal bank as a reagent source for the selected
skill batch. The bank row shows the quantity that can move into the current
bags. Details names the tab and slot when readable. The open transfer takes
priority over the vendor or auction cue. WhatNow recalculates the shortage
from the carried quantity after the player moves the stack. Locked entries,
the account bank and closing the bank withdraw their transfer cues. The
replay covers partial withdrawals, bag space, material reserves, closing
and reopening the bank, and independent market routes. Native acceptance
remains in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

Alpha.255 limits a skill-up recipe's batch and reagent estimates to the
fixed output that fits in normal bags. A matching unlocked partial stack
can qualify even when there is no empty slot. If the space cannot hold
one craft, Details retain the recipe and per-craft ingredients while the
cue checks bag space. The batch resumes from current observations when
room is verified. The replay covers multi-item output, bag and item-lock
updates, and exact stack matching. Signed-in validation remains in #11.
[Issue #492](https://github.com/felipebarbosa4/whatnow/issues/492)

Alpha.267 checks output room when comparing learned skill recipes. The
**Next option** card requires space for one full output as well as the
current time and spending checks. If the automatic recipe is blocked
by bag space, an eligible learned recipe with carried materials and a
matching unlocked output stack can take its place. Explicit recipe and
acquisition choices retain their own batch and recheck their current
requirements. One bag scan supplies the partial stacks for the
comparison. The Lua replay covers both options, bag changes, locked
stacks and an explicit choice. [Issue #515](https://github.com/felipebarbosa4/whatnow/issues/515)

### Recipe learning, batch quantities and panel placement

Alpha.199 pairs exact pattern, recipe and fixed item output across the six
primary crafting professions. The reviewed catalog joins the build 71346
Item, ItemSparse, ItemEffect, ItemXItemEffect, SkillLineAbility and
SpellEffect tables. Each candidate still requires the player's own recipe
identity, unmet learning status, supported ingredients and an orange or
yellow skill band. An orange band can use its build-pinned cutoff when
the client's unlearned view omits difficulty. A static record establishes
identity and binding. The market uses recent, optional Auctionator
estimates. An unpriced or stale pattern or output cannot support an
auction purchase recommendation. Bound pattern routes cover Wicked
Leather Gauntlets and Runic Leather Headband through their reviewed
suppliers. Vendor prices are base estimates and can change in the live
merchant window.

The replay checks market and vendor choices, an invalid AH channel for a
bound pattern, cost after learning, arrival and bag acquisition, observed
recipe learning, and missing or stale quotes. The reagent card shows bag
quantity against one craft and displays the batch requirement separately.
The title bar moves on Shift + left-drag and retains its position through
reloads and changes to panel or screen size. Exact successful player
craft spell casts consume one attempt in the current skill batch.
Repeated cast IDs, unrelated spells and bag-only changes leave the
attempt count unchanged. At zero, the card clears purchases for that batch.
The skill milestone still depends on the reported profession rank.
Signed-in recipe comparison, market listings, purchase guidance, batch
progress and dragging remain in #11.

[Forever item learning effects](https://wago.tools/db2/ItemEffect/csv?build=1.60.1.71346)
· [Item bindings and base prices](https://wago.tools/db2/ItemSparse/csv?build=1.60.1.71346)
· [Skill thresholds](https://wago.tools/db2/SkillLineAbility/csv?build=1.60.1.71346)
· [Native recipe fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua#L388)
· [Recipe comparison #397](https://github.com/felipebarbosa4/whatnow/issues/397)
· [Panel movement #398](https://github.com/felipebarbosa4/whatnow/issues/398)
· [Batch progression #399](https://github.com/felipebarbosa4/whatnow/issues/399)

Alpha.200 adds lower-outlay recipe alternatives. The replay compares
a 45g pattern with a cheaper option, checks the separate source
selection and verifies that returning to a learned recipe restores
its remaining batch. The Auctionator estimate keeps the cash needed
today distinct from the full material value and projected sale spread.
[Issue #401](https://github.com/felipebarbosa4/whatnow/issues/401)

Alpha.202 puts the learned **Next option** above the reagents. The
recipe-learning comparison still shows an eligible, priced pattern
when the sale estimate is unavailable or too low. Budget restrictions
and uncertain or nonpositive sale margins leave the row in **Compare only**.
The replay uses a synthetic 45g Wicked Leather Armor pattern at skill 292
and a cheaper Runic Leather Pants option. Stale or absent pattern prices
remain unknown. The signed-in Auctionator check stays open in #11.

Alpha.206 shows the next learned recipe and its one-craft estimate
above the reagents. The **Learn recipes** shortcut shows the pattern
price and the next option. Eligible patterns compare by first-craft
outlay, with the planned batch total displayed separately. The replay
covers a 45g pattern, a cheaper option with a larger batch total, and a
quoted pattern with an unpriced reagent. Incomplete material estimates
stay in **Compare only**. Browsing those options preserves the learned
craft and its batch. The prices in the
replay are fixtures. Signed-in Auctionator and visual checks remain in #11.

Alpha.249 replaces the selected tradable pattern's cached price with
the lowest readable matching single-item buyout from the current
Auction House results. The live scan is bounded and excludes the
character's and account's auctions. The first craft and batch are
recalculated using the current price. The buyout remains a listing
observation before the player's own purchase. A confirmed auction ID
can retain a pending delivery across reload. The pattern must appear in
usable bags before the guide suggests learning it. The player can clear
an obsolete delivery reminder from Details. The replay covers expired,
restricted, wrong and changed item results, wallet limits, an unrelated
purchase, an exact receipt and carried delivery. Signed-in auction and
mail verification remain in QA.
[Pattern auctions #481](https://github.com/felipebarbosa4/whatnow/issues/481) ·
[Native auction rows and purchase event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/AuctionHouseDocumentation.lua)

Alpha.251 resumes a sole pending pattern purchase in the matching skill
plan across reload. Its bearing targets a reviewed nearby mailbox on the
current map in Stormwind, Ironforge, Darnassus, Orgrimmar, Thunder Bluff or
Undercity. The reported coordinates are approximate. Other locations use
the mail reminder when a nearby supported waypoint is unavailable.
The addon guides the player to the letter when its buyer invoice,
matching item and absence of a collection charge are readable in the open
inbox. Details shows the page and row, including matches on another loaded
page. The opening and collection actions stay in the game's UI. When the
buyer details are unreadable before opening the letter, the generic mail
cue remains until the exact attachment can be confirmed. Inbox evidence
does not establish bag receipt or award profession progress.

The replay covers both factions, browsing past a pending option, a location
outside the reviewed area, a pending mail command, unrelated and paid-on-collection
attachments, a match on the second inbox page and carried receipt. Signed-in
navigation and native invoice visibility remain in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Issue #484](https://github.com/felipebarbosa4/whatnow/issues/484) · [Native mailbox UI](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L658-L747) ·
[Stormwind and Orgrimmar](https://playermanual.com/games/world-of-warcraft/forever/start-here/bank-and-mail/) ·
[Ironforge and Darnassus](https://wowforeverinfo.com/guides/where-is-it/) · [Thunder Bluff](https://zephras.com/forever/enUS/object/143985/) · [Undercity](https://zephras.com/forever/enUS/object/644441/)

Alpha.268 shows the estimated number of complete crafts that must sell
at the quoted output price to recover a paid pattern. The margin uses
the full estimated value of consumed materials, including carried
reagents, and excludes selling fees. A positive margin that takes more
attempts than the current skill or play window is marked beyond the batch.
The cash line separately compares the pattern plus missing ingredients
against the current eligible learned recipe. Both lines update when
applicable quotes change. An exactly recovered batch remains a comparison.
The Lua replay covers a 45g input, exact recovery, a cost beyond the
available batch, missing quotes and a changed native auction buyout.
[Recipe comparison #397](https://github.com/felipebarbosa4/whatnow/issues/397)

### Cooking and First Aid skill goals

Alpha.205 adds deliberate Cooking and First Aid rank targets for
level-cap characters. It uses the pinned secondary skill lines and
the player's learned rank, cap, own recipe window and fixed schematics.
The established recipe card shows known reagent shortages, optional
Auctionator estimates and lower-outlay alternatives. Exact craft events
count down the batch while the actual rank governs the goal and the cap.
A native unmet requirement can identify the current tool or station.

The Artisan paths cover Clamlette Surprise and both faction versions
of Triage. The Cooking quest shows the recorded ingredients and usable
carried counts. Tender Wolf Steak has a confirmed Gadgetzan vendor and a
base-price comparison with cached auction prices. The current trainer,
quest or merchant confirms actual requirements and price. Existing
stock and previous goal intent survive completion and rollback.
The two skills have separate goals from Legacy Points. Signed-in
profession window and trainer verification remains in #11.

[Build 71346 skill lines](https://wago.tools/db2/SkillLine/csv?build=1.60.1.71346)
· [Clamlette Surprise](https://www.wowhead.com/forever/quest=6610/clamlette-surprise)
· [Tender Wolf Steak pattern](https://www.foreverdb.app/en/forever/items/18046/recipe-tender-wolf-steak)
· [Issue #410](https://github.com/felipebarbosa4/whatnow/issues/410)

### Fishing skill and Artisan

Alpha.207 uses the Camelot Fishing roster slot and base rank. The
native modifier appears separately. The exact equipped item class
and subclass identify a fishing pole. The scope includes the capital
trainer approach for each faction, the Expert Fishing book in Booty
Bay, Nat Pagle in Dustwallow Marsh and four distinct quest catches.
The book seller and the trainer confirm their current price and
availability. The water coordinates are reported approaches.

A short play window requires a verified nearby approach and enough
time for one Fishing channel. Catch time, skill gains, water
conditions and unmeasured travel stay unknown. Observed quest
readiness, required coin and carried fish control the Artisan
hand-in cue. The requested base rank controls completion. Live
tournament activity can take priority during the Fishing goal.
The synthetic replay covers both factions, travel and tool checks,
bonus versus base rank, all four quest catches, the open tournament,
prior stock and rollback. Signed-in Fishing and waypoint checks
remain in #11.

[Camelot profession book](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ProfessionsBook/Camelot/Blizzard_ProfessionsBook.lua)
· [Forever fishing routes and training](https://www.icy-veins.com/wow-forever/fishing-leveling-guide)
· [Artisan quest 6607](https://zephras.com/forever/enUS/quest/6607/)
· [Issue #412](https://github.com/felipebarbosa4/whatnow/issues/412)

### Independent primary profession targets

Alpha.208 adds rank targets for Alchemy, Blacksmithing, Enchanting,
Engineering, Leatherworking and Tailoring outside the Legacy challenge.
The observed base or Forever skill line in either primary roster slot
identifies the learned profession. A cap change opens the next rank
range. Only the requested skill value finishes the goal and resumes
the previous focus. The separate stock target and progress persist.

The shared recipe card compares currently learned fixed-item crafts.
Missing prices or insufficient cash can leave an option in cost
review. Exact current requirements and craft receipts govern the
craft cue and batch count. Equipment-target enchants, variable outputs
and unresolved schematics remain outside this comparison.

Reviewed approaches cover the three rank transitions for both
factions. The current trainer confirms the next rank, price and
availability. Artisan Enchanting points to Uldaman's rear entrance
in an open-ended session. Inside, Annora's location remains a named
instruction until an exact floor route is verified. The replay covers
all six professions, both slot positions, budget and recipe gates,
current rank service, the two faction routes, the Uldaman time gate,
and upgrade and rollback. Signed-in verification remains in #11.

[Build 71346 skill lines](https://wago.tools/db2/SkillLine/csv?build=1.60.1.71346)
· [Forever rank trainers](https://azeroth.wiki/forever/professions/trainers)
· [Artisan Enchanting approach](https://www.method.gg/wow-forever/enchanting-in-wow-forever-1-300-leveling-guide-and-trainers)
· [Issue #415](https://github.com/felipebarbosa4/whatnow/issues/415)

### Equipment enchants in skill goals

Alpha.210 compares learned direct enchants with fixed-output recipes
in the Enchanting skill goal. The live schematic and current skill
color govern eligibility. The recipe card shows the estimate for one
application. A direct enchant does not create a sellable output or
advance stock.

The native enchanting form supplies the selected item. The adapter
checks the exact GUID, current equipment or carried bag location,
item lock, native recipe fit, saved equipment sets, material reserve
and permanent enchant field. Accepting a replacement applies only
to that recipe and item selection in the current session. WhatNow
never starts the enchant. A matching cast and a native enchant result
for the same item confirm the attempt. The actual profession rank
still controls completion and goal restoration.

Signed-in confirmation of native selection, replacement and the
result event remains in #11. The replays use synthetic gear and
quotes. The feature does not use trade targets or predict sale profit.

[Pinned native trade-skill API](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua)
· [Native enchant allocation](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_ProfessionsTemplates/Blizzard_ProfessionsTransaction.lua)
· [Issue #417](https://github.com/felipebarbosa4/whatnow/issues/417)

### Talent points and Tier 1 review

Alpha.201 observes the committed point split for each of the nine
supported classes in Settings and the Tier 1 Journal. It uses the
matching client build and native combat configuration. The Journal
can open a variant when a chosen role maps to one set or one eligible
set matches a clear talent majority. The display identifies the basis.
Twenty-six points and more than half of the spent total constitute a
clear majority for this suggestion. The rule prioritizes the review
without determining the player's specialization or assigning gear.
Multiple matches, mixed builds and unavailable data keep manual
variant browsing available. A manually selected variant or active
piece keeps priority.

The packaged replay checks all 27 group identities, the optional
Settings view, group and role changes, Feral ambiguity, staged edits,
unknown data and an existing pursuit. The exact client UI remains in
signed-in QA.

[Native Camelot talent headers](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_PlayerSpells/Camelot/ClassTalents/Blizzard_ClassTalentsFrame.lua#L82)
· [Build-pinned combat talent group records](https://wago.tools/db2/TraitNodeGroupDisplayInfo/csv?build=1.60.1.71346)
· [Generated trait API and currency fields](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/SharedTraitsDocumentation.lua#L281)
· [Issue #403](https://github.com/felipebarbosa4/whatnow/issues/403)

### Artisan Tier pattern acquisition

Alpha.252 connects the Crafted Tier 1 Journal to the unlearned recipes for
its 72 pieces across 18 variants. A missing piece can be followed when the
character has its own relevant profession at 300. The track keeps the
previous goal across reload. An active stock target keeps its materials and
its place. The player's own recipe window confirms the exact spell before
travel can start, and a stored pattern offers retrieval.

A reviewed waypoint leads to Aisarra Nightmeadow at the Summit of Eternity.
From supported departures the same Mount Hyjal access planner supplies the
next leg. Aisarra's published leg patterns require Friendly with Guardians
of Hyjal. Other patterns use the current merchant pane for availability.
The native quote must match the chosen pattern and use one exact Malleable
Essence of Nature cost. Current bag room, available stock and reserves
govern the purchase cue. The player buys and learns the recipe. The exact
verified spell, output and ingredients advance the existing craft planner,
and acquired equipment restores the previous goal.

The packaged replay exercises Leatherworking, Tailoring and Blacksmithing
with Alliance and Horde characters, Hyjal access from the reviewed
Winterspring approach, a different vendor and pattern, changed purchase
eligibility, protected materials, carried and stored patterns, reload,
cancellation, learning and the separate crafted piece receipt.
Signed-in vendor availability, access and craft acceptance remain in
[#11](https://github.com/felipebarbosa4/whatnow/issues/11).
[Issue #486](https://github.com/felipebarbosa4/whatnow/issues/486) · [Aisarra's observed inventory and location](https://foreverdb.net/npc/264797-aisarra-nightmeadow) · [Reviewed Guardians of Hyjal requirements](https://www.method.gg/wow-forever/guardians-of-hyjal-reputation-guide-and-all-item-rewards-in-wow-forever) · [Build 71346 recipe event](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua#L1182-L1190)

### Artisan Tier second-piece unlock

Alpha.203 connects the Tier 1 Crafted Journal to the Rousing Seed Pod.
Build 71346 data links item 274379 to spell 1293805. Its successful use
completes character flag 96411 to unlock the second equipped piece. The
route checks current Guardians of Hyjal standing and uses native waypoint
evidence for eligible reviewed reputation quests. Below Revered, broader
reputation progress remains outside this route. At Revered, the route can
use the reviewed Hyjal approach and point to Rhylin Stonethorn.

The exact open merchant quote authorizes purchase guidance when current
stock, space, gear budget and available gold agree. Carried stock, use
and unlock confirmation are separate checks. The previous goal and craft
resume after native completion. The replay covers both factions, an
accepted quest, Winterspring and outdoor Hyjal, quote restrictions and
reload and rollback. Signed-in standings, offer and unlock are in #11.

[Build-pinned item effects](https://wago.tools/db2/ItemEffect/csv?build=1.60.1.71346)
· [Rousing Seed Pod spell](https://www.wowhead.com/forever/spell=1293805/rousing-seed-pod)
· [Guardians of Hyjal faction and quests](https://zephras.com/forever/enUS/faction/2765/)
· [Issue #405](https://github.com/felipebarbosa4/whatnow/issues/405)

### Hyjal Summit reputation quests

Alpha.204 covers The Gods of the Summit, The Darkness Below and The Wild
King Must Die. Their identities are present in build 71346 QuestV2.
Guidance uses the current raid instance, roster and visible offer or
active quest. The player can see current named objective progress in
Details. The arrow and pins require a native same-floor waypoint with
readable position and distance. Unknown floors or routes keep the quest
objective visible. The route never supplies a fixed boss order or assumes
reputation from kills.

A reported boss defeat in the current personal save prompts a credit and
lockout check while the quest is still incomplete. Objective completion
and the native quest turn-in remain separate. The replay covers matching
and wrong instances, verified or missing floors, the active play window,
Seed Pod standing, readiness, receipt recovery and rollback. Current
in-raid client map and quest panes still need signed-in verification.

[Build-pinned quest IDs](https://wago.tools/db2/QuestV2/csv?build=1.60.1.71346)
· [Hyjal Summit quest and reputation records](https://foreverdb.wiki/dungeon/16597-hyjal-summit/)
· [Issue #408](https://github.com/felipebarbosa4/whatnow/issues/408)

### Permanent enchant changes

Alpha.193 checks the dedicated permanent enchant field of the exact item
hyperlinks when comparing equipped gear. A different, absent or unreadable
replacement enchant sends the trade-off to deliberate review when the
currently worn enchant is known. The check applies to occupied-slot
carried guidance, qualifying bank or merchant comparisons and quest reward
promotion. Gear and Rewards details identify the worn item affected. When a
two-handed replacement displaces both hands, its permanent enchant can
match the main hand and the off-hand change remains visible.

The item stat comparison remains a base-stat comparison. Exact links
distinguish permanent enchants from random suffixes and temporary weapon
buffs. The update leaves valuation of permanent proc effects and protection
for other modifications outside its evidence. The packaged replay
exercises differing, matching, absent and unreadable enchant fields,
independent paired slots, both hands and the existing receipt policy.
Authenticated tooltip and comparison behavior remains in QA.

[Native item stat call](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua)
· [Item hyperlink fields](https://warcraft.wiki.gg/wiki/ItemLink)
· [Base item stats](https://warcraft.wiki.gg/wiki/GetItemStats)
· [Forever enchant read corroboration](https://www.curseforge.com/wow/addons/dalorrians-stat-tracker/files/9764687/additional-files)
· [Issue #386](https://github.com/felipebarbosa4/whatnow/issues/386)

### Comparing local Gold farms

Alpha.194 can prefer another material at a covered local source while in
Gold focus. The current site and the alternative each need at least two
fresh, compatible solo measurements. A comparison uses the recorded
purse change and the hypothetical vendor value of unreserved gains. The
alternative needs a better entire range and some measured gain. Live
profession eligibility, bag room, material reserves and active
measurements and crafts govern the recommendation. Overlapping ranges
keep the original plan. Measured history supplies a ten-minute comparison,
with supplies consumed from stock and travel outside the observations.

Gold Details can show a recent Auctionator unit price through the
optional v1 adapter. Cached prices, realized receipts and native listings
each show their own evidence. The farm ranking uses personal measurements.
A local Gold pin keeps the selected material and
site while they remain usable. The ordinary farm-start command follows
the current local recommendation and still allows an explicit item ID.

Alpha.285 checks the provider's installed version before reading cached
prices. Auctionator 348 introduced separate Forever faction databases.
Absent or unreadable version information, older releases and unavailable
price methods leave the cached estimate unavailable. The provider's v1
price and age methods do not expose the original scope of individual
imported quotes. The native auction view retains its own checkout checks.
[Auctionator 348 changelog](https://www.curseforge.com/wow/addons/auctionator/files/9688385/additional-files)
· [Issue #554](https://github.com/felipebarbosa4/whatnow/issues/554)

[Auctionator 359](https://www.curseforge.com/wow/addons/auctionator/files/10115300/additional-files)
· [Issue #388](https://github.com/felipebarbosa4/whatnow/issues/388)

These entries identify the parts exercised by each check. A case with an
additional live-client, performance or wider content requirement remains open.
The candidate does not advertise a verified realm-wide routine, combat stat
model, third-party waypoint integration, a realm-wide market feed or fastest-route
coverage. The [installation guide](../INSTALL.md) gives the candidate smoke
procedure and compatible rollback.
