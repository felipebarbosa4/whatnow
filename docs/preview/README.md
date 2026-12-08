# WhatNow design preview

This is the English GUI preview for the design and data-planning phase. It is **not a WoW addon** and does not read or change a character, install anything in the game, or execute gameplay actions.

## Open it

Open `index.html` in a modern browser, keeping the `vendor/` folder beside it. There is no build step, server, account, or network dependency for the controls and icons. Source links open external reference pages only when selected.

The example is a generic, **simulated Hunter at level 58**. Applying a plan switches to a simulated level 60 planning state; it does not confirm a character's eligibility.

## Explore the controls

- **Plan / Preview a plan:** open goal, available-time, and group-preference choices.
- **View / Why this?:** inspect a check's reason, prerequisites, completion evidence, destination status, and source.
- **Pin as next check:** move a check to the front of the draft. A pending pin survives draft rebuilds while it still belongs to the selected goal. **Use preview plan** applies that draft to the compact card.
- **Defer:** remove a check for this browser session without counting it as completed.
- **Simulate completion:** advance **Current step** and **Up next**, using explicit demonstration clicks rather than game observations.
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

The layout is designed to adapt to narrow screens and the browser's light/dark appearance. Static checks and focused JavaScript state-transition checks were run; browser rendering, layout measurements, and keyboard/screen-reader behavior have **not** been verified in a running browser in this environment.

## Local icon attribution

`vendor/lucide-icons.js` is a local subset of the installed **Lucide 1.8.0** package. It includes the exact upstream icon nodes and render functions for `compass`, `pause`, `play`, `check`, `book-open`, `hammer`, `pickaxe`, `swords`, `scroll-text`, `key-round`, and `shield`.

The selected ESM modules were concatenated, with their imports, exports, and source-map comments removed, and exposed through the small `WhatNowIcons` wrapper for direct `file://` use. Icon paths were not drawn or altered. No CDN request is made.

- Upstream: <https://github.com/lucide-icons/lucide>
- Package: <https://www.npmjs.com/package/lucide/v/1.8.0>
- License: ISC; identified Feather-derived icons also carry MIT terms. The complete upstream notice is included in [`vendor/LUCIDE-LICENSE.txt`](vendor/LUCIDE-LICENSE.txt).
