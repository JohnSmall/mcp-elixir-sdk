# Sprint 20 — findings register

**Sprint goal, as set at planning on 2026-11-30.** Sprint 20 is a Jira sprint on board 267, which the
PO creates and starts (PO Q4). Its planning page is Confluence 372834315. The PO completed Sprint 19
(2289) on 2026-11-20 (read back closed, completeDate 2026-11-20T15:32Z). The PO approved the plan
in session (Q1–Q4, all YES):

- The list, in order: MES-254 → MES-246 → MES-253 → MES-249 → MES-250 → MES-247, with MES-242 as
  the stretch item. MES-254 is in epic MES-209; the rest are in MES-118.
- MES-254 bumps plug and accepts the telemetry 1.3.0 → 1.4.3 co-bump in the same lock change.
- MES-247 runs last. MES-254, MES-253, MES-249 and MES-250 each block MES-247, so its capture
  includes their test changes.

> Make gate 6 green again (plug bump); repair the attribution control and the :6631 pin; harden
> rows_drift replays; re-adjudicate six D1-server verdicts; re-capture the test rows so rows_drift
> is CLEAN.

**Start state.** main = origin/main = `4f30600`, `2.0.0-dev.125`.
- Gate 6 is red at main (plug 1.19.5, EEF-CVE-2026-120287) until MES-254. It applies only to
  tickets that change `mix.exs` or `mix.lock`.
- `mix conformance.rows_drift` reports DRIFT at main (+83 / 294 / 6) until MES-247. Gate 9 is green
  at main regardless, because that drift reaches only `out_of_scope`.

## Size survey at `4f30600` (before the list was drafted)

Run in scratch clones under `env -i … --norc --noprofile` (EMFA_names=0), running each candidate's
consumers, not only the artefact diff (S19-1).

| ticket | measured |
|--------|----------|
| MES-254 | `mix deps.update plug`: plug 1.19.5 → 1.20.4 and telemetry 1.3.0 → 1.4.3; `mix.exs` unchanged. `mix hex.audit` clean; `mix compile --warnings-as-errors` 0; `mix conformance.oc_gate` PASS (62 declarations, 2 whole runs, 11.9 s); `mix test --seed 0` 24 doctests, 2179 tests, 0 failures. Gate 9 not applicable. `lib/` has no `Plug.Parsers` use |
| MES-246 | `etcc_attribution_controls.exs mutation` prints BROKEN CONTROL at main (5 s); the anchor is hard-coded at :526-527 |
| MES-253 | The guard is in `test/conformance/adjudications_test.exs` near :6631. A pin outside the test body is a file-context change and would make gate 7 require a declaration on every test in the file |
| MES-249 | By reading: port register_drift's RT1–RT3 to the rows_drift `--fresh` path, with controls and mutants |
| MES-250 | By reading: six D1-server rows, re-read against main under G32 |
| MES-247 | `rows_drift --keep`, copied over the committed rows file, then `conformance/build_etcc_register.exs`: in scope 811 (unchanged), out of scope 1392; register diff +500 / −2, all `out_of_scope`. `keysets` ok; `reproduce` identical (md5 e55401ac); `mix test test/conformance --seed 0` 11 doctests, 1381 tests, 0 failures; after a commit, `rows_drift` CLEAN (md5 3d26773b); G31, G32, G33 CLEAN. Left: the MES-84 pointer re-points. Gate 9 applies. **Correction (2026-12-20):** the `--keep` copy is not the re-capture recipe. MES-249 made `--keep` write `suite_rc`, which a committed rows file must not carry. The build used `etcc-row-key.md` §6 (the formatter) at a clean tip, and measured at 45dda89 the population had grown to out of scope 1395 (see dev.131) |

## Merges

