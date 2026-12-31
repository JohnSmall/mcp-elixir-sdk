# End-of-Sprint Procedure

> **Moved verbatim from `CLAUDE.md` by MES-177** (lines 611-751 at e74bf3f; heading promoted
> one level). "The gate-6 applicability rule above" and gate 5 are in `CLAUDE.md`,
> *Definition-of-Done Gates*; "the two-step gate 6" (6a, 6b) is `docs/procedure/gate-6.md`;
> the push rule (D8) is `docs/procedure/publication.md`. **One content change, MES-177 AC7:**
> step 4's sweep cost ("~22 s per mutation cycle × 50 directions … 25–30 minutes", and "a
> 25–30 minute gate") is replaced by the figure measured on MES-174. **Step 6 was added by
> MES-240** and **step 7 by MES-259** after the move; neither is part of the moved text.

**Runs in the gap between sprints — after the last ticket is Done, before the next
sprint's first dispatch. PM-owned.** Seats run strict-sequentially, so at a sprint
boundary there is by construction no work in flight; that is what makes this the one
moment an advisory can be acted on without disrupting anything.

1. **Write up `docs/sprint_{N}_issues.md`** — the sprint's findings register.

2. **Dependency-advisory sweep.** Run the **two-step gate 6** (6a baseline sentinel,
   then 6b) against `main` at the sprint's final tip.

   - **The gate-6 applicability rule above does NOT apply here.** That rule is about
     *tickets*; this is a cadence sweep and it runs every sprint regardless of what
     changed. Do not skip it because no ticket touched `mix.lock` — the whole point
     is to catch advisories published against dependencies nobody touched.
   - **Two-step, never bare.** Known limitation 1 still holds: a bare `mix hex.audit`
     exits 0 over an outstanding advisory when the local cache is incomplete. 6a is
     what makes a green mean something.
   - **Record the result in `docs/sprint_{N}_issues.md`, including a clean one.**
     "Checked, and zero" and "never asked" read identically when only the answer is
     printed — so print the question.

3. **Any advisory becomes a Jira ticket. Do not fix it in place.** Raising it on the
   board is the reason this sits between sprints rather than inside one: it gets
   scoped, prioritised and scheduled like any other work, instead of being absorbed
   silently into whatever ticket happened to notice it.

