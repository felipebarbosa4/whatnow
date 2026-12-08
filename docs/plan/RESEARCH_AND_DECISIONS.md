# WhatNow — research and product decisions

**Checked:** 2026-12-08 · **Scope:** original author/publisher documentation for design inspiration.  
Related: [#15](https://github.com/felipebarbosa4/whatnow/issues/15), [travel evidence](TRAVEL_SOURCES.md), [recommendation evidence](RECOMMENDATION_SOURCES.md), [existing source registry](../design/SOURCES.md).

These findings do not make WhatNow compatible with another addon's internal APIs. Generic manuals can describe a different WoW flavour. A listed Forever release is publisher evidence about that product, not a test of our integration. Guide texts, paid routes and third-party datasets are not copied into this repository.

## Original sources inspected

| Source | What was observed | Design consequence |
| --- | --- | --- |
| [RestedXP custom-guide documentation](https://community.restedxp.com/custom-guides/) | The author's format distinguishes conditional steps, class/race/version filters, quest progression and travel actions. | Keep typed steps and explicit applicability/dependencies. Author our own data and rules. |
| [RestedXP Forever update, November 3, 2026](https://community.restedxp.com/forever-guides-update-major-update/) | The author reports Forever-specific class, quest-log and dungeon-route changes. | Version quest capacity, class utility and route assumptions by ruleset; do not reuse Era constants silently. |
| [RestedXP Forever product page](https://shop.restedxp.com/forever/) | Different experiences and dungeon preparation are described; some feature coverage is explicitly presented as planned. | Support ordered goals and optional dungeon preparation. Do not equate a roadmap claim with complete route coverage. |
| [Zygor Travel System manual](https://zygorguides.com/support/manual/travel) | The author describes multiple transport methods and configurable travel preferences. | Compare complete itineraries and retain a user's preferred/forbidden modes. WhatNow's Hearthstone lookahead is our own proposed policy. |
| [Zygor interface manual](https://www.zygorguides.com/support/manual/interface.php) | The author documents a compact mode and step/action types. | Use a single minimal direction/destination cue and at most three words of English benefit/action copy under owner revision #21; keep planning detail on demand. The exact minimal layout is a WhatNow product choice, not a sourced guide feature. Do not copy interface artwork. |
| [Zygor Smart Injection System manual](https://www.zygorguides.com/support/manual/sis) | The Classic section describes catching up required prequests and explaining skipped/retained steps. | Resume from actual progress and preserve prerequisites after detours or level changes. The manual is inspiration, not Forever API evidence. |
| [Guidelime authoring wiki](https://github.com/max-ri/Guidelime/wiki/WriteAGuide) | The author describes guide steps and travel-completion limitations. | Verify intended arrival/bind identity instead of treating any transport event as success. Details are in the travel evidence ledger. |
| [TomTom author page](https://www.curseforge.com/wow/addons/tomtom) | Waypoints/arrow features and a Forever flavour are listed; project metadata lists All Rights Reserved. | Consider an optional installed-provider adapter, verify its public contract, own only our markers, and do not bundle its code without applicable rights. |
| [TradeSkillMaster price-source documentation](https://support.tradeskillmaster.com/which-price-sources-can-i-use-and-what-do-they-mean) | The author distinguishes listing-derived prices, recorded sales and dated realm/region observations. | Preserve price semantics, market identity and age; never label an asking price guaranteed gold. Provider fields and Forever support still need integration verification. |
| [Mobalytics: what to do at level 60](https://mobalytics.gg/wow-forever/guides/what-to-do-at-level-60) | The publisher's guide groups character setup, gear, professions, unlocks, reputation, PvP and gold as optional goals. | Use these as candidate goal domains. A guide's suggested order is not every player's mandatory route. |

## Retrieval limits

Some official Blizzard Forever pages were available as search-index excerpts while direct article retrieval failed. In particular, the class overview at [article 24304075](https://worldofwarcraft.blizzard.com/en-us/news/24304075/) identifies nine classes in the indexed text; [starter guide 24315280](https://news.blizzard.com/en-us/article/24315280/new-players-starter-guide-welcome-to-world-of-warcraft-forever) discusses profession/travel basics. This is weaker than a full article review and must not be upgraded to client verification. The domain ledgers record additional retrieval details. Exact current client APIs, cooldown durations, identifiers and race/faction restrictions remain verification work.

The [Zygor Forever archive](https://mail.zygorguides.com/archive/?package=ZygorGuidesViewerForever) surfaced dated route updates in search results, but the direct fetched page did not reliably expose the same dated entries. It is a review lead, not a pinned data release or sufficient basis for importing routes.

## Decisions that are WhatNow policy

The following are original design choices, not claims copied from a guide:

- Optimize a bounded player-selected session, including preparation and return.
- Compare Hearthstone use against preserving a later return option.
- Treat unknown facts as explicit verification needs and keep them out of executable routes.
- Separate profession suitability, switching costs and current profitability.
- Compare item usefulness separately from acquisition effort and availability.
- Keep liquid gold separate from unsold inventory valuation.
- Replan on meaningful changes, preserving valid current work and manual pauses.
- Prefer deterministic, explainable rules in a local runtime; no live LLM is required.
- Gate each release on declared content and client capability coverage.

## Citation and maintenance rules

Keep exact source URLs, retrieval method/date, scope and reuse status with accepted claims. Use concise original paraphrases and links. A page listing a feature is not a benchmark of its quality. No claim of a globally best guide, universally optimal profession, guaranteed profit or optimal route is established by this research.

Future data changes follow the existing [update policy](../design/UPDATE_POLICY.md) and [Issue workflow](../ISSUE_TRACKING.md). There is no running background research job. A maintainer must actually review a source before advancing its verification date.
