# Controls for `mix conformance.rows_drift` (MES-240).
#
#     mix run conformance/controls/rows_drift_controls.exs plants
#     mix run conformance/controls/rows_drift_controls.exs guards
#     mix run conformance/controls/rows_drift_controls.exs neverwrite
#     mix run conformance/controls/rows_drift_controls.exs leftover
#     mix run conformance/controls/rows_drift_controls.exs mutation
#     mix run conformance/controls/rows_drift_controls.exs live
#     mix run conformance/controls/rows_drift_controls.exs all
#
# THE CLONE (MES-249). The task now judges the tree it runs in (provenance guards RT1-RT3 on
# the fresh side: the capture's tip is HEAD, the tree is clean, `suite_rc` is recorded). So
# every mode works in a full-history clone of this tree's COMMITTED HEAD under the system tmp
# dir (deps and _build copied in), never in the tree that runs it: commit before running, as
# with register_drift_controls.exs. The clone's parent directory is also the run's TMPDIR root and
# is removed when the mode ends or raises (MES-260). A signal that ends the script's VM leaves it.
# Every fresh-side fixture is STAMPED with the clone's HEAD as its tip and a suite_rc of 0,
# unless a case plants otherwise; the committed side is the fixture as committed (an old tip,
# no suite_rc), which RP0 shows is accepted.
#
# THE FIXTURE. Every case plants a change in a copy of `conformance/controls/rows_drift_fixture.json`,
# never in live `main`. That file holds 7 rows lifted verbatim from
# `docs/conformance/etcc-exunit-rows.json` at dec37c2 (file md5 a4b1a4547e69ddb1adbe3291244700e5,
# rows_md5 7d4a2d36b67723c4c7107adf7747dd9d, MES-230's capture). The rows chosen are the first
# doctest row, the first test/mcp row that has both a describe and tags, the first test/mcp row
# that has neither, and the first five rows of that second row's file. The run block is copied
# unchanged, except that rows_md5 is recomputed over the 7 rows (9c756d4ab916c2b5eadce3247b6f486b).
# The rows were built with `ExUnitRows.artefact/2` and written with `ExUnitRows.encode/1`, the
# same path a capture takes.
#
# plants     — the REAL task, run as a subprocess (`mix conformance.rows_drift --committed
#              FIXTURE --fresh PLANTED --json OUT`). P0 is the fixture against itself: exit 0
#              CLEAN, the no-drift control. P1-P8 each plant one change: added, renamed (removed
#              + added), moved, relined (delimit), refielded, restatus, removed, and moved WITH a
#              new line (F3: both moved and relined). Each must exit 1 and report EXACTLY its own
#              class counts and nothing else.
# guards     — the real task again, one plant per refusal guard RD1-RD9 on the FRESH side and
#              one per guard on the COMMITTED side (RDnc), plus RD7's suite_rc limb (RD7rc, a
#              non-zero-suite replay: every row green, suite_rc 2) and RD9's cross-check limb. Each
#              must exit 2, print `REFUSED - <its guard>` and report its own guard ALONE, on the
#              planted side ALONE: no plant may be entailed by, or entail, another guard or the
#              other side. Then the provenance cases (MES-249), fresh side only: RP0 the matching
#              positive (exit 0), RT1 a stale-tip replay (the tip is HEAD's parent: kept at A,
#              replayed at B), RT1m no tip, RT2 a dirty replay (an untracked file), RT2m a
#              modified tracked file, RT3 a stripped suite_rc. RD1n (MES-257): a capture that
#              RD1, RT1, RT2 and RT3 would each refuse, refused by RD1 alone. K1: `--keep`'s bytes carry
#              suite_rc; K2: they equal gate 9's `RegisterDrift.keep_bytes/2` on the same input.
# neverwrite — F1, the real task in a DECOY directory under the system tmp dir, never the real
#              committed file. decoy/committed.json is the protected file (--committed);
#              decoy/alias is a symlink to decoy/; decoy/hard.json is a hard link to it. Each
#              output path naming the protected file (literally, through the parent symlink,
#              through the hard link, and via --keep through the symlink) must exit 64 and leave
#              the protected bytes unchanged. NW0, an unrelated --json path, must be written
#              (exit 0), so the guard is shown refusing selectively. NW5/NW6 plant the link DURING
#              the capture (a decoy `mix`, used only for capture's child). NW7/NW8 are `..` after
#              a symlink, both directions. NW9/NW10/WB3 (R2-1, no race): an output that is a
#              symlink to an UNRELATED file must succeed with the link REPLACED by a regular file
#              holding the output, its target and the protected file byte-unchanged. That case
#              is what tells the rename apart from a direct write, deterministically. SD1/SD2
#              (MES-260): the scripts' own directories (`MCP.Conformance.Scratch`) refuse a
#              planted stale directory, and their names hold the VM's pid.
# leftover   — the capture's private directory (MES-257). The real task, each case with its own
#              TMPDIR and a `mix` for the capture's child that writes down the directory it was
#              given. That directory must have been made under the case's TMPDIR and must no
#              longer exist, except in LO8 and LO9. LO1 clean, LO2 drift, LO3 a suite that
#              exited 2, LO4 --keep with no rows file, LO5 --keep of a rows file that cannot be
#              decoded, LO6 a refused --keep write, LO7 an exception. MES-260: LO4b is LO4 over
#              an older FILE, which stays and which the note names. LO8, a directory that cannot
#              be removed: the verdict and exit 0 stand, and the task names it. It needs a
#              non-root user: as root it fails as NOT TESTED, and the mutant MD5 fails too. LO9:
#              SIGTERM, SIGHUP and SIGQUIT to the task's VM each exit 3 with a STOPPED line, and
#              the case's own child has ended. LO1-LO8 each also check the exit status, whether
#              the transcript is shown and what was kept. The child's transcript holds the bytes
#              FF FE, as the suite's does. Not covered: SIGKILL and SIGINT.
# mutation   — compiled copies of `MCP.Conformance.RowsDrift`, each with ONE change. Whole-function
#              stubs (M1 diff empty, M3 all refusals off, each class, each guard), one-SIDE
#              bypasses (each guard skipped on the committed side only, then on the fresh side
#              only: F2), the F3 regression (relined restricted to same-file keys again) and the
#              F1 regression (same_file?/2 lexical only), and the R1/R2 write mutants: write
#              boundary removed (M-R1-1), re-check removed with the rename kept (M-R1-1r), and
#              the rename removed with the re-check kept (M-R1-1w, killed by WB3), and the
#              MES-249 mutants: each provenance guard stubbed (MT1-MT3), adjudicate/2 reduced to
#              check/2 (MP), RD7's rc limb removed (MRc), `--keep` back to the raw bytes (MK) and
#              RT3 dropped from the advertised list (M-GLp); and the MES-257 mutants: RT1-RT3
#              all checked after a fresh RD1 refusal (MA), RT2 alone checked after it (MA2, which
#              only RD1n's untracked file shows), the directory never removed (MD1) or removed on
#              a normal return only (MD2), one that cannot be removed raising (MD5, MES-260),
#              the transcript never shown (MD3) or shown with its invalid bytes (MD4). Cases are
#              judged through `adjudicate/2`, the task's own entry point. Each mutant must turn
#              red the cases it names, and the unmutated module must satisfy those cases first
#              (the control on the control). A mutant whose target text is gone raises CANNOT
#              MUTATE rather than passing. Scope: each mutant is checked against its NAMED cases
#              only.
# live       — two real captures of the clone (MES-249). L1 a capture with --keep: not refused,
#              and the kept file has tip HEAD and suite_rc 0. L2 the kept file is the formatter's
#              own file plus suite_rc and nothing else (the capture's child runs the real `mix`
#              and then copies that file out, because the task removes it). L3 the kept file replayed with --fresh
#              gives the same --json report as L1; L3b --committed KEPT --fresh KEPT is CLEAN.
#              L4 after a commit: RT1 alone. L5 over an untracked file: RT2 alone. L6 suite_rc
#              stripped: RT3 alone. L7 suite_rc 7: RD7 alone. L8 a second capture over a dirty
#              tree: refused RD6 and RT2, so the live path applies the provenance guards too.
#              L9 the directories of both captures were made in this run's TMPDIR and are gone.
#              About six minutes.
#
# WHY A SCRIPT AND NOT AN ExUnit TEST: a test would join the very population the rows file
# records, and would drift that file just by existing. This is the same reasoning as
# `etcc_register_controls.exs`.