| version | ticket | commit | note |
|---------|--------|--------|------|
| 2.0.0-dev.126 | MES-254 | `f86fe6a` | mix.lock only: plug 1.20.6, mint 1.12.1, hpax 1.1.1; nine advisories cleared |
| 2.0.0-dev.127 | MES-246 | `1deee7c` | attribution control `mutation`: M4 anchor derived; BROKEN → 5 of 5 |
| 2.0.0-dev.128 | MES-253 | `cfea806` | adjudications_test :6631 pins the 7 retired reddens as {n, sha256} |
| 2.0.0-dev.129 | MES-249 | `7c9ecd8` | rows_drift `--fresh`/`--keep` gain RT1–RT3 provenance refusals and `adjudicate/2`; `--keep` writes `suite_rc` |
| 2.0.0-dev.130 | MES-250 | `45dda89` | six D1-server rows re-read: R1 → not_a_conformance_claim, R3 and R5 → genuine_extra_coverage, R2, R4 and R6 confirmed; bucket-1 53/86/53/3 → 55/86/52/2; G32 56/59/3 → 58/58/2 |
| 2.0.0-dev.131 | MES-247 | `6977bec` | rows file re-captured by §6 at a clean tip (2206 rows, md5 30c29dd8); register out_of_scope 1309 → 1395, in_scope 811 unchanged; `rows_drift` CLEAN at main for the first time since MES-240 |
| 2.0.0-dev.132 | MES-242 | `8417502` | etcc-boundaries.json gains the `MCP.Transport.StreamableHTTP.Client` path row (5 mutation lines, LIVE, 38 live units); E2 ET-OUT g3 → ET-CC (PO Q0 YES); 37 ET-CC rows name the boundary; register ET-CC 479 → 480, ET-OUT 224 → 223, gate-3 55 → 54 |

## Findings

**S20-1. Gate 6 widened from one advisory to nine during the sprint (MES-254).** At planning
(4f30600) 6b reported only plug's EEF-CVE-2026-120287. By 2026-12-19, at fb059df, it reported
nine: plug ×1, hpax 1.1.0 ×3 and mint 1.10.2 ×5, including CRITICAL 144982 (partial_chain skips
the hostname check). Nobody had touched a dependency in between. The PO ruled in session to widen
MES-254 to all nine (YES), and to keep KNOWN_IDS at 22 (Q-A NO). The PM chose the narrow lock
change (Q-B: unlock and get three packages; telemetry stays 1.3.0). The Jira summary still names
plug only: the Rovo connector returned 404 all session, and the FutureSynch connector has no
grant for the site. The dev.126 tag therefore carries the old summary. The commit message carries
the real scope.

**S20-2. A published exposure claim was false as an absolute (MES-254 review F-1).** The plan and
the close-out both said the SDK client does not reach mint's HTTP/2 code or client-side hpax. Req
merges `config :req, :default_options`, so a deployment's global Req settings reach the SDK's
`Req.post`. The CR showed this with a decoy probe. No branch change was needed. The PM corrected
the claim in the merge record before merging. Backlog: MES-255.

**S20-3. A control nothing runs stayed broken unseen from MES-229 to MES-246.** The mutation
mode had halted BROKEN CONTROL since MES-229 `dea3afe`, and no gate runs the control script.
Gates 8 and 9 do not match `etcc-attribution.md`. Gate 9 stays unwidened, because
register_drift cannot see this class of defect. Follow-up MES-256 (drive the cases from gate 5)
needs a PO yes/no at its plan hop, because it re-opens MES-113's ratified split. Residual NB-1:
the M4 derivation is scoped to the §3.3 section, not to the CG7 paragraph.

**S20-4. A close-out wrote "--seed 1..22" (MES-246).** That form does not name the seeds, and its
logs had been removed. The CR's run over the named seeds (0, then 1000001-1000021) is the
evidence. Every later brief asks for the seeds by value.

**S20-5. The MES-253 pin's residuals.** The hash covers line suffixes and order. A legitimate G33
relining or reordering of the 7 lists needs a re-pin in the :6631 body (CR N1). The `oc_reason`
does not name the pin, but the CR judged it honest (N2). This pin is also the only guard on a
count-only edit to the server-i prose record. G33 is CLEAN on that edit.

