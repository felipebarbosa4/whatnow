# WhatNow design preview

[View the Gold card](quest-gold.svg) before, during and after an interruption. These are three states of one cue. The quest, NPC, amount and icon are illustrative. [#1260](https://github.com/felipebarbosa4/whatnow/issues/1260)

[Preview the current Hunter card](step-card.svg) for [#1143](https://github.com/felipebarbosa4/whatnow/issues/1143). This simulation uses a stand-in icon, browser fonts and the Beaststalker's Pants objective from the catalog. The game supplies its own fonts and item art. The older interactive demo below focuses on planner behavior.

This English GUI preview uses a simulated session. Its single cue demonstrates the addon's default presentation.

[View the alpha.392 design examples](folio.png) for the cue, Details, play time and Brazilian Portuguese resume prompt. This simulated sheet uses the original texture atlas with illustrative text, a stand-in icon, browser fonts and an invented landscape. The interactive page below demonstrates planning behavior separately.

## Open it

Open `index.html` in a modern browser, keeping `waypoint.png` and the `vendor/` folder beside it. There is no build step, server, account, or network dependency for the controls and icons. Source links open external reference pages only when selected.

The example starts after the character's welcome with an illustrative level-60 quest check. Click the cue to open Details and Next. The demo banner and combat switch identify the browser simulation.

Choose **Simulate waypoint** from the open cue to preview a flight master approach. The PNG is a browser copy of WhatNow's game texture. The simulated 125-yard run at 7.5 yards per second takes about 17 seconds. The time applies only to reaching the NPC. This example uses the same fixture as the flight network test and makes no claim about a live flight offer. [#1151](https://github.com/felipebarbosa4/whatnow/issues/1151)

## Explore the controls

- **Plan:** open goal, available-time, and group-preference choices.
- **View / Why this?:** inspect a check's reason, prerequisites, completion evidence, destination status, and source.
- **Pin as next check:** move a check to the front of the draft. A pending pin survives draft rebuilds while it still belongs to the selected goal. **Use preview plan** applies that draft to the compact card.
- **Defer:** remove a check for this browser session without counting it as completed.
- **Simulate completion:** advance the simulated step. **Up next** stays inside the open details.
- **Pause:** keep the current step. **Simulate combat** suspends the compact card; ending combat preserves a separate manual pause.
- **Data / Sources:** inspect the source references and the difference between catalog evidence and unavailable character observations.

Completed and deferred checks are remembered by their stable task identities for the current browser session. Opening **Why this?**, changing goals, and reapplying a plan do not reintroduce them. The completion count covers the session and excludes deferrals.

The login-resume checkbox demonstrates a proposed preference. Reloading the page resets the queue, completion/deferral history, pending pin, pause state, and settings; nothing is persisted.

## Check the session behavior

Run from the repository root:

```sh
node docs/preview/check_preview.cjs
```

This focused regression check executes the actual inline application JavaScript with a small DOM stub. It covers the completion/replan regression in [issue #13](https://github.com/felipebarbosa4/whatnow/issues/13), pending pins, manual pause through simulated combat, deferrals, goal changes, completion counts, empty drafts, and a fresh page load. It does not test browser rendering or replace manual browser verification.

## Scope and limitations

The small task list is an illustrative fixture. Its ordering demonstrates interactions; it is not the production recommendation engine and is not loaded from the repository's catalog database. Checks remain marked **Needs verification**. The preview does not claim a current weekly variant, real prices, exact travel time, coordinates, eligibility, or a working navigation arrow. No background updater is active.

The separate [Chromium check](../../tools/check_preview_browser.cjs) exercises
keyboard access and dismissal, hidden hover details, independent waypoint
placement at 320 and 960 pixels, 200% text size and a long destination. Run it with an installed Chromium
executable and the local `playwright-core` package directory. Screen-reader
and native game UI coverage are listed separately in the [acceptance record](../validation/FOREVER_71346.md).

## Local icon attribution

`vendor/lucide-icons.js` is a local subset of the installed **Lucide 1.8.0** package. It includes the exact upstream icon nodes and render functions for `compass`, `pause`, `play`, `check`, `book-open`, `hammer`, `pickaxe`, `swords`, `scroll-text`, `key-round`, and `shield`.

The selected ESM modules were concatenated, with their imports, exports, and source-map comments removed, and exposed through the small `WhatNowIcons` wrapper for direct `file://` use. Icon paths were not drawn or altered. No CDN request is made.

- Upstream: <https://github.com/lucide-icons/lucide>
- Package: <https://www.npmjs.com/package/lucide/v/1.8.0>
- License: ISC; identified Feather-derived icons also carry MIT terms. The complete upstream notice is included in [`vendor/LUCIDE-LICENSE.txt`](vendor/LUCIDE-LICENSE.txt).
