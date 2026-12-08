# Travel research sources and applicability

**Reviewed:** 2026-12-08. **Planning issue:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15).

These are original project/author sources used for design inspiration and technical caution. They do not establish current character access, all-class runtime support, complete Forever routes or permission to redistribute guide content. The design in [TRAVEL_AND_MAPS.md](TRAVEL_AND_MAPS.md) is WhatNow's proposed behavior. Existing curated game facts remain governed by [the catalog source registry](../design/SOURCES.md).

## Sources actually inspected

### T1 — RestedXP custom-guide documentation

- URL: <https://community.restedxp.com/custom-guides/>
- Publisher: RestedXP community/documentation site.
- Retrieval: full page opened through web search on the review date.
- Supported observation: the published guide language has class/race/game-version conditions, prerequisite-linked steps and separate commands for binding, Hearthstone use, flying and learning a flight point. It also describes cooldown-related conditions.
- WhatNow use: separate travel action types and observable completion; class/ruleset conditions stay explicit.
- Limits: examples span game variants. A documented guide command is not a verified public Forever client API. No guide text, route sequence or paid content is copied. Some documented automation is outside WhatNow's scope.

### T2 — Zygor Travel System user manual

- URL: <https://zygorguides.com/support/manual/travel>
- Publisher: Zygor Guides.
- Retrieval: full manual page opened on the review date; no login used.
- Supported observation: the manual describes routing across several transport methods, detailed directions, configurable transport preferences and flight-map destination guidance.
- WhatNow use: compare whole journeys, expose alternatives and provide a full route behind a compact current step.
- Limits: a general product manual does not certify every feature for the selected Forever build. Do not copy licensed route data or imitate its automatic flight execution. The page states All Rights Reserved.

### T3 — Guidelime author wiki

- URL: <https://github.com/max-ri/Guidelime/wiki/WriteAGuide>
- Publisher: Guidelime project wiki; page visibly edited November 21, 2026 when retrieved.
- Retrieval: full page and relevant travel sections opened on the review date.
- Supported observation: its travel section documents completion cases that do not verify the intended bind or destination. The guide language also separates coordinates from additional location markers.
- WhatNow use: confirm the expected bind/arrival rather than treating any similar event as completion; distinguish a target waypoint from a contextual map marker.
- Limits: this records what the documentation says, not a live audit of the current addon. No guide or implementation is imported.

### T4 — Guidelime project README

- URL: <https://github.com/max-ri/Guidelime/blob/master/README.md>
- Publisher: original Guidelime repository.
- Retrieval: full README opened on the review date.
- Supported observation: guides present steps, update recognized progress and retain manual confirmation for some activities. The README's Forever statement is forward-looking.
- WhatNow use: state-based progression and explicit manual confirmation remain useful even when observations are incomplete.
- Limits: do not turn a future-support statement into a tested integration claim. Other editions mentioned on the page are not Forever evidence.

### T5 — TomTom author project and source listing

- URLs: <https://www.curseforge.com/wow/addons/tomtom> and <https://www.curseforge.com/wow/addons/tomtom/source>
- Publisher: author's CurseForge project, listed under jnwhiteh.
- Retrieval: project page opened; source listing found in indexed primary-project results on the review date.
- Supported observation: the project advertises waypoints, coordinate displays and a destination arrow. The project page lists a Forever flavor and a December 2, 2026 release. It lists All Rights Reserved.
- WhatNow use: candidate optional waypoint presentation provider with explicit ownership and a non-provider fallback.
- Limits: install/version/API and Forever behavior must be validated before integration. No code, art or dataset is bundled. Third-party GitHub mirrors were not treated as authoritative API contracts.

### T6 — HereBeDragons original source

- URL: <https://github.com/Nevcairiel/HereBeDragons/blob/master/HereBeDragons-2.0.lua>
- Publisher: original Nevcairiel/HereBeDragons repository.
- Retrieval: original source page and indexed source excerpts inspected on the review date.
- Supported observation: its coordinate conversion and distance code distinguishes map/instance contexts and can return unavailable results for unsupported transformations.
- WhatNow use: retain frame identity, validate conversion results and distinguish geometric distance from graph traversability.
- Limits: the moving `master` reference was inspected but not pinned or executed for WhatNow. A later adapter must pin and review the exact version, license and selected client compatibility. No API name from this source is declared a tested Forever capability here.

### T7 — Flight Master: Forever author notes

- URL: <https://flightmasterforever.com/>
- Publisher: the route planner's own site, labeled an unofficial fan project.
- Retrieval: full page and travel notes opened on the review date.
- Supported observation: its author distinguishes estimated travel times from real fares and explicitly says Hearthstone and engineering cooldowns are not tracked.
- WhatNow use: treat cooldown state and future resource availability as separate inputs; expose timing uncertainty rather than inheriting a nominal travel option as currently usable.
- Limits: its fixed travel assumptions, spell levels, build claims and raw game-data coverage were not independently verified. Do not import them as authoritative mechanics or copy its map assets, route database or interface. Its stated upstream licenses do not establish rights for every asset.

## Additional leads deliberately not promoted to contracts

- **WoW-Pro syntax:** <https://www.wow-pro.com/wow-pro-addon-syntax/>. Search-index extracts from the author's page show separate travel steps, prerequisite and map conventions. Direct page retrieval failed in this session. This remains a reference lead, not a fully reviewed current API contract.
- **RestedXP-Navigator:** <https://www.curseforge.com/wow/addons/restedxp-navigator>. The author project page describes a navigation extension and travel-step handling. It is a separate project; WhatNow does not claim it is the official RestedXP navigation implementation, compatible with our future adapter or an approved source of route data.
- **Shortest Path Forever:** <https://www.curseforge.com/wow/addons/shortest-path-forever>. The author project page is a useful candidate for later comparison. No code/license/API or runtime validation was performed, so it is not a dependency decision.
- **Zygor website hostname:** opening <https://zygor.com/> failed through the research tool. The inspected manual is on `zygorguides.com`; no claim depends on the inaccessible hostname.

## Research-to-build gate

Before shipping any navigation adapter, record the actual installed client build, dependency release/commit, license terms, documented public interface, readable/unavailable data cases and an observed route test. Before shipping a catalog edge, establish its source, scope, coordinate frame, direction, prerequisite semantics and validity. Vendor claims and search snippets remain distinct from independently tested behavior.

This research created no source watcher, scheduler, downloader, installed addon or route-data import. Future source changes follow the repository's Issue-first review and [update policy](../design/UPDATE_POLICY.md).
