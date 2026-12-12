# WhatNow project state

**Checkpoint:** 2026-12-12 · **Current candidate:** `0.1.0-alpha.284` · **Pack:** `forever-71346.152` · **Last signed-in build:** [0.1.0-alpha.270](https://github.com/felipebarbosa4/whatnow/releases/tag/v0.1.0-alpha.270)

The scoped M0–M5 addon targets WoW: Forever 1.60.1 build 71346, interface 16001. Alpha.284 compares measured Gold farm alternatives after the offered fare and measured travel time. Its timed farm review shows observed wallet costs, vendor value and remaining uncertainty. QA #11 records the archive, integration head and installation evidence. [Gold comparison #552](https://github.com/felipebarbosa4/whatnow/issues/552) · [Releases](https://github.com/felipebarbosa4/whatnow/releases) · [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

## Recovered work

- At recovery, local `main`, remote `main` and the release tag pointed to the same runtime. The root and all four registered auxiliary worktrees were clean, the stash was empty and there were no open PRs or GitHub milestone objects. M0–M5 are the delivery stages defined in the [handoff](docs/plan/CODEX_HANDOFF.md).
- The diagnostic worktree is at integrated commit `e61ec37`. The worktrees for #401 (`5db8633`), #289 (`5aca289`) and #397 (`4ca86ad`) retain patch-equivalent commits integrated through #406, #470 and #400 respectively. Their branches, worktrees and existing ignored artifacts are preserved.
- The original foundation, all-class design and autonomous delivery contract were integrated under #1, #15 and #21. [Epic #2](https://github.com/felipebarbosa4/whatnow/issues/2) holds roadmap status. [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11) holds acceptance evidence and the next executable check.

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

The [build evidence](docs/validation/FOREVER_71346.md) defines the candidate's supported content. The [alpha.282 acceptance trace](docs/validation/ALPHA_282_ACCEPTANCE.md) maps all 80 [product scenarios](docs/plan/ACCEPTANCE_MATRIX.md) to the exact package and records the missing offline and signed-in evidence.

## Recovery verification

- Rebuilt alpha.270 byte-for-byte against the published SHA-256. Verified all 70 installed files and all 70 alpha.269 rollback files against their archives.
- Repeated 353 Lua 5.1 packaged replay groups, manifest and rollback verification, catalog snapshot validation, issue-link self-tests and Chrome layout and keyboard checks of the simulated preview. [Alpha.270 acceptance trace](docs/validation/ALPHA_270_ACCEPTANCE.md)
- The owner supplied the in-world diagnostic for alpha.270, build 71346 and pack `.152` at level 60. This confirms the exact load and diagnostic export on the tested character. The recovery session lacks direct game-window access. HUD, route, farm, performance and broader class checks require additional observations. [Native smoke and recovery evidence](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7651878653)
- Installed alpha.283 after Forever exited. All 72 installed files and all 70 files in the alpha.282 rollback matched their public archives. [Alpha.283 installation verification](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7654320661)
- Verified WN-A06 on alpha.283. A high estimate for the final craft cannot fund the first ingredient checkout. Current coin and observed bag materials let the two crafts advance. The compiler rejects an indirect cycle in a synthetic copy of the recipe inputs. [Craft funding #550](https://github.com/felipebarbosa4/whatnow/issues/550)

## Known bugs and pending checks

- Alpha.270 corrects late Gold credit. Alpha.276 also preserves the verified partial sample when an exact closing read is unavailable, with the target outcome unconfirmed. Signed-in deadline behavior remains open. [#178](https://github.com/felipebarbosa4/whatnow/issues/178)
- Gear Journal losing a pinned coin-vendor offer after the merchant closed is corrected in alpha.269. The signed-in pin and possession checks remain open. [#518](https://github.com/felipebarbosa4/whatnow/issues/518)
- Recipe alternatives without output room and ambiguous taxi offers have integrated fixes. Their native edge cases remain in QA. [#515](https://github.com/felipebarbosa4/whatnow/issues/515) · [#509](https://github.com/felipebarbosa4/whatnow/issues/509)
- Alpha.270 can combine timings for different landing frames. Alpha.271 requires the current landing for timed offers and future itinerary legs and preserves untimed departure checks. [#524](https://github.com/felipebarbosa4/whatnow/issues/524)
- Alpha.271 can suppress a usable ring when a competing item adds its own equipment limit to the shared slot observation. Alpha.272 keeps those flags local to each comparison. [#526](https://github.com/felipebarbosa4/whatnow/issues/526)
- Alpha.272 can recommend a unique ring alongside an equipped ring whose limit is unreadable. Alpha.273 keeps that pairing at review. [#528](https://github.com/felipebarbosa4/whatnow/issues/528)
- Alpha.273 can offer a full stock craft batch in a short session when a pack duration is missing. Alpha.274 uses the matching live cast duration or a covered pack duration and withholds the craft when timing is unknown. Signed-in timing remains open. [#530](https://github.com/felipebarbosa4/whatnow/issues/530)
- Alpha.274 can read a cosmetic class as the actual player class. Alpha.275 scopes class-specific planning and the class diagnostic to a verified base-class token. Native class observations remain open. [#532](https://github.com/felipebarbosa4/whatnow/issues/532)
- Alpha.276 can exceed the visible game width at a large cue scale and can truncate long destinations. Alpha.277 reflows the card when the viewport or text changes. Signed-in layout and keyboard checks remain open. [#535](https://github.com/felipebarbosa4/whatnow/issues/535)
- Alpha.277 can retain a timed travel cue after a supporting observation ages out. Alpha.278 rechecks current and forecast legs at their first relevant expiry. Signed-in corridor and return checks remain open. [#537](https://github.com/felipebarbosa4/whatnow/issues/537)
- Alpha.278 can keep a reaccepted quest retired if the acceptance event was missed. Alpha.279 uses confirmed active log evidence and the relevant reset scope to establish a fresh occurrence. Signed-in event ordering and reload remain open. [#539](https://github.com/felipebarbosa4/whatnow/issues/539)
- Alpha.279 can interpret a malformed saved flag as confirmed evidence. Alpha.280 shows `Needs check` and preserves the original save when a quest, progress or flight flag has an invalid type. The packaged replay also covers reload and the reservation for a valid unpaid fare. [#541](https://github.com/felipebarbosa4/whatnow/issues/541)
- Alpha.280 can hide the unfinished welcome after loading. Alpha.281 restores the same page and choices at a safe cap-level return and respects deliberate dismissal. Signed-in welcome and quiet resume remain open. [#543](https://github.com/felipebarbosa4/whatnow/issues/543) · [#188](https://github.com/felipebarbosa4/whatnow/issues/188)
- Alpha.281 can reconcile an uncertain fare on a stale taxi reading. Alpha.282 protects the pending fare through boarding, observes confirmed payment first and accepts reconciliation once the character is confirmed off the taxi. Signed-in travel remains open. [#545](https://github.com/felipebarbosa4/whatnow/issues/545)
- Alpha.282 can open a save with a malformed installed data pack. Alpha.283 checks the entire loaded pack before running the planner. The packaged recovery replay verifies the corrupt-pack part of WN-S06. [#548](https://github.com/felipebarbosa4/whatnow/issues/548)
- Alpha.283 can offer an affordable flight even when its fare and travel time erase a remote farm's measured advantage. Alpha.284 requires a positive net improvement in the same remaining play window and rechecks the cue as time runs down. Timed Details now show observed costs and conditional vendor value. Complete auction-based profit and the signed-in Gold check remain open. [#552](https://github.com/felipebarbosa4/whatnow/issues/552)
- The recovery audit corrected an authoring catalog error that accepted a failed or unperformed source check as fact evidence. The fix is integrated at `2bae555cdf9c085e233d7d15ca66a606a4107ef6` and the catalog passes 27 regressions. [#521](https://github.com/felipebarbosa4/whatnow/issues/521) · [#522](https://github.com/felipebarbosa4/whatnow/pull/522)
- [Open bug issues](https://github.com/felipebarbosa4/whatnow/issues?q=is%3Aissue+is%3Aopen+label%3Abug) retain the full scope and disposition of tracked defects.

## Resume here

1. Reconcile `main`, the current release and the latest [#11](https://github.com/felipebarbosa4/whatnow/issues/11) checkpoint. Keep this file short and update it when the verified runtime or next gate changes.
2. Confirm the installed build and base class in the player-requested diagnostic on a configured level-60 character. Install the latest verified candidate when Forever is closed and retain the verified rollback. [Installation and rollback](docs/INSTALL.md)
3. Record the bounded performance sample, HUD, Details, resume behavior, player-driven corridor, current farm deadline and applicable class/domain checks in #11. Use the diagnostic class row to index signed-in class observations. Use two matching landings for the timed-flight check. Check stock when the window fits a smaller batch and again when it expires. Attach only redacted evidence and link any newly reproduced defect to its owning Issue.
