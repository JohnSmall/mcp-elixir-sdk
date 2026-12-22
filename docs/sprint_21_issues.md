# Sprint 21 — findings register

**Sprint goal, as set at planning on 2026-12-22.** Sprint 21 is a Jira sprint on board 267, which the
PO creates and starts. Its planning page is Confluence 390692918. The PO approved the plan in
session (Q1–Q4, all YES):

- Q1, Q2: the list, in order: MES-221 → MES-259 → MES-256 → MES-257 → MES-260 → MES-261 → MES-255,
  with MES-258 as the stretch item. MES-221 is in epic MES-201, MES-255 in MES-209 and the rest in
  MES-118.
- Q3: gate 5 may run the mutation cases of `etcc_attribution_controls.exs` (MES-256). This changes
  the split ratified in MES-113.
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
decides what a sprint-end sweep runs instead.
