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
