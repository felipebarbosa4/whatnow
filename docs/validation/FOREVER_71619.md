# Forever 1.60.1 build 71619

Reviewed December 22 for [#1243](https://github.com/felipebarbosa4/whatnow/issues/1243).

The active wowf installation record and the Blizzard-signed Forever executable both reported 1.60.1.71619. This changed during the alpha.524 rollout. Installation stopped before swapping the existing .523 directory. In simulated startup with build 71619, both published packages showed **Unsupported client**.

## Compatibility

The [71619 UI export](https://github.com/Gethe/wow-ui-source/commit/2b3f09328bec9bc7ccc08aa3a15090d0307d86ac) adds an optional TCP checkbox in Network settings and updates the version marker. The comparison with 71542 contains no generated API changes. WhatNow does not use this checkbox. [Blizzard's hotfix list](https://worldofwarcraft.blizzard.com/en-gb/news/24315281/wow-forever-hotfixes-november-23-2026) provides gameplay context. The review concerns startup only. All catalog facts retain their existing evidence scope.

Alpha.525 pack `forever-71619.161` adds 71619 to the existing list of 71346, 71427 and 71542. The project, version and interface 16001 checks remain in place. Visible recurring quests can retain their identity within the same reset window. Old durations remain scoped to the build where they were measured. The compiler reconstructs the prior build list before checking the four older timing digests.

## Combat and landing recovery

[Issue #1220](https://github.com/felipebarbosa4/whatnow/issues/1220) covers overlapping combat and control events. On the published .525 archive, a simulated delayed combat read followed by a control event cancelled the one-second recovery check. Reversing the signals also lost the check. The task remained visible without a fresh direction.

The .526 replay holds the same pinned objective across both orders for every class. It checks that an unrelated event cannot start or cancel a pending check, that a matching new interruption invalidates the old callback, and that overlapping restrictions share the 1, 2 and 5 second deadlines. Safe recovery uses fresh observations. No game event ordering or actual latency is inferred from this simulation.

## Listed gear rewards

On the published .526 ZIP, skipping the timer lost a nearby listed upgrade
in a simulated Hunter session. A second case showed the same Stamina gain
on two capes even when Block Value decided the choice. The .527 replay
covers [untimed delivery](https://github.com/felipebarbosa4/whatnow/issues/1248)
on simulated 71619 and [the deciding stat](https://github.com/felipebarbosa4/whatnow/issues/1249)
with both timer settings. It exercises all nine classes, competing rewards,
changed equipment, insufficient space, missing fees, mixed rewards,
ambiguous locations and independent receipts.

A separate offline check read one quest's finisher, spawn and zone mapping
from the installed Forever QuestieDB 1.1.16 provider in an isolated Lua 5.1
runtime. Replaying those fields with a synthetic character and synthetic
rewards produced a listed destination, bearing and **Claim gear upgrade**
without a speed sample. This checks the provider format only. It establishes
no in-game reward or signed-in behavior.

## Gear cards during interrupted reads

On the public .527 archive a simulated Hunter lost the displayed gain in
combat and on a taxi. The carried cape name appeared twice. A direct gear
delivery changed to **Turn in quest** in flight. Swapping two capes while
reads were suspended left **No verified task** after combat when the
inventory notification had yet to arrive.

The .528 regressions cover [task continuity](https://github.com/felipebarbosa4/whatnow/issues/1220)
and [bag recovery](https://github.com/felipebarbosa4/whatnow/issues/1196).
They check the held item, stat, hidden arrows and inactive tooltip target,
then the new equipped baseline or changed bag position. The simulated
order of events establishes no timing guarantee for the live client.

## Timed farm approaches

[Issue #1254](https://github.com/felipebarbosa4/whatnow/issues/1254) uses
synthetic maps, speeds, sample values and rewards. On the public .528 ZIP,
a farm 100 yards away displaced a ready 1 gold payment while its card lost
the value. On .529 at 5 yards per second, the 20 seconds of travel leave
100 of 120 seconds for work. The projected 500 to 600 copper becomes
416 to 500 after rounding. At 500 the farm holds the tie. At 501 the
payment wins. The fixture exercises all nine class inputs, both search
area shapes, the 50 percent threshold, movement, missing speed, short
windows and skipping the timer.

In the client, check the bearing, lower estimate, Details and crossover
during movement. The fixture establishes neither live earnings nor the
walkability of terrain.

## Open-ended local gold deliveries

[Issue #1257](https://github.com/felipebarbosa4/whatnow/issues/1257) covers
the case where skipping the timer preserved a low-value destination. In
a simulation the .529 package kept a 1 silver delivery 100 yards away
over 1 gold at 200 yards. It also preferred a native 3 silver point to
a 6 silver listed point at half the distance. On .530 the second quest
wins both comparisons. The planner uses confirmed payment per direct
yard, including with no speed reading. Tests exercise nine classes,
a shared native location, a single provider location, fees, missing
rewards, movement, combat and taxi recovery. Amounts are synthetic.

On a signed-in client verify the direction, payment, Details and
separate receipts before and after moving or landing.

## Quest gold cue through interruptions

[Issue #1260](https://github.com/felipebarbosa4/whatnow/issues/1260)
reproduced a single listed 600 copper delivery on the .530 ZIP. The
benefit became Reach turn-in when the other candidate disappeared and
Turn in quest on a taxi. The name and payment were absent from the cue.

The .531 simulation checks all nine classes on a narrow 286-unit
viewport, with and without a play timer. Combat and taxi retain the
mission and suppress the old value and direction. On recovery, a new
12,345 copper observation replaces 600. The local action takes over
at arrival. Two native payments at one stop show only the current
share on the cue and advance on separate receipts. All amounts are
fixtures. Verify actual text fit, icon, controls and revalidation in
the client. The [preview](../preview/quest-gold.svg) is illustrative.

### Timed farm returns (#1263)

In the synthetic client, the .531 archive kept a paid flight for Gold or
local work for Auto when a measured return came off cooldown without a
client event. Alpha.532 schedules a fresh comparison if the trip and
gathering still fit and the matching observations will remain current.
Replay covers a changed cooldown, a better flight, quote release, saving
the stone, the work cutoff, expiring history and recovery after combat.
Check the native timer and the actual trip in game under #11.

### Combat during travel (#1220)

The public .532 replay kept Use Hearthstone and the inn in combat on a
measured farm trip. A Druid teleport and a tram trip also kept their
transport instructions. Alpha.533 checks the material and the farm
destination in combat for all nine classes. The estimate and controls
disappear. The quest fixtures keep the quest title and hand-in objective
through combat. A cooldown change prevents a stale teleport suggestion
on recovery. These are simulated events. Check the native card, action
pointer, map and actual recovery under #11.

## Verification

The [release matrix](RELEASE_COVERAGE.md) covers the four builds, nine class tokens and two simulated factions. The upgrade replay checks pins, flight expenses, session time, quest receipts and rejection of an unlisted build. A separate local replay exercised a direct .523 to .525 upgrade and file rollback. Delayed combat and flight recovery run on simulated 71619.

Signed-in checks remain under [#11](https://github.com/felipebarbosa4/whatnow/issues/11). Verify the normal level-cap cue, session time, task continuity through a fight and flight, and current direction after recovery. [Installation and rollback](../INSTALL.md).