**S20-6. A measured figure was matched by line, not by test (MES-250 review B1).** The build
reported M11 at 5/6 at `bb68d9f`, recorded as "MES-161 removes 1 of 6". The figure was taken by
matching list lines against each commit's record. One of the record's lines,
`subscriptions_stream_test.exs:835`, was never re-lined by MES-161, so at `bb68d9f` it pointed
into a different test. The CR re-ran the pair by test name and got 6/6. The correction round
set `bb68d9f` to 6/6 and re-pinned G-B to [6, 6, 0]. It also marked `:835` as a pin MES-161
left un-relined, without editing it. No verdict or count moved. Lesson: the subject of a
mutant's measurement is the test, and a line citation can point at another test after a
relining. Backlog: MES-258, which holds the qualified `owner_record`, the stale MES-161
`oc_reason` parentheticals and the unpinned `unrelined_entry` marking.

**S20-7. MES-249's residuals.** The RD1-skip control has a gap (mutant mA), there is stale text
at `rows_drift.ex:57`, and `capture!/0` leaks `/tmp/rows-drift-*` directories (about 180 remain
in `/tmp`). Backlog: MES-257.

**S20-8. The re-capture broke a control that no gate runs (MES-247 commit D).** Commit B's
re-capture added the Gate9TriggerTest rows to the committed file. `register_drift_controls`
INJ6 appended the same row itself, so the duplicate was refused by RD8 before the RT4 the
case expects. That gave guards 29/30 and mutation 16/19, while gates 1–9 all stayed green.
CC found it by sweeping for comments that the merge would make false. Commit D appends the
row only when it is absent, and every mode is green at the tip. This is the S20-3 class
again. Each change that touches the expiring caveats (end-of-sprint.md step 6, gate-9.md) was
folded into MES-247 as commits A and C rather than being left stale.

**S20-9. Five more control scripts are red at main (MES-247 review N2).** The scripts are
`crosswalk_controls`, `crosswalk_falsification` and `a3_escalation_rulings` (G30 dated
limb, by reading MES-234 `017fe10`), `crosswalk_dated` (M8 expired) and `etcc_tags_controls`
(198 missing). Nothing runs them, and their outcome lines are identical before and after
MES-247. Backlog: MES-259, to be taken with MES-256, which needs a PO yes/no on driving
controls from a gate. CR N1 (gate 9's second hop covers in-scope keys only) and N3 (stale
decoy directory) are in MES-260.

**S20-10. A PM merge commit missed its version bump.** `git merge --squash` stages the
branch, and the `sed` on `mix.exs` that runs after it is unstaged. The first commit,
`96ae25d`, therefore carried the branch without the bump. Step 6 (`git diff --stat KEY HEAD`
must show `mix.exs` only) caught it, because it came out empty. The PM amended the commit,
which was local and unpushed, before tagging. Only `6977bec` was published. Step 4 needs a
`git add mix.exs`.

**S20-11. The committed boundary table holds a mixed population (MES-242).** The new row was
measured by `--check --only` at 2182 tests, and the other 50 rows were last committed at 2089. The
row note discloses this, and the CR verified it. The end-of-sprint sweep (below) measured all 51
at 2182 with no verdict moved, but by procedure (step 4, as in Sprint 19) a measurement-only
delta is reported, not committed. So the committed table stays mixed until a ticket re-commits a
full `--out` table. GUARD 23's hand seed of 1 was overwritten by the measured 38 (PM ruling Q5),
and no field of the row keeps the seed.

**S20-12. No instrument enforces F2's "exactly" on the decisions' boundary lists (MES-242 review
NB-1).** CR plant P2 dropped the new boundary from one decision row and rebuilt the register,
and gate 9, G31, G32, G33, gate 8 and `test/conformance` all stayed green. The 38 rows are right
at dev.132 because the CR re-measured them by test name (the S20-6 lesson applied). Filed on
MES-261 (37511) as the converse of its HeaderMirror observation. NB-2:
`etcc-register.md` §6a (:873-893) restates "= 50" in the present tense. It sits in a section
dated 2026-08-24, so it is history and was left unedited.

## End-of-sprint sweeps, at the final tip `8417502`

All four ran under `env -i … /bin/bash --norc --noprofile`, printing `EMFA_names=0`, with the
shared clone on main and clean (porcelain 0 before and after).

### Gate 6 (dependency advisories), two-step — green

```
$ bash g6.sh        # 6a then 6b, verbatim from docs/procedure/gate-6.md
Hex:    2.5.1
No retired or security advisory packages found
rc 0
```

