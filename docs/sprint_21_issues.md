# Sprint 21 — findings register

**Sprint goal, as set at planning on 2026-12-22.** Sprint 21 is a Jira sprint on board 267, which the
PO creates and starts. Its planning page is Confluence 390692918. The PO approved the plan in
session (Q1–Q4, all YES):

- Q1, Q2: the list, in order: MES-221 → MES-259 → MES-256 → MES-257 → MES-260 → MES-261 → MES-255,
  with MES-258 as the stretch item. MES-221 is in epic MES-201, MES-255 in MES-209 and the rest in
  MES-118.
- Q3: gate 5 may run the mutation cases of `etcc_attribution_controls.exs` (MES-256). This changes
  the split ratified in MES-113. On 2026-12-31 the PO also allowed the 16 guard cases of the same
  script (MES-256, comment 38492).
- Q4: MES-261 stays limited to its 14 rows. The wider population is MES-262, in the backlog.

Blocks links: MES-259 → MES-256, MES-257 → MES-260, MES-261 → MES-262. MES-259 relates to MES-245.

> Stop a null tools/call reply killing the client; repair the red control scripts (etcc_tags waits
> for MES-245); run the attribution controls in gate 5; close the rows_drift residuals; settle 14
> HeaderMirror rows; decide on inherited Req defaults.

**Start state.** main = origin/main = `d4f0495`, `2.0.0-dev.132`. `mix hex.audit` (6b) is clean; the 6a
positive control was not run at planning. No ticket was assigned to a seat.

## Size survey at `d4f0495` (before the list was drafted)

Run in scratch copies under `env -i … --norc --noprofile` (EMFA_names=0).

| ticket | measured |
|--------|----------|
| MES-221 | Reproduced over a Bandit listener with `call_tool/3`: a 200 reply with `result: null`, and one with `error: null`, each kill the client with BadMapError in `input_required?/1`. A good reply does not. The 400 trigger was not run |
| MES-259 | 120 script/mode pairs run; see S21-1 to S21-3 |
| MES-256 | `etcc_attribution_controls.exs`: 5 of 5 mutation cases, 16 of 16 fail-closed conditions |
| MES-257, MES-260 | By reading: code sites confirmed |
| MES-261 | By joining committed `live_units` to the register, not by re-running mutations: 101 row/boundary pairs, 86 rows, 12 boundaries. It gives 12 for HeaderMirror (encode), where MES-242's plan measured 14 |
| MES-255 | By reading: one call site, `lib/mcp/transport/streamable_http/client.ex:286` |

## Merges

| version | ticket | commit | note |
|---------|--------|--------|------|
| `2.0.0-dev.133` | MES-221 | `e630e33` | Approved at `475b0ad`; one correction round for a CHANGELOG claim; approved at `bd72b55`. Also closes MES-42 |
| `2.0.0-dev.134` | MES-259 | `ea4c4ef` | Approved at `47a4cc0` after five correction rounds, one of them before review. Full control sweep at `17a4d82`: 145 runs, 57 min, 0 fail, 4 known red. MES-264 and MES-265 filed |
| `2.0.0-dev.135` | MES-256 | `cc85905` | Approved at `c9355a3`, no correction round. Gate 5 runs the 5 mutation and 16 guard cases. NB-1 and NB-2 (wording) go to MES-257. MES-266 filed |
| `2.0.0-dev.136` | MES-257 | `cc10045` | Approved at `f35d8a3`, no correction round. Also fixes a `--keep` crash that was not in the ticket (S21-15). NB-1 to NB-4 go to MES-260 |
| `2.0.0-dev.137` | MES-260 | `d00ac8d` | Approved at `ce0b38f`, no correction round. Takes in the four MES-257 review notes and the signal fix (S21-17). MES-267 filed; F1 to F3 go to it |
| `2.0.0-dev.138` | MES-261 | `bee4a16` | Approved at `f475edc`, no correction round. 12 rows re-decided, two recorded mutations widened, ET-CC stays 483. NB-1, NB-2 and NB-4 go to MES-262, NB-3 to MES-243 |
| `2.0.0-dev.139` | MES-255 | `10d95e7` | Approved at `47c010c` after one correction round (text only). PO ruling 2027-01-01. 17 tests, all ET-OUT; ET-CC stays 483. MES-268, MES-269 and MES-270 filed |

## Findings

**S21-1. A sixth control script is red at main, and no gate runs it.** `adjudications_controls anchors`
expects 127 citations anchored at one sha. The tree has 156 at four. By reading, it has been stale
since MES-163 and MES-165 (2026-10-12). The other reds are the five in MES-259: the three G30
dated-limb scripts, `crosswalk_dated` M8 and `etcc_tags`. It joins MES-259's scope.

