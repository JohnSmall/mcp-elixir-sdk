#!/usr/bin/env elixir
# MES-83 (B3) CONTROLS — the evidence that the row capture DISCRIMINATES.
#
#     mix run conformance/controls/exunit_rows_controls.exs states
#     mix run conformance/controls/exunit_rows_controls.exs flip
#     mix run conformance/controls/exunit_rows_controls.exs reconcile
#     mix run conformance/controls/exunit_rows_controls.exs sweep [seeds [from <seed>]]
#     mix run conformance/controls/exunit_rows_controls.exs exit
#     mix run conformance/controls/exunit_rows_controls.exs all
#
# ## What this exists to establish (hazard 4)
#
# A reporter that emitted `{"status": "passed"}` unconditionally would produce a
# perfect-looking artefact on every run, and a suite that is green tells you
# nothing about which of the two you have. "A control never seen red is a
# claim." So:
#
#   * `states`    — POSITIVE control. A real run over the committed fixtures
#                   produces all five statuses, each with its own row. The rows
#                   are PRINTED, not described.
#   * `flip`      — NEGATIVE control, and the sharper one. The SAME test, the
#                   same bytes, run twice: once excluded, once not. Its row must
#                   change status. A reporter that stamped a constant cannot do
#                   that, and neither can one that reads the source rather than
#                   the run.
#   * `reconcile` — AC1. The row count against ExUnit's OWN summary, per test
#                   type, on the full suite.
#   * `sweep`     — AC5. Row content across ~20 seeds. `sweep 5 from 10` runs
#                   seeds 10-14, so the 20 can be split and run side by side.
#                   Each part shows ONE md5 for its own seeds only: whoever
#                   splits it must also compare the parts' md5s with each other,
#                   as `mix conformance.controls_sweep` does (MES-259).
#   * `exit`      — MES-228. A test process, and a `setup_all` process, that
#                   DIE because a linked process crashed: ExUnit's
#                   `{:EXIT, pid}` failure kind. Before MES-228 that kind
#                   killed the formatter and no artefact was written, so this
#                   control read CONTROL DID NOT FIRE at the pre-fix tip.
#
# ## S7-4 — the instrument must be shown to have FIRED
#
# "The fixture did not load" and "the formatter emitted nothing" both produce a
# clean-looking run with no failure row: the well-formed answer that means the
# instrument never ran. Every subcommand therefore checks, as its own reported
# outcome, that the artefact exists, was written by THIS run (mtime at or after
# the run's start), and that the formatter announced itself on stderr. A miss
# prints `CONTROL DID NOT FIRE (not a result)` and exits non-zero, rather than
# printing a table that reads as a result.
#
# ## S7-2 — nothing here is restored, because nothing here is mutated
#
# The fixtures are committed files outside `test_paths`. The tree is checked
# with `git status --porcelain` before and after every subcommand anyway: an
# assurance that nothing was mutated is worth less than a measurement of it.
# A tree that changed exits non-zero.
defmodule ExUnitRowsControls do
  alias MCP.Conformance.ExUnitRows

  @fixture "conformance/controls/exunit_rows_control_fixture.exs"
  @invalid_fixture "conformance/controls/exunit_rows_invalid_fixture.exs"
  @exit_fixture "conformance/controls/exunit_rows_exit_fixture.exs"
  @exit_setup_all_fixture "conformance/controls/exunit_rows_exit_setup_all_fixture.exs"
  @exclude_tag "mes83_control_excluded"
  @seed "0"
  @default_seeds 20

  # The five keys the `states` control must produce, and the status each must
  # carry. Stated up front so the control has an expectation to MISS, rather
  # than a table to describe after the fact.
  @expected %{
    "MES83.ControlFixture/test passes" => "passed",
    "MES83.ControlFixture/test fails deliberately" => "failed",
    "MES83.ControlFixture/test is skipped by tag" => "skipped",
    "MES83.ControlFixture/test is excluded by filter" => "excluded",
    "MES83.InvalidFixture/test never runs, and is invalid rather than failed" => "invalid"
  }

  # MES-228. The three planted deaths, and what each row must carry. `kind` is
  # "EXIT" for all three; `exception` is the crash unwrapped from the exit
  # reason, the way ExUnit's own formatter unwraps it.
  @expected_exit %{
    "MES228.ExitFixture/test a linked process raises and takes the test process down" =>
      {"failed", "RuntimeError"},
    "MES228.ExitFixture/test a linked process hits a function clause and takes the test process down" =>
      {"failed", "FunctionClauseError"},
    "MES228.ExitSetupAllFixture/test never runs, because its setup_all process died" =>
      {"invalid", "RuntimeError"}
  }

  def main(argv) do
    before = tree_state()

    try do
      case argv do
        ["states"] -> states()
        ["flip"] -> flip()
        ["reconcile"] -> reconcile()
        ["sweep"] -> sweep(@default_seeds)
        ["sweep", n] -> sweep(String.to_integer(n))
        ["sweep", n, "from", k] -> sweep(String.to_integer(n), String.to_integer(k))
        ["exit"] -> exit_kind()
        ["all"] -> all()
        _ -> usage()
      end
    after
      tree_check!(before)
    end

    # Said above, also on the way out of a crash; here it decides the exit status.
    if tree_state() != before, do: System.halt(1)
  end

  defp usage do
    IO.puts(
      "usage: mix run #{__ENV__.file} states|flip|reconcile|sweep [seeds [from <seed>]]|exit|all"
    )
  end

  defp all do
    states()
    flip()
    reconcile()
    exit_kind()
  end

  # --- positive control: all five states, from one real run ------------------

  defp states do
    section("STATES — the five ExUnit states, each with its own row")

    {out, artefact} = capture([@fixture, @invalid_fixture], ["--exclude", @exclude_tag])

    print_rows(artefact["rows"])
    IO.puts("\nExUnit's own summary: #{summary_line(out)}")

    print_totals(artefact)
    print_cross_check(artefact)

    seen = Map.new(artefact["rows"], &{&1["key"], &1["status"]})
    misses = for {key, want} <- @expected, Map.get(seen, key) != want, do: {key, want, seen[key]}

    if misses == [] do
      IO.puts("\nall five expected keys carry their expected status: OK")
    else
      for {key, want, got} <- misses,
          do: IO.puts("MISS  #{key}: wanted #{want}, got #{inspect(got)}")

      halt("expected states not produced")
    end

    present = artefact["rows"] |> Enum.map(& &1["status"]) |> Enum.uniq() |> Enum.sort()

    if present == Enum.sort(ExUnitRows.statuses()) do
      IO.puts("all five statuses present in one run: #{Enum.join(present, " ")}")
    else
      halt("statuses present were #{inspect(present)}")
    end
  end

  # --- MES-228: a test process that DIES must still produce its row ----------

  defp exit_kind do
    section("EXIT — test and setup_all processes killed by a linked crash (MES-228)")

    # `capture/2` halts with CONTROL DID NOT FIRE when no artefact is written:
    # the pre-fix outcome, since the formatter died on the first EXIT row.
    {out, artefact} = capture([@exit_fixture, @exit_setup_all_fixture], [])

    print_rows(artefact["rows"])
    IO.puts("\nExUnit's own summary: #{summary_line(out)}")
    IO.puts("CLI 'EXIT from' lines: #{length(Regex.scan(~r/\(EXIT from #PID</, out))}")

    run = artefact["run"]
    IO.puts("run.complete:   #{inspect(run["complete"])}")
    IO.puts("run.row_errors: #{inspect(run["row_errors"])}")

    by_key = Map.new(artefact["rows"], &{&1["key"], &1})

    misses =
      for {key, {status, exception}} <- @expected_exit,
          row = by_key[key],
          f = row && List.first(row["failure"] || []),
          not (row && row["status"] == status && f && f["kind"] == "EXIT" &&
                 f["exception"] == exception),
          do: {key, status, exception, row && row["status"], f}

    absent = for {key, _} <- @expected_exit, not Map.has_key?(by_key, key), do: key

    cond do
      run["row_errors"] != [] ->
        halt("row_errors is #{inspect(run["row_errors"])} — a death was not recorded as a row")

      run["complete"] != true ->
        halt("run.complete is #{inspect(run["complete"])}")

      absent != [] ->
        halt("no row for #{inspect(absent)}")

      misses != [] ->
        for m <- misses, do: IO.puts("MISS  #{inspect(m)}")
        halt("an EXIT row did not carry its expected status, kind and exception")

      Map.keys(by_key) |> Enum.sort() != @expected_exit |> Map.keys() |> Enum.sort() ->
        halt("row keys are not exactly the planted keys: #{inspect(Map.keys(by_key))}")

      true ->
        IO.puts(
          "\nall three deaths produced a row: kind EXIT, crash unwrapped, keys unchanged: OK"
        )
    end
  end

  # --- negative control: the same test, two runs, two statuses ---------------

  defp flip do
    section("FLIP — one test, two runs. The status is a function of the RUN.")

    key = "MES83.ControlFixture/test is excluded by filter"

    {_out_a, a} = capture([@fixture], ["--exclude", @exclude_tag])
    {_out_b, b} = capture([@fixture], [])

    row_a = find_row(a, key)
    row_b = find_row(b, key)

    IO.puts(
      "with    --exclude #{@exclude_tag}:  status=#{row_a["status"]}  reason=#{inspect(row_a["reason"])}"
    )

    IO.puts(
      "without --exclude #{@exclude_tag}:  status=#{row_b["status"]}  reason=#{inspect(row_b["reason"])}"
    )

    cond do
      row_a["status"] != "excluded" ->
        halt("the excluded run did not produce an excluded row")

      row_b["status"] != "passed" ->
        halt("the unfiltered run did not produce a passed row")

      row_a["file"] != row_b["file"] or row_a["line"] != row_b["line"] ->
        halt("the two rows are not the same test")

      true ->
        IO.puts("\nsame key, same file:line, status flipped excluded -> passed: OK")
        IO.puts("A reporter stamping a constant, or reading the source rather than the run,")
        IO.puts("cannot produce this pair. That is what the flip buys over the states table.")
    end
  end

  # --- AC1: the full suite against ExUnit's own summary ----------------------

  defp reconcile do
    section("RECONCILE — rows against ExUnit's OWN summary, per test type (AC1)")

    {out, artefact} = capture([], ["--seed", @seed])
    result = ExUnitRows.reconcile(out, artefact["totals"])

    IO.puts("ExUnit says: #{result["summary_line"]}")
    IO.puts("rows:        #{artefact["totals"]["total"]}\n")

    IO.puts(pad("check", 20) <> pad("exunit", 10) <> pad("rows", 10) <> "verdict")

    for c <- result["checks"] do
      IO.puts(
        pad(c["name"], 20) <>
          pad(to_string(c["exunit"]), 10) <>
          pad(to_string(c["rows"]), 10) <> if(c["ok"], do: "agree", else: "DISAGREE")
      )
    end

    run = artefact["run"]
    IO.puts("\nkey_collisions: #{inspect(run["key_collisions"])}")
    IO.puts("complete: #{run["complete"]}")
    unless result["ok"], do: halt("reconciliation disagreed")
    if run["key_collisions"] != [], do: halt("two tests share a key")
    if run["complete"] != true, do: halt("the capture is not complete")
    print_cross_check(artefact)
    IO.puts("\nreconciliation: OK")
  end

  # --- AC5: row content across seeds ----------------------------------------

  defp sweep(seeds, from \\ 0) do
    section("SWEEP — row CONTENT across #{seeds} seeds from #{from} (AC5)")

    results =
      for seed <- from..(from + seeds - 1)//1 do
        {_out, artefact} = capture([], ["--seed", to_string(seed)])
        {seed, ExUnitRows.rows_md5(artefact["rows"]), artefact["run"]}
      end

    for {seed, md5, _run} <- results,
        do: IO.puts("seed #{pad(to_string(seed), 6)} rows md5 #{md5}")

    md5s = results |> Enum.map(fn {_, md5, _} -> md5 end) |> Enum.uniq()

    if length(md5s) == 1 do
      IO.puts("\n#{seeds} seeds, ONE rows md5: #{hd(md5s)}")
    else
      IO.puts("\nROW CONTENT MOVED WITH THE SEED: #{inspect(md5s)}")
      halt("row content is not seed-independent")
    end

    # What is NOT claimed: the run block. Show exactly which of its fields move.
    {_, _, first} = hd(results)

    moved =
      results
      |> Enum.flat_map(fn {_, _, run} -> for {k, v} <- run, v != first[k], do: k end)
      |> Enum.uniq()
      |> Enum.sort()

    IO.puts("run-block fields that differ across the sweep: #{inspect(moved)}")
    IO.puts("(claimed: `rows` is byte-identical. NOT claimed: the run block, or")
    IO.puts(" failure-detail text — a green suite has no failure rows to exercise it.)")
  end

  # --- running, and the S7-4 fire check -------------------------------------

  defp capture(paths, args) do
    out_path =
      Path.join(System.tmp_dir!(), "mes83_control_#{System.unique_integer([:positive])}.json")

    File.rm_rf!(out_path)
    started = System.os_time(:second)

    {out, _status} =
      System.cmd("mix", ["test"] ++ paths ++ args,
        env: [{"MIX_ENV", "test"}, {ExUnitRows.env_path_var(), out_path}],
        stderr_to_stdout: true
      )

    fired!(out, out_path, started)
    artefact = out_path |> File.read!() |> Jason.decode!()
    File.rm_rf!(out_path)
    {out, artefact}
  end

  # S7-4, one domain over: assert the instrument LANDED before believing its
  # result. Three independent conditions, because each fails differently.
  defp fired!(out, path, started) do
    cond do
      not String.contains?(out, "[etcc-rows] wrote") ->
        IO.puts(out)
        halt("CONTROL DID NOT FIRE (not a result): the formatter never announced a write")

      not File.exists?(path) ->
        halt("CONTROL DID NOT FIRE (not a result): no artefact at #{path}")

      File.stat!(path, time: :posix).mtime < started ->
        halt("CONTROL DID NOT FIRE (not a result): #{path} predates this run — stale artefact")

      true ->
        :ok
    end
  end

  # --- tree state — a measurement, not an assurance -------------------------

  defp tree_state do
    {out, 0} = System.cmd("git", ["status", "--porcelain"], stderr_to_stdout: true)
    String.trim(out)
  end

  defp tree_check!(before) do
    now = tree_state()

    cond do
      now == before and now == "" ->
        IO.puts("\ntree clean before and after: OK (nothing was mutated)")

      now == before ->
        IO.puts("\ntree unchanged by this run (it was already dirty): OK")

      true ->
        IO.puts("\nTREE CHANGED BY THIS RUN:\n#{now}")
    end
  end

  # --- printing --------------------------------------------------------------

  defp print_rows(rows) do
    IO.puts(pad("status", 10) <> pad("type", 10) <> pad("file:line", 56) <> "key")

    for row <- rows do
      IO.puts(
        pad(row["status"], 10) <>
          pad(row["test_type"], 10) <>
          pad("#{row["file"]}:#{row["line"]}", 56) <> row["key"]
      )

      if row["reason"], do: IO.puts(pad("", 20) <> "reason: " <> row["reason"])

      for f <- row["failure"] || [] do
        IO.puts(
          pad("", 20) <> "failure: #{f["exception"]} at #{f["at"]} — #{one_line(f["message"])}"
        )
      end
    end
  end

  defp print_totals(artefact) do
    t = artefact["totals"]
    IO.puts("\ntotals (DERIVED from the rows above, never counted alongside them):")
    IO.puts("  total            #{t["total"]}")
    IO.puts("  by_status        #{inspect(t["by_status"])}")
    IO.puts("  by_test_type     #{inspect(t["by_test_type"])}")

    derived = ExUnitRows.derive_totals(artefact["rows"])

    IO.puts(
      "  re-derived here: #{if derived == t, do: "identical", else: "DIFFERS — #{inspect(derived)}"}"
    )

    if derived != t, do: halt("the artefact's totals are not the totals of its rows")
  end

  # The second witness. Its MEMBERSHIP is established here rather than
  # described: `module_finished` carries the module's own test list, and the
  # control run says which rows are in it.
  # The second witness, and its MEMBERSHIP established rather than described.
  #
  # `compared` is the number of keys the modules' own `module_finished` lists
  # carried. Only rows with status passed/failed/invalid are offered to the
  # comparison, so if an excluded or skipped test WERE in those lists the run
  # would report `missing_from_events` for it and `compared` would exceed the
  # run/invalid row count. An empty disagreement list in the presence of
  # excluded and skipped rows is therefore a measurement of what that list
  # holds, not an assumption about it.
  defp print_cross_check(artefact) do
    cc = artefact["run"]["module_cross_check"]
    by_status = artefact["totals"]["by_status"]
    in_list = by_status["passed"] + by_status["failed"] + by_status["invalid"]
    not_in_list = by_status["excluded"] + by_status["skipped"]

    IO.puts("\nmodule_finished membership (established by this run, not described):")
    IO.puts("  modules reporting a test list        #{cc["modules"]}")
    IO.puts("  keys in those lists                  #{cc["compared"]}")
    IO.puts("  rows passed/failed/invalid           #{in_list}")
    IO.puts("  rows excluded/skipped                #{not_in_list}  <- absent from those lists")
    IO.puts("  disagreements                        #{inspect(cc["disagreements"])}")

    if cc["disagreements"] != [],
      do: halt("the module_finished lists disagree with the rows")
  end

  defp summary_line(out) do
    case ExUnitRows.parse_summary(out) do
      {:ok, s} -> s["line"]
      :error -> "(no summary line found)"
    end
  end

  defp find_row(artefact, key) do
    Enum.find(artefact["rows"], &(&1["key"] == key)) ||
      halt("no row for #{key} — the fixture did not produce it")
  end

  defp one_line(nil), do: ""
  defp one_line(s), do: s |> String.split("\n") |> Enum.reject(&(&1 == "")) |> Enum.join(" / ")

  defp pad(s, n), do: String.pad_trailing(to_string(s), n)

  defp section(title) do
    IO.puts("\n" <> String.duplicate("=", 78))
    IO.puts(title)
    IO.puts(String.duplicate("=", 78))
  end

  defp halt(message) do
    IO.puts("\n" <> message)
    System.halt(1)
  end
end

ExUnitRowsControls.main(System.argv())
