# WhatNow project state

**Checkpoint:** 2026-12-18 · **Current release:** `0.1.0-alpha.419` · **Pack:** `forever-71542.156` · **Last confirmed active:** [0.1.0-alpha.415 on a level-60 Hunter](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7858817180)

[Alpha.419](https://github.com/felipebarbosa4/whatnow/releases/tag/v0.1.0-alpha.419) is installed for WoW Forever 1.60.1 build 71542, interface 16001. The verified rollback is alpha.418. [Installation and rollback](docs/INSTALL.md) · [QA record](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7860494819) · [Changes by alpha](docs/ALPHA_HISTORY.md)

## Resume here

1. Check `git status -sb`, `git worktree list`, the [Epic](https://github.com/felipebarbosa4/whatnow/issues/2) and [QA](https://github.com/felipebarbosa4/whatnow/issues/11). Preserve the separate 55-line replay draft on `fix/693-budget-remote-hand-ins`. The remote hand-in fix was integrated in [#696](https://github.com/felipebarbosa4/whatnow/pull/696).
2. Continue independent work without waiting for a player report between alphas. Prioritize a useful Auto decision for the available time. Compare a verified role upgrade, the complete ready stop and a measured farm after travel. Check the winning cue, its reason in Details and the next decision after each receipt. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)
3. Keep signed-in checks separate. On a safe login verify the 30-minute choice and unused time on return. In a raid check **Add play time** and the personal save. The [combat observation](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7860209808) showed one cue in Scholomance. It did not identify the active version. [#607](https://github.com/felipebarbosa4/whatnow/issues/607) · [#615](https://github.com/felipebarbosa4/whatnow/issues/615) · [#907](https://github.com/felipebarbosa4/whatnow/issues/907)

## Current changes and evidence

The alpha.420 candidate measures comparable group dungeon visits in Auto without a selected route. Release and signed-in verification are pending. [#921](https://github.com/felipebarbosa4/whatnow/issues/921)

- Alpha.419 counts the run to a shared reward stop once. Verify the total, the separate receipts and the reason for a later independent arrival at a [discarded farm](https://github.com/felipebarbosa4/whatnow/issues/918). [#917](https://github.com/felipebarbosa4/whatnow/issues/917)
- Alpha.418 compares a free local hand-in with the high estimate for a measured farm. An unbooked [farm flight](https://github.com/felipebarbosa4/whatnow/issues/915) keeps its quote through a money refresh while the earlier quest stays saved. Verify the fare, estimated window, actual reward and next decision in game. [#913](https://github.com/felipebarbosa4/whatnow/issues/913)
- Alpha.417 prefers an eligible gear upgrade that pays at least as much as the coin-only option and takes no longer to reach. Check both payouts, the role gain, the travel estimate and the actual reward in game. [#910](https://github.com/felipebarbosa4/whatnow/issues/910)
- Alpha.416 shows Add play time at expiry. In a covered raid, check Details for the current personal save, extend the window and verify the outside task survives departure. [#907](https://github.com/felipebarbosa4/whatnow/issues/907)
- Alpha.419 passed 520 local packaged checks and both exact CI runs. The public ZIP, all 79 installed files and all 79 alpha.418 rollback files were verified. Its ZIP SHA-256 is `58fe3f927fad1f0ebb2d7c0690a1f764043d20521db91fdae19ca3c6d681349a`. [#11](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7860494819)
- The packaged replay covers startup and quest flow for all nine classes. A signed-in level-60 Hunter on alpha.347 confirmed automatic enUS. The 24 refreshes averaged 8.89 ms and peaked at 14.66 ms with up to 34 visible quests, 32 candidates and one queued step. Native tick average and peak were 0.285 and 20.476 ms, with 32751.6 KB reported. The refresh peak leaves little headroom at 60 FPS. [WN-S08 sample and limits](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7703881575)

## Known bugs and pending checks

- Recheck delayed position and quest charges [#895](https://github.com/felipebarbosa4/whatnow/issues/895), unverified quest destinations [#872](https://github.com/felipebarbosa4/whatnow/issues/872) and unmeasured gathering detours [#863](https://github.com/felipebarbosa4/whatnow/issues/863). The prior [Hunter observations](docs/validation/FOREVER_71542.md) do not establish current behavior.
- Timed Auto compares confirmed gear gains with strong local or remote farm opportunities. Verify actual yields, travel, supported purchases and the decision on a signed-in character. [#805](https://github.com/felipebarbosa4/whatnow/issues/805)
- The [QuestieDB integration](docs/validation/FOREVER_71542.md#optional-questiedb-destinations) uses the installed database with the current log. [Questie and QuestieDB review](https://github.com/felipebarbosa4/whatnow/issues/738#issuecomment-7708372144) found no public interface that confirms a live destination on its own. Keep native route checks and leave ambiguous spawns out of Auto.
- A one-time quest may never produce the three comparable character observations needed to estimate a duration. Unmeasured stages, unsupported encounters and travel handoffs can leave the full route time unknown. Verify a missing destination against a usable alternative in each content scope. [#608](https://github.com/felipebarbosa4/whatnow/issues/608) · [#285](https://github.com/felipebarbosa4/whatnow/issues/285)
- English is the primary language and fallback. Auto follows a `ptBR` client. [Further ptBR work is on hold by owner request](https://github.com/felipebarbosa4/whatnow/issues/611#issuecomment-7845317254). Preserve existing translations and automatic selection. Use `/whatnow language enUS|ptBR|auto` and reload to apply a character override or restore detection. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)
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

## Recovery history

The [alpha.418 checkpoint](https://github.com/felipebarbosa4/whatnow/blob/b52dece4fea78981c50df57bef427847af781b5b/PROJECT_STATE.md) preserves the previous recovery audit, earlier bug reports, detailed in-game checks by domain and release evidence. Read it offline with `git show b52dece4fea7:PROJECT_STATE.md`. Keep the latest evidence here and use [Changes by alpha](docs/ALPHA_HISTORY.md) for the full history. GitHub Issues own status and acceptance.
