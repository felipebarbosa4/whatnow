# Alpha.301 market-price acceptance

**Build:** Forever 71346 · **Pack:** `forever-71346.152` · **Case:** WN-G01 · **Evidence:** Core and adapter replay

WN-G01 passes at its specified Core scope on the public alpha.301 ZIP. An
origin-unconfirmed or stale cached quote cannot establish a confident local
cheapest option or profit ranking. This adds one scoped pass to the
[alpha.296 acceptance trace](ALPHA_296_ACCEPTANCE.md), bringing the total to
**57 of 80 cases**. The 23 cases needing signed-in evidence retain their
original scope. [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

| Covered path | Verified outcome |
| --- | --- |
| Provider ingress | A pre-348 Auctionator release, stale day age, unreadable metadata, missing functions or malformed prices leave the quote unavailable. Supported v1 values supply an advisory price and day age. [Provider evidence #554](https://github.com/felipebarbosa4/whatnow/issues/554) |
| Gold | The ordinary cue leaves cached price reads for optional Details. Conflicting cached prices leave the observed net-vendor comparison, selected farm and wallet intact. Details shows the selected item's price as cached. |
| Learned recipes | Carried stock, observed eligibility and skill tiers control normal selection. An unscoped material estimate above the budget prompts a price check without selecting a weaker recipe. Estimated spend, material values and spreads render in Details. [Learned recipe evidence #588](https://github.com/felipebarbosa4/whatnow/issues/588) |
| Reagents and patterns | A reviewed reagent vendor remains the default when available. A deliberate listing check survives cache changes. Pattern comparisons label the cached source and treat costs as estimates. The exact current checkout controls spending and a confirmed receipt controls advancement. [Reagent evidence #591](https://github.com/felipebarbosa4/whatnow/issues/591) · [Pattern evidence #594](https://github.com/felipebarbosa4/whatnow/issues/594) · [Deliberate choices #597](https://github.com/felipebarbosa4/whatnow/issues/597) |
| Mining | An eligible smelt can be reviewed under its explicit material budget. A mapped reagent check persists through repricing and expiry. The player still needs the exact current checkout to spend. [Mining evidence #499](https://github.com/felipebarbosa4/whatnow/issues/499) |

The reviewed Auctionator 359 item APIs expose a cached price and day age
without the quote's original realm, faction, auction venue or import
provenance. The installed accessors and database file match the publisher
archive. WhatNow keeps that origin unknown when showing an estimate. Native
provider behavior and original import provenance remain tracked in #554.
[Publisher archive review](https://github.com/felipebarbosa4/whatnow/issues/554#issuecomment-7663557211)

The focused audit used the public alpha.301 ZIP with SHA-256
`9c2fe0c922bf532f3d0f1955460e9e3e811e6531e5554577da7627242f07c419`,
exact alpha.300 rollback, the [Lua 5.1 replay](../../tests/replay.lua), and
review of all three runtime consumers of the cache. The conflicting
Gold quotes are synthetic values chosen to contradict the observed farm
comparison. They are not market observations. The original release replay
and exact main CI remain available. [Package QA](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7671779800)
