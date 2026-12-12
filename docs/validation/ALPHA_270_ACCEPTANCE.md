# Alpha.270 release acceptance checkpoint

**Recorded:** 2026-12-12 · **Runtime commit:** `1b1dfd679fa0da4e4ac72070d91d7e3506dbd033` · **Pack:** `forever-71346.152` · **Client build:** 1.60.1.71346, interface 16001

The release archive rebuilt byte-for-byte with SHA-256 `b6761805a8b20e0fa907c8ba7d9a365c99ded9c1cd3be0f4790fd2a5c0112b1f`. All 70 installed WhatNow files match alpha.270. All 70 files in the available rollback match alpha.269 at SHA-256 `dc30408d5c05cb7042d795c352e512a2713600e129130beb3a4ce0a82725bd9e`. The Forever executable supplied the installation path and version. [Alpha.270 package](https://github.com/felipebarbosa4/whatnow/releases/tag/v0.1.0-alpha.270) · [Release CI](https://github.com/felipebarbosa4/whatnow/actions/runs/48948787962)

## Checks repeated on the recovered runtime

| Check | Result and scope |
| --- | --- |
| Authoring catalog | Rebuilt and passed the 2026-12-08 snapshot validation, all 26 baseline regressions and the empty runtime check. The date identifies the snapshot. |
| Packaged runtime | 353 Lua 5.1 replay groups and the manifest check passed. The replay exercised upgrade and rollback with the exact alpha.269 ZIP. The pack revision and digest matched the predecessor. |
| Timed Gold | The packaged replay covered early and exact completion, delayed stock and wallet reads, a lost play clock, and replacement of an expired play window. The late read keeps the last confirmed sample and leaves the final target unconfirmed. [PR #520](https://github.com/felipebarbosa4/whatnow/pull/520) |
| Browser preview | Static transitions and rendered checks passed in Chrome 158 at 320 and 960 px. Keyboard, deliberate Details and Next, long destination, 200% text and waypoint distance were exercised with simulated data. |
| Issue workflow | All 11 self-test cases passed. |
| Current signed-in client | The owner returned a redacted in-world diagnostic reporting alpha.270, pack `.152`, build 71346 and level 60/60. This confirms the in-world load and deliberate diagnostic on the tested character. The report contains readable and unknown capability statuses. HUD rendering, preference and plan persistence, native route transitions and timed Gold need separate observations. [Native smoke and recovery evidence](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7651878653) |

## Acceptance case trace

The [80-case matrix](../plan/ACCEPTANCE_MATRIX.md) supplies the required outcomes and evidence. The [build evidence table](FOREVER_71346.md#candidate-evidence) names the fixture scenarios for individual cases. The table below indexes those scoped results against the current package and identifies the outstanding parts. Case ranges include both endpoints.

| Cases | Verified portion | Remaining acceptance |
| --- | --- | --- |
| WN-C01–C10 | Build and class rejection/fallback, common startup and progression replay for all nine class tokens, committed role/loadout handling, unavailable reads, scoped identity and evidence precedence. The native diagnostic shows explicit unreadable capability states. For C10, the catalog rejects an observation of the wrong field, and packaged gear and auction tests withhold unreadable effects and stale prices. | C02, C03 and C07 need broader live capability and class coverage. C10 still needs field-level source review where an advertised rule or effect depends on it. |
| WN-P01–P10 | First-use and below-cap fixtures, known and unknown prerequisite paths, required-cycle rejection, scoped time and deadline decisions, explicit pins, stable selection, refresh cancellation and conservative fallback. | P01 and P02 need native welcome and below-cap or transition checks. The planner coverage is limited to the exercised goals and dependency paths. |
| WN-A01–A12 | Scoped profession choices, recipes and stations, shared stock, stale storage, bounded output, affordability, exact gear restrictions, protected items, uncertain drops and alternative quest rewards. | A11 and A12 need native loot and reward-choice evidence. Keep profession and gear claims tied to exact reviewed recipes, items and roles. |
| WN-Q01–Q10 | Covered local offers, full quest log, lifecycle and distinct receipts, shared destinations, recurrence and rolling clocks, instance/character scope, group readiness and recovery. | Q03 and Q08 need native transitions. Q01 and Q05 need the applicable content, prerequisites and reset evidence for each activity advertised. |
| WN-G01–G08 | Scoped quotes, unsold stock and proceeds, costs and reserves, sample confidence, fallback and stable reroute decisions in the packaged replay. Alpha.270 adds the late-deadline sample cases under G03, G04 and G07. | Signed-in Gold timer and Details for #178, with review limited to the sampled sites and fees supported by current evidence. |
| WN-T01–T18 | Map frames, scoped live-shaped taxi offers and flight allowance, known and unknown bind and cooldown, usable class travel, passenger transfers, timed finish, native waypoint ownership and invalid routes. | T02, T04–T06, T09, T11, T14 and T15 need the relevant native route evidence. T17 exercises the native waypoint and manual handoff paths. Third-party provider compatibility has its own scope. |
| WN-S01–S06, WN-S08–S12 | Packaged cue and optional Details, pause, saved history, rerouting fallback, migration and rollback, bounded refresh, safe optional adapters and redacted diagnostics. The browser run adds simulated layout and keyboard evidence. The owner supplied the native copyable export for S10. | S01, S02, S04, S08 and S11 need native rendering, reload/route interruption, accessibility or client performance as applicable. Revised content and integrations require their own compatible-migration and adapter evidence. |
| WN-S07 | The release commit accepted a failed-check link as fact evidence. The authoring correction at `2bae555cdf9c085e233d7d15ca66a606a4107ef6` rejects that link, preserves earlier successful evidence and validates real conflicts. The original snapshot and all 27 catalog regressions passed. [Issue #521](https://github.com/felipebarbosa4/whatnow/issues/521) · [PR #522](https://github.com/felipebarbosa4/whatnow/pull/522) | Continue scoped source review when the pack changes. |

## Next native check

1. With the confirmed alpha.270 load, observe the default cue and optional Details. Use a previously configured character for quiet resume and a fresh cap-level character for the welcome and character defaults.
2. Observe one player-driven covered corridor. Record the current map and next leg, current taxi quote and selected flight, correct arrival, the preserved allowance, and the available return. Check reload and wrong-arrival recovery only when they can be observed without losing the player's progress.
3. Use an opted-in timed Gold run to check the ending observation and Details. Collect the bounded performance report using the [installation guide](../INSTALL.md) and record additional classes and domains as they become available. Record exact case IDs and outcomes in [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11).

The owner supplied the native report because the recovery session had file and process access and lacked the computer-use JavaScript session needed for direct window inspection. The repository records only the case evidence.