6a printed no `GATE 6 FAILS` line, so all 22 baseline ids were reported and the advisory data
is complete. 6b exits 0 at `8417502`. MES-254's lock change cleared all nine (S20-1), and
nothing has been published against the tree since. No ticket.

### Publication (`mix origin.sync`)

`IN SYNC — main and the version's tag are both published as held.` main = origin/main at
`8417502`, and `2.0.0-dev.132` peels to a commit main contains.

### Test-rows drift (`mix conformance.rows_drift`), exit 0

```
rows-drift: CLEAN - 0 added, 0 removed, 0 moved, 0 relined, 0 refielded, 0 restatus (2206 committed rows, 2206 fresh; committed md5 30c29dd84d4e4be8d2e856eea703eb31 = fresh md5 30c29dd84d4e4be8d2e856eea703eb31)
```

This is the first clean end-of-sprint rows_drift since the step was added (MES-240). Fresh
`rows_md5` is `30c29dd8…`.

### Boundary-liveness sweep

The last completed sweep tip was `329e9ff` (Sprint 19). The three skip conditions:

```
(a) git diff --name-only 329e9ff...HEAD -- lib/
    (empty)
(b) git diff --name-only 329e9ff...HEAD -- test/ test/support/ conformance/lib/
    11 paths
(c) mix conformance.sweep --host
    recorded with the table: node=v24.13.0 harness=available
    this host:               node=v24.13.0 harness=available
    HOST MATCHES — condition (c) is satisfied.  (exit 0)
```

(b) is non-empty, so the sweep ran: `mix conformance.sweep --check --out <scratch>`, in the
shared clone at `8417502`, started with `setsid nohup`.

```
START=2026-12-21T01:02:18Z
  baseline: 24 doctests, 2182 tests, 0 failures
== MEASUREMENT DELTA (§2.3(e), reported not raised on) ==
  50 direction(s) differ on measurement fields only
  CAUSE: the unit population, not lib/.
== BASELINE PROBE (reported not raised on) ==
  unchanged — the probe's baseline fingerprint matches control.probe.
== L2 CARRIED FORWARD (reported not raised on) ==
  0 LIVE verdict(s) decided by L2 stand over a probe that moved NOTHING this run
== VERDICT DIFF (AC5 — this is the loud one) ==
  none — every verdict field reproduces byte-exactly.
SWEEP_RC=0
END=2026-12-21T03:35:06Z
```

**51/51 directions, 0 verdicts moved, 2 h 33 m. The last completed sweep tip is now `8417502`.**
The 50 differing rows are the 2089-population rows (S20-11); the new Client row reproduced
exactly. Three rows also moved their reddened counts, all still LIVE:

| direction | reddened_total | outside_own | outside_own_and_dead | live_units |
|-----------|----------------|-------------|----------------------|------------|
| `MCP.Protocol.Error (decode)` | 35 → 41 | 33 → 39 | 33 → 39 | 33 → 39 |
| `MCP.Transport.SSE (decode)` | 77 → 78 | 66 → 67 | 66 → 67 | 66 → 67 |
| `MCP.Protocol.decode_message/1` | 117 → 118 | 112 → 113 | — | 111 → 111 |

Nothing was refused and no ticket was opened. Error (decode) and SSE (decode) moved at the
Sprint 18 and 19 closes too. decode_message/1 is new to the list. Its live_units count is
unchanged, so the extra reddened unit is outside the live set.

## Carried into Sprint 21

- Backlog filed this sprint: MES-255 (Req global options reach the SDK), MES-256 (drive control
  cases from gate 5; needs a PO yes/no, pair with MES-259), MES-257 (MES-249 residuals),
  MES-258 (MES-250 residuals), MES-259 (five red control scripts), MES-260 (gate 9 second hop,
  stale decoy dir), MES-261 (HeaderMirror rows its mutation leaves green, plus the NB-1
  converse).
- Owed by the PM: retitle MES-254 when the Rovo connector is back (S20-1); the Confluence
  server-i mirror on page 277741649 (MES-250).
- Open PO items: `lanes.md` PM-alone guard omits `conformance/data/`; `etcc-register.md` §14
  doctest note is stale against gate 9; Confluence 330956801 lacks 250052681 v16, v20 and v22.
