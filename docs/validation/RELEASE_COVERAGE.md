# WhatNow class coverage

**72 synthetic profiles passed** for 0.1.0-alpha.525 on WoW Forever with pack `forever-71619.161` and interface 16001.

ZIP SHA-256 `752057de40253699523caf7d63d4bc80e7a9b024062b0fbdbada5432c57285e8`

A + H means separate Alliance and Horde inputs in fresh Lua 5.1 clients. These inputs test class handling independently of faction. They make no claim about playable combinations, regional availability or live results. Region is unspecified.

| Class | 71346 | 71427 | 71542 | 71619 | Talent skill → comparison role | Book → quest → reward |
| --- |  --- | --- | --- | --- | --- | --- |
| Druid | A + H | A + H | A + H | A + H | 574 → Caster, 134 → Unassigned, 573 → Healer | 18364 → 7506 → 18470 |
| Hunter | A + H | A + H | A + H | A + H | 50 → Unassigned, 163 → Ranged, 51 → Unassigned | 18361 → 7503 → 18473 |
| Mage | A + H | A + H | A + H | A + H | 237 → Caster, 8 → Caster, 6 → Caster | 18358 → 7500 → 18468 |
| Paladin | A + H | A + H | A + H | A + H | 594 → Unassigned, 267 → Tank, 184 → Melee | 18359 → 7501 → 18472 |
| Priest | A + H | A + H | A + H | A + H | 613 → Unassigned, 56 → Healer, 78 → Caster | 18362 → 7504 → 18469 |
| Rogue | A + H | A + H | A + H | A + H | 253 → Melee, 38 → Melee, 39 → Melee | 18356 → 7498 → 18465 |
| Shaman | A + H | A + H | A + H | A + H | 375 → Caster, 373 → Melee, 374 → Healer | 18363 → 7505 → 18471 |
| Warlock | A + H | A + H | A + H | A + H | 355 → Caster, 354 → Caster, 593 → Caster | 18360 → 7502 → 18467 |
| Warrior | A + H | A + H | A + H | A + H | 26 → Melee, 256 → Melee, 257 → Tank | 18357 → 7499 → 18466 |

Each profile runs two separate Lua clients. The routine starts from a new character state with setup complete. Each JSON case includes the observed routine values.

## Class and quest scenario

- No guide at 59. At 60, complete the welcome, skip the timer, start Auto for 30 minutes, open settings, switch to Quests and back, reload with 29 minutes left, skip on return and reload without a timer.
- Check three committed talent groups separately. Mixed or staged talents leave the role unassigned. A chosen Tank override stays on its original loadout across reload.
- Ignore a cosmetic class and withhold class work when the base class is hidden. Advance on quest receipt, ignore a duplicate receipt, pause, reload, resume and abandon without credit.
- Reject eight other books. Hold the matching quest when its book, charge, readiness, Crescent Key or timed route is unconfirmed. Switch to a local reward and preserve manual review.
- Locate the book in a bag and backpack. Check scaled pointer placement and fallback on a closed bag, changed button, hidden geometry, lock, link change, pause, combat and open offer.
- On confirmed access, show the North entrance arrow and the reward item, reject the wrong wing and NPC, and use an indoor arrow only with a waypoint. Withdraw it when the marker disappears. Require the turn-in event for progress.
- Preserve progress on a simulated unsupported build.

## Equipment, gathering, crafting and travel scenario

- Auto locates the stronger cloak in backpack slot 2 and shows +5 Agility. Equipping it ends that review.
- On changing zones, Alliance goes to Jangolode Mine and Horde to The Merchant Coast. A full bag prevents gathering. A partial stack makes linen eligible again.
- Request three Linen Bandages, keep eight cloth protected and reserve only three more. Wait for the output before granting credit.
- Wait for observed Hearthstone readiness and respect the choice to save it. Withdraw an unreadable taxi fare between quotes of 40 and 55 copper. Closing the map spends nothing.
- Restore automatic Hearthstone guidance, simulate an arrival and require a separate quest receipt. Keep the observed craft completion.

**13 rejection checks** cover invalid build sets, missing and duplicate results, wrong profiles, malformed evidence, faction mismatch and incorrect spending.

## Limits and reproduction

The checks exercise guide text and frame state. Rendering, real inventory changes, server acceptance and the signed-in class matrix remain open under WN-C03. This matrix does not repeat every profession, farm, PvP or travel test for every class.

Run `python3 tests/run_coverage.py path/to/trusted.zip` from the matching checkout with Lua 5.1 or Python's lupa.lua51. The command executes the archive. Compare the digest above before using this snapshot for a release. CI retains the per-case JSON and Markdown with its ZIP.
