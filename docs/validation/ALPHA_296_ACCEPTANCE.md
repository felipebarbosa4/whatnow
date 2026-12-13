# Alpha.296 release acceptance

Recorded 2026-12-12 for WoW: Forever 1.60.1 build 71346, interface 16001, runtime commit `408fd6adcea405116d283517c8d8120b056be938` and pack `forever-71346.152`. The [alpha.282 trace](ALPHA_282_ACCEPTANCE.md) retains the original evidence for all 80 [acceptance cases](../plan/ACCEPTANCE_MATRIX.md). This checkpoint records the evidence that changed the result of an open case or is needed for the remaining checks. [Current QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

- The published ZIP has SHA-256 `85331adfc5870b9810d8d054a74f76e05329b1fc003f913747b3a4dde0062bc2`. The package reproduced locally and in CI. All 73 installed alpha.296 files and 73 alpha.295 rollback files match their archives. [Release](https://github.com/felipebarbosa4/whatnow/releases/tag/v0.1.0-alpha.296) · [Archive and install verification](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7664347456)
- The full local Lua 5.1 run passed 385 replay groups with upgrade and rollback using the published alpha.295 ZIP. The pinned catalog snapshot check, 28 catalog regressions, six simulated preview checks and 11 issue-workflow checks passed. [Exact runtime CI](https://github.com/felipebarbosa4/whatnow/actions/runs/49055952553)
- The rendered preview passed a fresh Chrome 158.0.8127.108 run on the simulated page at 320 and 960 pixels. It covered keyboard access, 200% text, optional Details and waypoint separation. [Browser check](https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tools/check_preview_browser.cjs)
- The common startup, settings, quest and pause fixture passed for Druid, Hunter, Mage, Paladin, Priest, Rogue, Shaman, Warlock and Warrior. The last signed-in report is alpha.270 on one level-60 character. The base class was unavailable in that report. [All-class replay][class] · [Signed-in report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7651878653)

The original 46 scoped passes and the ten added passes below account for **56 of 80 cases at their specified test scope**. WN-G01 still has an offline gap. The 23 cases listed under signed-in evidence still require that verification. The 385 replay groups are checks within and across these cases.

## Cases with added passing evidence

| Case | Verified condition | Evidence |
| --- | --- | --- |
| WN-C01 | Another edition cannot overwrite the same quest ID/name, and a different release cannot substantiate the retained fact. The runtime rejects the incompatible project. | [Catalog fixture][catalog] · [Runtime replay][class] |
| WN-C08 | Two same-name character records with unavailable realm data keep their own reset and transient live market observations under reload. | [Character replay][character] |
| WN-P03 | Compound gates keep the reasons for unresolved terms. A satisfied OR or failed AND discards irrelevant terms. A verified alternative still qualifies. | [Prerequisite replay][prerequisites] |
| WN-P08 | Reversing the same native-shaped log preserves the selected daily, the weekly Next and the displayed explanation with a competing invite. Refresh and reload preserve the fare ledger. | [Planner replay][ordering] |
| WN-A06 | A high final sale estimate cannot fund the first checkout. Observed cash and carried materials enable the steps. The compiler rejects an indirect recipe cycle. | [Craft replay][craft] · [Compiler fixture][compiler] |
| WN-G03 | The calculation for an explicitly attributed sale includes the cut, measured cash changes, travel, repair, supplies and loss costs. Details preserves the remaining uncertainty and separately compares measured local, paid and free farm routes. | [Settlement replay][settlement] · [Farm route replay][farm] |
| WN-G04 | A short sample and a lucky rare drop do not drive a rate guarantee or a switch on their own. Details retains the sample range, zero-yield runs and evidence expiry. | [Sampling replay][sampling] |
| WN-T18 | The compiler rejects orphaned links and wrong map frames. A synthetic successor removes the retired flight bearing while keeping other routes, the quest and fare history. | [Compiler fixture][compiler] · [Travel replay][retirement] |
| WN-S06 | A future or malformed save stays recoverable. Altered or missing installed pack data stops normal startup and preserves the save. | [Startup and migration replay][startup] |
| WN-S09 | An absent or incompatible market provider leaves local Gold and profession guidance available. The fixture also exercises unverified optional navigation reads. | [Market replay][market] · [Navigation replay][tomtom] |

## Open offline case

| Case | Current evidence and gap |
| --- | --- |
| WN-G01 | The adapter withholds stale, malformed and pre-faction-separation Auctionator quotes. Ready learned recipes use observed skill tiers. The provider's cached price and age fields do not identify an individual import's original market. The shopping comparison still uses the estimated spread for recipes that need materials. [Publisher archive and API review](https://github.com/felipebarbosa4/whatnow/issues/554#issuecomment-7663557211) · [Market replay][market] · [Skill selection][skill-selection] |

## Signed-in evidence still needed

| Cases | Observation to record in QA #11 |
| --- | --- |
| WN-C02, WN-C03, WN-C07 | Record the current level-60 diagnostic and verified base class. For each manifest class, check Auto, settings, a supported goal, route, pause and completion. Exercise a restricted or partial read and its fallback where applicable. [All-class replay][class] |
| WN-P01, WN-P02 | Observe below-cap silence, cap activation, first welcome, the saved focus and scope, and quiet resume on the next login. The existing below-cap observation and alpha.270 diagnostic came from separate sessions. [Packaged welcome][welcome] · [Below-cap observation](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7663067099) |
| WN-A11, WN-A12 | Observe a dungeon completion without the selected drop, then exact item possession where available. For an exclusive quest reward, record the selected reward and owned variant separately. The pinned Real gear replay also verifies the bag-lock transition. [Original gear fixtures](ALPHA_282_ACCEPTANCE.md#professions-and-equipment) · [Pinned Real replay][gear] |
| WN-Q03, WN-Q08 | Observe offer, acceptance, arrival and reward as distinct events. Exercise a party or access change and check the saved pursuit and qualified solo fallback. [Quest fixtures](ALPHA_282_ACCEPTANCE.md#quests-and-progression) |
| WN-T02, WN-T04, WN-T05, WN-T06 | In a player-driven corridor, record the departure check, current offer, quoted fare, debit, correct arrival and intended destination. Recheck discovery and quote scope when the pane changes. [Travel fixtures](ALPHA_282_ACCEPTANCE.md#travel) |
| WN-T09, WN-T11 | Compare the forecast with a fresh ready/cooldown read on arrival. An interrupted or diverted trip should preserve the objective, expense and distinct arrival status. [Travel fixtures](ALPHA_282_ACCEPTANCE.md#travel) |
| WN-T14, WN-T15 | Exercise supported Mage, Shaman and Druid travel capabilities and ordinary fallbacks. Observe a covered passenger transition independently of boarding advice. [Travel fixtures](ALPHA_282_ACCEPTANCE.md#travel) |
| WN-T17 | The packaged provider fixture covers supported TomTom startup, callbacks, explicit handoff, restricted reads and Pause. Confirm live ownership and handoff while TomTom has an active route. [Provider replay][tomtom] · [Provider archive verification](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7663320520) |
| WN-S01, WN-S02, WN-S04, WN-S11 | Observe one in-game cue, a short action, scaled and keyboard controls, Pause and recovery through a real interruption and reload. Confirm when optional Details and Next appear. [Interface fixtures](ALPHA_282_ACCEPTANCE.md#state-interface-and-release) |
| WN-S08 | Capture the bounded `/whatnow diagnose performance` report from a real cap-level session. The replay times synthetic refreshes. [Performance replay][performance] · [Report instructions](../INSTALL.md) |

Native Gold settlement and recipe or market checks remain release gates in #11 even where the relevant core fixture passed. Start with the cap-level class diagnostic, then record the HUD, controlled corridor, and the applicable domain checks against the installed runtime. The [project checkpoint](../../PROJECT_STATE.md) and [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11) record the current installation and evidence.

[catalog]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/catalog/validate_database.py#L340-L354
[class]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L625-L691
[character]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L13975-L14039
[prerequisites]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L4409-L4465
[ordering]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L25190-L25266
[craft]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L13820-L13890
[compiler]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/run_addon.py#L67-L145
[settlement]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L17964-L18055
[farm]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L16355-L16558
[sampling]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L30740-L30786
[retirement]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L25080-L25147
[startup]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L4468-L4546
[market]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L30788-L30841
[tomtom]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L4318-L4406
[skill-selection]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/addon/WhatNow/Recommendations/Professions.lua#L1386-L1410
[welcome]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L23748-L23933
[gear]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L12100-L12140
[performance]: https://github.com/felipebarbosa4/whatnow/blob/408fd6adcea405116d283517c8d8120b056be938/tests/replay.lua#L4985-L5064
