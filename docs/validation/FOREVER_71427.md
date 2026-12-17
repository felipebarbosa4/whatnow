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

Signed-in checks remain open in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).
Start with a level-60 character on the ground. Verify the build, pack, class,
language, current cue and saved progress with `/whatnow diagnose` and Details.
Check flight offers and measured routes on the new build before relying on
timing. The [acceptance matrix](../plan/ACCEPTANCE_MATRIX.md) separates
simulations from observations on a signed-in client.
