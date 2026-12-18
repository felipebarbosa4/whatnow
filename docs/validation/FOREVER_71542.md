# Forever 1.60.1 build 71542

Reviewed 2026-12-17 for [#820](https://github.com/felipebarbosa4/whatnow/issues/820).

## Startup failure

Alpha.385 reported **Unsupported client** with `build=outside coverage` and pack
`forever-71427.155`. The active wowf installation record and running Forever
executable both identify 1.60.1.71542. The diagnostic itself omits the rejected
build. Replaying the published archive against that build reproduces the refusal.
The compatibility check stops before character reads, which explains the unknown
level and class.

## Scope

The [71542 UI export compared with 71427](https://github.com/Gethe/wow-ui-source/commit/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5)
changes the version marker, language dropdown callback handling and Camelot
store subscription handling. WhatNow uses neither handler. The diff contains
no generated API documentation changes. [Blizzard's December 16 hotfixes](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-december-16-2026)
include class and encounter adjustments. This review covers startup compatibility
only. Existing catalog sources retain their recorded scope. No new DB2 review
or gameplay measurements are implied.

Alpha.386 pack `forever-71542.156` accepts 71346, 71427 and 71542 under the
existing Forever project, version and interface 16001 checks. An observed
recurring quest can keep its accepted identity across these patches within
the same reset window. Duration estimates remain specific to the client build.

## Verification

The packaged replay exercises all nine class tokens, pins, completion receipts,
remaining time, flight spending, reset rollover and refusal of a different
project, interface or unlisted build. The 34-objective benchmark uses synthetic
data.

## Signed-in recovery

On December 17 the [redacted report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7827505199)
confirmed a level-60 Hunter on 71542 with alpha.386 and pack
`forever-71542.156`. Auto was active for both scopes with no pin. World
reads were enabled. The log, play window and position were readable and
automatic language selection followed enUS.

The selected quest had a point outside the named diagnostic categories and
no bearing. The map waypoint was clear. The report does not identify the
action or establish why no bearing was available. Route quality, reward,
duration and preservation of a particular saved session remain unverified.

## Combat and later guidance

On December 18, a level-60 Hunter on alpha.397 in Auto and Both with
automatic enUS and no pin reported [combat](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7838017462).
The play window was readable. Quest coverage, position, cash and Hearthstone
were unknown. The [later diagnostic](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7838024983)
showed enabled world reads, readable data in those fields and a mapped
non-quest task. Both reports used pack `forever-71542.156`.

The two snapshots cannot identify the first step after combat, the exact
activity, a manual pause, route quality, a hand-in or its reward.
[Issue #855](https://github.com/felipebarbosa4/whatnow/issues/855) tracks
the new diagnostic categories and their live check.

## Eastwall Tower

On December 18 the [signed-in Hunter report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7845317740)
confirmed alpha.400 with pack `forever-71542.156`, Auto, both content types,
automatic enUS and no pin. At level 60 the cue showed Find rugged leather at
Eastwall Tower, 755 yd away. Details named Noxious Plaguebats and asked the
player to measure their haul. The report confirms a mapped Gold action.
It does not establish a return, session length, arrival or competing options.

The public alpha.400 ZIP reproduced the detour on a synthetic map with
an open window and a 30-minute window. [#863](https://github.com/felipebarbosa4/whatnow/issues/863)
tracks the comparison with nearby work and explicit Gold.

[Installation and rollback](../INSTALL.md).
