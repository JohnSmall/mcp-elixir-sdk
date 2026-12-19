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
| MES-247 | `rows_drift --keep`, copied over the committed rows file, then `conformance/build_etcc_register.exs`: in scope 811 (unchanged), out of scope 1392; register diff +500 / −2, all `out_of_scope`. `keysets` ok; `reproduce` identical (md5 e55401ac); `mix test test/conformance --seed 0` 11 doctests, 1381 tests, 0 failures; after a commit, `rows_drift` CLEAN (md5 3d26773b); G31, G32, G33 CLEAN. Left: the MES-84 pointer re-points. Gate 9 applies |

## Merges

| version | ticket | commit | note |
|---------|--------|--------|------|
| 2.0.0-dev.126 | MES-254 | `f86fe6a` | mix.lock only: plug 1.20.6, mint 1.12.1, hpax 1.1.1; nine advisories cleared |
| 2.0.0-dev.127 | MES-246 | `1deee7c` | attribution control `mutation`: M4 anchor derived; BROKEN → 5 of 5 |
| 2.0.0-dev.128 | MES-253 | `cfea806` | adjudications_test :6631 pins the 7 retired reddens as {n, sha256} |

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
