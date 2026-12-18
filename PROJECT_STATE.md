# WhatNow project state

**Checkpoint:** 2026-12-17 · **Current release:** `0.1.0-alpha.390` · **Pack:** `forever-71542.156` · **Last confirmed active:** [0.1.0-alpha.389 on a level-60 Hunter](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7828715277)

[Alpha.390](https://github.com/felipebarbosa4/whatnow/releases/tag/v0.1.0-alpha.390) is installed for WoW Forever 1.60.1 build 71542, interface 16001. The verified rollback is alpha.389. Alpha.385 reported Unsupported client on [71542](docs/validation/FOREVER_71542.md). Alpha.386 restored Auto, world reads, the visible log, position and play window on a level-60 Hunter. The owner [identified the Everlook arrow as TomTom's](https://github.com/felipebarbosa4/whatnow/issues/288#issuecomment-7827787503). WhatNow's separate timed pier check at Auberdine was reproduced with Gadgetzan offered. Alpha.378 read the log, position and play window and showed an untimed mapped quest in a 30-minute session. Alpha.374 confirmed the expired-session cue. The expiry prompt, recurring-offer choice and actual quest rewards still need signed-in verification. Measure refresh cost and verify the final walking approach at a live transport landing. [Installation and rollback](docs/INSTALL.md) · [QA record](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7828914167) · [Changes by alpha](docs/ALPHA_HISTORY.md)

## Resume here

1. Check `git status`, `git worktree list`, the [Epic](https://github.com/felipebarbosa4/whatnow/issues/2) and the latest [QA evidence](https://github.com/felipebarbosa4/whatnow/issues/11). The uncommitted replay draft on `fix/693-budget-remote-hand-ins` was preserved separately. The integrated remote hand-in fix is [#696](https://github.com/felipebarbosa4/whatnow/pull/696).
2. On build 71542, alpha.389 showed Check quest log with no confirmed action. Check #832 first in open and timed Auto with no pin. The [Hunter report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7819565891) confirmed alpha.378 selected a mapped solo objective 568 yards away with almost 30 minutes left and unknown completion time. Verify the next timed Auto choice with the same map pin. A separate quest reward and translated client check remain open in [#11](https://github.com/felipebarbosa4/whatnow/issues/11). The [earlier item check report](docs/validation/FOREVER_71427.md#signed-in-hunter) remains evidence for #775.
3. Check the session prompt on a real login. Choose 30 minutes, log out normally and verify that resuming preserves the unused time. Compare open and timed Auto with a blocked offer and a mapped objective. Recheck after freeing a quest slot and with a deliberate pin. Verify one default cue, the reason and follow-up in Details, and progress after the real reward. [#607](https://github.com/felipebarbosa4/whatnow/issues/607) · [#615](https://github.com/felipebarbosa4/whatnow/issues/615)

## Current changes and evidence

The alpha.391 candidate compares carried rings and trinkets for the same occupied slot in Auto. Release and signed-in verification are pending. [#835](https://github.com/felipebarbosa4/whatnow/issues/835)

- Alpha.390 defers unconfirmed journal steps and incidental objectives without a benefit. Verify another activity, the reason in Details and automatic recovery on a real quest update. [#832](https://github.com/felipebarbosa4/whatnow/issues/832)
- Alpha.389 defers blocked quest charges in Auto. Verify another eligible activity and automatic recovery on a real quest or money update. [#828](https://github.com/felipebarbosa4/whatnow/issues/828)
- Alpha.388 shows supported builds and recovery steps on an incompatible client. Confirm the localized message at the next actual client mismatch. [#826](https://github.com/felipebarbosa4/whatnow/issues/826)
- Alpha.387 checks the Gadgetzan flight from Auberdine before a pier detour. Verify the live cue, flight and separate Wizzik reward. [#288](https://github.com/felipebarbosa4/whatnow/issues/288)
- Alpha.386 adds build 71542 and retains 71346 and 71427. Signed-in recovery confirmed on a Hunter with automatic enUS. Verify the route and benefit independently. [#820](https://github.com/felipebarbosa4/whatnow/issues/820)
- Alpha.385 translates gear losses, missing stats, role suggestions, material costs and recipe price sources in ptBR. Check the live labels and native names in both languages. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Alpha.384 prefers a confirmed free role gain already in the bags over an ordinary hand-in with no verified benefit. Check the review, equipment change and separate quest receipt in game. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)
- Alpha.383 compares tied ready equipment rewards at the same stop against the worn slot and current role. Verify the selected hand-in and its receipt on a signed-in character. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)
- Alpha.382 learns from repeated solo looting in timed Auto. Check the measured recommendation after two uninterrupted intervals at a covered site. [#810](https://github.com/felipebarbosa4/whatnow/issues/810)
- Alpha.381 subtracts measured travel time and live fares from timed Auto farm comparisons. Verify the current offer, Hearthstone alternative and arrival on a signed-in character. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)
- Alpha.380 compares verified equipment gains and measured local gold value over the same usable time. Confirm the winning option in a signed-in timed Auto session. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)
- Alpha.379 avoids a long walk to an unmeasured ordinary quest during timed Auto. Confirm the 30-minute choice with the same native map pin. [#803](https://github.com/felipebarbosa4/whatnow/issues/803)
- Alpha.378 checks ground evidence at the predicted and actual landing. Check a timed taxi, Hearthstone or tram trip and the subsequent native receipt in-game. [#800](https://github.com/felipebarbosa4/whatnow/issues/800)
- Alpha.377 reduces unnecessary result filtering on quest reads. The benchmark compares exact packages on either supported build. Measure a signed-in refresh separately. [#718](https://github.com/felipebarbosa4/whatnow/issues/718)
- Alpha.376 keeps daily and weekly offer checks out of Next while their reset or play window is unconfirmed. Verify the local objective and check that the offer returns with a readable reset. [#795](https://github.com/felipebarbosa4/whatnow/issues/795)
- Alpha.375 offers more time once at expiry and replans when the player chooses. Verify the prompt and the next recommendation on a signed-in character. [#792](https://github.com/felipebarbosa4/whatnow/issues/792)
- Alpha.374 leads to a nearby quest marker or giver when other candidates only need evidence. Confirm the cue with a full log and recheck when an objective or hand-in becomes available. [#789](https://github.com/felipebarbosa4/whatnow/issues/789)
- Alpha.373 explains the in-flight read limit and hides the destination of an earlier unresolved fare. Check world reads during a flight and after landing. Confirm the current quest from the log. [#786](https://github.com/felipebarbosa4/whatnow/issues/786) [#785](https://github.com/felipebarbosa4/whatnow/issues/785)
- Alpha.372 distinguishes the cached price, current listing and checkout in ptBR and translates partial weapon stats. Compare one live quote and the equipped items in both locales. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Alpha.371 translates reputation progress, quest item counts, recipe requirements and 62 action cues in ptBR. Compare automatic ptBR and English with the same quest and character progress. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Alpha.370 uses measured trips for ready Twilight deliveries. Verify the final approach and a separate receipt. When time is unknown, check the destination in Details. [#778](https://github.com/felipebarbosa4/whatnow/issues/778)
- Alpha.369 sets aside unresolved quest item checks in Auto. Compare an available action and local map marker with an unconfirmed quest requirement. [#775](https://github.com/felipebarbosa4/whatnow/issues/775)
- Alpha.368 uses the selected journey for timed pickup estimates. Check an eligible flight against a measured Hearthstone trip with the same quest destination, then check the fare and countdown after changing the offer. [#772](https://github.com/felipebarbosa4/whatnow/issues/772)
- Alpha.367 reconciles carried daily and weekly quests across builds 71346 and 71427. Verify a visible quest, the current reset, the pin and the actual reward after updating. [#769](https://github.com/felipebarbosa4/whatnow/issues/769)
- Alpha.366 adds [Forever 71427](docs/validation/FOREVER_71427.md). Verify saved progress and fresh timing on the updated client. The alpha.365 file backup can guide only on 71346. [#766](https://github.com/felipebarbosa4/whatnow/issues/766)
- Alpha.365 prefers the nearby hand-in when two free solo quests tie at the same reset. Check the cue, explanation, local reward and remaining travel time on a live character. [#763](https://github.com/felipebarbosa4/whatnow/issues/763)
- Alpha.364 translates 498 guidance sentences and six templates. Verify the end of a play window, crafting limits and gear comparisons in both client languages. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Alpha.363 translates 65 travel explanations. Check flight, return and cooldown messages in both client languages. Native names, fares and commands should remain unchanged. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Alpha.362 compares timed flights and checks the total fare for a return. Only the current offer is reserved. Confirm multiple available landings at a live flight master. [#756](https://github.com/felipebarbosa4/whatnow/issues/756)
- The [timed gear matrix](docs/validation/FOREVER_71346.md#timed-comparison-by-talent-group) exercises all 27 committed groups on alpha.361. It covers 81 synthetic scope comparisons and 27 staged talent checks. Five groups retain neutral comparisons. Signed-in class and role checks remain open in [#713](https://github.com/felipebarbosa4/whatnow/issues/713).
- Alpha.361 adds `/whatnow report` and a Report button under Commands. Check the five reasons and manual copy on the live client. Feedback stays local and leaves the plan intact. [#752](https://github.com/felipebarbosa4/whatnow/issues/752)
- Alpha.360 opens the time choices from an expired or pending session cue. Verify left-click, right-click for Details and a dismissed resume question on a real login. [#749](https://github.com/felipebarbosa4/whatnow/issues/749)
- Alpha.359 checks bag slots and partial stacks before local gathering in Auto, Gold and crafting. Verify the action after a bag fills and a compatible stack unlocks. [#746](https://github.com/felipebarbosa4/whatnow/issues/746)
- Alpha.358 uses the native quest category for ready NPC deliveries without a waypoint, including PvP. Verify a matching hand-in and a controlled flight using the [redacted diagnostic](docs/INSTALL.md). [Content scope #170](https://github.com/felipebarbosa4/whatnow/issues/170) [#743](https://github.com/felipebarbosa4/whatnow/issues/743)
- Alpha.357 suggests a free solo hand-in without a waypoint when the open NPC conversation and visible quest log agree. Verify the cue, return to the previous task and native reward confirmation in game. The [34-quest Hunter simulation](https://github.com/felipebarbosa4/whatnow/issues/718#issuecomment-7708822260) took 2.974 ms per refresh on alpha.357 and 3.983 ms on alpha.347 by median. Live timing remains open. [#739](https://github.com/felipebarbosa4/whatnow/issues/739)
- Alpha.356 offers a free, nontrivial solo objective within 30 yards when a timed Auto route is unconfirmed and no local hand-in, recurring task or offer qualifies. Verify the native cue and route recovery after moving. [#198](https://github.com/felipebarbosa4/whatnow/issues/198)
- Alpha.355 translates the current and next unlock and access tabs in Brazilian Portuguese. Check native titles, unknown counts and tab width in-game. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- WN-T17 passed the [TomTom provider integration replay](docs/plan/ACCEPTANCE_MATRIX.md#tomtom-provider-replay) on alpha.363 with a simultaneous native marker. Timed Auto preserved the quest and deadline through both release orders, Pause and handoff. A signed-in handoff remains open in [#570](https://github.com/felipebarbosa4/whatnow/issues/570).

- Alpha.354 parses objective descriptions on demand. The [34-quest simulation](docs/validation/FOREVER_71346.md#auto-refresh-cost) retained all objective reads. Recheck actual timing and guidance in-game. [#718](https://github.com/felipebarbosa4/whatnow/issues/718)
- Alpha.353 favors less remaining work on matching single objectives at the same nearby waypoint. Verify the native progress line, explanation and separate receipt on the client. [#729](https://github.com/felipebarbosa4/whatnow/issues/729)
- Alpha.352 adds 118 Brazilian Portuguese messages and templates for crafting, prices, equipment and travel. Verify Details and the active cue in both client languages. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Alpha.351 skips ordinary hand-ins without a usable quest point. Verify the nearby marker, redacted guidance and separate reward after reload. [#724](https://github.com/felipebarbosa4/whatnow/issues/724)
- Alpha.350 prefers nearby ordinary objectives and compatible shared waypoints in Auto. Check the 30-minute choice, independent progress and hand-in after reload. [#721](https://github.com/felipebarbosa4/whatnow/issues/721)
- Alpha.349 avoids repeated map reads and ranking work inside a refresh. Compare the live cue and timing with the [synthetic benchmark](docs/validation/FOREVER_71346.md#auto-refresh-cost). [#718](https://github.com/felipebarbosa4/whatnow/issues/718)
- Alpha.348 keeps unconfirmed unlocks out of Auto. Check the guidance to a local offer, a ready hand-in and the next confirmed stage after a reward. · [#615](https://github.com/felipebarbosa4/whatnow/issues/615)
- Alpha.347 compares carried role gains for all nine classes and keeps competing replacements out of Next. Check a protected slot, a live PvP queue and the comparison in Details. [Class replay matrix](docs/validation/FOREVER_71346.md#carried-gear-in-auto) · [#713](https://github.com/felipebarbosa4/whatnow/issues/713)
- Alpha.346 prefers the larger confirmed coin reward between otherwise tied free solo hand-ins at the same nearby waypoint. Check the amount, Details and progression after a real hand-in. [#710](https://github.com/felipebarbosa4/whatnow/issues/710)
- Alpha.345 uses the remaining solo queue and match time for timed follow-ups. Only comparable runs with a later invitation count. A matching Field of Honor quest stays on its current queue. [#233](https://github.com/felipebarbosa4/whatnow/issues/233)
- Alpha.344 translates additional quest requirements, directions and weekly reward explanations in Brazilian Portuguese. Check automatic language selection and NPC and reward names on a live offer. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Alpha.343 keeps blocked chain, mail and weekly offers and quest-space checks behind usable objectives. The player can still pin a check. Alpha.342 requires zero completed encounters at entry and compatible clocks and wing evidence before learning a dungeon duration. [#615](https://github.com/felipebarbosa4/whatnow/issues/615) · [#702](https://github.com/felipebarbosa4/whatnow/issues/702)
- Alpha.390 passed 486 local packaged checks and both exact CI runs. The public ZIP, all 77 installed files and all 77 alpha.389 rollback files were verified. Its ZIP SHA-256 is `209db3d03446a2b6f246a23ee047aa3b5195fcd1086545d6a6567d2722ed682b`. [#11](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7828914167)
- The packaged replay covers startup and quest flow for all nine classes. A signed-in level-60 Hunter on alpha.347 confirmed automatic enUS. The 24 refreshes averaged 8.89 ms and peaked at 14.66 ms with up to 34 visible quests, 32 candidates and one queued step. Native tick average and peak were 0.285 and 20.476 ms, with 32751.6 KB reported. The refresh peak leaves little headroom at 60 FPS. [WN-S08 sample and limits](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7703881575)

## Known bugs and pending checks

- Timed Auto compares confirmed gear gains with strong local or remote farm opportunities. Verify actual yields, travel, supported purchases and the decision on a signed-in character. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)

- [Questie and QuestieDB review](https://github.com/felipebarbosa4/whatnow/issues/738#issuecomment-7708372144) found no public interface that confirms a live destination on its own. Keep native route checks and leave ambiguous spawns out of Auto.

- A one-time quest may never produce the three comparable character observations needed to estimate a duration. Unmeasured stages, unsupported encounters and travel handoffs can leave the full route time unknown. Verify a missing destination against a usable alternative in each content scope. [#608](https://github.com/felipebarbosa4/whatnow/issues/608) · [#285](https://github.com/felipebarbosa4/whatnow/issues/285)
- English is the primary language and fallback. Auto follows a `ptBR` client. Some optional copy still needs translation and signed-in verification. Use `/whatnow language enUS|ptBR|auto` and reload to apply a character override or restore detection. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
- Verify role-sensitive gear choices with confirmed talents, both language settings, UI scaling, and actual class-specific routes. Native market providers, imported prices and in-game settlement still need evidence. [Open bugs](https://github.com/felipebarbosa4/whatnow/issues?q=is%3Aissue+is%3Aopen+label%3Abug)

## Completed work and remaining gates

| Stage | Integrated in the candidate | Open acceptance |
| --- | --- | --- |
| M0 client and data | Build-scoped adapter and redacted diagnostics, reviewed source pack and explicit unknown states | Broader capability and live class coverage [#4](https://github.com/felipebarbosa4/whatnow/issues/4) · [#8](https://github.com/felipebarbosa4/whatnow/issues/8) |
| M1 planner and UI | Level-60 welcome, quiet resume, one default cue, optional details and next step, Auto policy and saved state | Exact-build welcome, rendering, reload and class/profile observations [#3](https://github.com/felipebarbosa4/whatnow/issues/3) · [#5](https://github.com/felipebarbosa4/whatnow/issues/5) · [#16](https://github.com/felipebarbosa4/whatnow/issues/16) · [#19](https://github.com/felipebarbosa4/whatnow/issues/19) |
| M2 travel | Covered map legs, flight quotes and reservations, measured routes, Hearthstone and selected class travel | Controlled live corridor with flight, arrival, reload and return [#10](https://github.com/felipebarbosa4/whatnow/issues/10) |
| M3 quests and unlocks | Covered quest lifecycle, daily and weekly occurrences, group preparation, unlocks and reputation | Native reset, history, readiness and completion checks for the covered activities [#7](https://github.com/felipebarbosa4/whatnow/issues/7) · [#18](https://github.com/felipebarbosa4/whatnow/issues/18) |
| M4a professions | Covered stock, rank, training, pattern and ingredient routes with spending and capacity checks | Native recipe, storage, vendor, auction and craft checks [#6](https://github.com/felipebarbosa4/whatnow/issues/6) · [#397](https://github.com/felipebarbosa4/whatnow/issues/397) |
| M4b gear | Covered item comparisons and vendor, quest, craft and drop pursuits | Native ownership, loadout, acquisition and class/role evidence [#17](https://github.com/felipebarbosa4/whatnow/issues/17) · [#518](https://github.com/felipebarbosa4/whatnow/issues/518) |
| M4c Gold | Covered farm measurement, timing, expense and sale evidence, and alternative review | Signed-in timed Gold run and Details review on the current candidate [#178](https://github.com/felipebarbosa4/whatnow/issues/178) |
| M5 release | Versioned deterministic package, provenance checks and compatible upgrade/rollback [#9](https://github.com/felipebarbosa4/whatnow/issues/9) | Case-level acceptance, signed-in smoke and timing, and release coverage sign-off [#11](https://github.com/felipebarbosa4/whatnow/issues/11) |

The [build evidence](docs/validation/FOREVER_71346.md) defines the candidate's supported content. The [case breakdown](docs/plan/ACCEPTANCE_MATRIX.md#acceptance-evidence-through-alpha363) records minimum evidence for 60 of 80 cases across releases. Twenty need in-game observations to reach that minimum. WN-T17 meets the provider integration minimum and still needs a live handoff, keeping 21 signed-in checks open. Native providers and individual import provenance remain open in [#554](https://github.com/felipebarbosa4/whatnow/issues/554).

## Focused in-game checks

### PvP timing and localization

Compare the live solo wait with Details, including the transition to an invitation. Verify that the matching Field of Honor quest keeps the queue and the measured follow-up clears when fewer than three comparisons qualify. On a ptBR client, compare the named Battlemaster and the required marks, rank and Honor in Details with the native values. Confirm the same action in English.

With fewer than three comparable solo invitations, check that Details shows the available history without a timed follow-up. After three comparable solo battleground runs, check a valid invitation at the timed allowance boundary and with an active armor pursuit. In a later confirmed match, check the remaining estimate and measured follow-up before and after the first comparison ceases to qualify.

### Travel and finish

In Feralas confirm two observed Hearthstone returns from the opposite verified shore to the current bind. With two matching return flight observations, check a marked finish after a ready hand-in in short and fitting windows. Check the current quote after the quest receipt and confirm the separate finish arrival.

### Dungeon visits

Track same-gate group dungeon visits in #285. For #702, compare a fresh entrance with an instance already in progress. Only the fresh run should add a timing sample after the verified return. Confirm the group, exact matching boss and return to the original gate while a nearby ready task is current. For Solakar, record whether a living target or nameplate and the matching death event are observable in Upper Blackrock Spire. During a later witnessed visit to the same boss, compare the estimate before defeat and after defeat and check a measured outside follow-up. Verify that the post-defeat allowance disappears on movement.

### Quests and attunements

Use three normal daily or weekly occurrences to verify the hand-in allowance, the selection at the session or reset cutoff and the combined forecast in Details. With a matching measured route, check the remote hand-in against a local alternative on both sides of the combined deadline. For a covered solo kill quest, record two incomplete counts before each matching reward and check the time estimate at the earlier count in the next occurrence. For a qualifying ready attunement with matched history, compare a fitting and shorter window and the measured follow-up.

### Stock and reporting

Check stock when the window fits a smaller batch and again when it expires. Attach only redacted evidence and link any newly reproduced defect to its owning Issue.

## Recovery history

[The previous checkpoint](https://github.com/felipebarbosa4/whatnow/blob/a125d80b7c702fb007308924fc652a10278543da/PROJECT_STATE.md) preserves the recovery audit, worktree inventory, earlier bugs, package hashes and QA links through alpha.342 and the alpha.343 candidate. For offline access, run `git show a125d80b7c70:PROJECT_STATE.md`. Keep the current checkpoint short and record release history in [Changes by alpha](docs/ALPHA_HISTORY.md). GitHub Issues remain the source of truth for status and acceptance.
