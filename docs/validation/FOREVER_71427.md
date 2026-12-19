# Forever 1.60.1 build 71427

Reviewed 2026-12-16 for [#766](https://github.com/felipebarbosa4/whatnow/issues/766).
The active `wowf` manifest and the local Forever executable both identify
`1.60.1.71427`. The [exported UI source change](https://github.com/Gethe/wow-ui-source/commit/28a0b3411eda620d36866662e04400b8d27cdd2f)
from [71346](https://github.com/Gethe/wow-ui-source/tree/733304ddcbc8d5253be566457fd2e95f59985d76)
changes only `version.txt`. The exported Blizzard UI, TOCs and generated API
documentation match. The addon still requires version 1.60.1, interface 16001,
a listed build and no conflicting project identity.

## What carries forward

Pack `forever-71427.155` retains the [71346 catalog and its limits](FOREVER_71346.md#supported-scope).
The build list is the only change to gameplay inputs. The comparison against
the previous archive removes only the declared addition of 71427 before
checking the timing digest. Measurements must still match the actual build.
Keep older samples and receipts in character storage. Expect estimates to
remain unknown on the new client until enough comparable runs are recorded.

The [December 11–16 publisher changes](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-december-16-2026)
include class and encounter tuning, raid gear and quest rewards, and alchemy
costs. Use current client stats, recipe requirements and quest receipts.
The Wild King objective in the pack does not establish which reward a player
received. The pack makes no new drop, alternate hand-in or recipe claims.
The DB2 export service denied the new trait table request. The static sources
retain their original build dates and have not been revalidated table by table.

## Verification boundary

The public alpha.365 ZIP failed activation with a simulated 71427 client.
The packaged regression starts on 71346, confirms a reward and pins the next
quest before switching to 71427 for each of the nine class tokens. It checks
diagnostics, the remaining 20 minutes of a 30-minute window, the pinned
objective, prior receipt and flight spending. It also checks refusal on a
different build, interface or project and restoration on 71346.
The timing regression separates old and new observations for the same quest.

## Signed-in Hunter

The [December 17 diagnostic](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7806440083)
confirms that alpha.368 loaded pack `forever-71427.155` on a level-60 Hunter.
Automatic language selection matched enUS. Auto included PvE and PvP with
no pin. The log was visible. Position, talent configuration, weekly and play
windows and chain history were readable. WhatNow owned navigation and the
game waypoint was clear.

The report showed `guidance=quest other`, `quest point=unknown` and
`direction=none`. [Alpha.368](https://github.com/felipebarbosa4/whatnow/blob/b871268416f0c60f91e0ad3c26861c67157337ce/addon/WhatNow/Main.lua#L291-L300)
groups several phases under this label. A subsequent view of Details
identified The Deserter with “Check quest items” and 58 min 19 sec remaining.
It showed a reputation benefit and the successor without confirming that
the required item was available. [#775](https://github.com/felipebarbosa4/whatnow/issues/775)
tracks the Auto selection defect. The [Forever quest entry](https://db.icy-veins.com/wow-forever/quests/8285)
identifies the tablet and recipient. Only the client can establish available
stock, readiness and a reward. No new performance sample was supplied.

### In-flight report

The [December 17 alpha.372 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7814441433)
confirms the same build and pack on a level-60 Hunter with automatic
enUS, Auto, both content scopes and no pin. The player confirmed taxi
travel. The report showed status guidance with no bearing. Cash and the
play window were readable. The quest log, talents, position, chain history,
weekly window and flight map were unknown. This is consistent with the
[early return during flight](https://github.com/felipebarbosa4/whatnow/blob/d4c0baba4db63032b34d176dcc0edbccb85b67aa/addon/WhatNow/Adapters/Forever.lua#L2634-L2653).
The report leaves the destination, fare, landing and grounded Auto choice
unverified. [#785](https://github.com/felipebarbosa4/whatnow/issues/785)
tracks the distinction between the flight map and a taxi ride.

### World reads and expired play time

The [alpha.374 diagnostic](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7815271796)
confirmed normal world reads on a level-60 Hunter, including the visible
quest log, position and play window. The player identified the active cue
as **Session time elapsed** and requested the option to add time.
The packaged expiry replay checks the prompt, dismissal, reload,
deferred opening after a taxi and combat, and selection of additional
minutes. Verify the prompt and next recommendation in game for [#792](https://github.com/felipebarbosa4/whatnow/issues/792).

### Automatic refresh benchmark

Run `python tests/benchmark_auto.py --build 71427 --objectives <alpha.376.zip> <alpha.377.zip>`
with the verified packages. The benchmark uses the shared synthetic client
setup and compares a 30-minute Hunter play window with 34 visible quests.
Omit `--objectives` to exercise the same route without monster counters.
The default benchmark build remains 71346 for historical packages.

With objective counters, the alpha.376 batches measured 2.571 and 1.927 ms
per synthetic refresh. Alpha.377 measured 2.282 and 1.920 ms with identical
223.70 KiB heap growth per refresh. Each run reports the median of seven
batches of 20 refreshes with collection suspended. A separate Lua call
trace counted 1,621 value-filter calls on alpha.376 and 1,281 on alpha.377.
Both packages read all 34 log entries, waypoints and objective rows and
selected the same ready hand-in. The batches without counters gave mixed
timing results. Measure signed-in frame time separately. [#718](https://github.com/felipebarbosa4/whatnow/issues/718)

## Withdrawing an Auto farm departure

On the published alpha.418 ZIP, a simulated free flight initially won over a ready 40 copper reward. A 10 copper fare reduced the farm estimate from 47 to 37 copper. Auto chose the delivery and released the quote. Visiting the farm independently still produced an arrival claim.

The alpha.419 replay checks single and shared payouts against the changed fare. It preserves the travel identity and budget when the offer returns. After the hand-in wins, an unrelated visit can still show the local material without claiming the player followed the original route. Verify actual route changes and separate credit in [#918](https://github.com/felipebarbosa4/whatnow/issues/918).

Check flight offers and measured routes on the new build before relying on
timing. The [acceptance matrix](../plan/ACCEPTANCE_MATRIX.md) separates
simulations from observations on a signed-in client.