**S21-2. A sweep of the control scripts depends on how they are launched.** The first pass at planning
gave false reds. An exported `MIX_ENV` reached child `mix test` runs, one fixture needs a git
identity, and `etcc_boundary_sweep_controls verify` needs a linked worktree. A script stopped by
SIGTERM exits 0, so the exit code alone does not show that it finished. The details are on MES-259.

**S21-3. `adjudications_controls swap-audit` has no result at main.** It is quadratic in the committed
rows: 71,631 pairs now, against the 9,453 in its header. At the rate measured on a 64-pair sample
(8-way, loaded host) a full run is about 12.7 hours, so the PM stopped it after 88 minutes. MES-259
decides what a sprint-end sweep runs instead. **Later result:** a pass at `103a0e7`, see S21-11.

**S21-4. MES-42 is closed by MES-221.** MES-42 (raised 2026-08-20, never in a sprint) owned the same
crash and asked for every response clause to be enumerated. MES-221 did that: 18 calls and 486
non-object replies, where the client died in 156 cases at `f661ceb` and in none after the fix.
`connect/2` died too, which neither ticket had named. Replies that are objects but malformed, and an
`:on_input_required` resolver that raises, still kill the client: MES-263.

**S21-5. Tagging a new ET-CC test turned `bucket_3_6_controls` red.** The script required the tagged tests to
equal the pinned register, so any ticket that tags a new ET-CC member would break it. No gate runs
it; CODE_CREATOR found it by running every script that reads the register. MES-221 sets the later
members aside by name, until MES-244 re-points the script.

**S21-6. Two backlog populations were understated.** MES-243 and MES-244 say 198 members. It was 199 at
`f661ceb`, by test name, and is 202 at `e630e33`. Both tickets carry a note.

**S21-7. The first red control dates from MES-161, not from MES-234.** CODE_CREATOR bisected each
script. The three crosswalk scripts went red at `bb68d9f` (MES-161) and stayed red under the dated
limb of `017fe10` (MES-234). `adjudications` anchors hid a second stale case, M4, behind its first
(`58cb0c0`, then `810f6c6`). `etcc_tags` has been red since `7ca2b07`. Five are repaired by MES-259;
`etcc_tags` is a recorded known red until MES-245.

**S21-8. The first runner read every process's environment.** Its search for leftover children opened
`/proc/*/environ`, against the rule adopted in Sprint 16 (pid and comm only). It printed process ids
and no value. The PM's dispatch had not repeated the rule. The runner now uses pid, state and parent
only. CODE_CREATOR also reported three looks by hand outside the rule. The rule now goes in every
dispatch, not only in review briefs.

**S21-9. A runner that classes failures needs its own review for false passes.** The review of MES-259
took five correction rounds, all for the runner and its text, none for the repairs. A sweep
stopped by SIGTERM exited 0. Two control modes printed a false verdict and passed, and a census of
135 runs found the same in seven more scripts. The sweep already caught four of those by their FAIL
line (MES-264, backlog); three were fixed. `swap-audit since` did not see a change to its own
exchange rule. A new mode could be left off the list with gate 5 green.

**S21-10. Suites run side by side need a TMPDIR each.** Some tests name their temporary directory with
`System.unique_integer/1`, which repeats across VMs. Five suites that shared one TMPDIR gave two
false failures on each of three seeds. ExUnit's own `tmp_dir` is a fixed path in the checkout, so each suite
also needs its own checkout. Seed sweeps must do both.

**S21-11. `swap-audit` passes at `103a0e7`, but its full run could not end by itself.** It finished
71,630 of 71,631 pairs. One `git` child had never reported its exit, and the task stream has no time
limit, so the run waited, silent and idle, until the PM looked. The PM took the finished results from a
crash dump, audited the missing pair, and ran the script's own final checks: 585 CLEAN pairs, equal to
the committed fixture. As a check on the dump, 1,585 pairs were audited again and all agreed. So the
last audited commit in `controls_sweep.json` rests on a result. MES-265 (backlog) adds a time limit and
progress output. A long run needs a watcher that checks CPU use, not only the end of its log.

**S21-12. One slow test can turn gate 5 red on any branch when the host is loaded.** In MES-256's first
seed round, 3 of 22 seeds failed on the K1-R/K1-R2 figures test in `adjudications_test.exs`, which
passed ExUnit's 60 s limit. MES-256 does not change that file, and host load was 47 to 61. The seeds
passed when run again, and first time in the review. The test took 27 s and 30 s in side-by-side
suites. MES-266 (backlog) gives it its own limit.

