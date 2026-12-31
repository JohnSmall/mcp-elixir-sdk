defmodule Mix.Tasks.Conformance.RowsDrift do
  @shortdoc "Capture the suite fresh and compare it with the committed etcc-exunit-rows.json"

  @moduledoc """
  The test-rows drift check (MES-240). `docs/procedure/end-of-sprint.md` step 6 runs it at
  the sprint's final tip.

      mix conformance.rows_drift
      mix conformance.rows_drift --keep /tmp/fresh.json --json /tmp/drift.json
      mix conformance.rows_drift --fresh /tmp/fresh.json
      mix conformance.rows_drift --committed-at main

  By default it captures the suite at HEAD, running `mix test --seed 0` with
  `MCP_ETCC_ROWS` naming a temporary file and never the committed one. It then compares
  that capture with `docs/conformance/etcc-exunit-rows.json` in the working tree. The
  comparison and its refusal guards are documented in `MCP.Conformance.RowsDrift`. On
  both paths, a live capture and a `--fresh` replay, the fresh capture must also pass the
  provenance guards (MES-249): RT1, its tip is HEAD; RT2, the tree being judged is clean;
  RT3, it records `suite_rc`. Run it with the tree clean.

  The capture's temporary directory is removed when the task ends (MES-257). If it cannot be
  removed, the task names it on stderr, and the verdict and exit status stand (MES-260). A
  signal that ends the VM first leaves it behind. When the suite did not exit 0, or left no
  artefact that records its exit, its whole output is printed above the report. The report's
  verdict is still the last line, so a reader who pipes the task through `tail` loses that
  output.

  ## Options

    * `--committed FILE` compares against FILE instead of the committed path.
    * `--committed-at REF` compares against `git show REF:docs/conformance/etcc-exunit-rows.json`.
      Gate 9 (MES-241) does not use it: it builds the register from one fresh capture
      instead (`docs/procedure/gate-9.md`).
    * `--fresh FILE` adjudicates an existing capture instead of capturing. It must be a
      capture of HEAD that records `suite_rc` (RT1, RT3), such as one kept with `--keep`,
      and the tree must still be clean (RT2).
    * `--keep FILE` writes the adjudicated capture to FILE once it is taken, `suite_rc`
      included (`RowsDrift.keep_bytes/2`), so a `--fresh` replay is judged on the same
      facts. When the suite wrote no rows file, nothing is kept. The capture itself is
      always made in a private, freshly created temporary directory. Keep FILE outside the
      tree: an untracked file in it is refused RT2. This is not how the committed rows file
      is re-captured: that is `etcc-row-key.md` §6, the formatter itself, and a committed
      rows file carries no `suite_rc`.
    * `--json OUT` also writes the `etcc-rows-drift/1` report to OUT.

  **Never-write.** Neither `--keep` nor `--json` may name the committed rows file, or the
  `--committed` file, by any route. Paths are compared with every symlink resolved and,
  when both exist, by device and inode (`MCP.Conformance.RowsDrift.same_file?/2`). A match
  exits 64 before anything is captured or written.

  **Comparable refs for `--committed-at`.** The earliest committed rows file that passes
  every guard is `b439347` (MES-230, 2026-11-14). The two before it, `18df3a6` (MES-84)
  and `1a0fe5c` (MES-83), predate `run.row_errors` and are refused RD3. A base at or after
  `b439347` is comparable; one before it is refused, never compared.

  **Outputs are re-checked at the write.** `--keep` and `--json` are checked again just
  before each is written, and written by an exclusive temporary file renamed over the
  target in its resolved real directory (`RowsDrift.write_output!/3`), so a link planted
  during the capture is refused (64) and a link at the final name is replaced, not
  followed.

  `--committed` and `--committed-at` are mutually exclusive, and so are `--fresh` and
  `--keep`.

  ## Exit status

  `0` clean. `1` drift: every drifted key is listed by class. `2` refused: the guard is
  named (RD1-RD9 on either side, RT1-RT3 on the fresh side), and nothing was compared. `3`
  stopped by SIGTERM, SIGHUP or SIGQUIT, with a STOPPED line (MES-260). `64` usage error.

  A signal that ends the VM during the capture does not stop the `mix test` it started. That
  suite runs on to its end and can disturb the next run, so let it end first.

  Exit 0 alone is not a clean result: a SIGTERM or SIGQUIT before this task has started, and a
  SIGINT (Ctrl-C), can end the VM with 0 and no verdict line. Read the last line too.
  """

  use Mix.Task

  alias MCP.Conformance.{Argv, RowsDrift}

  @switches [
    committed: :string,
    committed_at: :string,
    fresh: :string,
    keep: :string,
    json: :string
  ]
  @usage "mix conformance.rows_drift [--committed FILE | --committed-at REF] " <>
           "[--fresh FILE | --keep FILE] [--json OUT]"

  @impl Mix.Task
  def run(argv) do
    RowsDrift.trap_signals("rows-drift")
    {opts, _} = Argv.parse!("conformance.rows_drift", argv, strict: @switches, usage: @usage)
    exclusive!(opts, :committed, :committed_at)
    exclusive!(opts, :fresh, :keep)

    protected = protected(opts)
    never_write!(opts, protected)

    committed = committed(opts)
    {fresh, note} = fresh(opts, protected)

    report = RowsDrift.adjudicate(committed, fresh)
    Mix.shell().info(note)
    Mix.shell().info(RowsDrift.render(report))

    if out = opts[:json] do
      write!(:json, out, Jason.encode_to_iodata!(report, pretty: true), protected)
    end

    case RowsDrift.exit_status(report) do
      0 -> :ok
      n -> exit({:shutdown, n})
    end
  end

  defp exclusive!(opts, a, b) do
    if Keyword.has_key?(opts, a) and Keyword.has_key?(opts, b) do
      Mix.shell().error(
        "mix conformance.rows_drift: --#{dash(a)} and --#{dash(b)} are mutually exclusive\n" <>
          "usage: #{@usage}"
      )

      exit({:shutdown, Argv.usage_exit()})
    end
  end

  # The never-write condition (MES-240 F1). The protected files are the committed rows file
  # and, when given, the --committed file. No output path (--keep, --json) may name one of
  # them by any route: literally, through a symlink in any parent directory, or through a
  # hard link. `RowsDrift.same_file?/2` decides that, never a lexical comparison.
  defp protected(opts) do
    Enum.reject([RowsDrift.committed_path(), opts[:committed]], &is_nil/1)
  end

  defp never_write!(opts, protected) do
    for flag <- [:keep, :json], out = opts[flag], p <- protected, RowsDrift.same_file?(out, p) do
      Mix.shell().error(
        "mix conformance.rows_drift: --#{flag} #{out} is the protected file #{p} " <>
          "(resolved: #{RowsDrift.real_path(out)}). This check never writes a rows file it " <>
          "compares against; re-capturing it is a ticket, not a side effect."
      )

      exit({:shutdown, Argv.usage_exit()})
    end

    :ok
  end

  # Every output goes through `RowsDrift.write_output!/3`, which re-checks the protected
  # files at the write itself and writes by rename (MES-240 R1-1).
  defp write!(flag, out, bytes, protected) do
    case RowsDrift.write_output!(out, bytes, protected) do
      :ok ->
        :ok

      {:refused, p} ->
        Mix.shell().error(
          "mix conformance.rows_drift: --#{flag} #{out} became the protected file #{p} " <>
            "during the run (resolved: #{RowsDrift.real_path(out)}). Nothing was written."
        )

        exit({:shutdown, Argv.usage_exit()})
    end
  end

  defp dash(k), do: k |> Atom.to_string() |> String.replace("_", "-")

  defp committed(opts) do
    if ref = opts[:committed_at] do
      case System.cmd("git", ["show", "#{ref}:#{RowsDrift.committed_path()}"],
             stderr_to_stdout: true
           ) do
        {bytes, 0} -> decode(bytes)
        {_, _} -> :missing
      end
    else
      read(opts[:committed] || RowsDrift.committed_path())
    end
  end

  defp fresh(opts, protected) do
    if path = opts[:fresh] do
      {read(path), "fresh: #{path} (given, not captured)"}
    else
      RowsDrift.capture!(&captured(&1, opts[:keep], protected))
    end
  end

  # Runs while the capture's temporary directory exists; `capture!/1` removes it after this.
  defp captured({artefact, path, out}, keep, protected) do
    if transcript = RowsDrift.transcript(artefact, out), do: Mix.shell().info(transcript)
    note = "fresh: captured at HEAD"

    cond do
      keep == nil ->
        {artefact, note}

      # MES-257: reading the absent file raised, and exit 1 means drift.
      not File.exists?(path) ->
        {artefact, note <> "; the suite wrote no rows file, so nothing was kept" <> older(keep)}

      true ->
        # Checked again at the write itself: the capture took minutes (R1-1). The
        # adjudicated artefact, suite_rc included, not the formatter's raw bytes (MES-249).
        write!(:keep, keep, RowsDrift.keep_bytes(artefact, path), protected)
        {artefact, note <> "; kept as #{keep}"}
    end
  end

  # An older FILE at the --keep path is left as it was, and a reader could take it for this run's.
  defp older(keep) do
    if File.exists?(keep), do: ". #{keep} exists, and this task did not write it", else: ""
  end

  defp read(path) do
    case File.read(path) do
      {:ok, bytes} -> decode(bytes)
      {:error, _} -> :missing
    end
  end

  defp decode(bytes) do
    case Jason.decode(bytes) do
      {:ok, %{} = a} -> a
      _ -> :missing
    end
  end
end
