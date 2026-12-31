defmodule MCP.Conformance.RowsDrift do
  @moduledoc """
  MES-240. Compare a fresh ExUnit row capture with the committed one, so the test-rows
  file `docs/conformance/etcc-exunit-rows.json` never again ages unseen.

  ## Why

  The committed rows file was captured at `584e115` on 2026-08-24, and by MES-230's size
  survey it had lost about 210 tests and many of its lines before a sweep refused
  (MES-228). A plain `mix test` writes no rows (`MCP.Conformance.ExUnitRows` is off by
  default), so nothing re-captured the file. This module is that comparison, and
  `mix conformance.rows_drift` is its command. It runs at the sprint boundary
  (`docs/procedure/end-of-sprint.md`, step 6). Per ticket, gate 9
  (`MCP.Conformance.RegisterDrift`, MES-241) reuses its capture, its guards and its
  never-write output path.

  ## The comparison

  Unit keys are compared in both directions. For each shared key, the fields that
  `docs/conformance/etcc-row-key.md` §5 calls a finding regardless of host are compared
  too. Each class below is computed by its own function:

    * `added` — a key the fresh capture has and the committed file does not.
    * `removed` — the reverse. A renamed test is one removed key plus one added key,
      because the key is the unit's identity (§1). A removed and an added key in the same
      file at the same line are paired as `rename_candidates`, for information only.
    * `moved` — a shared key whose `file` differs.
    * `relined` — a shared key whose `line` differs (delimit drift). Every shared key is
      compared, including one that moved file: a move with a new line is reported under
      both `moved` and `relined` (MES-240 F3).
    * `refielded` — a shared key whose `describe`, `test_type` or `tags` differ.
    * `restatus` — a shared key whose `status` or `reason` differ.

  ## Refusals

  A capture that cannot be adjudicated is refused, never compared. **Every artefact guard
  is two-sided**: `refusals/2` runs all nine (RD1-RD9) on the committed artefact and on the
  fresh one, and every refusal found is reported, not just the first. That is how the
  controls show that each plant fails only its own guard, on each side, and a mutant that
  skips a guard on one side only is killed (MES-240 F2). One limb is one-sided by data, not
  by code: `run.suite_rc` (RD7) is written only by `capture!/1` (and kept by `--keep`), so a
  committed file never carries it.

    * RD1 `schema`: `schema` is not `etcc-exunit-rows/1`, or `rows` is not a list.
    * RD2 `md5`: the recorded `run.rows_md5` is not the md5 of the rows as they are,
      for example in a hand-edited file.
    * RD3 `incomplete`: `run.complete` is not true, `run.row_errors` is not empty, or
      the started and finished module counts differ.
    * RD4 `partial`: `run.argv` is anything other than `test` with an optional
      `--seed N`, `run.include` is set, or the run was `--only-test-ids` or
      `--max-failures`.
    * RD5 `host`: `run.exclude` is set. On a host without `node`, `test_helper.exs`
      excludes `:requires_live_harness` with no argv change, which is the §5.1 host
      variation. RD4 does not read `exclude`, so the two guards stay separable.
    * RD6 `dirty`: `run.tree_clean` is not true, or `run.tree_dirty` is not empty.
    * RD7 `red`: a row is `failed` or `invalid`, or the capture's own `mix test` exited
      non-zero (`suite_rc`: a live capture carries it, and so does a kept one replayed with
      `--fresh`; a committed file does not).
    * RD8 `collisions`: `run.key_collisions` is not empty, or two rows share a key.
    * RD9 `consistency`: a row's `key` is not `module <> "/" <> name`, or
      `run.module_cross_check.disagreements` is not empty. `ExUnitRows` derives all three
      together and records the cross-check, so either is a file not written by it as
      recorded. An absent `module_cross_check` is not refused here.

  ## Provenance guards (MES-249)

  `adjudicate/2`, which is what `mix conformance.rows_drift` runs on both of its paths (a
  live capture and a `--fresh` replay), adds three guards on the FRESH side only. They
  relate the capture to the tree being judged now, so they are fresh-only by design: a
  committed rows file is never a capture of HEAD (its tip is the parent of the commit that
  adds it, `etcc-row-key.md` §5) and it carries no `suite_rc`. They are gate 9's RT1-RT3
  (MES-241 correction round 1), and `MCP.Conformance.RegisterDrift` delegates to the
  functions here, so the two checks share one body per guard:

    * RT1 `tip`: the capture's `run.tip` is not the current `git rev-parse HEAD`, or is
      missing. A capture from another commit says nothing about this one.
    * RT2 `worktree`: the CURRENT tree is not clean (`git status --porcelain` is not empty,
      or git cannot answer). RD6 reads the clean state the capture recorded; RT2 reads the
      tree being judged now.
    * RT3 `suite_rc`: the capture carries no integer `run.suite_rc`. Only `capture!/1`
      writes it, and RD7 reads it; a replayed capture without it could hide a suite that
      exited non-zero with every row green.

  After an RD1 refusal on the fresh side they are not checked, as nothing else is.
  `provenance_guards/0` lists them; `guards/0` stays RD1-RD9, because gate 9's list is built
  from it.

  ## Report

  `check/2` and `adjudicate/2` return a map with schema `etcc-rows-drift/1`, whose
  `verdict` is `clean`, `drift` or `refused`. `exit_status/1` maps that verdict to 0, 1 or 2. The report is
  JSON-encodable as it stands.
  """

  alias MCP.Conformance.ExUnitRows

  @schema "etcc-rows-drift/1"
  @rows_schema "etcc-exunit-rows/1"
  @committed "docs/conformance/etcc-exunit-rows.json"
  @classes ~w(added removed moved relined refielded restatus)
  @guards ~w(RD1 RD2 RD3 RD4 RD5 RD6 RD7 RD8 RD9)
  @provenance_guards ~w(RT1 RT2 RT3)
  @red ~w(failed invalid)
  @refields ~w(describe test_type tags)

  @typedoc "A decoded `etcc-exunit-rows/1` artefact."
  @type artefact :: map()
  @typedoc "A decoded `etcc-rows-drift/1` report."
  @type report :: map()

  @doc "The report's schema identifier."
  @spec schema() :: String.t()
  def schema, do: @schema

  @doc "The committed rows file's path, relative to the project root."
  @spec committed_path() :: String.t()
  def committed_path, do: @committed

  @doc "The drift classes, in report order."
  @spec classes() :: [String.t()]
  def classes, do: @classes

  @doc "The artefact refusal guards, two-sided, in check order."
  @spec guards() :: [String.t()]
  def guards, do: @guards

  @doc "The provenance guards `adjudicate/2` adds on the fresh side (MES-249)."
  @spec provenance_guards() :: [String.t()]
  def provenance_guards, do: @provenance_guards

  # ---------------------------------------------------------------------------
  # The verdict
  # ---------------------------------------------------------------------------

  @doc """
  Adjudicate `fresh` against `committed`. Refusals are checked first, on both sides. If
  any refusal fires, the report carries no drift classes, because nothing was compared.
  """
  @spec check(artefact(), artefact()) :: report()
  def check(committed, fresh) do
    refusals = refusals("committed", committed) ++ refusals("fresh", fresh)

    base = %{
      "schema" => @schema,
      "refusals" => refusals,
      "committed_md5" => get_in_run(committed, "rows_md5"),
      "fresh_md5" => get_in_run(fresh, "rows_md5"),
      "fresh_tip" => get_in_run(fresh, "tip"),
      "committed_rows" => row_count(committed),
      "fresh_rows" => row_count(fresh)
    }

    if refusals != [] do
      Map.put(base, "verdict", "refused")
    else
      drift = diff(committed, fresh)
      verdict = if Enum.all?(@classes, &(drift[&1] == [])), do: "clean", else: "drift"
      base |> Map.merge(drift) |> Map.put("verdict", verdict)
    end
  end

  @doc """
  What `mix conformance.rows_drift` runs: `check/2`, plus the provenance guards RT1-RT3 on
  the fresh side (MES-249). If any of them fires, the report is refused and carries no drift
  classes. They are skipped after a fresh-side RD1 refusal.
  """
  @spec adjudicate(artefact(), artefact()) :: report()
  def adjudicate(committed, fresh) do
    report = check(committed, fresh)

    case provenance_refusals(fresh) do
      [] ->
        report

      extra ->
        report
        |> Map.drop(@classes ++ ["rename_candidates"])
        |> Map.merge(%{"refusals" => report["refusals"] ++ extra, "verdict" => "refused"})
    end
  end

  @doc """
  RT1-RT3 on `fresh`, as `%{"guard", "side", "detail"}`, with side `fresh`. None after a
  fresh-side RD1 refusal.
  """
  @spec provenance_refusals(term()) :: [map()]
  def provenance_refusals(fresh) do
    if rd1_schema(fresh) == nil do
      [rt1_tip(fresh), rt2_worktree(), rt3_suite_rc(fresh)]
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&tag(&1, "fresh"))
    else
      []
    end
  end

  @doc "0 for clean, 1 for drift, 2 for refused."
  @spec exit_status(report()) :: 0 | 1 | 2
  def exit_status(%{"verdict" => "clean"}), do: 0
  def exit_status(%{"verdict" => "drift"}), do: 1
  def exit_status(%{"verdict" => "refused"}), do: 2

  # ---------------------------------------------------------------------------
  # Refusals — one function per guard, so each can be shown firing alone
  # ---------------------------------------------------------------------------

  @doc """
  Every refusal `artefact` earns, as `%{"guard", "side", "detail"}`. An artefact that
  fails RD1 is checked for nothing else, because no other field of it can be trusted.
  """
  @spec refusals(String.t(), term()) :: [map()]
  def refusals(side, artefact) do
    case rd1_schema(artefact) do
      nil ->
        [
          rd2_md5(artefact),
          rd3_incomplete(artefact),
          rd4_partial(artefact),
          rd5_host(artefact),
          rd6_dirty(artefact),
          rd7_red(artefact),
          rd8_collisions(artefact),
          rd9_consistency(artefact)
        ]
        |> Enum.reject(&is_nil/1)
        |> Enum.map(&tag(&1, side))

      refusal ->
        [tag(refusal, side)]
    end
  end

  defp tag({guard, detail}, side), do: %{"guard" => guard, "side" => side, "detail" => detail}

  @doc false
  def rd1_schema(%{"schema" => @rows_schema, "run" => run, "rows" => rows})
      when is_map(run) and is_list(rows),
      do: nil

  def rd1_schema(%{"schema" => s}) when s != @rows_schema,
    do: {"RD1", "schema #{inspect(s)}, not #{@rows_schema}"}

  def rd1_schema(_), do: {"RD1", "not an #{@rows_schema} artefact (no run map or rows list)"}

  @doc false
  def rd2_md5(%{"run" => run, "rows" => rows}) do
    actual = ExUnitRows.rows_md5(rows)

    if run["rows_md5"] == actual,
      do: nil,
      else: {"RD2", "recorded rows_md5 #{inspect(run["rows_md5"])}, rows hash to #{actual}"}
  end

  @doc false
  def rd3_incomplete(%{"run" => run}) do
    if run["complete"] == true and run["row_errors"] == [] and
         run["modules_started"] == run["modules_finished"],
       do: nil,
       else:
         {"RD3",
          "complete #{inspect(run["complete"])}, row_errors #{inspect(run["row_errors"], limit: 3)}, " <>
            "modules #{inspect(run["modules_started"])} started / " <>
            "#{inspect(run["modules_finished"])} finished"}
  end

  @doc false
  def rd4_partial(%{"run" => run}) do
    faults =
      [
        unless(whole_suite_argv?(run["argv"]), do: "argv #{inspect(run["argv"])}"),
        unless(run["include"] in [[], nil], do: "include #{inspect(run["include"])}"),
        unless(run["only_test_ids"] == nil,
          do: "only_test_ids #{inspect(run["only_test_ids"])}"
        ),
        unless(run["max_failures"] in [":infinity", nil],
          do: "max_failures #{inspect(run["max_failures"])}"
        )
      ]
      |> Enum.reject(&is_nil/1)

    if faults == [], do: nil, else: {"RD4", "not the whole suite: " <> Enum.join(faults, "; ")}
  end

  defp whole_suite_argv?(["test"]), do: true
  defp whole_suite_argv?(["test", "--seed", seed]), do: Regex.match?(~r/\A\d+\z/, seed)
  defp whole_suite_argv?(_), do: false

  @doc false
  def rd5_host(%{"run" => run}) do
    if run["exclude"] in [[], nil],
      do: nil,
      else: {"RD5", "exclude #{inspect(run["exclude"])}: a host-incomplete population (§5.1)"}
  end

  @doc false
  def rd6_dirty(%{"run" => run}) do
    if run["tree_clean"] == true and run["tree_dirty"] in [[], nil],
      do: nil,
      else:
        {"RD6",
         "tree_clean #{inspect(run["tree_clean"])}, tree_dirty #{inspect(run["tree_dirty"])}"}
  end

  @doc false
  def rd7_red(%{"run" => run, "rows" => rows}) do
    red = for r <- rows, r["status"] in @red, do: r["key"]
    rc = run["suite_rc"]

    cond do
      red != [] -> {"RD7", "#{length(red)} red row(s), first #{inspect(hd(red))}"}
      rc not in [0, nil] -> {"RD7", "the capture's mix test exited #{rc}"}
      true -> nil
    end
  end

  @doc false
  def rd8_collisions(%{"run" => run, "rows" => rows}) do
    dupes = ExUnitRows.key_collisions(rows)
    recorded = run["key_collisions"]

    if dupes == [] and recorded in [[], nil],
      do: nil,
      else: {"RD8", "duplicate keys #{inspect(dupes, limit: 3)}, recorded #{inspect(recorded)}"}
  end

  @doc false
  def rd9_consistency(%{"run" => run, "rows" => rows}) do
    bad = for r <- rows, r["key"] != "#{r["module"]}/#{r["name"]}", do: r["key"]

    disagreements =
      case run["module_cross_check"] do
        %{"disagreements" => d} when is_list(d) -> d
        _ -> []
      end

    if bad == [] and disagreements == [],
      do: nil,
      else:
        {"RD9",
         "#{length(bad)} row(s) whose key is not module/name#{first(bad)}, " <>
           "#{length(disagreements)} module_cross_check disagreement(s)"}
  end

  defp first([]), do: ""
  defp first([k | _]), do: " (first #{inspect(k)})"

  # ---------------------------------------------------------------------------
  # Provenance — fresh side only, shared with RegisterDrift (MES-249)
  # ---------------------------------------------------------------------------

  @doc false
  def rt1_tip(fresh) do
    tip = get_in_run(fresh, "tip")
    head = git(["rev-parse", "HEAD"])

    if is_binary(tip) and tip != "" and tip == head,
      do: nil,
      else: {"RT1", "the capture's tip #{inspect(tip)} is not HEAD #{inspect(head)}"}
  end

  @doc false
  def rt2_worktree do
    case git(["status", "--porcelain"]) do
      "" ->
        nil

      nil ->
        {"RT2", "git status could not be read, so the tree is not known to be clean"}

      out ->
        {"RT2",
         "the tree being judged is dirty: #{out |> String.split("\n") |> Enum.take(3) |> Enum.join("; ")}"}
    end
  end

  @doc false
  def rt3_suite_rc(fresh) do
    if is_integer(get_in_run(fresh, "suite_rc")),
      do: nil,
      else:
        {"RT3",
         "the capture carries no suite_rc, so the suite's own exit status is unknown " <>
           "(only a capture made by this gate or rows_drift records it)"}
  end

  defp git(args) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {out, 0} -> String.trim(out)
      _ -> nil
    end
  rescue
    _ -> nil
  end

  @doc """
  The bytes `--keep` writes: the adjudicated artefact, `run.suite_rc` included, so a
  replay with `--fresh` is judged on the same facts as the live run (MES-249, as gate 9's
  `RegisterDrift.keep_bytes/2`, MES-241 R2). Only a capture that could not be decoded falls
  back to the formatter's file as written. The committed rows file is never written this
  way: it is re-captured by the formatter itself (`etcc-row-key.md` §6) and carries no
  `suite_rc`.
  """
  @spec keep_bytes(artefact() | :missing, Path.t()) :: binary()
  def keep_bytes(%{} = artefact, _raw_path), do: ExUnitRows.encode(artefact)
  def keep_bytes(_, raw_path), do: File.read!(raw_path)

  # ---------------------------------------------------------------------------
  # Drift — one function per class, so each can be mutated alone
  # ---------------------------------------------------------------------------

  @doc """
  The drift classes between two adjudicable artefacts, plus `rename_candidates`. Every
  list is sorted by key.
  """
  @spec diff(artefact(), artefact()) :: map()
  def diff(committed, fresh) do
    c = index(committed)
    f = index(fresh)
    shared = c |> Map.keys() |> Enum.filter(&Map.has_key?(f, &1)) |> Enum.sort()

    added = added(c, f)
    removed = removed(c, f)

    %{
      "added" => added,
      "removed" => removed,
      "moved" => moved(c, f, shared),
      "relined" => relined(c, f, shared),
      "refielded" => refielded(c, f, shared),
      "restatus" => restatus(c, f, shared),
      "rename_candidates" => rename_candidates(c, f, removed, added)
    }
  end

  defp index(%{"rows" => rows}), do: Map.new(rows, &{&1["key"], &1})

  @doc false
  def added(c, f), do: f |> Map.keys() |> Enum.reject(&Map.has_key?(c, &1)) |> Enum.sort()

  @doc false
  def removed(c, f), do: c |> Map.keys() |> Enum.reject(&Map.has_key?(f, &1)) |> Enum.sort()

  @doc false
  def moved(c, f, shared) do
    for k <- shared,
        c[k]["file"] != f[k]["file"],
        do: %{"key" => k, "from" => c[k]["file"], "to" => f[k]["file"]}
  end

  @doc false
  def relined(c, f, shared) do
    for k <- shared,
        c[k]["line"] != f[k]["line"],
        do: %{"key" => k, "file" => f[k]["file"], "from" => c[k]["line"], "to" => f[k]["line"]}
  end

  @doc false
  def refielded(c, f, shared) do
    for k <- shared,
        field <- @refields,
        c[k][field] != f[k][field],
        do: %{"key" => k, "field" => field, "from" => c[k][field], "to" => f[k][field]}
  end

  @doc false
  def restatus(c, f, shared) do
    for k <- shared,
        {c[k]["status"], c[k]["reason"]} != {f[k]["status"], f[k]["reason"]},
        do: %{"key" => k, "from" => c[k]["status"], "to" => f[k]["status"]}
  end

  defp rename_candidates(c, f, removed, added) do
    for r <- removed,
        a <- added,
        c[r]["file"] == f[a]["file"] and c[r]["line"] == f[a]["line"],
        do: %{"removed" => r, "added" => a, "file" => f[a]["file"], "line" => f[a]["line"]}
  end

  # ---------------------------------------------------------------------------
  # Capture
  # ---------------------------------------------------------------------------

  @doc """
  Capture the suite fresh: `mix test --seed 0` in `MIX_ENV=test`, with `MCP_ETCC_ROWS`
  naming `rows.json` inside a directory this call creates. `File.mkdir!/1` refuses a
  directory that already exists, so the path is private and freshly made, and no
  caller-supplied path is ever written, removed or captured into. Keeping the capture
  elsewhere is the caller's copy, guarded by `same_file?/2` (MES-240 F1).

  `fun` is called with `{artefact | :missing, rows_path, output}` and its result is
  returned. The suite's exit status is recorded in the artefact's `run.suite_rc`, which RD7
  reads. `output` is the suite's transcript, for `transcript/2`.

  The directory is removed when `fun` returns, raises, throws or exits (MES-257), so
  `rows_path` can be read inside `fun` and not after it. When it cannot be removed, that is
  printed to stderr with its path, and `fun`'s result still stands (MES-260). A signal that
  ends the VM during the call leaves the directory behind.
  """
  @spec capture!(({artefact() | :missing, Path.t(), String.t()} -> result)) :: result
        when result: term()
  def capture!(fun) do
    dir =
      Path.join(
        System.tmp_dir!(),
        "rows-drift-#{System.os_time(:nanosecond)}-#{System.unique_integer([:positive])}"
      )

    File.mkdir!(dir)

    try do
      dir |> Path.join("rows.json") |> run_suite() |> fun.()
    after
      remove(dir)
    end
  end

  # Not `File.rm_rf!/1`: its exception replaced the verdict, and exit 1 means drift (MES-260).
  defp remove(dir) do
    with {:error, _, _} <- File.rm_rf(dir) do
      Mix.shell().error(
        "the capture's temporary directory #{dir} could not be removed; remove it by hand"
      )
    end
  end

  @stopping [:sigterm, :sighup, :sigquit]

  @doc """
  Makes SIGTERM, SIGHUP and SIGQUIT end a drift task with exit 3 and a STOPPED line (MES-260).
  By default Erlang exits 0 on SIGTERM and SIGQUIT, the clean status, with no verdict line.
  `task` is the name the task's verdict line starts with. The capture's directory stays. The
  `mix test` it started is not stopped: it runs on to its end and can disturb the next run.
  """
  # `stopped/2` ends the VM, so the handler never returns, which is all this turns off.
  @dialyzer {:no_return, trap_signals: 1}
  @spec trap_signals(String.t()) :: :ok
  def trap_signals(task) do
    for signal <- @stopping do
      {:ok, _} = System.trap_signal(signal, fn -> stopped(task, signal) end)
    end

    :ok
  end

  @spec stopped(String.t(), atom()) :: no_return()
  defp stopped(task, signal) do
    name = signal |> to_string() |> String.upcase()
    Mix.shell().info("#{task}: STOPPED by #{name} before its end, so this is not a result")
    System.halt(3)
  end

  defp run_suite(path) do
    {out, rc} =
      System.cmd("mix", ["test", "--seed", "0"],
        stderr_to_stdout: true,
        env: [{"MIX_ENV", "test"}, {ExUnitRows.env_path_var(), path}]
      )

    artefact =
      with {:ok, bytes} <- File.read(path),
           {:ok, %{} = a} <- Jason.decode(bytes) do
        update_in(a, ["run"], &if(is_map(&1), do: Map.put(&1, "suite_rc", rc), else: &1))
      else
        _ -> :missing
      end

    {artefact, path, out}
  end

  @doc """
  The suite's transcript, headed, when the suite did not exit 0 or left no artefact that
  records its exit; otherwise nil. Both drift tasks print it above their report, because the
  capture's directory is gone when they end (MES-257). The report's verdict stays the last
  line, so a reader who pipes the task through `tail` loses the transcript.

  Bytes that are not UTF-8 are replaced: the suite prints some, and `Mix.shell/0` raises on
  them.
  """
  @spec transcript(artefact() | :missing, String.t()) :: String.t() | nil
  def transcript(artefact, out) do
    if get_in_run(artefact, "suite_rc") != 0 do
      "the capture's mix test output:\n\n" <>
        String.replace_invalid(out) <> "\nend of the capture's mix test output"
    end
  end

  # ---------------------------------------------------------------------------
  # Never-write: is an output path the protected file, by any name?
  # ---------------------------------------------------------------------------

  @doc """
  True when `a` and `b` name the same file. `Path.expand/1` is lexical: it does not
  resolve a symlink in a parent directory, and an output path written through such an
  alias overwrote a decoy committed file (MES-240 F1). So both paths are resolved with
  `real_path/1`, the way the kernel resolves them. Two paths that both exist are also
  compared by device and inode, which adds one case real paths cannot see, a hard link.
  It never repairs a wrong real path: a correct `real_path/1` is what decides.
  """
  @spec same_file?(Path.t(), Path.t()) :: boolean()
  def same_file?(a, b) do
    real_path(a) == real_path(b) or same_inode?(a, b)
  end

  defp same_inode?(a, b) do
    with {:ok, %File.Stat{inode: i, major_device: d}} <- File.stat(a),
         {:ok, %File.Stat{inode: ^i, major_device: ^d}} <- File.stat(b) do
      true
    else
      _ -> false
    end
  end

  @doc """
  The path the kernel would open, with every symlink resolved. A relative path is taken
  against the current directory. Components are walked left to right and nothing is
  collapsed first: a symlink is resolved (recursively, including the components of its
  target) BEFORE a following `..` is applied, so `a/link/../x` names `x` beside the link's
  target, not `a/x` (MES-240 R1-2). A missing component is kept as written, because an
  output file may not exist yet. More than 40 links raise. Pure Elixir: no `realpath`
  binary is used.
  """
  @spec real_path(Path.t()) :: String.t()
  def real_path(path), do: path |> absolute_parts() |> walk("/", 0)

  # The components of `path`, absolute against the cwd, with `.` and `..` left as written.
  defp absolute_parts(path) do
    abs = if Path.type(path) == :absolute, do: path, else: Path.join(File.cwd!(), path)
    ["/" | parts] = Path.split(abs)
    parts
  end

  defp walk(_, _, depth) when depth > 40, do: raise(ArgumentError, "too many symlinks")
  defp walk([], acc, _), do: acc
  defp walk([seg | rest], acc, depth) when seg in [".", ""], do: walk(rest, acc, depth)
  defp walk([".." | rest], acc, depth), do: walk(rest, Path.dirname(acc), depth)

  defp walk([seg | rest], acc, depth) do
    candidate = Path.join(acc, seg)

    case :file.read_link_all(candidate) do
      {:ok, target} ->
        target = to_string(target)

        case Path.split(target) do
          ["/" | parts] -> walk(parts ++ rest, "/", depth + 1)
          parts -> walk(parts ++ rest, acc, depth + 1)
        end

      {:error, _} ->
        walk(rest, candidate, depth)
    end
  end

  @doc """
  Write `bytes` to the output path `out`, unless `out` names a `protected` file by any
  route. The check is made HERE, at the write itself, and not only when the task starts:
  a link planted while the suite was being captured redirected the report onto a decoy
  committed file (MES-240 R1-1). Then the write goes to a temporary file created
  exclusively in `out`'s real directory and is renamed over the final name. A rename
  replaces a symlink at the final component rather than following it, and the real
  directory was resolved by the same check, so a link planted at either point after the
  check cannot redirect the write. Returns `:ok` or `{:refused, protected_path}`.
  """
  @spec write_output!(Path.t(), iodata(), [Path.t()]) :: :ok | {:refused, Path.t()}
  def write_output!(out, bytes, protected) do
    File.mkdir_p!(Path.dirname(out))

    case Enum.find(protected, &same_file?(out, &1)) do
      nil -> atomic_write!(out, bytes)
      p -> {:refused, p}
    end
  end

  defp atomic_write!(out, bytes) do
    dir = real_path(Path.dirname(out))
    target = Path.join(dir, Path.basename(out))
    tmp = Path.join(dir, ".rows-drift-#{System.unique_integer([:positive])}.tmp")
    File.write!(tmp, bytes, [:exclusive])
    File.rename!(tmp, target)
    :ok
  end

  # ---------------------------------------------------------------------------
  # Rendering
  # ---------------------------------------------------------------------------

  @doc "The human-readable report. The last line is the verdict line."
  @spec render(report()) :: String.t()
  def render(%{"verdict" => "refused"} = r) do
    lines =
      for x <- r["refusals"], do: "  #{x["guard"]} (#{x["side"]}): #{x["detail"]}"

    guards = r["refusals"] |> Enum.map(& &1["guard"]) |> Enum.uniq() |> Enum.join(", ")

    Enum.join(
      ["REFUSED, nothing was compared:" | lines] ++
        ["rows-drift: REFUSED - #{guards} (a refusal is not a clean result)"],
      "\n"
    )
  end

  def render(r) do
    detail =
      for class <- @classes ++ ["rename_candidates"], r[class] != [] do
        ["#{class} (#{length(r[class])}):" | Enum.map(r[class], &"  #{entry(&1)}")]
        |> Enum.join("\n")
      end

    counts = Enum.map_join(@classes, ", ", &"#{length(r[&1])} #{&1}")

    md5 =
      if r["committed_md5"] == r["fresh_md5"],
        do: "committed md5 #{r["committed_md5"]} = fresh md5 #{r["fresh_md5"]}",
        else: "committed md5 #{r["committed_md5"]}, fresh md5 #{r["fresh_md5"]}"

    verdict = String.upcase(r["verdict"])

    Enum.join(
      detail ++
        [
          "rows-drift: #{verdict} - #{counts} " <>
            "(#{r["committed_rows"]} committed rows, #{r["fresh_rows"]} fresh; #{md5})"
        ],
      "\n"
    )
  end

  defp entry(k) when is_binary(k), do: k

  defp entry(%{"field" => fld} = e),
    do: "#{e["key"]}: #{fld} #{inspect(e["from"])} -> #{inspect(e["to"])}"

  defp entry(%{"removed" => r, "added" => a} = e),
    do: "#{e["file"]}:#{e["line"]} #{r}  =>  #{a}"

  defp entry(e), do: "#{e["key"]}: #{inspect(e["from"])} -> #{inspect(e["to"])}"

  defp get_in_run(%{"run" => %{} = run}, k), do: run[k]
  defp get_in_run(_, _), do: nil

  defp row_count(%{"rows" => rows}) when is_list(rows), do: length(rows)
  defp row_count(_), do: nil
end