**S21-13. The guards mode counted any exception as a refusal.** With a `git` that always fails, the
script at `5125449` printed 16 of 16 and exited 0, because every case stopped on the pinned register
and not on its own guard. MES-256 makes each case name words of its own refusal; the same run now
reports 16 other exceptions and exits 1.

**S21-14. A container rebuild removes tools the gates need.** The rebuild before 2026-12-31 put hex back to
2.5.0, below gate 6's floor, and removed the pinned harness gate 7 needs from `/tmp/conf11`. The PM
restored both; the harness `dist/index.js` has the pinned sha256. The PO pinned hex 2.5.1 in
the image the same day: after that rebuild hex was 2.5.1, and only the harness had to be installed
again. Check both after every rebuild.

**S21-15. `--keep` reported a missing capture as drift.** When the suite wrote no rows file, both drift
tasks raised while copying it and exited 1, the status that means drift. Nothing covered the case.
CODE_CREATOR met it while listing the exits for the `/tmp` leak. MES-257 makes it a refusal, exit 2.

**S21-16. Printing the suite's own output can crash the task that prints it.** The suite writes the
bytes FF FE, and `Mix.shell/0` raises on bytes that are not UTF-8. The fake transcripts in the new
controls were clean text, so only the real capture in the `live` mode showed the crash, before
anything was committed. The fakes now carry those bytes.

**S21-17. Stopping a drift task looked like success.** At `a2f6439`, SIGTERM or SIGQUIT to either drift
task gave exit 0 and no verdict line. The MES-257 review saw it for SIGTERM, and MES-259 had fixed the same
fault in the control sweep. MES-260 makes both, and SIGHUP, exit 3 with a STOPPED line. Ctrl-C can
still exit 0, because Erlang does not let a program trap it. The `mix test` that the task started
runs on for about two to three minutes after a stop.

**S21-18. Most control scripts can share a temporary path with another run.** `System.unique_integer/1`
repeats across VMs: six fresh VMs gave 2562 four times. MES-260 reproduced the collision in both
drift scripts and moved them to one shared module. By reading, 18 more scripts have the pattern:
MES-267 (backlog). The control sweep gives each run its own TMPDIR, so runs started by hand are
the ones at risk.

**S21-19. A control can test the parts and miss the function that callers use.** The new controls for
the shared module call its two helpers and not `dir!/1`. The reviewer put the old defect back in
`dir!/1` and all 14 cases passed. MES-267 closes this before other scripts move to the module.

**S21-20. A test can name a producer it does not depend on, and a raise does not settle it.** Of the 14
rows in MES-261, 11 do not run the encoder in a way that matters: a raise in it leaves them green.
For two the attribution was right and the recorded mutation too narrow. The last one goes red on a raise
but not on an ordinary wrong value, because the test calls the encoder only to build its input.

**S21-21. Two rulings on attribution disagree at the edge.** 35238 keeps a producer whose mutant reddens
the row. 26070 asks whether its correctness is load-bearing for the assertion. On 2027-01-01 the PO ruled
YES for that last row: code that only builds a test's input is not a producer (MES-261, comment
38816). The review notes that 26070 keeps such code when the asserted value passed through it, so
MES-262 needs a PO answer on the general form before it applies the rule to about 100 pairs.

**S21-22. The `live_units` join cannot see a boundary's own tests.** It found 12 of the 14 rows. The other two are
in `header_mirror_test.exs`, which the join leaves out by design. MES-262 carries the suggestion
that the sweep record every reddened unit by test name.

**S21-23. The plan's own table contradicted its CHANGELOG text, and the PM accepted both.** In MES-255, plan
comment 39017 lists the global options that had no effect, and comment 39020 says the client applied every
option. The PM accepted the text as written. The reviewer found the contradiction by running the options on
main's code. User-facing text needs the same check against the measurements as a figure does.

**S21-24. A test passed every gate and seed, and depended on the length of `TMPDIR`.** The `:unix_socket` test of
MES-255 put its socket under `TMPDIR`, and a socket path has room for about 100 bytes. Only the control
sweep, which runs with longer temporary paths, turned it red. The gates all run with one short `TMPDIR`.

**S21-25. The client follows redirects to another origin with custom headers.** Measured in the MES-255 plan with no
global option set: on a 307 or 308 the second server receives the message and `x-api-key`, but not
`authorization`. It is filed as MES-268, and the choice of behaviour is the PO's.
