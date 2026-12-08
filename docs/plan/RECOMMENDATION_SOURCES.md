# WhatNow — Recommendation research sources

**Reviewed:** 2026-12-08. **Task:** [#15](https://github.com/felipebarbosa4/whatnow/issues/15). This is a design evidence ledger. It does not import source content into the gameplay catalog, establish a functioning addon integration or claim in-client verification.

Primary means the original game publisher, tool author or guide publisher for the claim being made. A guide publisher is primary evidence for its own features and recommendations, not final authority for current game mechanics. Direct retrieval failures below are disclosed; a search-index excerpt is not a saved full-page snapshot. No source hashes were collected and none are invented.

## REC-S01 — Official class roster

- Publisher: Blizzard Entertainment.
- Title: *Create the Hero You Want to Be in World of Warcraft: Forever*.
- URL: https://worldofwarcraft.blizzard.com/en-us/news/24304075/erschafft-den-helden-der-ihr-sein-wollt-in-world-of-warcraft-forever
- Evidence: official article's indexed class matrix names Druid, Hunter, Mage, Paladin, Priest, Rogue, Shaman, Warlock and Warrior and distinguishes faction/race combinations.
- Retrieval: official-domain search result inspected; direct article fetch failed. Current live-client roster remains a separate verification.
- Design use: a versioned initial class coverage matrix and capability-driven extension. The matrix does not establish spec performance, gear weights or the availability of a particular character's abilities.

## REC-S02 — Official profession model

- Publisher: Blizzard Entertainment.
- Titles: *New Player’s Starter Guide: Welcome to World of Warcraft: Forever* and *Gather Around the Campfire in World of Warcraft: Forever*.
- URLs: https://worldofwarcraft.blizzard.com/en-us/news/24315280 and https://worldofwarcraft.blizzard.com/en-gb/news/24301516
- Evidence: indexed official text describes two primary and all three secondary professions, recipe/material/tool requirements and profession-associated camp features.
- Retrieval: official-domain search text inspected; direct camp article fetch failed. No current character skill, recipe or camp facility was observed.
- Design use: separate primary-slot constraints, secondary goals, recipe graphs and facility availability. Keep slot/cap/cooldown details in ruleset data and revalidate after updates; no particular camp recipe is made actionable here.

## REC-S03 — Official Legacy system

- Publisher: Blizzard Entertainment.
- Title: *Get to Know the World of Warcraft: Forever Legacy System*.
- URL: https://worldofwarcraft.blizzard.com/en-us/news/24307383/scopri-il-legacy-system-di-world-of-warcraft-forever
- Evidence: indexed official article distinguishes account-earned Legacy Points from per-character allocation and discusses profession-related progression.
- Retrieval: official-domain search text inspected; direct fetch failed.
- Design use: track account scope and character-selected benefits separately. Neither another character's professions nor an account point balance proves this character's recipes, inventory or chosen perks. Current caps and specific perk effects are not seeded from this design.

## REC-S04 — Official hotfixes

- Publisher: Blizzard Entertainment.
- Title observed: *WoW: Forever Hotfixes — December 7, 2026*.
- URL: https://worldofwarcraft.blizzard.com/en-us/news/24315281
- Evidence: current indexed official text contains changes to class effects, item behavior and loot eligibility. It also explicitly distinguishes the intentionally unavailable repeatable Encrypted Twilight Texts reputation turn-in from other related quests.
- Retrieval: official-domain search result inspected; direct canonical URL retrieval failed. This is evidence for why version-scoped validation matters, not a complete imported hotfix feed.
- Design use: reject mechanically incompatible Classic advice and invalidate only affected capability/acquisition/quest records. No farm, probability, damage model or reset schedule is established by the example.

## REC-S05 — RestedXP custom guide model

- Publisher: RestedXP.
- Title: *Custom Guides*.
- URL: https://community.restedxp.com/custom-guides/
- Retrieval: full page opened on 2026-12-08; source provides a public guide-authoring reference.
- Evidence/design use: conditional class/race/level filtering, objective-specific steps, inventory requirements and dependencies are useful patterns for an explainable step system. WhatNow defines its own contracts and preserves player control. The documentation's commands and auto-interaction features are not a promise that WhatNow can or will execute them.
- Reuse: no route scripts, guide text, paid content or copied tables are included. Public authoring documentation does not grant blanket rights to guide packages. No RXP dependency is required by this plan.

## REC-S06 — RestedXP Forever changelog

- Publisher: RestedXP; author shown as Brandung.
- Title: *Forever Guides Update — Major Update*; page date November 3, 2026.
- URL: https://community.restedxp.com/forever-guides-update-major-update/
- Retrieval: full page opened on 2026-12-08.
- Evidence/design use: the publisher reports changes for class-dependent travel, flight access checks, quest capacity, current item costs and grouping route options. These are concrete examples of why a route engine needs character context and versioned data. A changelog claim about its own guide is not live-client proof for WhatNow.
- Reuse: no waypoint route, quest sequence, paid guide or class-specific script is copied. Risky speed-run patterns mentioned by the source are not default WhatNow policy.

## REC-S07 — TSM price semantics

- Publisher: TradeSkillMaster; article by Gumdrops.
- Title: *Which Price Sources can I use and what do they mean?*; page update shown as November 19, 2024.
- URL: https://support.tradeskillmaster.com/which-price-sources-can-i-use-and-what-do-they-mean
- Retrieval: full page opened on 2026-12-08.
- Evidence: the author distinguishes auction-listing aggregates, dated minimum listings, regional sale-accounting data, material costs and the player's accounting history. Market listing value does not establish the eventual selling price.
- Design use: separate cash, realized sales, unsold inventory estimates and projected outcomes; keep price scope/freshness explicit. Do not interpret a provider's regional sale statistic as a guaranteed per-auction time-to-sale probability.
- Integration/reuse boundary: semantics inform our design; they do not establish that a particular field or API is accessible in the installed Forever client. No price feed, credentials or market scan was configured.

## REC-S08 — TSM Forever support announcement

- Publisher: TradeSkillMaster.
- Title: *TSM 4.15 brings WoW: Forever Support, plus New Desktop app*.
- URL: https://tradeskillmaster.com/news/tsm-4-15-brings-wow-forever-support-plus-new-desktop-app-1180
- Retrieval: official publisher search text inspected; direct article fetch failed. Search surfaced differing date labels in the article and news listing, so no exact release date is relied upon here.
- Evidence/design use: the publisher announces Forever support, making TSM a candidate optional provider to investigate. This does not verify WhatNow integration, provider contracts, regional data completeness, access costs or current installed version. The core must work without it.

## REC-S09 — Mobalytics level-60 priorities

- Publisher: Mobalytics; byline Mobalytics-Oli.
- Title: *What to Do at Level 60 — Gear, Dungeons & PvP — WoW Forever*; updated November 30, 2026.
- URL: https://mobalytics.gg/wow-forever/guides/what-to-do-at-level-60
- Retrieval: full page opened on 2026-12-08.
- Evidence/design use: the author's original guide organizes several endgame paths and discusses budget gear alternatives and overlapping goals. WhatNow uses that as inspiration for a goal-based portfolio with constraints. Editorial preferences are not a universal priority order or verified current item list.
- Reuse: no article text, tables, images, item rankings or routes are reproduced. Individual gameplay records still require scoped evidence and the catalog review process.

## Sources investigated but not established as dependencies

- TSM public-data page, https://tradeskillmaster.com/public-data: search excerpts were available but direct retrieval failed. No concrete feed contract, authorization, completeness, cadence or Forever market coverage was accepted into this plan.
- Questie source and the existing [SOURCES.md](../design/SOURCES.md) identify possible objective/data references. This work does not establish or copy a Questie integration contract. The existing provenance/license review remains necessary before any data import.

## What these sources do not establish

They do not establish a current “best profession” for every class, verified stat weights for all builds, guaranteed gold/hour, a current auction price, a universal item ranking, exact quest availability for the user, learned recipes, chosen Legacy perks or live completion. Those are either future researched data packs, current character observations or explicit player preferences.

All ranking, reservation, fallback and example arithmetic in [RECOMMENDATION_SYSTEMS.md](RECOMMENDATION_SYSTEMS.md) is original proposed product logic. Synthetic examples are test inputs, not measured game statistics. The maintainer must review relevant changes according to [UPDATE_POLICY.md](../design/UPDATE_POLICY.md); no updater has been scheduled by this work.
