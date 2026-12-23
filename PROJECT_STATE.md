# WhatNow project state

**Checkpoint:** 2026-12-22 · **Current release:** `0.1.0-alpha.533` · **Pack:** `forever-71619.161` · **Last saved planner marker:** [alpha.522 on 71542](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7969971356) · **Latest versioned player report:** [0.1.0-alpha.513 on a level-60 Hunter](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7954390890)

[Alpha.533](https://github.com/felipebarbosa4/whatnow/releases/tag/v0.1.0-alpha.533) is installed for WoW Forever 1.60.1 build 71619, interface 16001. The verified backup is alpha.532, which also supports 71619. [Installation and rollback](docs/INSTALL.md) · [QA record](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7979329205) · [Changes by alpha](docs/ALPHA_HISTORY.md)

## Resume here

1. Check `git status -sb`, `git worktree list`, the [Epic](https://github.com/felipebarbosa4/whatnow/issues/2) and [QA](https://github.com/felipebarbosa4/whatnow/issues/11). Preserve the separate 55-line replay draft on `fix/693-budget-remote-hand-ins`. The remote hand-in fix was integrated in [#696](https://github.com/felipebarbosa4/whatnow/pull/696).
2. Compare the [current build notes](docs/validation/FOREVER_71619.md) with the installed Forever client. File verification is separate from signed-in execution. Preserve other addons, player files and the previous rollback.
3. First signed-in checks on 71619 cover the selected task through combat and taxi, then the arrow and reward after landing. Verify a 30-minute session, Skip timer, unused time on return and Add play time. Check a weekly pickup, its dungeon and LFG shortcut, then the next recommendation after completion. Use the [case matrix](docs/plan/ACCEPTANCE_MATRIX.md) and record evidence in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
4. Continue independent work from the [delivery contract](docs/plan/AUTONOMOUS_DELIVERY.md) and [handoff](docs/plan/CODEX_HANDOFF.md). Check open and closed Issues before changing code. Keep this summary short by replacing superseded evidence and adding one entry to [Changes by alpha](docs/ALPHA_HISTORY.md).

## Current changes and evidence

- [Alpha.533](https://github.com/felipebarbosa4/whatnow/issues/1220) keeps the objective and destination in combat before a travel leg. Check the quest title, hidden controls and refreshed travel after combat.
- [Alpha.532](https://github.com/felipebarbosa4/whatnow/issues/1263) rechecks timed farm travel when Hearthstone becomes ready. Verify the current task during combat and the fresh destination and fare on recovery.
- [Alpha.531](https://github.com/felipebarbosa4/whatnow/issues/1260) shows the current [quest payment](docs/preview/quest-gold.svg) and retains the objective during combat or a taxi. Confirm the refreshed amount and direction when guidance resumes.
- [Alpha.530](https://github.com/felipebarbosa4/whatnow/issues/1257) compares confirmed local gold per yard without a deadline. Verify the payment, destination and retained cue during combat or flight.

- Alpha.533 passed 655 packaged groups with the .532 predecessor locally and in both CI runs, 144 isolated scenarios on 72 profiles and 13 rejection checks. [QA evidence](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7979329205) covers the public archive and all 79 files in both the installation and .532 backup. SHA-256 `45bb8b24627cb08c1418e4a498932f1460b7f1ec1ce48efc15311b5a4d30c0da`.
- [Upgrade and rollback #1237](https://github.com/felipebarbosa4/whatnow/issues/1237) adds the published predecessor to PR and main replay. For alpha.533 the reviewed input is alpha.532. When advancing the addon version, rotate [the previous ZIP digest](tests/previous_release.sha256) in the same PR using the [release procedure](docs/design/UPDATE_POLICY.md#published-predecessor-in-ci). The offline candidate-only command skips predecessor checks.

The [class report](docs/validation/RELEASE_COVERAGE.md) exercises startup, quest credit, carried upgrades, linen gathering, protected crafting stock, Hearthstone readiness and changing flight quotes. These fixtures do not satisfy signed-in WN-C03. [Coverage scope](https://github.com/felipebarbosa4/whatnow/issues/1235)

The packaged replay covers startup and quest flow for all nine classes. A signed-in level-60 Hunter on alpha.347 confirmed automatic enUS. The 24 refreshes averaged 8.89 ms and peaked at 14.66 ms with up to 34 visible quests, 32 candidates and one queued step. Native tick average and peak were 0.285 and 20.476 ms, with 32751.6 KB reported. The refresh peak leaves little headroom at 60 FPS. [WN-S08 sample and limits](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7703881575)

## Known bugs and pending checks

- Recheck delayed position and quest charges [#895](https://github.com/felipebarbosa4/whatnow/issues/895), unverified quest destinations [#872](https://github.com/felipebarbosa4/whatnow/issues/872) and unmeasured gathering detours [#863](https://github.com/felipebarbosa4/whatnow/issues/863). The [outdoor idle cue](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7860732927) did not show which filter applied. The prior [Hunter observations](docs/validation/FOREVER_71542.md) do not establish current behavior.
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

The [build evidence](docs/validation/FOREVER_71346.md) defines the candidate's supported content. The [case breakdown](docs/plan/ACCEPTANCE_MATRIX.md#acceptance-evidence-through-alpha363) records minimum evidence for 60 of 80 cases across releases. Twenty need in-game observations to reach that minimum. WN-T17 meets the provider integration minimum and still needs a live handoff, keeping 21 signed-in checks open. The [Auctionator 360 check](https://github.com/felipebarbosa4/whatnow/issues/554#issuecomment-7875951899) confirms that cached prices still lack market origin. Native providers and individual import provenance remain open in [#554](https://github.com/felipebarbosa4/whatnow/issues/554).

## Recovery history

The [full state through alpha.530](https://github.com/felipebarbosa4/whatnow/blob/cbba5104ff8ab55984a541fb1b6e8b3094ddfce5/PROJECT_STATE.md) preserves the earlier release evidence and signed-in checks by domain. Read it offline with `git show cbba5104ff8ab55984a541fb1b6e8b3094ddfce5:PROJECT_STATE.md`. The current state links to GitHub Issues for acceptance and to [Changes by alpha](docs/ALPHA_HISTORY.md) for the release history.