4. **Boundary-liveness sweep** (added by MES-88 under PM ruling `26994`). Re-run the
   ET-CC boundary-liveness measurement against `main` at the sprint's final tip and
   diff it against the committed table:

   ```bash
   mix conformance.sweep --check
   ```

   - **Why it is here and not on a ticket.** The ET-CC register's `boundary` field and
     its liveness verdict are the register's only **measurements**; every other field
     is a judgement. A judgement goes stale when the *criterion* changes, and the
     criterion is under change control. A measurement goes stale when the *code*
     changes, which happens constantly and under none. `etcc_register.ex`'s guard 19
     validates the register against the **recorded table**, never the table against
     the **tree**, so it stays green while the verdicts under it rot. Nothing else
     re-runs the sweep.
   - **The per-ticket half is gate 8** (MES-175). `mix conformance.sweep --verify` checks,
     on every ticket that changes `lib/`, the ET-CC table or a guard source (the command is
     in `docs/procedure/gate-8.md`), that the `mutation_spec` anchors still resolve.
     It re-measures nothing, so liveness stays here (`docs/procedure/gate-8.md`).
   - **Cost, measured not assumed:** **119 min 26 s, measured on MES-174 (31981) at 1790 tests**, all of it on the
     critical path of whoever runs it. That is why it is a cadence check and not a
     per-ticket gate, the same reasoning gate 6's applicability rule uses.
   - **A verdict that has drifted fails loudly**, naming the direction, the old and
     new verdict, and the ET-CC register rows it would move. Like an advisory, it
     becomes a **Jira ticket** — it is not fixed in place.

   **The three-condition skip, and all three conditions are required.** The sweep may be
   skipped only when **all three** of these come back clean at the sprint's final tip:

   ```bash
   # (a) no lib/ change since the last sweep tip -- THREE dots, per the gate-6 rule
   git diff --name-only <last-sweep-tip>...HEAD -- lib/

   # (b) no change to the UNIT POPULATION since the last sweep tip
   git diff --name-only <last-sweep-tip>...HEAD -- test/ test/support/ conformance/lib/

   # (c) this HOST is the host the committed table was measured on. Exits 0 on a match
   #     and 1 otherwise; prints both fingerprints either way. Seconds, no sweep.
   mix conformance.sweep --host
   ```

   **Either diff non-empty, or `--host` nonzero ⇒ run the sweep.** Condition (b) is not
   belt-and-braces. L1 — the liveness proxy — quantifies over the **suite**, not over
   `lib/`, so a **test-only** change moves a verdict in either direction: a new unit
   outside a dead direction's own-tests that reddens under its mutation raises the live
   count above zero (dead → live), and deleting the last such unit drops it to zero,
   firing L2's mechanical trigger (live → dead). *"`lib/` unchanged ⇒ no verdict moved"*
   is **unsound**, and it was in use here until MES-88 measured the population moving
   **979 → 1021 with `lib/` byte-unchanged**. This is ratified criterion, not local
   practice: `docs/conformance/etcc-membership.md` §2.3(e) as extended,
   `[authored 26988 | ratified 26995]`.

   **Condition (c) exists because (a) and (b) are `git diff`s and the population is not a
   function of the repository.** `test/test_helper.exs` excludes the three
   `:requires_live_harness` conformance tests where `node` or the pinned harness is
   absent — deliberately, per MES-56, because a silent skip reads absence as
   satisfaction. Measured on MES-88 at **one unchanged tip, with (a) and (b) both
   empty**: `13 doctests, 1021 tests, 0 failures` with `node` on PATH and
   `13 doctests, 1018 tests, 0 failures (3 excluded)` without. Two conditions alone would
   therefore permit a skip on a host whose population is not the one the verdicts were
   taken on, and **both commands would print nothing while it happened**. `--host`
   compares this host's fingerprint against the one the committed table's generated
   `control` block records, and is **fail-closed**: it refuses the skip when the
   fingerprints differ, when no host is recorded, and when the current one cannot be read.
   "I could not tell" means *run the sweep*. Shown firing — on a real host difference,
   not a fabricated string — by
   `mix run conformance/controls/etcc_boundary_sweep_controls.exs host`.

   **Record the result in `docs/sprint_{N}_issues.md`, including a skip** — with all
   three commands and all three outputs, **the host fingerprint among them**, not just
   the conclusion. "Checked, and zero" and "never asked" read identically when only the
   answer is printed; and "checked, and zero" without the host does not say *where* it
   was zero.

   **What this cadence gives up, stated because a rule that states only its benefit is
   not honest.** Between sprint boundaries a merged `lib/` change can rot a verdict and
   nothing notices — guard 19 goes on passing over the rotted table, which is the exact
   failure MES-88 was raised for, merely **bounded to one sprint instead of forever**.
   That is a bound, not a guarantee. The trade is taken because a ~2-hour gate on a
   ticket that touches no `lib/` file yields no information about the work under review,
   and because a verdict that rotted mid-sprint is not the reviewing seat's to fix.

   **And what condition (c) does not do.** It makes a *skip* answer for the host. It does
   **not** stop a sweep being **run** on a host where the exclusion fires: that run
   measures 1018 units instead of 1021 and records a table taken over the smaller
   population. That is now **visible rather than silent** — `control.host` records
   `harness=unavailable` and every `suite_summary` carries `(3 excluded)` — and the next
   `--host` refuses a skip against it, so it cannot propagate. Whether the sweep should
   additionally **refuse** an incomplete host, the way `CLAUDE.md` already says a run
   reporting "3 excluded" is not a complete gate 5, is a policy question and is not
   settled here.

