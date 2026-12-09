# Forever 1.60.1 (71346) source and runtime evidence

The Battle.net installation metadata identifies product `wowf` and version
`1.60.1.71346`. The development machine has the `_forever_` client and an AddOns
directory. This establishes an installation target and build identity.

On 2026-12-08, the public [Forever UI source at
`733304ddcbc8d5253be566457fd2e95f59985d76`](https://github.com/Gethe/wow-ui-source/tree/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns)
was downloaded from GitHub and relevant generated declarations reviewed.
Blizzard's [class overview](https://worldofwarcraft.blizzard.com/en-us/news/24304075/)
was retrieved over HTTPS and lists the same nine class families used by the
generic profiles. The pack distributes interface and applicability facts.

| Input | Source and implementation | Availability boundary |
| --- | --- | --- |
| Client, class, level, faction, ruleset | `GetBuildInfo`, `UnitClass`, `UnitLevel`, `UnitFactionGroup`, `C_GameRules.GetActiveGameMode` | Exact build and interface gate. Role, specialization and character preferences are independent. |
| Quest presence and status | `C_QuestLog.GetNumQuestLogEntries`, `GetInfo`, `IsOnQuest`, `IsFailed`, `IsEliteQuest`, `ReadyForTurnIn` in `QuestLogDocumentation.lua` | Partial or collapsed logs do not prove absence. Unreadable hard gates withhold execution. |
| Quest completion | `QUEST_TURNED_IN` payload in `QuestLogDocumentation.lua` | Requires a matching observed acceptance occurrence. Removal, waypoint arrival and readiness leave rewards unconfirmed. |
| Map and native destination | `C_Map.GetBestMapForUnit`, `GetPlayerMapPosition`, `GetMapInfo` and `C_QuestLog.GetNextWaypoint` | A quest log destination is guidance; topology and traversability require separate evidence. |
| Currency and bind | `GetMoney`, `GetBindLocation` in `PlayerScriptDocumentation.lua` | Cash is observed in copper. The bind name alone cannot authorize a transport leg. |
| Taxi offers | `C_TaxiMap.GetAllTaxiNodes`, `TAXIMAP_OPENED` and `TAXIMAP_CLOSED` in `TaxiMapDocumentation.lua`. `GetTaxiMapID` and `TaxiNodeCost` are used by the pinned Blizzard Flight Map UI. | Only the opened flight network and current node are observed. Special fares, map-layer transitions, absent nodes, and missing positions remain ineligible. Testing so far uses synthetic flight-map returns and receipts. |
| Hearthstone | `C_Item.GetItemCount`, `GetItemCooldown`, `IsUsableItem`, and `HEARTHSTONE_BOUND`. The item identifier comes from the pinned `Blizzard_FrameXMLBase/Constants.lua`. | Use a bind observed or deliberately located in the current session. Cached cooldown times never cross a reload. |
| Recurrence | Blizzard's Pix Xizzix weekly reset notice, native `QuestInfo.frequency` and `C_DateAndTime.GetWeeklyResetStartTime` | Only the identified Titan Relics quest gets a weekly identity when the client reports its frequency and current window. No forecast of the next variant. |
| Nearby chain offers | `C_GossipInfo.GetAvailableQuests`, character-scoped `C_QuestLog.IsQuestFlaggedCompleted`, and the client's log capacity | The Hyjal mail chain uses exact quest IDs. Only the currently offered step can be suggested for pickup. |
| Professions and materials | Camelot's Professions Frame reads `GetProfessions` and `GetProfessionInfo`. The recipe adapter uses `C_TradeSkillUI.GetRecipeInfo`, `GetRecipeSchematic`, `IsRecipeInSkillLine` and the profession view events. | An open, own profession view must confirm the learned recipe and exact simple schematic. Bank, reagent bank and account bank are excluded. |
| Equipment | `C_Container.GetContainerNumSlots`, `GetContainerNumFreeSlots`, native quest reward fields, `C_MerchantFrame.GetItemInfo` and `C_Item.GetItemStats` | Bag candidates use ordinary bag capacity. A separate comparison shows readable single-slot primary-stat differences and leaves effects unmodeled. |
| Gold | `GetQuestLogRewardMoney` in the authored QuestUtils consumer, `QUEST_TURNED_IN` cash and guarded purse reads | Expected quest rewards, observed quest cash, purse change, and unsold value are separate. Market prices are outside the bundled scope. |
| Restricted context | `issecretvalue` in `FrameScriptDocumentation.lua`, `InCombatLockdown`, `UnitIsDeadOrGhost`, `UnitOnTaxi` | Unreadable values remain unknown. Combat, death, taxi and loading suspend ordinary recommendations. |
| Identity and persistence | TOC `SavedVariablesPerCharacter`, scoped installation and save schema 1 | The diagnostic prints capability categories and omits raw character names, IDs, positions and money. |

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
read of cash is insufficient to identify a flight payment. If the scoped
selection, departure and expected debit cannot be corroborated, the quoted fare
remains reserved until the player reconciles it.

The [Hyjal mail route report](https://www.method.gg/wow-forever/get-a-free-18-slot-bag-and-running-speed-trinket-in-wow-forever-hyjal-quest-chain)
and [quest-ID cross-reference](https://pd.zroot.it/forever/quests/93406)
cover the level-56 chain for Alliance and Horde. The [Efficient Games observation
of Titan Relics](https://guide.wow4ever.se/uppdrag/96088) supplies the quest identity
and activity context under CC BY 4.0. [Blizzard's hotfix entry](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-december-8-2026)
documents weekly removal for Pix's dungeon quests and the subsequent one-time
writ policy. WhatNow consumes current native offers, history, map points and
reset observations before advising any action.