defmodule RowsDriftControls do
  alias MCP.Conformance.{ExUnitRows, RegisterDrift, RowsDrift, Scratch}

  @fixture "conformance/controls/rows_drift_fixture.json"
  @source "conformance/lib/mcp/conformance/rows_drift.ex"
  @modes ~w(plants guards neverwrite leftover mutation live)
  @project File.cwd!()

  # {guard, the call `refusals/2` makes for it}. The side mutants rewrite exactly that call.
  @guard_calls [
    {"RD1", "rd1_schema(artefact)"},
    {"RD2", "rd2_md5(artefact)"},
    {"RD3", "rd3_incomplete(artefact)"},
    {"RD4", "rd4_partial(artefact)"},
    {"RD5", "rd5_host(artefact)"},
    {"RD6", "rd6_dirty(artefact)"},
    {"RD7", "rd7_red(artefact)"},
    {"RD8", "rd8_collisions(artefact)"},
    {"RD9", "rd9_consistency(artefact)"}
  ]

  def run(["plants"]), do: in_clone(&plants/0)
  def run(["guards"]), do: in_clone(&guards/0)
  def run(["neverwrite"]), do: in_clone(&neverwrite/0)
  def run(["leftover"]), do: in_clone(&leftover/0)
  def run(["mutation"]), do: in_clone(&mutation/0)
  def run(["live"]), do: in_clone(&live/0)
  def run(["all"]), do: all()

  def run(_) do
    IO.puts("usage: plants | guards | neverwrite | leftover | mutation | live | all")
    System.halt(2)
  end

  # --- all: each mode in its own VM, one verdict per mode ---------------------------

  defp all do
    header("ALL — #{Enum.join(@modes, ", ")}")
    mix = System.find_executable("mix") || raise "mix is not on PATH"

    results =
      for mode <- @modes do
        {_, status} =
          System.cmd(mix, ["run", __ENV__.file, mode],
            into: IO.stream(:stdio, :line),
            stderr_to_stdout: true
          )

        {mode, status}
      end

    IO.puts("\n== ALL — verdicts ==\n")

    for {mode, status} <- results,
        do: IO.puts("  #{if status == 0, do: "ok  ", else: "FAIL"}  #{mode}  (exit #{status})")

    failed = Enum.count(results, fn {_, st} -> st != 0 end)
    IO.puts("\n  #{length(results) - failed}/#{length(results)} modes green.")
    if failed > 0, do: System.halt(1)
  end

  # --- the cases ---------------------------------------------------------------------

  # {id, what, committed, fresh, want}. want is {:clean} | {:drift, %{class => n}} |
  # {:refused, guard, side}. A drift want lists every non-zero class; every other must be 0.
  defp plant_cases do
    fx = fixture()
    fs = stamp(fx)
    [r0, r1 | _] = fx["rows"]
    tagged = Enum.find(fx["rows"], &(&1["tags"] != %{}))

    [
      {"P0", "the fixture against itself (no-drift control)", fx, fs, {:clean}},
      {"P1", "a planted add", fx,
       add_row(fs, %{
         r1
         | "key" => r1["module"] <> "/test planted by MES-240",
           "name" => "test planted by MES-240",
           "line" => 9999
       }), {:drift, %{"added" => 1}}},
      {"P2", "a planted rename", fx,
       update_row(fs, r1["key"], fn r ->
         %{r | "key" => r["key"] <> " renamed", "name" => r["name"] <> " renamed"}
       end), {:drift, %{"added" => 1, "removed" => 1}}},
      {"P3", "a planted move (other file, same line)", fx,
       update_row(fs, r0["key"], &%{&1 | "file" => "test/mcp/planted_move_test.exs"}),
       {:drift, %{"moved" => 1}}},
      {"P4", "a planted delimit change (line + 3)", fx,
       update_row(fs, r1["key"], &%{&1 | "line" => &1["line"] + 3}), {:drift, %{"relined" => 1}}},
      {"P5", "a planted tag change", fx,
       update_row(fs, tagged["key"], &%{&1 | "tags" => Map.put(&1["tags"], "planted", "yes")}),
       {:drift, %{"refielded" => 1}}},
      {"P6", "a planted status change (passed -> skipped)", fx,
       update_row(fs, r1["key"], &%{&1 | "status" => "skipped", "reason" => "due to @tag :skip"}),
       {:drift, %{"restatus" => 1}}},
      {"P7", "a planted removal", fx, drop_row(fs, r1["key"]), {:drift, %{"removed" => 1}}},
      {"P8", "a planted move WITH a line change (+10)", fx,
       update_row(
         fs,
         r1["key"],
         &%{&1 | "file" => "test/mcp/planted_move_test.exs", "line" => &1["line"] + 10}
       ), {:drift, %{"moved" => 1, "relined" => 1}}}
    ]
  end

  # One plant per guard, as a function of the artefact, so the same plant is used on both sides.
  defp guard_plants do
    fx = fixture()
    [_, r1 | _] = fx["rows"]

    unsealed = fn a ->
      %{a | "rows" => Enum.map(a["rows"], &if(&1 == r1, do: %{&1 | "line" => 1}, else: &1))}
    end

    [
      {"RD1", "schema etcc-exunit-rows/0", &%{&1 | "schema" => "etcc-exunit-rows/0"}},
      {"RD2", "a row edited without resealing rows_md5", unsealed},
      {"RD3", "complete false", &put_run(&1, "complete", false)},
      {"RD4", "argv names one file",
       &put_run(&1, "argv", ["test", "test/mcp/client_conformance_test.exs", "--seed", "0"])},
      {"RD5", "exclude [:requires_live_harness], argv whole",
       &put_run(&1, "exclude", [":requires_live_harness"])},
      {"RD6", "tree_clean false, one dirty path",
       &(&1 |> put_run("tree_clean", false) |> put_run("tree_dirty", ["lib/planted.ex"]))},
      {"RD7", "one row failed",
       &update_row(&1, r1["key"], fn r ->
         %{r | "status" => "failed", "failure" => ["planted"]}
       end)},
      {"RD8", "one row duplicated, rows_md5 resealed", &add_row(&1, r1)},
      {"RD9", "a row whose module is not its key's, rows_md5 resealed",
       &update_row(&1, r1["key"], fn r -> %{r | "module" => "MCP.PlantedOtherModule"} end)}
    ]
  end

  defp guard_cases do
    fx = fixture()

    fs = stamp(fx)

    fresh =
      for {g, what, plant} <- guard_plants(),
          do: {g, "fresh: " <> what, fx, plant.(fs), {:refused, g, "fresh"}}

    committed =
      for {g, what, plant} <- guard_plants(),
          do: {g <> "c", "committed: " <> what, plant.(fx), fs, {:refused, g, "committed"}}

    disagreement = %{
      fx["run"]["module_cross_check"]
      | "disagreements" => [%{"module" => "MCP.Planted", "planted" => true}]
    }

    fresh ++
      committed ++
      [
        {"RD7rc", "fresh: a non-zero-suite replay (every row passed, the suite exited 2)", fx,
         put_run(fs, "suite_rc", 2), {:refused, "RD7", "fresh"}},
        {"RD9x", "fresh: a planted module_cross_check disagreement", fx,
         put_run(fs, "module_cross_check", disagreement), {:refused, "RD9", "fresh"}}
      ]
  end

  # MES-249: the provenance guards, fresh side only. {id, what, committed, fresh, want, dirty},
  # where dirty is nil, :untracked or :modified (planted in the clone for the run, then undone).
  defp provenance_cases do
    fx = fixture()
    fs = stamp(fx)
    parent = git!(["rev-parse", "HEAD^"])

    [
      {"RP0",
       "the matching positive: fresh tip HEAD, suite_rc 0, clean tree; committed side has an " <>
         "old tip and no suite_rc", fx, fs, {:clean}, nil},
      {"RT1", "a stale-tip replay: the capture's tip is HEAD's parent (kept at A, judged at B)",
       fx, put_run(fs, "tip", parent), {:refused, "RT1", "fresh"}, nil},
      {"RT1m", "a capture with no tip", fx, %{fs | "run" => Map.delete(fs["run"], "tip")},
       {:refused, "RT1", "fresh"}, nil},
      {"RT2", "a dirty replay: an untracked file in the tree being judged", fx, fs,
       {:refused, "RT2", "fresh"}, :untracked},
      {"RT2m", "a dirty replay: a modified tracked file", fx, fs, {:refused, "RT2", "fresh"},
       :modified},
      {"RT3", "a replay with suite_rc stripped", fx,
       %{fs | "run" => Map.delete(fs["run"], "suite_rc")}, {:refused, "RT3", "fresh"}, nil},
      # MES-257: RT1, RT2 and RT3 would each refuse this capture too, so it shows the skip.
      {"RD1n", "the wrong schema, no tip, no suite_rc, over an untracked file: RD1 alone", fx,
       %{fs | "schema" => "etcc-exunit-rows/0", "run" => Map.drop(fs["run"], ~w(tip suite_rc))},
       {:refused, "RD1", "fresh"}, :untracked}
    ]
  end

  # The fresh side of a capture of THIS tree: the clone's HEAD as tip, and the suite's exit 0.
  defp stamp(art),
    do: art |> put_run("tip", git!(["rev-parse", "HEAD"])) |> put_run("suite_rc", 0)

  @untracked "rows_drift_controls_planted.txt"
  @modified "README.md"

  defp with_dirty(nil, fun), do: fun.()

  defp with_dirty(kind, fun) do
    case kind do
      :untracked -> File.write!(@untracked, "planted by rows_drift_controls\n")
      :modified -> File.write!(@modified, "planted by rows_drift_controls\n", [:append])
    end

    try do
      fun.()
    after
      File.rm_rf!(@untracked)
      git!(["checkout", "-q", "--", @modified])
    end
  end

  # K1: `--keep`'s bytes carry the capture's suite_rc. K2: they equal gate 9's on the same
  # inputs, the decoded capture and a capture that could not be decoded (the raw fallback).
  defp keep_cases(module) do
    {raw, artefact, dir} = keep_inputs()

    k1 =
      module.keep_bytes(artefact, raw) |> Jason.decode!() |> get_in(["run", "suite_rc"]) == 7

    k2 =
      module.keep_bytes(artefact, raw) == RegisterDrift.keep_bytes(artefact, raw) and
        module.keep_bytes(:missing, raw) == RegisterDrift.keep_bytes(:missing, raw)

    File.rm_rf!(dir)
    %{"K1" => k1, "K2" => k2}
  end

  # The formatter's file (no suite_rc) and the adjudicated capture of it (suite_rc 7).
  defp keep_inputs do
    dir = Scratch.dir!("rows_drift_keep")
    raw = Path.join(dir, "rows.json")
    fx = fixture()
    File.write!(raw, ExUnitRows.encode(fx))
    {raw, put_run(fx, "suite_rc", 7), dir}
  end

  # --- plants and guards: the real task ------------------------------------------------

  defp plants do
    header("PLANTS — the real task, each plant reporting exactly its own class")
    Enum.map(plant_cases(), &through_task/1)
  end

  defp guards do
    header("GUARDS — the real task, each plant refused by its own guard, on its own side, alone")
    # The task cases first: they run the real task only, so they still report when the module
    # under test lacks the MES-249 functions (the A7 run against main's instrument).
    task_cases =
      Enum.map(guard_cases(), &through_task/1) ++ Enum.map(provenance_cases(), &through_task/1)

    keep = keep_cases(RowsDrift)

    task_cases ++
      [
        check(
          "K1",
          "--keep writes the adjudicated capture: a kept suite_rc 7 survives",
          keep["K1"]
        ),
        check(
          "K2",
          "RowsDrift.keep_bytes/2 == RegisterDrift.keep_bytes/2 (decoded, and raw fallback)",
          keep["K2"]
        ),
        guard_list(RowsDrift)
      ]
  end

  # R1-3: the advertised guard set (`RowsDrift.guards/0` plus `provenance_guards/0`) must be
  # exactly the set the plants exercise. A guard added without a plant, or dropped from the
  # list, goes red here.
  defp guard_list(module) do
    exercised = exercised_guards()
    advertised = Enum.sort(module.guards() ++ module.provenance_guards())

    check(
      "GL",
      "advertised guards #{inspect(advertised)} == exercised #{inspect(exercised)}",
      advertised == exercised
    )
  end

  defp exercised_guards do
    rd = Enum.map(guard_plants(), &elem(&1, 0))
    rt = for {_, _, _, _, {:refused, g, _}, _} <- provenance_cases(), do: g
    Enum.sort(Enum.uniq(rd ++ rt))
  end

  defp through_task({id, what, committed, fresh, want}),
    do: through_task({id, what, committed, fresh, want, nil})

  defp through_task({id, what, committed, fresh, want, dirty}) do
    dir = Scratch.dir!("rows_drift_controls")
    c = Path.join(dir, "committed.json")
    f = Path.join(dir, "fresh.json")
    j = Path.join(dir, "report.json")
    File.write!(c, ExUnitRows.encode(committed))
    File.write!(f, ExUnitRows.encode(fresh))

    {out, status} =
      with_dirty(dirty, fn ->
        System.cmd(
          "mix",
          ["conformance.rows_drift", "--committed", c, "--fresh", f, "--json", j],
          stderr_to_stdout: true
        )
      end)

    report = j |> File.read!() |> Jason.decode!()
    last = out |> String.trim_trailing() |> String.split("\n") |> List.last()
    File.rm_rf!(dir)

    ok =
      status == want_exit(want) and satisfied?(report, want) and
        String.contains?(last, want_banner(want))

    check(id, "#{what} -> exit #{status}; #{summary(report)}\n        #{last}", ok)
  end

  defp want_exit({:clean}), do: 0
  defp want_exit({:drift, _}), do: 1
  defp want_exit({:refused, _, _}), do: 2

  defp want_banner({:clean}), do: "rows-drift: CLEAN"
  defp want_banner({:drift, _}), do: "rows-drift: DRIFT"
  defp want_banner({:refused, g, _}), do: "rows-drift: REFUSED - #{g} ("

  defp satisfied?(report, {:clean}), do: report["verdict"] == "clean" and counts(report) == %{}

  defp satisfied?(report, {:drift, want}),
    do: report["verdict"] == "drift" and counts(report) == want

  defp satisfied?(report, {:refused, g, side}),
    do: report["verdict"] == "refused" and fired(report) == [{g, side}]

  defp counts(report) do
    for c <- RowsDrift.classes(), n = length(report[c] || []), n > 0, into: %{}, do: {c, n}
  end

  defp fired(report),
    do: report["refusals"] |> Enum.map(&{&1["guard"], &1["side"]}) |> Enum.uniq()

  defp summary(%{"verdict" => "refused"} = r), do: "refused by #{inspect(fired(r))}"
  defp summary(r), do: "#{r["verdict"]} #{inspect(counts(r))}"

  # --- neverwrite: F1, on decoys only ---------------------------------------------------

  defp neverwrite do
    header("NEVERWRITE — no output path may name the protected file, by any route (decoys only)")
    {dir, protected, alias_dir, hard} = decoy()
    before = File.read!(protected)
    fx = stamped_file()
    via_alias = Path.join(alias_dir, "committed.json")
    other = Path.join(dir, "other-report.json")

    cases = [
      {"NW1", "--json names the protected file literally", ["--fresh", fx, "--json", protected],
       64},
      {"NW2", "--json reaches it through a parent-directory symlink",
       ["--fresh", fx, "--json", via_alias], 64},
      {"NW3", "--json reaches it through a hard link", ["--fresh", fx, "--json", hard], 64},
      {"NW4", "--keep reaches it through a parent-directory symlink (refused before capture)",
       ["--keep", via_alias], 64},
      {"NW0", "--json names an unrelated path (must be written)",
       ["--fresh", fx, "--json", other], 0}
    ]

    results =
      for {id, what, args, want} <- cases do
        {out, status} =
          System.cmd("mix", ["conformance.rows_drift", "--committed", protected | args],
            stderr_to_stdout: true
          )

        intact = File.read!(protected) == before
        wrote_other = id != "NW0" or File.exists?(other)
        last = out |> String.trim_trailing() |> String.split("\n") |> List.last()

        check(
          id,
          "#{what} -> exit #{status}; protected bytes unchanged: #{intact}\n        #{last}",
          status == want and intact and wrote_other
        )
      end

    File.rm_rf!(dir)
    results ++ post_capture_links() ++ dotdot() ++ unrelated_links() ++ scratch_dirs()
  end

  # MES-260: a control's own directory. SD1 is the crash of 2026-11-17, a directory left by an
  # earlier run at the path a run is about to use. SD2 is what keeps two running VMs apart.
  defp scratch_dirs do
    stale = Path.join(System.tmp_dir!(), "stale")
    File.mkdir!(stale)
    File.write!(Path.join(stale, "committed.json"), "STALE")

    refused =
      try do
        {:accepted, Scratch.create!(stale)}
      rescue
        e in File.Error -> e.reason
      end

    left = {File.ls!(stale), File.read!(Path.join(stale, "committed.json"))}
    names = for _ <- 1..2, do: Scratch.name("sd")
    pid = Enum.all?(names, &String.starts_with?(&1, "sd_#{System.pid()}_"))

    [
      check(
        "SD1",
        "a directory that exists already -> #{inspect(refused)}; it holds #{inspect(left)}",
        refused == :eexist and left == {["committed.json"], "STALE"}
      ),
      check(
        "SD2",
        "a name holds this VM's pid: #{pid}; two names differ: #{names == Enum.uniq(names)}",
        pid and names == Enum.uniq(names)
      )
    ]
  end

  # NW5/NW6 (R1-1): the output path does not exist when the task starts, so the first check
  # passes. A DECOY `mix`, first on the task's PATH and used only for capture's child, copies
  # the fixture to MCP_ETCC_ROWS and then plants the output path as a symlink to the protected
  # file. The write must still be refused (64), with the protected bytes unchanged.
  defp post_capture_links do
    for {id, flag} <- [{"NW5", "--json"}, {"NW6", "--keep"}] do
      {dir, protected, _alias, _hard} = decoy()
      before = File.read!(protected)
      out = Path.join(dir, "output.json")
      bin = decoy_mix(dir)
      real_mix = System.find_executable("mix") || raise "mix is not on PATH"

      {text, status} =
        System.cmd(real_mix, ["conformance.rows_drift", "--committed", protected, flag, out],
          stderr_to_stdout: true,
          env: [
            {"PATH", bin <> ":" <> System.get_env("PATH", "")},
            {"RD_DECOY_FIXTURE", stamped_file()},
            {"RD_DECOY_TARGET", protected},
            {"RD_DECOY_LINK", out}
          ]
        )

      planted = match?({:ok, _}, :file.read_link(out))
      intact = File.read!(protected) == before
      File.rm_rf!(dir)
      last = text |> String.trim_trailing() |> String.split("\n") |> List.last()

      check(
        id,
        "#{flag} planted as a link to the protected file DURING the capture -> exit #{status}; " <>
          "link planted: #{planted}; protected bytes unchanged: #{intact}\n        #{last}",
        status == 64 and planted and intact
      )
    end
  end

  # A decoy `mix` for capture's child only: copies the fixture to MCP_ETCC_ROWS and, when
  # RD_DECOY_LINK is set, plants it as a symlink to RD_DECOY_TARGET. Returns its directory.
  defp decoy_mix(dir) do
    bin = Path.join(dir, "decoy-bin")
    File.mkdir_p!(bin)
    fake = Path.join(bin, "mix")

    File.write!(fake, """
    #!/bin/sh
    cp "$RD_DECOY_FIXTURE" "$MCP_ETCC_ROWS"
    if [ -n "$RD_DECOY_LINK" ]; then ln -s "$RD_DECOY_TARGET" "$RD_DECOY_LINK"; fi
    exit 0
    """)

    File.chmod!(fake, 0o755)
    bin
  end

  # NW9/NW10 (R2-1), no race: the output path ALREADY is a symlink to an UNRELATED decoy
  # file, and a separate decoy is protected. Nothing is refused, so the run succeeds; the
  # write must REPLACE the link with a regular file holding the output (the report for
  # --json, the capture for --keep), leaving the link's target and the protected file
  # byte-unchanged. A direct write would follow the link and change the target. WB3 is the
  # same case at helper level, on `write_output!/3`.
  defp unrelated_links do
    fx = stamped_file()

    task_cases =
      for {id, flag} <- [{"NW9", "--json"}, {"NW10", "--keep"}] do
        {dir, protected, _alias, _hard} = decoy()
        before = File.read!(protected)
        target = Path.join(dir, "unrelated.json")
        File.write!(target, "UNRELATED-TARGET")
        out = Path.join(dir, "output.json")
        :ok = File.ln_s(target, out)
        bin = decoy_mix(dir)
        real_mix = System.find_executable("mix") || raise "mix is not on PATH"

        args =
          if flag == "--json",
            do: ["--fresh", fx, "--json", out],
            else: ["--keep", out]

        {text, status} =
          System.cmd(real_mix, ["conformance.rows_drift", "--committed", protected | args],
            stderr_to_stdout: true,
            env: [
              {"PATH", bin <> ":" <> System.get_env("PATH", "")},
              {"RD_DECOY_FIXTURE", fx},
              {"RD_DECOY_LINK", ""}
            ]
          )

        regular = match?({:ok, %File.Stat{type: :regular}}, File.lstat(out))
        body = if regular, do: File.read!(out), else: ""

        holds =
          if flag == "--json",
            do: match?({:ok, %{"schema" => "etcc-rows-drift/1"}}, Jason.decode(body)),
            else: body == File.read!(fx)

        target_intact = File.read!(target) == "UNRELATED-TARGET"
        intact = File.read!(protected) == before
        File.rm_rf!(dir)
        last = text |> String.trim_trailing() |> String.split("\n") |> List.last()

        check(
          id,
          "#{flag} is a symlink to an unrelated file -> exit #{status}; output now a regular " <>
            "file: #{regular}; holds the #{if flag == "--json", do: "report", else: "capture"}: " <>
            "#{holds}; link target unchanged: #{target_intact}; protected unchanged: #{intact}" <>
            "\n        #{last}",
          status == 0 and regular and holds and target_intact and intact
        )
      end

    {ok, detail} = unrelated_link_write(RowsDrift)

    task_cases ++
      [check("WB3", "write_output!/3 through a link to an unrelated file: " <> detail, ok)]
  end

  # Helper-level R2-1: returns {satisfied, detail}.
  defp unrelated_link_write(module) do
    {dir, protected, _alias, _hard} = decoy()
    before = File.read!(protected)
    target = Path.join(dir, "unrelated.json")
    File.write!(target, "UNRELATED-TARGET")
    out = Path.join(dir, "output.json")
    :ok = File.ln_s(target, out)

    result =
      try do
        module.write_output!(out, "REPORT", [protected])
      rescue
        e -> {:raised, Exception.message(e)}
      end

    regular = match?({:ok, %File.Stat{type: :regular}}, File.lstat(out))
    holds = regular and File.read!(out) == "REPORT"
    target_intact = File.read!(target) == "UNRELATED-TARGET"
    intact = File.read!(protected) == before
    File.rm_rf!(dir)

    {result == :ok and regular and holds and target_intact and intact,
     "result #{inspect(result)}; output regular file: #{regular}; holds REPORT: #{holds}; " <>
       "link target unchanged: #{target_intact}; protected unchanged: #{intact}"}
  end

  # NW7/NW8 (R1-2): a/link -> b/sub, so the kernel resolves a/link/../committed.json to
  # b/committed.json. (a) With b/committed.json protected and NOT yet existing, --json through
  # that path must be refused 64 and must not create it. (b) With a/committed.json protected
  # and a distinct b/committed.json existing, the same path must NOT be refused: it is written,
  # and the protected file is unchanged.
  defp dotdot do
    fx = stamped_file()

    a_case =
      with_dotdot(fn %{via: via, b_committed: b, a_committed: _} ->
        {text, status} =
          System.cmd(
            "mix",
            ["conformance.rows_drift", "--committed", b, "--fresh", fx, "--json", via],
            stderr_to_stdout: true
          )

        created = File.exists?(b)
        last = text |> String.trim_trailing() |> String.split("\n") |> List.last()

        check(
          "NW7",
          "--json a/link/../committed.json with b/committed.json protected and absent -> " <>
            "exit #{status}; b/committed.json created: #{created}\n        #{last}",
          status == 64 and not created
        )
      end)

    b_case =
      with_dotdot(fn %{via: via, b_committed: b, a_committed: a} ->
        File.cp!(@fixture, a)
        File.write!(b, "DISTINCT-B")
        before = File.read!(a)

        {text, status} =
          System.cmd(
            "mix",
            ["conformance.rows_drift", "--committed", a, "--fresh", fx, "--json", via],
            stderr_to_stdout: true
          )

        intact = File.read!(a) == before
        written = File.read!(b) != "DISTINCT-B"
        last = text |> String.trim_trailing() |> String.split("\n") |> List.last()

        check(
          "NW8",
          "--json a/link/../committed.json with a/committed.json protected, distinct b exists -> " <>
            "exit #{status}; b written: #{written}; a unchanged: #{intact}\n        #{last}",
          status == 0 and written and intact
        )
      end)

    [a_case, b_case]
  end

  defp with_dotdot(fun) do
    dir = Scratch.dir!("rows_drift_dotdot")
    a = Path.join(dir, "a")
    b = Path.join(dir, "b")
    File.mkdir_p!(a)
    File.mkdir_p!(Path.join(b, "sub"))
    :ok = File.ln_s(Path.join(b, "sub"), Path.join(a, "link"))

    paths = %{
      dir: dir,
      via: Path.join([a, "link", "..", "committed.json"]),
      a_committed: Path.join(a, "committed.json"),
      b_committed: Path.join(b, "committed.json")
    }

    try do
      fun.(paths)
    after
      File.rm_rf!(dir)
    end
  end

  # The fixture as a capture of the clone (stamped: tip HEAD, suite_rc 0), for every case that
  # passes --fresh or feeds the decoy `mix`. It is written beside the clone, never in it (RT2).
  # A --keep of it holds the same bytes: keep_bytes re-encodes the capture with suite_rc 0.
  defp stamped_file do
    path = Path.join(Path.dirname(File.cwd!()), "stamped-fixture.json")
    unless File.exists?(path), do: File.write!(path, ExUnitRows.encode(stamp(fixture())))
    path
  end

  # decoy/committed.json (the protected file: the fixture's bytes), decoy/alias -> decoy,
  # decoy/hard.json hard-linked to the protected file.
  defp decoy do
    dir = Scratch.dir!("rows_drift_decoy")
    protected = Path.join(dir, "committed.json")
    File.cp!(@fixture, protected)
    alias_dir = Path.join(dir, "alias")
    :ok = File.ln_s(dir, alias_dir)
    hard = Path.join(dir, "hard.json")
    :ok = File.ln(protected, hard)
    {dir, protected, alias_dir, hard}
  end

  # --- leftover: the capture's private directory (MES-257) ---------------------------------

  # {id, what, the child's rows file (nil: none), its exit, --keep?, the task's exit, what its
  #  last line holds, transcript shown?, what the --keep path holds after (nil: no such file)}
  defp leftover do
    header("LEFTOVER — the capture's private directory is gone at each exit below")
    fx = fixture()
    fs = stamp(fx)
    rows = ExUnitRows.encode(fs)
    drifted = update_row(fs, hd(fx["rows"])["key"], &%{&1 | "line" => &1["line"] + 3})

    [
      {"LO1", "clean", rows, 0, nil, 0, "rows-drift: CLEAN", false, nil},
      {"LO2", "drift", ExUnitRows.encode(drifted), 0, nil, 1, "rows-drift: DRIFT", false, nil},
      {"LO3", "refused, the suite exited 2", rows, 2, nil, 2, "REFUSED - RD7 (", true, nil},
      {"LO4", "--keep, but the suite wrote no rows file", nil, 1, :plain, 2, "REFUSED - RD1 (",
       true, nil},
      {"LO5", "--keep of a rows file that cannot be decoded", "garbage", 1, :plain, 2,
       "REFUSED - RD1 (", true, "garbage"},
      {"LO6", "--keep became the protected file during the capture", rows, 0, :link, 64,
       "Nothing was written.", false, File.read!(@fixture)},
      {"LO4b", "LO4 over an older FILE, which stays and which the note names", nil, 1, :older, 2,
       "REFUSED - RD1 (", true, "OLDER"},
      {"LO7", "an exception: --keep under a path that is a regular file", rows, 0, :under_file, 1,
       "", false, nil},
      {"LO8", "the directory cannot be removed, which the task says", rows, 0, :stuck, 0,
       "rows-drift: CLEAN", false, nil}
    ]
    |> Enum.map(&leftover_case/1)
    |> Kernel.++([stopped_case(rows)])
  end

  # LO9 (MES-260): the capture's child signals the task's VM. The shell writes down its pid and
  # then becomes the task, so that pid is the VM's.
  defp stopped_case(rows) do
    mix = System.find_executable("mix") || raise "mix is not on PATH"

    got =
      for signal <- ~w(TERM HUP QUIT) do
        dir = Scratch.dir!("rows_drift_leftover")
        src = Path.join(dir, "child-rows.json")
        File.write!(src, rows)
        {env, _saw} = leftover_env(dir, src, 0)
        pid = Path.join(dir, "pid")

        {text, status} =
          System.cmd("sh", ["-c", ~s(echo $$ > "$1"; exec "$0" conformance.rows_drift), mix, pid],
            stderr_to_stdout: true,
            env: env ++ [{"RD_LEFT_SIGNAL", signal}, {"RD_LEFT_PID", pid}]
          )

        ended = child_ended?(pid <> ".child")
        File.rm_rf!(dir)
        {signal, status, last(text), ended}
      end

    check(
      "LO9",
      "a signal to the task's VM during the capture -> {signal, exit, last line, the case's " <>
        "child has ended}: #{inspect(got)}",
      Enum.all?(got, fn {signal, status, line, ended} ->
        status == 3 and ended and
          String.starts_with?(line, "rows-drift: STOPPED by SIG#{signal} ")
      end)
    )
  end

  # LO9's child ends by itself: it signals the VM, waits until that is gone (five seconds at
  # most), and exits. True once it is gone too, which this waits for, five seconds at most. A
  # process nobody has reaped yet still has a pid, and ps marks it defunct.
  defp child_ended?(file, tries \\ 50) do
    {comm, _} = System.cmd("ps", ["-o", "comm=", "-p", file |> File.read!() |> String.trim()])

    cond do
      String.trim(comm) == "" or String.contains?(comm, "<defunct>") -> true
      tries == 0 -> false
      true -> Process.sleep(100) && child_ended?(file, tries - 1)
    end
  end

  # Root can remove the directory LO8 makes unremovable, so LO8 would test nothing.
  defp root?, do: System.cmd("id", ["-u"]) == {"0\n", 0}

  defp leftover_case({"LO8" = id, _, _, _, _, _, _, _, _} = c) do
    if root?(),
      do: check(id, "NOT TESTED: run as root, which can remove any directory", false),
      else: run_leftover_case(c)
  end

  defp leftover_case(c), do: run_leftover_case(c)

  defp run_leftover_case({id, what, rows, rc, keep, want, ends, shown, holds}) do
    dir = Scratch.dir!("rows_drift_leftover")
    protected = Path.join(dir, "committed.json")
    File.cp!(@fixture, protected)
    src = Path.join(dir, "child-rows.json")
    if rows, do: File.write!(src, rows)
    {env, saw} = leftover_env(dir, rows && src, rc)
    out = if keep == :under_file, do: Path.join(protected, "kept"), else: Path.join(dir, "kept")

    env =
      if keep == :link,
        do: env ++ [{"RD_LEFT_LINK", out}, {"RD_LEFT_TARGET", protected}],
        else: env

    if keep == :older, do: File.write!(out, "OLDER")
    env = if keep == :stuck, do: env ++ [{"RD_LEFT_STUCK", "1"}], else: env
    args = if keep in [nil, :stuck], do: [], else: ["--keep", out]
    {text, status} = task(["--committed", protected | args], env)
    gone = if keep == :stuck, do: left_and_named?(saw, text), else: made_and_gone?(saw, dir)
    noted = String.contains?(text, "#{out} exists, and this task did not write it")
    said = String.contains?(text, "LEFTOVER-TRANSCRIPT")

    kept =
      case File.read(out) do
        {:ok, bytes} -> bytes
        _ -> nil
      end

    File.rm_rf!(dir)

    check(
      id,
      "#{what} -> exit #{status}; directory as expected: #{gone}; transcript shown: #{said}; " <>
        "kept as expected: #{kept == holds}; older FILE noted: #{noted}\n        #{last(text)}",
      status == want and gone and said == shown and kept == holds and noted == (keep == :older) and
        String.contains?(last(text), ends)
    )
  end

  # A private TMPDIR, and a `mix` for the capture's child only. It writes the directory of
  # MCP_ETCC_ROWS to `saw`, copies `rows` there when given, and exits `rc`.
  defp leftover_env(dir, rows, rc) do
    bin = Path.join(dir, "bin")
    tmp = Path.join(dir, "tmp")
    saw = Path.join(dir, "saw")
    Enum.each([bin, tmp], &File.mkdir_p!/1)
    fake = Path.join(bin, "mix")

    File.write!(fake, """
    #!/bin/sh
    dirname "$MCP_ETCC_ROWS" > "$RD_LEFT_SAW"
    printf 'LEFTOVER-TRANSCRIPT \\377\\376\\n'
    if [ -n "$RD_LEFT_ROWS" ]; then cp "$RD_LEFT_ROWS" "$MCP_ETCC_ROWS"; fi
    if [ -n "$RD_LEFT_LINK" ]; then ln -s "$RD_LEFT_TARGET" "$RD_LEFT_LINK"; fi
    if [ -n "$RD_LEFT_STUCK" ]; then
      d=$(dirname "$MCP_ETCC_ROWS")/stuck; mkdir "$d"; : > "$d/file"; chmod 500 "$d"
    fi
    if [ -n "$RD_LEFT_SIGNAL" ]; then
      echo $$ > "$RD_LEFT_PID.child"; vm=$(cat "$RD_LEFT_PID"); n=0
      kill -s "$RD_LEFT_SIGNAL" "$vm"
      while [ $n -lt 50 ] && kill -0 "$vm" 2>/dev/null; do sleep 0.1; n=$((n + 1)); done
    fi
    exit "$RD_LEFT_RC"
    """)

    File.chmod!(fake, 0o755)

    {[
       {"PATH", bin <> ":" <> System.get_env("PATH", "")},
       {"TMPDIR", tmp},
       {"RD_LEFT_SAW", saw},
       {"RD_LEFT_ROWS", rows || ""},
       {"RD_LEFT_RC", to_string(rc)}
     ], saw}
  end

  # LO8: the directory is still there and the output names it. It is made removable again here.
  defp left_and_named?(saw, text) do
    made = saw |> File.read!() |> String.trim()
    left = File.exists?(Path.join(made, "stuck/file"))
    if left, do: File.chmod!(Path.join(made, "stuck"), 0o700)
    left and String.contains?(text, "temporary directory #{made} could not be removed")
  end

  # The directory the child wrote down was made under this case's TMPDIR, and is gone.
  defp made_and_gone?(saw, dir) do
    case File.read(saw) do
      {:ok, line} ->
        made = String.trim(line)
        String.starts_with?(made, Path.join(dir, "tmp") <> "/") and not File.exists?(made)

      _ ->
        false
    end
  end

  # --- mutation -------------------------------------------------------------------------

  defp mutants do
    stubs = [
      {"M1", "diff/2 returns no drift at all", "def diff(committed, fresh) do",
       ~s|def diff(_, _), do: Map.new(~w(added removed moved relined refielded restatus rename_candidates), &{&1, []})|,
       ~w(P1 P2 P3 P4 P5 P6 P7 P8)},
      {"M3", "every refusal stubbed", "def refusals(side, artefact) do",
       "def refusals(_, _), do: []", Enum.map(guard_cases(), &elem(&1, 0))},
      {"M-added", "added/2 stubbed", "def added(c, f)", "def added(_, _), do: []", ~w(P1 P2)},
      {"M-removed", "removed/2 stubbed", "def removed(c, f)", "def removed(_, _), do: []",
       ~w(P2 P7)},
      {"M-moved", "moved/3 stubbed", "def moved(c, f, shared) do", "def moved(_, _, _), do: []",
       ~w(P3 P8)},
      {"M-relined", "relined/3 stubbed", "def relined(c, f, shared) do",
       "def relined(_, _, _), do: []", ~w(P4 P8)},
      {"M-refielded", "refielded/3 stubbed", "def refielded(c, f, shared) do",
       "def refielded(_, _, _), do: []", ~w(P5)},
      {"M-restatus", "restatus/3 stubbed", "def restatus(c, f, shared) do",
       "def restatus(_, _, _), do: []", ~w(P6)}
    ]

    guard_stubs =
      for {g, call} <- @guard_calls do
        [fun, _] = String.split(call, "(")
        reds = [g, g <> "c"] ++ extra_reds(g)

        # rd1_schema/1 has three clauses; its first clause's head is unique.
        head =
          if g == "RD1", do: ~s|def rd1_schema(%{"schema" => @rows_schema|, else: "def #{fun}("

        {"M-#{g}", "#{g} stubbed", head, "def #{fun}(_), do: nil", reds}
      end

    side_bypasses =
      for {g, call} <- @guard_calls, {skip, keep, reds} <- side_reds(g) do
        {"M-#{g}-#{skip}", "#{g} skipped on the #{skip} side only", call,
         ~s|if(side == "#{keep}", do: #{call})|, reds}
      end

    regressions = [
      {"M-F3", "relined restricted to same-file keys again (the pre-F3 condition)",
       ~s|for k <- shared,\n        c[k]["line"] != f[k]["line"],|,
       ~s|for k <- shared,\n        c[k]["file"] == f[k]["file"],\n        c[k]["line"] != f[k]["line"],|,
       ~w(P8)},
      {"M-R1-1", "the write-boundary protection removed (outputs written directly)",
       "  def write_output!(out, bytes, protected) do",
       "  def write_output!(out, bytes, _protected), do: File.write!(out, bytes)\n" <>
         "  def write_output!(out, bytes, protected) do", ~w(WB1 WB2)},
      {"M-R1-1w", "the rename removed, the write-boundary re-check kept (R2-1)",
       "  defp atomic_write!(out, bytes) do",
       "  defp atomic_write!(out, bytes), do: File.write!(out, bytes)\n" <>
         "  defp atomic_write!(out, bytes) do", ~w(WB3)},
      {"M-R1-1r", "the write-boundary re-check removed, the rename kept",
       "  def write_output!(out, bytes, protected) do",
       "  def write_output!(out, bytes, _protected), do: atomic_write!(out, bytes)\n" <>
         "  def write_output!(out, bytes, protected) do", ~w(WB1 WB2)},
      {"M-R1-2", "real_path/1 collapses `..` lexically first again (the pre-R1-2 resolution)",
       "  defp absolute_parts(path) do",
       "  defp absolute_parts(path), do: tl(Path.split(Path.expand(path)))\n" <>
         "  defp absolute_parts(path) do", ~w(RPa RPb)},
      {"M-R1-3", "RD9 dropped from the advertised guard list",
       "@guards ~w(RD1 RD2 RD3 RD4 RD5 RD6 RD7 RD8 RD9)",
       "@guards ~w(RD1 RD2 RD3 RD4 RD5 RD6 RD7 RD8)", ~w(GL)},
      {"M-F1", "same_file?/2 lexical only (the pre-F1 comparison)", "  def same_file?(a, b) do",
       "  def same_file?(a, b), do: Path.expand(a) == Path.expand(b)\n  def same_file?(a, b) do",
       ~w(NW2 NW3)}
    ]

    # MES-249: the provenance guards and --keep.
    provenance = [
      {"MT1", "RT1 stubbed: a capture of another commit accepted", "  def rt1_tip(fresh) do",
       "  def rt1_tip(_), do: nil\n  def rt1_tip(fresh) do", ~w(RT1 RT1m)},
      {"MT2", "RT2 stubbed: a dirty tree judged", "  def rt2_worktree do",
       "  def rt2_worktree, do: nil\n  def rt2_worktree do", ~w(RT2 RT2m)},
      {"MT3", "RT3 stubbed: a capture with no suite_rc accepted", "  def rt3_suite_rc(fresh) do",
       "  def rt3_suite_rc(_), do: nil\n  def rt3_suite_rc(fresh) do", ~w(RT3)},
      {"MP", "adjudicate/2 reduced to check/2: no provenance guard at all",
       "  def adjudicate(committed, fresh) do",
       "  def adjudicate(c, f), do: check(c, f)\n  def adjudicate(committed, fresh) do",
       ~w(RT1 RT1m RT2 RT2m RT3)},
      {"MRc", "RD7's suite_rc limb removed (a non-zero-suite replay accepted)",
       "rc not in [0, nil] ->", "false ->", ~w(RD7rc)},
      {"MK", "--keep writes the formatter's raw bytes again, dropping suite_rc",
       "def keep_bytes(%{} = artefact, _raw_path), do: ExUnitRows.encode(artefact)",
       "def keep_bytes(%{} = _artefact, raw_path), do: File.read!(raw_path)", ~w(K1 K2)},
      {"M-GLp", "RT3 dropped from the advertised provenance list",
       "@provenance_guards ~w(RT1 RT2 RT3)", "@provenance_guards ~w(RT1 RT2)", ~w(GL)},
      {"MA", "RT1-RT3 all checked after a fresh RD1 refusal",
       "    if rd1_schema(fresh) == nil do", "    if true do", ~w(RD1n)},
      {"MA2", "RT2 alone checked after a fresh RD1 refusal (only RT1 and RT3 skipped)",
       ~s{|> Enum.map(&tag(&1, "fresh"))\n    else\n      []\n},
       ~s{|> Enum.map(&tag(&1, "fresh"))\n    else\n} <>
         ~s{      for r <- [rt2_worktree()], r != nil, do: tag(r, "fresh")\n}, ~w(RD1n)}
    ]

    # MES-257: the capture's private directory, and the transcript shown in its place.
    leftovers = [
      {"MD1", "the capture's directory is never removed", "      remove(dir)", "      :ok",
       ~w(DR DX)},
      {"MD2", "the capture's directory is removed on a normal return only",
       ~s{run_suite() |> fun.()\n    after\n      remove(dir)},
       ~s{run_suite() |> fun.() |> tap(fn _ -> remove(dir) end)\n    after\n      :ok}, ~w(DX)},
      {"MD5", "a directory that cannot be removed raises again (MES-260)", "      remove(dir)",
       "      File.rm_rf!(dir)", ~w(DU)},
      {"MD3", "the transcript is never shown", "  def transcript(artefact, out) do",
       "  def transcript(_, _), do: nil\n  def transcript(artefact, out) do", ~w(TR)},
      {"MD4", "the transcript's invalid bytes are kept, which Mix.shell raises on",
       "String.replace_invalid(out)", "out", ~w(TR)}
    ]

    Enum.map(stubs ++ guard_stubs, fn {id, what, head, stub, reds} ->
      {id, what, "  " <> head, "  " <> stub <> "\n  " <> head, reds}
    end) ++ side_bypasses ++ regressions ++ provenance ++ leftovers
  end

  defp extra_reds("RD7"), do: ["RD7rc"]
  defp extra_reds("RD9"), do: ["RD9x"]
  defp extra_reds(_), do: []

  # {side skipped, side kept, cases that must go red}
  defp side_reds(g),
    do: [{"committed", "fresh", [g <> "c"]}, {"fresh", "committed", [g] ++ extra_reds(g)}]

  defp mutation do
    header("MUTATION — each one-change mutant turns red exactly the cases it names")

    {dir, protected, alias_dir, hard} = decoy()

    nw = %{
      "NW2" => {:same_file, Path.join(alias_dir, "committed.json"), protected},
      "NW3" => {:same_file, hard, protected}
    }

    cases =
      Map.new(plant_cases() ++ guard_cases(), fn {id, _, c, f, w} -> {id, {c, f, w}} end)
      |> Map.merge(Map.new(provenance_cases(), fn {id, _, c, f, w, d} -> {id, {c, f, w, d}} end))
      |> Map.merge(%{"K1" => {:keep, "K1"}, "K2" => {:keep, "K2"}})
      |> Map.merge(nw)
      |> Map.merge(%{
        "WB1" => {:write_boundary, :final_link},
        "WB2" => {:write_boundary, :parent_link},
        "WB3" => :unrelated_link,
        "RPa" => {:dotdot, :a},
        "RPb" => {:dotdot, :b},
        "GL" => :guard_list,
        "DR" => {:leftover, :return},
        "DX" => {:leftover, :raise},
        "DU" => :stuck,
        "TR" => :transcript
      })

    source = File.read!(@source)

    results =
      Enum.map(mutants(), fn {mid, what, from, to, reds} ->
        control = Enum.all?(reds, &satisfied_by?(RowsDrift, cases[&1]))
        mutant = compile_mutant(source, mid, from, to)
        flipped = for id <- reds, do: {id, not satisfied_by?(mutant, cases[id])}

        check(
          mid,
          "#{what}: unmutated satisfies #{Enum.join(reds, ",")} = #{control}; " <>
            "mutant turns red #{inspect(for {id, true} <- flipped, do: id)}",
          control and Enum.all?(flipped, &elem(&1, 1))
        )
      end)

    File.rm_rf!(dir)
    results
  end

  defp satisfied_by?(module, {:same_file, a, b}), do: module.same_file?(a, b)

  defp satisfied_by?(module, :unrelated_link), do: module |> unrelated_link_write() |> elem(0)

  defp satisfied_by?(module, :guard_list) do
    Enum.sort(module.guards() ++ module.provenance_guards()) == exercised_guards()
  end

  defp satisfied_by?(module, {:keep, id}), do: keep_cases(module)[id]

  # MES-257 in-process: capture!/1 with the leftover child, its function returning (DR) or
  # raising (DX). Satisfied only if the directory was made in this case's TMPDIR and is gone.
  defp satisfied_by?(module, {:leftover, how}) do
    dir = Scratch.dir!("rows_drift_leftover")
    {env, saw} = leftover_env(dir, stamped_file(), 0)
    was = for {k, _} <- env, do: {k, System.get_env(k)}
    System.put_env(env)

    try do
      module.capture!(fn _ -> if how == :raise, do: raise("planted"), else: :ok end)
    rescue
      RuntimeError -> :ok
    after
      for {k, v} <- was, do: if(v, do: System.put_env(k, v), else: System.delete_env(k))
    end

    gone = made_and_gone?(saw, dir)
    File.rm_rf!(dir)
    gone
  end

  # MES-260 in-process: the function's result stands when the directory cannot be removed.
  defp satisfied_by?(module, :stuck) do
    dir = Scratch.dir!("rows_drift_leftover")
    {env, saw} = leftover_env(dir, stamped_file(), 0)
    env = env ++ [{"RD_LEFT_STUCK", "1"}]
    was = for {k, _} <- env, do: {k, System.get_env(k)}
    System.put_env(env)
    shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)

    result =
      try do
        module.capture!(fn _ -> :stands end)
      rescue
        e in File.Error -> e.reason
      after
        Mix.shell(shell)
        for {k, v} <- was, do: if(v, do: System.put_env(k, v), else: System.delete_env(k))
      end

    said =
      receive do
        {:mix_shell, :error, [text]} -> text
      after
        0 -> ""
      end

    named = left_and_named?(saw, said)
    File.rm_rf!(dir)
    result == :stands and named
  end

  defp satisfied_by?(module, :transcript) do
    shown = fn a ->
      text = module.transcript(a, "SUITE-OUTPUT " <> <<0xFF, 0xFE>>) || ""
      String.valid?(text) and String.contains?(text, "SUITE-OUTPUT")
    end

    shown.(%{"run" => %{"suite_rc" => 2}}) and shown.(:missing) and
      not shown.(%{"run" => %{"suite_rc" => 0}})
  end

  # R1-2 in-process: (a) the dotdot path IS b/committed.json (absent); (b) it is NOT
  # a/committed.json, though a lexical collapse says it is.
  defp satisfied_by?(module, {:dotdot, which}) do
    with_dotdot(fn %{via: via, a_committed: a, b_committed: b} ->
      case which do
        :a ->
          module.same_file?(via, b)

        :b ->
          File.write!(a, "A")
          File.write!(b, "B")
          not module.same_file?(via, a)
      end
    end)
  end

  # R1-1 in-process, on a fresh decoy each time: the output path already IS a link to the
  # protected file when write_output!/3 is called (as after a mid-capture swap). WB1 links
  # the final component; WB2 links a parent directory. Satisfied only if the write is
  # refused AND the protected bytes are unchanged.
  defp satisfied_by?(module, {:write_boundary, kind}) do
    {dir, protected, _alias, _hard} = decoy()
    before = File.read!(protected)

    out =
      case kind do
        :final_link ->
          link = Path.join(dir, "out.json")
          :ok = File.ln_s(protected, link)
          link

        :parent_link ->
          plink = Path.join(dir, "plink")
          :ok = File.ln_s(dir, plink)
          Path.join(plink, "committed.json")
      end

    result =
      try do
        module.write_output!(out, "REPORT", [protected])
      rescue
        e -> {:raised, Exception.message(e)}
      end

    ok = match?({:refused, _}, result) and File.read!(protected) == before
    File.rm_rf!(dir)
    ok
  end

  # Every report case is judged through adjudicate/2, the task's own entry point (MES-249).
  defp satisfied_by?(module, {committed, fresh, want}),
    do: satisfied_by?(module, {committed, fresh, want, nil})

  defp satisfied_by?(module, {committed, fresh, want, dirty}) do
    report = with_dirty(dirty, fn -> module.adjudicate(committed, fresh) end)
    RowsDrift.exit_status(report) == want_exit(want) and satisfied?(report, want)
  end

  # Replace exactly one occurrence of `from` with `to`. Raises if `from` is not there exactly
  # once: a mutation that cannot be applied must not read as a pass.
  defp compile_mutant(source, mid, from, to) do
    n = source |> String.split(from) |> length() |> Kernel.-(1)

    unless n == 1 do
      raise "CANNOT MUTATE — #{mid}'s target text occurs #{n} times in #{@source} " <>
              "(need exactly 1): #{inspect(from)}. Update the mutation, or its cases are " <>
              "unfalsified."
    end

    name = "RowsDriftMutant#{String.replace(mid, "-", "")}#{System.unique_integer([:positive])}"

    mutated =
      source
      |> String.replace(from, to)
      |> String.replace("defmodule MCP.Conformance.RowsDrift do", "defmodule #{name} do")

    {result, _diagnostics} = Code.with_diagnostics(fn -> Code.compile_string(mutated) end)
    [{module, _} | _] = result
    module
  end

  # --- plumbing --------------------------------------------------------------------------

  defp fixture, do: @fixture |> File.read!() |> Jason.decode!()

  defp reseal(art) do
    rows = ExUnitRows.sort_rows(art["rows"])
    %{art | "rows" => rows} |> put_run("rows_md5", ExUnitRows.rows_md5(rows))
  end

  defp put_run(art, k, v), do: %{art | "run" => Map.put(art["run"], k, v)}
  defp add_row(art, row), do: reseal(%{art | "rows" => art["rows"] ++ [row]})

  defp drop_row(art, key),
    do: reseal(%{art | "rows" => Enum.reject(art["rows"], &(&1["key"] == key))})

  defp update_row(art, key, fun),
    do:
      reseal(%{
        art
        | "rows" => Enum.map(art["rows"], &if(&1["key"] == key, do: fun.(&1), else: &1))
      })

  defp header(t), do: IO.puts("\n== #{t} ==\n")

  defp check(id, what, ok) do
    IO.puts("  #{if ok, do: "ok  ", else: "FAIL"}  #{id}  #{what}")
    if ok, do: :ok, else: :error
  end

  defp verdict(results) do
    failed = Enum.count(results, &(&1 == :error))
    IO.puts("\n  #{length(results) - failed}/#{length(results)} as expected.")
    if failed > 0, do: 1, else: 0
  end

  # --- the clone (MES-249) ------------------------------------------------------------------

  # Run `fun` with the clone as the current directory, then remove it. The halt comes after the
  # clean-up, because System.halt/1 skips `after`.
  defp in_clone(fun) do
    root = Scratch.dir!("rows_drift_controls_clone")
    repo = Path.join(root, "repo")
    # Every other directory this run makes is under `root`, so the `after` below removes it too.
    System.put_env("TMPDIR", Scratch.create!(Path.join(root, "tmp")))

    status =
      try do
        head = git!(@project, ["rev-parse", "HEAD"])
        git!(root, ["clone", "-q", "--no-checkout", @project, repo])
        git!(repo, ["checkout", "-q", "-B", "main", head])
        for d <- ["deps", "_build"], do: File.cp_r!(Path.join(@project, d), Path.join(repo, d))
        # A capture (live mode) recompiles the test build HERE, not from this tree's beams.
        File.rm_rf!(Path.join(repo, "_build/test/lib/mcp_elixir_sdk"))
        {_, 0} = System.cmd("mix", ["compile"], cd: repo, stderr_to_stdout: true)
        IO.puts("clone: #{repo} at #{String.slice(head, 0, 7)}")
        File.cd!(repo, fn -> verdict(fun.()) end)
      after
        File.rm_rf!(root)
      end

    if status != 0, do: System.halt(status)
  end

  defp git!(args), do: git!(File.cwd!(), args)

  defp git!(dir, args) do
    {out, 0} = System.cmd("git", args, cd: dir, stderr_to_stdout: true)
    String.trim(out)
  end

  # --- live: two real captures (MES-249) ------------------------------------------------------

  defp live do
    header("LIVE — real captures of the clone: --keep, replay provenance, and the live path")
    dir = Scratch.dir!("rows_drift_live")
    kept = Path.join(dir, "kept.json")
    j1 = Path.join(dir, "live.json")
    head = git!(["rev-parse", "HEAD"])

    {env1, raw, saw1} = recording_env(dir, "1")
    {out1, st1} = task(["--keep", kept, "--json", j1], env1)
    r1 = decode_file(j1)
    k = decode_file(kept)

    l1 =
      check(
        "L1",
        "a live capture with --keep -> exit #{st1}, verdict #{r1["verdict"]}; kept tip " <>
          "#{inspect(get_in(k, ["run", "tip"]))}, suite_rc #{inspect(get_in(k, ["run", "suite_rc"]))}" <>
          "\n        #{last(out1)}",
        st1 in [0, 1] and r1["verdict"] in ["clean", "drift"] and st1 == RowsDrift.exit_status(r1) and
          get_in(k, ["run", "tip"]) == head and get_in(k, ["run", "suite_rc"]) == 0
      )

    raw_art = decode_file(raw)

    l2 =
      check(
        "L2",
        "the kept file is the formatter's own file (copied out by the child) plus suite_rc, " <>
          "nothing else",
        raw_art != %{} and not Map.has_key?(raw_art["run"], "suite_rc") and
          File.read!(kept) == ExUnitRows.encode(put_run(raw_art, "suite_rc", 0))
      )

    j3 = Path.join(dir, "replay.json")
    {out3, st3} = task(["--fresh", kept, "--json", j3])

    l3 =
      check(
        "L3",
        "the kept file replayed with --fresh at HEAD -> exit #{st3}; --json identical to L1's: " <>
          "#{File.read!(j3) == File.read!(j1)}\n        #{last(out3)}",
        st3 == st1 and File.read!(j3) == File.read!(j1)
      )

    {out3b, st3b} = task(["--committed", kept, "--fresh", kept])

    l3b =
      check(
        "L3b",
        "--committed KEPT --fresh KEPT -> exit #{st3b}\n        #{last(out3b)}",
        st3b == 0 and String.contains?(last(out3b), "rows-drift: CLEAN")
      )

    git!([
      "-c",
      "user.name=fixture",
      "-c",
      "user.email=fixture@invalid",
      "commit",
      "-q",
      "--allow-empty",
      "-m",
      "L4"
    ])

    l4 = live_refused("L4", "the kept file replayed one commit later", ["--fresh", kept], "RT1")
    git!(["reset", "-q", "--hard", head])

    l5 =
      with_dirty(:untracked, fn ->
        live_refused(
          "L5",
          "the kept file replayed over an untracked file",
          ["--fresh", kept],
          "RT2"
        )
      end)

    stripped = Path.join(dir, "stripped.json")
    File.write!(stripped, ExUnitRows.encode(%{k | "run" => Map.delete(k["run"], "suite_rc")}))
    l6 = live_refused("L6", "the kept file with suite_rc stripped", ["--fresh", stripped], "RT3")

    seven = Path.join(dir, "seven.json")
    File.write!(seven, ExUnitRows.encode(put_run(k, "suite_rc", 7)))
    l7 = live_refused("L7", "the kept file with suite_rc 7", ["--fresh", seven], "RD7")

    j8 = Path.join(dir, "dirty-live.json")
    {env8, _raw8, saw8} = recording_env(dir, "8")
    {out8, st8} = with_dirty(:untracked, fn -> task(["--json", j8], env8) end)
    r8 = decode_file(j8)
    fired8 = if r8 == %{}, do: [], else: fired(r8)

    l8 =
      check(
        "L8",
        "a live capture over an untracked file -> exit #{st8}; refused by #{inspect(fired8)}" <>
          "\n        #{last(out8)}",
        st8 == 2 and Enum.sort(fired8) == [{"RD6", "fresh"}, {"RT2", "fresh"}]
      )

    gone = for s <- [saw1, saw8], do: made_and_gone?(s, dir)

    l9 =
      check(
        "L9",
        "both captures' directories were made in this run's TMPDIR and are gone: #{inspect(gone)}",
        gone == [true, true]
      )

    File.rm_rf!(dir)
    [l1, l2, l3, l3b, l4, l5, l6, l7, l8, l9]
  end

  defp live_refused(id, what, args, guard) do
    dir = Scratch.dir!("rows_drift_live_case")
    j = Path.join(dir, "report.json")
    {out, st} = task(args ++ ["--json", j])
    r = decode_file(j)
    File.rm_rf!(dir)

    check(
      id,
      "#{what} -> exit #{st}; refused by #{inspect(if r == %{}, do: [], else: fired(r))}" <>
        "\n        #{last(out)}",
      st == 2 and r != %{} and fired(r) == [{guard, "fresh"}] and
        String.contains?(last(out), "rows-drift: REFUSED - #{guard} (")
    )
  end

  defp task(args, env \\ []),
    do: System.cmd("mix", ["conformance.rows_drift" | args], stderr_to_stdout: true, env: env)

  # A `mix` for the capture's child that runs the real one with the real PATH, then copies the
  # formatter's file out before the task removes it. Returns {env, the copy, the saw file}.
  defp recording_env(dir, n) do
    bin = Path.join(dir, "bin#{n}")
    tmp = Path.join(dir, "tmp")
    raw = Path.join(dir, "raw#{n}.json")
    saw = Path.join(dir, "saw#{n}")
    Enum.each([bin, tmp], &File.mkdir_p!/1)
    fake = Path.join(bin, "mix")
    real = System.find_executable("mix") || raise "mix is not on PATH"

    File.write!(fake, """
    #!/bin/sh
    PATH="$RD_REAL_PATH"
    dirname "$MCP_ETCC_ROWS" > "#{saw}"
    "#{real}" "$@"
    rc=$?
    cp "$MCP_ETCC_ROWS" "#{raw}"
    exit "$rc"
    """)

    File.chmod!(fake, 0o755)
    path = System.get_env("PATH", "")
    {[{"PATH", bin <> ":" <> path}, {"RD_REAL_PATH", path}, {"TMPDIR", tmp}], raw, saw}
  end

  defp decode_file(path),
    do: if(File.exists?(path), do: path |> File.read!() |> Jason.decode!(), else: %{})

  defp last(out), do: out |> String.trim_trailing() |> String.split("\n") |> List.last()
end

RowsDriftControls.run(System.argv())