5. **Publication sweep** (added by MES-95; run point (c) of the push rule, D8).
   Run `mix origin.sync` against `main` at the sprint's final tip and record its
   output in `docs/sprint_{N}_issues.md`.

   - **Never skipped, and it has no applicability rule.** It costs seconds and is
     read-only. The question it answers — *is what we hold what we published?* — is
     a function of `origin` and wall-clock, not of what any ticket changed, so no
     diff over the sprint's commits can excuse it. That is the same reason the
     dependency sweep at step 2 ignores the gate-6 applicability rule.
   - **Record it, including a clean one.** "Checked, and zero" and "never asked"
     read identically when only the answer is printed.
   - **A red becomes a Jira ticket only if the remedy is more than the push.**
     Ordinarily it is not: `git push origin main` and the missing tag close it on
     the spot, and the finding belongs in the sprint's register as a lapse of the
     merge gate. A red that the push does **not** fix — C3, C4-as-different-object
     or C5 — is a damaged tag or a rewritten `main`, and that is a ticket.

6. **Test-rows drift sweep** (added by MES-240). At the sprint's final tip, with the tree
   clean and `node` on `PATH`, capture the suite afresh and compare it with the committed
   `docs/conformance/etcc-exunit-rows.json`:

   ```bash
   mix conformance.rows_drift
   ```

   It runs `mix test --seed 0` with `MCP_ETCC_ROWS` naming a file in a private, freshly
   created temporary directory, never the committed one, and compares the unit keys both
   ways (added, removed, moved to another file). On every shared key, including one that
   moved file, it compares `line` (delimit drift), `describe`, `test_type`, `tags` and
   `status`. A key that moved and changed line is reported under both `moved` and
   `relined`. The comparison and its guards are in `MCP.Conformance.RowsDrift`. No
   output path (`--keep`, `--json`) may name the committed file by any route (a symlinked
   parent, a `..` after a symlink, a hard link): such a run exits 64 before anything is
   captured or written, and each output is checked again at its own write.
   The temporary directory is removed when the task ends (MES-257). If it cannot be removed, the
   task names it on stderr, and the verdict and exit status stand (MES-260). A signal that ends
   the task's VM first leaves it behind. When the suite did not exit 0, or left no artefact that
   records its exit, its whole output is printed above the report. The verdict is still the
   last line, so piping the task through `tail` loses that output.
   A clean run ends with this line:

   ```
   rows-drift: CLEAN - 0 added, 0 removed, 0 moved, 0 relined, 0 refielded, 0 restatus (N committed rows, N fresh; committed md5 X = fresh md5 X)
   ```

   and exits 0. **Exit 1 is drift**: every drifted key is listed under its class.
   **Exit 2 is a refusal**: it names its guard and the side, committed or fresh (RD1-RD9:
   the wrong schema, a hand-edited file, an incomplete or partial run, a host that
   excluded tests, a dirty tree, a red suite, duplicate keys, a key that is not its
   module/name or a module cross-check disagreement; RT1-RT3, MES-249: a capture whose
   tip is not HEAD, a tree that is dirty now, a capture with no `suite_rc`), and compares
   nothing. RD1-RD9 apply to both sides; RT1-RT3 apply to the fresh side only. A refusal
   is never a clean result. Fix the cause and run it again.
   **Exit 3 is a stop** (MES-260): SIGTERM, SIGHUP or SIGQUIT, with a `rows-drift: STOPPED`
   line. The `mix test` it started is not stopped: it runs on to its end and can disturb the
   next run, so let it end first. Exit 0 with no `rows-drift: CLEAN` line is not a clean result
   either: Ctrl-C can end the VM that way.

   - **Never skipped, and it has no applicability rule.** The committed file goes stale
     whenever any test file changes, and no ticket re-captures it as a matter of course.
     That is how it aged unseen from `584e115` until a sweep refused on MES-228.
   - **Record it in `docs/sprint_{N}_issues.md`, including a clean one**: the command,
     its last line, its exit status and the fresh `rows_md5`. "Checked, and zero" and
     "never asked" read identically when only the answer is printed.
   - **Drift becomes a Jira ticket in the next sprint. Do not re-capture in place.** A
     re-capture moves the ET-CC register's `keysets` and `reproduce` controls (measured
     on MES-240) and can cascade through the register chain (MES-230, MES-231), so it is
     scoped like any other work.
   - **Cost:** about 2 min 20 s, nearly all of it the capture (measured on MES-240 at
     2151 rows). The compare itself takes under a second.
   - **Controls:** `mix run conformance/controls/rows_drift_controls.exs all` plants
     every drift class and every refusal (RD1-RD9 on each side, RT1-RT3 on the fresh
     side) in a committed fixture, plants the never-write cases on decoys, and shows each
     one going red by name. Its `leftover` mode shows the capture's temporary directory
     gone. It works in a clone of the committed HEAD, so commit first; its `live` mode
     takes two real captures and replays the kept one (MES-249).
   - **Comparing at a ref** (`--committed-at REF`):
     the earliest committed rows file that passes every guard is `b439347` (MES-230,
     2026-11-14). The two before it, `18df3a6` and `1a0fe5c`, predate `run.row_errors`
     and are refused RD3. A base before `b439347` is refused, never compared.

   **What it cannot see**, stated so a clean line is not read as more than it is:

   - **A body-only change.** Rows carry no body hash, so a test whose key, file, line
     and tags are unchanged reads as no drift. Gate 7 sees body changes per ticket. This
     step does not.
   - **Drift between boundaries.** A test added mid-sprint without a re-capture is seen
     at the next boundary, not on its own ticket, when it is under `test/conformance/`.
     A `test/mcp/` or doctest change is seen on its own ticket by gate 9
     (`docs/procedure/gate-9.md`, MES-241), which builds the register from a fresh capture.
   - **A host without `node`.** It refuses there (RD5) rather than compare a population
     three rows short (`docs/conformance/etcc-row-key.md` §5.1). That refusal is
     visible, but it still means the step could not run on that host.
   - **The register.** It compares rows with the suite, never the ET-CC register with
     the rows. After any re-capture, `etcc_register_controls.exs keysets` and
     `reproduce` still have to run; gate 9 runs both on every ticket its trigger matches.
   - **A rename's identity.** A renamed test is one removed key plus one added key,
     which is correct under the key rule. The `rename_candidates` pairing is advice only.
   - **Fields outside the row** (duration, failure text, the `run` block) are not
     compared, by design (`etcc-row-key.md` §5).
   - **Consistency beyond RD9.** RD9 checks that each key is its module/name and that
     the recorded module cross-check has no disagreements. Other relationships inside a
     file (for example `totals` against `rows`) are not re-derived. A file hand-edited
     to agree with itself, with its `rows_md5` resealed, is compared as written.
   - **A directory swapped in the last instant.** Each output (`--keep`, `--json`) is
     checked when the task starts and again at its write. It is written to an exclusive
     temporary file in its resolved real directory and renamed over the final name, so a
     link planted during the capture is refused, and a link at the final name is
     replaced, not followed. What is left is a component of that already-resolved real
     directory being replaced by a symlink between the second check and the rename.

7. **Control sweep** (added by MES-259). At the sprint's final tip, run the control scripts
   in `conformance/controls/`, each mode on the list `controls_sweep.json` there:

   ```bash
   /usr/bin/env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 /bin/bash --norc --noprofile \
     -c 'mix conformance.controls_sweep'
   ```

   No gate runs these scripts, with one exception: gate 5 runs the mutation and guard cases
   of `etcc_attribution_controls.exs` (MES-256), and this step still runs all its modes.
   Gate 5 also runs the planted controls that `string_citations_controls.exs` drives, from the
   module the two share (`MCP.Conformance.StringCitationControls`), but not that script.
   A control that nothing runs goes red and nobody sees it: six
   were red at `103a0e7`, the first of them since MES-161. The task refuses to start with an
   `EMFA_*` name set, on a dirty tree, or without `node`, `python3` and the pinned harness
   build. Add `--cores N` when something else is using the host. How it isolates the runs,
   and its options, are in `mix help conformance.controls_sweep`.

   **A sweep is clean only with exit 0 and the summary line `controls-sweep: COMPLETE at
   ...`, both.** Then each run on the list is in one of the first three classes below. Exit 0
   alone does not say it: Erlang decides what Ctrl-C (SIGINT) does, and a sweep ended that way
   exits 0 without the line. SIGTERM, SIGHUP and SIGQUIT exit 3 once the task has started. The
   summary puts each run in one class. What the PM does with each:

   | Class | Meaning | What to do |
   |---|---|---|
   | `PASS` | exit 0 and the script's own closing line | nothing |
   | `EXPECTED NON-ZERO` | a mode whose job is to exit non-zero, and it did | nothing |
   | `KNOWN RED` | the recorded exit status and failure lines, owned by a ticket | check that the ticket is still open and planned |
   | `FAIL` | anything else that ran to an end | a **Jira ticket** in the next sprint. Not fixed in place |
   | `NOT RUN` | killed, stopped, out of time, or never started | `--resume DIR`, and find out why. Never read as a pass |

   - **A run that failed and passed when it was run again still gets a ticket.** After
     `--resume DIR --only NAME` the sweep can end COMPLETE with exit 0; the summary then
     prints `run again; before: fail ...` beside that run. Look for it.
   - **A new `KNOWN RED` entry needs an owning ticket and a mask**, and gate 5 refuses one
     without either.
     The entry (`known_red` in `conformance/controls/controls_sweep.json`) records the exit
     status and the lines that say what failed. A run that differs in either is a `FAIL`; other
     output is not compared. The script runs a second time with the recorded members masked,
     and that run must pass. A known red that starts to pass is a `FAIL` too, so the ticket
     that repairs it also removes the entry.
   - **`swap-audit` runs `since` the last audited commit**, which is
     `swap_audit.last_audited_commit` in the same file. After a sweep in which that run
     passed, set it to the commit the sweep printed. While it is null the run is `NOT RUN`.
     It refuses, and so is a `FAIL`, when one of the inputs it compares changed since that
     commit, or when two rows no longer meet its conditions. The script's header names both,
     and what it does not compare. An edit to the script's `@swap_*` lists or to the comparison
     is not refused: it needs the full audit too, or a reviewer who knows the comparison. When
     it refuses, run the full audit: `mix run
     conformance/controls/adjudications_controls.exs swap-audit`, about 4.4 hours at 16
     cores (estimated on MES-259 from a sample of 240 of 71,631 pairs).
   - **Never skipped, and it has no applicability rule.** A control goes stale when what it
     reads changes, and that can be any file.
   - **Record it in `docs/sprint_{N}_issues.md`, including a clean one**: the command, the
     summary's last line, the exit status, and every `KNOWN RED` with its ticket.
   - **Cost:** 66 minutes at 20 cores, unattended: the first full sweep, 143 runs at
     `33b0c0f`, measured on MES-259.
   - **A sweep that is killed or stopped by a signal** takes its scripts down with it and
     leaves its worktrees. What each signal does is in the task's help. The
     next sweep names the directory. `--resume DIR` finishes that sweep at the same commit;
     `--clean DIR` removes its worktrees and keeps its logs. Neither uses `--force`.
   - **Run no gate 7 on the host while it runs.** `oc_gate_controls` starts the conformance
     server on port 3001, and so does `mix conformance.oc_gate`: side by side, one can
     measure the other's server. The sweep does not overlap two runs that name the same
     `port` in the list, and reports a run `NOT RUN` when something else holds its port at
     the start. It does not see a gate 7 that starts later.
   - **Between boundaries no gate runs these scripts**, except the mutation and guard
     cases of `etcc_attribution_controls.exs`, in gate 5, which also runs the planted controls
     that `string_citations_controls.exs` shares with it. A break can show up to a sprint late.
     Gate 5 compares the list with the files in the directory and with the modes it reads from
     each script's code (`test/conformance/controls_sweep_test.exs`), so a new script that is
     not on the list is red there. For modes it follows the usual ways to write them, and is
     red for the other ways it recognises. A way nobody thought of could still leave a mode out
     unseen: the doc of `ControlsSweep.modes/1` says what it follows. When you add a mode, look
     for it in the list yourself.
   - **Controls:** `mix run conformance/controls/controls_sweep_controls.exs all` shows the
     sweep refusing or going non-zero for the cases in its header, and stops one mid-run with
     SIGKILL, SIGTERM, SIGHUP, SIGQUIT and SIGINT.

**Relationship to release.** A release only ever follows a completed sprint — never
mid-sprint. So this sweep is always upstream of any release, and no release can ship
on advisory data older than the last sprint boundary. It does **not** replace MES-19's
whole-tree OSV cross-check at release: `hex.audit` reads the **local registry cache**
and OSV queries a **live external feed**, so the two fail differently and neither
subsumes the other. Both, in that order.
