# Controls for the control sweep, `mix conformance.controls_sweep` (MES-259).
#
#     mix run conformance/controls/controls_sweep_controls.exs cases
#     mix run conformance/controls/controls_sweep_controls.exs killed
#     mix run conformance/controls/controls_sweep_controls.exs signals
#     mix run conformance/controls/controls_sweep_controls.exs orphans
#     mix run conformance/controls/controls_sweep_controls.exs mutants
#     mix run conformance/controls/controls_sweep_controls.exs all
#
# The sweep's exit status is what a sprint is closed on, so it has to be seen going red. Each
# case builds a small git repository holding the REAL task and decision module, one stub
# control script and a list, then runs the task there and reads its exit status and output.
#
# `cases`: one sweep per case. P0-P2, J1 and S1 must exit 0. The others must end non-zero, and
# the output must name what the case is about.
# `killed`: the sweep itself is killed (SIGKILL) while a script runs. Nothing it started may
# still be running, its worktrees must be reported by the next sweep and not touched, and
# --resume and --clean must each deal with them.
# `signals`: SIGTERM, SIGHUP, SIGQUIT and SIGINT, each sent to the sweep's VM and to the
# shell that runs a script. The VM's end must never read as a clean sweep, and the scripts
# must be stopped both ways.
# `orphans`: a script leaves a child in a session of its own whose parent has gone. It must
# be stopped when the run ends and at its time limit, while a process of the same name that
# the sweep did not start lives on.
# `mutants`: the runner with one part of that taken out. The check it serves must go red.
#
# Processes are looked at by pid, parent, session, start time and name (/proc/PID/stat),
# never by command line or environment: those of other processes can hold credentials.
#
# The decisions are unit-tested in test/conformance/controls_sweep_test.exs, so gate 5
# covers them. This script covers what a unit test does not: the processes, the signals, the
# worktrees and the environment a script is given.

defmodule ControlsSweepControls do
  @sources ~w(conformance/lib/mcp/conformance/argv.ex
              conformance/lib/mcp/conformance/controls_sweep.ex
              conformance/lib/mix/tasks/conformance.controls_sweep.ex)
  @task List.last(@sources)
  @stub "conformance/controls/stub_controls.exs"
  @list "conformance/controls/controls_sweep.json"
  @secret "decoy-value-never-printed"

  # `red` is a stand-in for etcc_tags: rows of register.json that tagged.json does not name.
  # `second` is a check that only runs once nothing is missing.
  @stub_source ~S"""
  defmodule Stub do
    def run(["ok"]), do: close()
    def run(["other"]), do: close()
    def run(["usage"]), do: IO.puts("usage: ok|other")
    def run(["three"]), do: close() && System.halt(3)
    def run(["one"]), do: close() && System.halt(1)
    def run(["prints"]), do: IO.puts("  FAIL  a case") && close()

    def run(["red"]) do
      missing = keys("register.json") -- keys("tagged.json")
      for k <- missing, do: IO.puts("MISSING #{k}")
      if missing != [], do: System.halt(1)
      if File.exists?("second.json"), do: IO.puts("SECOND CHECK FAILED") && System.halt(1)
      close()
    end

    def run(["part", n]), do: IO.puts("md5 #{if File.exists?("split.json"), do: n, else: "same"}")

    def run(["dirty"]) do
      File.write!("register.json", "{}")
      File.write!("planted.txt", "x")
      close()
    end

    def run(["clean"]) do
      {"", 0} = System.cmd("git", ["status", "--porcelain"])
      close()
    end

    def run(["env"]) do
      nil = System.get_env("MIX_ENV")
      true = System.tmp_dir!() =~ "/tmp/stub_controls-env"
      [] = Enum.reject(File.ls!(System.tmp_dir!()), &String.starts_with?(&1, "mix_"))
      {who, 0} = System.cmd("git", ["var", "GIT_COMMITTER_IDENT"])
      true = who =~ "controls-sweep-fixture"
      {common, 0} = System.cmd("git", ["rev-parse", "--git-dir"])
      true = common =~ "/worktrees/"
      close()
    end

    # A server on a fixed port, as the conformance server is.
    def run(["serve", port]) do
      {:ok, _} = :gen_tcp.listen(String.to_integer(port), ip: {127, 0, 0, 1})
      Process.sleep(3000)
      close()
    end

    def run(["term"]), do: signal("TERM")
    def run(["kill"]), do: signal("KILL")

    # A nested program in a session of its own, as every script's `mix test` is.
    def run(["linger"]) do
      if File.exists?(Path.join(home(), "go")), do: close(), else: orphan() && nap()
    end

    def run(["orphan"]), do: orphan() && close()
    def run(["overrun"]), do: orphan() && nap()

    # The shell that starts it ends at once, so it has lost its parent; setsid gives it a
    # session of its own, and it ignores SIGTERM. The file is
    # written once it has its session.
    defp orphan do
      name = Path.basename(hd(Path.wildcard(home() <> "/dz*")))
      file = Path.join(home(), "orphan")

      System.cmd("sh", ["-c", ~s(setsid sh -c 'trap "" TERM; echo $$ >"$1.new"; exec "$2" 300' - "$1" "$2" ) <>
        "</dev/null >/dev/null 2>&1 &", "-", file, Path.join(home(), name)])

      {pid, sid, start} = lone(file, name, 100)
      true = pid == sid
      File.write!(file, "#{pid} #{start}") == :ok
    end

    defp lone(file, name, n) when n > 0 do
      with {:ok, text} <- File.read(file <> ".new"),
           pid = String.trim(text),
           {:ok, stat} <- File.read("/proc/#{pid}/stat"),
           true <- stat =~ "(#{name})" do
        fields = stat |> String.split(") ") |> List.last() |> String.split()
        {pid, Enum.at(fields, 3), Enum.at(fields, 19)}
      else
        _ -> Process.sleep(50) && lone(file, name, n - 1)
      end
    end

    defp home, do: System.get_env("HOME")
    defp nap, do: System.cmd("sleep", ["90"])
    defp keys(file), do: for(r <- Jason.decode!(File.read!(file))["rows"], do: r["key"])
    defp close, do: is_atom(IO.puts("CLOSED"))

    defp signal(name) do
      System.cmd("kill", ["-#{name}", System.pid()])
      Process.sleep(60_000)
    end
  end

  Stub.run(System.argv())
  """

  def run(["cases"]), do: finish(cases())
  def run(["killed"]), do: finish(killed())
  def run(["signals"]), do: finish(signals())
  def run(["orphans"]), do: finish(orphans())
  def run(["mutants"]), do: finish(mutants())
  def run(["all"]), do: finish(cases() ++ killed() ++ signals() ++ orphans() ++ mutants())

  def run(_) do
    IO.puts("usage: cases | killed | signals | orphans | mutants | all")
    System.halt(2)
  end

  # --- cases -------------------------------------------------------------------

  # {id, what, the change to the fixture, extra arguments, exit, what the output must hold}
  defp case_table do
    [
      {"P0", "a pass, a listed non-zero exit, a known red and its masked run: exit 0", & &1, [],
       0,
       [
         "PASS (3)",
         "EXPECTED NON-ZERO (2)",
         "KNOWN RED (1)",
         "MES-1: the recorded exit status and lines",
         "COMPLETE at"
       ]},
      {"P1",
       "the environment a script gets: linked worktree, own TMPDIR, fixture identity, no MIX_ENV",
       &only_runs(&1, ["env"]), [], 0, ["PASS (1)", "COMPLETE at"]},
      {"P2", "a run that dirties its worktree is named, and the next one starts clean",
       &only_runs(&1, [%{"args" => "dirty", "seconds" => 9}, "clean"]), ["--lanes", "1"], 0,
       ["PASS (2)", "stub_controls dirty", "left its worktree dirty", "planted.txt"]},
      {"L1", "a script missing from the list", &put_file(&1, "conformance/controls/new.exs", "1"),
       [], 2, ["REFUSED", "new.exs: in conformance/controls/ and not in the list"]},
      {"L2", "a mode missing from the list",
       &edit_file(
         &1,
         @stub,
         ~s|def run(["ok"])|,
         ~s|def run(["fresh"]), do: 1\n  def run(["ok"])|
       ), [], 2, ["REFUSED", ~s(mode "fresh" is not in the list)]},
      {"L3", "a listed script that does not exist",
       &edit_list(&1, fn l ->
         update_in(l["scripts"], fn s -> s ++ [%{"script" => "gone.exs", "runs" => []}] end)
       end), [], 2, ["REFUSED", "gone.exs: listed, and not in"]},
      {"L4", "a listed mode that does not exist", &also_run(&1, "gone"), [], 2,
       ["REFUSED", ~s(mode "gone" is listed, and the script does not accept it)]},
      {"C1", "exit 0 without the closing line", &only_runs(&1, ["ok", "usage"]), [], 1,
       ["FAIL (1)", "stub_controls usage", "exit 0 without its closing line"]},
      {"C2", "a wrong exit status", &only_runs(&1, ["ok", "three"]), [], 1,
       ["FAIL (1)", "stub_controls three", "exit 3, expected 0"]},
      {"C3", "exit 0 where a non-zero exit is listed",
       &only_runs(&1, [%{"args" => "ok", "exit" => 1}]), [], 1,
       ["FAIL (1)", "exit 0, expected 1"]},
      {"C4", "a FAIL line printed on the way to exit 0", &only_runs(&1, ["ok", "prints"]), [], 1,
       ["FAIL (1)", "stub_controls prints", "exit 0 after printing"]},
      {"K1", "a known red that fails differently: one more member missing",
       &rows(&1, "register.json", ~w(m1 m2 m3 m4)), [], 1,
       ["FAIL (2)", "stub_controls red", "fails differently", ~s(new ["m4"]), "red [masked]"]},
      {"K2", "a known red that has started to pass", &rows(&1, "tagged.json", ~w(m1 m2 m3)), [],
       1, ["FAIL (1)", "a known red (MES-1) that no longer fails: remove its entry"]},
      {"K3", "a second failure hidden behind the known one: the masked run shows it",
       &put_file(&1, "second.json", "{}"), [], 1,
       ["KNOWN RED (1)", "FAIL (1)", "stub_controls red [masked]"]},
      {"K4", "a known red naming a member that is gone", &rows(&1, "register.json", ~w(m1 m3)),
       [], 1, ["stub_controls red [masked]", ~s(does not hold, first "m2")]},
      {"N1", "a mode stopped by SIGTERM, which exits 0", &only_runs(&1, ["ok", "term"]), [], 3,
       ["NOT RUN (1)", "stub_controls term", "stopped by SIGTERM (exit 0)", "INCOMPLETE"]},
      {"N2", "a mode killed by SIGKILL", &only_runs(&1, ["ok", "kill"]), [], 3,
       ["NOT RUN (1)", "stub_controls kill", "killed by signal 9", "INCOMPLETE"]},
      {"N3", "no audited commit recorded for the swap-audit",
       &only_runs(&1, ["ok", %{"args" => "part {last_audited_commit}", "mode" => "part <n>"}]),
       [], 3, ["NOT RUN (1)", "no audited commit is recorded", "INCOMPLETE"]},
      {"N4", "--only leaves the rest unrun", & &1, ["--only", "stub_controls ok"], 3,
       ["PASS (1)", "not selected by --only", "INCOMPLETE"]},
      {"J1", "the parts of a split check carry the same value", &parts/1, [], 0, ["PASS (2)"]},
      {"J2", "the parts of a split check carry different values",
       &(&1 |> parts() |> put_file("split.json", "{}")), [], 1,
       ["FAIL (2)", "the parts of halves disagree"]},
      {"S1", "two modes that serve on one port do not overlap",
       fn fx ->
         {port, socket} = free_port()
         :gen_tcp.close(socket)
         only_runs(fx, for(n <- [1, 2], do: serve(port, n)))
       end, ["--lanes", "2"], 0, ["2 lanes of", "PASS (2)"]},
      {"S2", "a port something else on the host holds",
       fn fx ->
         {port, _held} = free_port()
         only_runs(fx, ["ok", serve(port, 1)])
       end, [], 3,
       [
         "PASS (1)",
         "NOT RUN (1)",
         "is in use by a process this sweep did not start",
         "INCOMPLETE"
       ]},
      {"R1", "a dirty calling tree", &Map.put(&1, :dirt, true), [], 2,
       ["REFUSED", "the tree is dirty", "uncommitted.txt"]},
      {"R2", "an EMFA_* name in the environment: named, its value not printed",
       &Map.put(&1, :emfa, true), [], 2, ["REFUSED", "EMFA_DECOY", "/usr/bin/env -i"]},
      {"R3", "more lanes than cores", & &1, ["--lanes", "5"], 2,
       ["REFUSED", "does not fit in 4 cores"]}
    ]
  end

  defp cases do
    header("CASES: one sweep each; all but P0-P2, J1 and S1 must end non-zero, by name")
    base = base!()

    results =
      case_table()
      |> Task.async_stream(&one_case(base, &1), max_concurrency: 4, timeout: :infinity)
      |> Enum.map(fn {:ok, r} -> r end)

    File.rm_rf!(base)
    for {ok, text} <- results, do: verdict(text, ok)
  end

  defp one_case(base, {id, what, change, args, want, fragments}) do
    fx = fixture!(base, id, change)
    {out, status} = sweep(fx, args)
    missing = Enum.reject(fragments, &String.contains?(out, &1))
    trees = worktrees(fx)
    leaked = String.contains?(out, @secret)
    ok = status == want and missing == [] and trees == 1 and not leaked
    File.rm_rf!(fx.root)

    {ok,
     "#{String.pad_trailing(id, 3)} #{what}\n        exit #{status} (wanted #{want}); named #{inspect(fragments -- missing)}" <>
       if(ok,
         do: "",
         else:
           "\n        NOT named #{inspect(missing)}; worktrees #{trees}; value printed: #{leaked}\n#{out}"
       )}
  end

  # --- killed ------------------------------------------------------------------

  defp killed do
    header("KILLED: the sweep dies by SIGKILL while a script's own child is running")
    base = base!()
    fx = fixture!(base, "killed", &only_runs(&1, [%{"args" => "linger", "seconds" => 9}, "ok"]))
    File.rm_rf!(base)
    dir = Path.join(fx.root, "mes-controls-sweep-one")
    bystander = bystander!(fx)
    {started, status, _, survivors} = stop_sweep(fx, dir, "KILL")
    left = worktrees(fx)

    {next, _} = sweep(fx, ["--only", "stub_controls ok"])
    after_next = worktrees(fx)

    File.write!(Path.join(fx.home, "go"), "")
    {resumed, rc} = sweep(fx, ["--lanes", "1", "--resume", dir])
    after_resume = worktrees(fx)

    # A second dead sweep, for --clean.
    File.rm!(Path.join(fx.home, "go"))
    two = Path.join(fx.root, "mes-controls-sweep-two")
    task = start_lingering(fx, two)
    {busy, busy_rc} = sweep(fx, ["--clean", two])
    signal(sweep_pid(two), "KILL")
    Task.await(task, :infinity)
    settle(fn -> orphan(fx) end)
    tree = Path.join(two, "w1")
    File.write!(Path.join(tree, "register.json"), "half-written")
    {_, clean_rc} = sweep(fx, ["--clean", two])

    results = [
      {started and status != 0,
       "KS  the sweep was killed while a script's child ran (exit #{status})"},
      {survivors == [],
       "KO  nothing it started is still running, the orphan included#{names(survivors)}"},
      {alive?(bystander), "KX  a process of the same name that it did not start is"},
      {left == 2, "KW  its worktree is left in place (#{left - 1} beside the repository's own)"},
      {next =~ dir and next =~ "--resume or --clean" and after_next == 2,
       "KN  the next sweep names it, leaves it alone, and removes only its own"},
      {rc == 0 and resumed =~ "PASS (2)" and after_resume == 1,
       "KR  --resume finishes it: exit #{rc}, worktrees left #{after_resume - 1}"},
      {busy_rc == 2 and busy =~ "still running",
       "KB  --clean refuses a sweep that is still running"},
      {clean_rc == 0 and worktrees(fx) == 1 and File.dir?(Path.join(two, "logs")),
       "KC  --clean restores a half-written worktree and removes it; the logs stay"}
    ]

    kill(bystander)
    File.rm_rf!(fx.root)
    for {ok, text} <- results, do: verdict(text, ok)
  end

  # Sends the sweep in `dir` a signal while its script runs. Its exit status and output, and
  # what it had started that still lives.
  defp stop_sweep(fx, dir, signal) do
    task = start_lingering(fx, dir)
    started = [orphan(fx) | descendants(sweep_pid(dir))]
    signal(sweep_pid(dir), signal)
    settle(fn -> Enum.find(started, &alive?/1) end)
    survivors = Enum.filter(started, &alive?/1)
    # A survivor holds the sweep's output open, and the task ends only when that closes.
    Enum.each(survivors, &kill/1)
    {out, status} = Task.await(task, :infinity)
    {length(started) > 3, status, out, survivors}
  end

  defp start_lingering(fx, dir) do
    File.rm(Path.join(fx.home, "orphan"))
    task = Task.async(fn -> sweep(fx, ["--lanes", "1", "--dir", dir]) end)

    wait(
      fn -> orphan(fx) && Enum.any?(descendants(sweep_pid(dir)), &(&1.name == "sleep")) end,
      60
    ) ||
      raise "the lingering script never started"

    task
  end

  defp sweep_pid(dir), do: dir |> Path.join("pid") |> File.read!() |> String.split() |> hd()
  defp signal(pid, name), do: {_, 0} = System.cmd("kill", ["-#{name}", pid])
  defp settle(left), do: wait(fn -> not alive?(left.()) end, 15)

  # --- signals -----------------------------------------------------------------

  # {check, signal, the exit status when the sweep's VM gets it}. SIGINT is Erlang's own: its
  # break menu finds no input here and ends the VM with 0, which is why exit 0 alone is not
  # a clean sweep.
  @signals [{"T", "TERM", 3}, {"H", "HUP", 3}, {"Q", "QUIT", 3}, {"I", "INT", 0}]

  defp signals do
    header("SIGNALS: sent to the sweep's VM (V) and to the shell that runs a script (W)")
    base = base!()
    results = signal_checks(base, "signals", & &1)
    File.rm_rf!(base)
    for {ok, text} <- results, do: verdict(text, ok)
  end

  defp signal_checks(base, id, change) do
    for(s <- @signals, to <- [&to_vm/4, &to_shell/4], do: {s, to})
    |> Task.async_stream(
      fn {{letter, _, _} = s, to} -> to.(base, "#{id}_#{letter}", s, change) end,
      max_concurrency: 4,
      timeout: :infinity
    )
    |> Enum.map(fn {:ok, r} -> r end)
  end

  defp to_vm(base, id, {letter, signal, want}, change) do
    fx = fixture!(base, "#{id}V", &(&1 |> only_runs(["linger"]) |> change.()))
    dir = Path.join(fx.root, "mes-controls-sweep-v")
    {started, status, out, survivors} = stop_sweep(fx, dir, signal)
    named = want == 0 or out =~ "STOPPED by SIG#{signal}"
    left = worktrees(fx) - 1
    File.rm_rf!(fx.root)

    {started and status == want and named and not (out =~ "COMPLETE at") and survivors == [] and
       left == 1,
     "V#{letter}  SIG#{signal} to the sweep: exit #{status} (wanted #{want}), COMPLETE printed: " <>
       "#{out =~ "COMPLETE at"}, worktrees left: #{left}, still running: #{length(survivors)}#{names(survivors)}"}
  end

  # The sweep goes on: the run is NOT RUN, what it had started is stopped, the next run passes.
  defp to_shell(base, id, {letter, signal, _}, change) do
    runs = [%{"args" => "linger", "seconds" => 9}, "ok"]
    fx = fixture!(base, "#{id}W", &(&1 |> only_runs(runs) |> change.()))
    dir = Path.join(fx.root, "mes-controls-sweep-w")
    task = start_lingering(fx, dir)
    started = [orphan(fx) | descendants(sweep_pid(dir))]
    shell = Enum.find(started, &(&1.name == "bash"))
    below = [orphan(fx) | descendants(shell.pid)]
    signal(shell.pid, signal)
    settle(fn -> Enum.find(below, &alive?/1) end)
    survivors = Enum.filter(below, &alive?/1)
    Enum.each(survivors, &kill/1)
    {out, status} = Task.await(task, :infinity)
    File.rm_rf!(fx.root)

    {status == 3 and out =~ "NOT RUN (1)" and out =~ "PASS (1)" and length(below) > 3 and
       survivors == [],
     "W#{letter}  SIG#{signal} to a script's shell: exit #{status} (wanted 3), " <>
       "NOT RUN: #{out =~ "NOT RUN (1)"}, still running: #{length(survivors)}#{names(survivors)}"}
  end

  # --- orphans -----------------------------------------------------------------

  defp orphans do
    header("ORPHANS: a script's child in its own session, its parent gone")
    base = base!()
    results = orphan_checks(base, "orphans", & &1)
    File.rm_rf!(base)
    for {ok, text} <- results, do: verdict(text, ok)
  end

  defp orphan_checks(base, id, change) do
    for {check, args, runs, want, fragment} <- [
          {"OE", "the run ends", ["orphan"], 0, "PASS (1)"},
          {"OL", "its time limit stops the run", [%{"args" => "overrun", "limit" => 8}], 3,
           "stopped at its time limit"}
        ] do
      fx = fixture!(base, "#{id}_#{check}", &(&1 |> only_runs(runs) |> change.()))
      bystander = bystander!(fx)
      {out, status} = sweep(fx, [])
      orphan = orphan(fx)
      stopped = orphan != nil and not alive?(orphan)
      spared = alive?(bystander)
      kill(orphan)
      kill(bystander)
      File.rm_rf!(fx.root)
      ran = status == want and out =~ fragment

      [
        {ran and stopped,
         "#{check}  it is stopped when #{args} (exit #{status}, stopped: #{stopped})" <>
           if(ran, do: "", else: "\n" <> out)},
        {ran and spared,
         "#{check}B a process of the same name that the sweep did not start lives on"}
      ]
    end
    |> List.flatten()
  end

  # --- mutants -----------------------------------------------------------------

  # {what is taken out, from, to, the checks that must go red}; every other must hold.
  # `NAME` is the fixture's own program name, so the mutant that goes by name can reach
  # nothing else on the host.
  defp mutant_table do
    [
      {"orphans are not adopted: only what is still its child is seen", "prctl(36, 1, 0, 0, 0)",
       "prctl(36, 0, 0, 0, 0)", ~w(OE OL KO)},
      {"processes are picked by name, not by parent", ~S/[ "${rest[1]}" = $$ ] || continue/,
       ~S/[[ $line == *"(NAME)"* ]] || continue/, ~w(OEB OLB KO KX)},
      {"nothing is stopped when a run ends", ~s(  stop\n  echo "status), ~s(  echo "status),
       ~w(OE OL KO)},
      {"SIGKILL never follows SIGTERM", "signal=KILL;", "signal=TERM;", ~w(OE OL KO)},
      {"nothing is stopped when the sweep dies", "stop $BASHPID ) >", ": ) >", ~w(KO)}
    ]
  end

  # The same, for the checks of `signals`.
  defp signal_mutant_table do
    [
      {"the sweep leaves its signals to Erlang", "for signal <- @stopping, do:",
       "for signal <- [], do:", ~w(VT VH VQ)},
      {"a script's shell catches no signal", "trap 'stop; exit 1' TERM HUP INT QUIT", ":",
       ~w(WT WH WQ WI)}
    ]
  end

  defp mutants do
    header("MUTANTS: the runner with one part taken out; the named checks must go red")
    base = base!()

    results =
      (Enum.map(mutant_table(), &{&1, :stop}) ++ Enum.map(signal_mutant_table(), &{&1, :signal}))
      |> Enum.with_index(1)
      |> Task.async_stream(&mutant(base, &1), max_concurrency: 4, timeout: :infinity)
      |> Enum.map(fn {:ok, r} -> r end)

    File.rm_rf!(base)
    for {ok, text} <- results, do: verdict(text, ok)
  end

  defp mutant(base, {{{what, from, to, want}, kind}, n}) do
    change = fn fx ->
      source = File.read!(@task)
      2 = source |> String.split(from) |> length()
      put_file(fx, @task, String.replace(source, from, String.replace(to, "NAME", fx.program)))
    end

    checks =
      case kind do
        :stop -> stop_checks(base, "mutant#{n}", change)
        :signal -> signal_checks(base, "mutant#{n}", change)
      end

    red = for {false, text} <- checks, do: text |> String.split() |> hd()

    {Enum.sort(red) == Enum.sort(want),
     "M#{n}  #{what}\n        red #{inspect(red)} (wanted #{inspect(want)})"}
  end

  defp stop_checks(base, id, change) do
    ended = orphan_checks(base, id, change)
    fx = fixture!(base, "#{id}_K", &(&1 |> only_runs(["linger"]) |> change.()))
    bystander = bystander!(fx)
    {_, _, _, survivors} = stop_sweep(fx, Path.join(fx.root, "mes-controls-sweep-m"), "KILL")
    spared = alive?(bystander)
    kill(bystander)
    File.rm_rf!(fx.root)
    ended ++ [{survivors == [], "KO "}, {spared, "KX "}]
  end

  # --- processes ---------------------------------------------------------------

  # One process by its /proc/PID/stat. The start time tells it from a later one with its pid.
  defp process(pid) do
    with {:ok, text} <- File.read("/proc/#{pid}/stat"),
         [_, name, rest] <- Regex.run(~r/\A\d+ \((.*)\) (.*)/s, text),
         [state, parent | _] = fields when state != "Z" <- String.split(rest) do
      %{pid: "#{pid}", name: name, parent: parent, start: Enum.at(fields, 19)}
    else
      _ -> nil
    end
  end

  defp alive?(nil), do: false
  defp alive?(p), do: match?(%{start: start} when start == p.start, process(p.pid))

  defp kill(p), do: alive?(p) && System.cmd("kill", ["-KILL", p.pid], stderr_to_stdout: true)

  defp descendants(pid) do
    all = for d <- File.ls!("/proc"), d =~ ~r/^\d+$/, p = process(d), do: p
    below(all, pid)
  end

  defp below(all, pid),
    do: for(p <- all, p.parent == pid, q <- [p | below(all, p.pid)], do: q)

  defp names([]), do: ""
  defp names(ps), do: ": " <> Enum.map_join(ps, ", ", & &1.name)

  # What the stub's `orphan` left: the stub wrote its pid and start time.
  defp orphan(fx) do
    with {:ok, text} <- File.read(Path.join(fx.home, "orphan")),
         [pid, start] <- String.split(text),
         do: %{pid: pid, start: start, name: fx.program},
         else: (_ -> nil)
  end

  defp bystander!(fx) do
    port = Port.open({:spawn_executable, Path.join(fx.home, fx.program)}, args: ["300"])
    {:os_pid, pid} = Port.info(port, :os_pid)
    %{} = process(pid)
  end

  # The name `sleep` gets in one fixture. Nothing else on the host has it.
  defp program, do: "dz#{System.pid()}_#{rem(System.unique_integer([:positive]), 10_000)}"

  defp wait(_, n) when n <= 0, do: false
  defp wait(fun, n), do: fun.() || (Process.sleep(500) && wait(fun, n - 0.5))

  # --- the fixture -------------------------------------------------------------

  # Compiled once, then copied for each case.
  defp base! do
    root =
      Path.join(
        System.tmp_dir!(),
        "controls_sweep_fx_#{System.pid()}_#{System.unique_integer([:positive])}"
      )

    File.mkdir_p!(root)

    for f <- @sources do
      File.mkdir_p!(Path.dirname(Path.join(root, f)))
      File.cp!(f, Path.join(root, f))
    end

    File.write!(Path.join(root, "mix.exs"), """
    defmodule Fx.MixProject do
      use Mix.Project
      def project, do: [app: :fx, version: "0.1.0", elixirc_paths: ["conformance/lib"], deps: deps()]
      defp deps, do: [{:jason, path: #{inspect(Path.expand("deps/jason"))}}]
    end
    """)

    File.write!(Path.join(root, ".gitignore"), "/_build\n/deps\n/mix.lock\n")

    {_, 0} =
      System.cmd("mix", ["compile"], cd: root, env: [{"MIX_ENV", nil}], stderr_to_stdout: true)

    root
  end

  defp fixture!(base, id, change) do
    fx =
      change.(%{
        program: program(),
        files: %{@stub => @stub_source},
        list: list(["ok", %{"args" => "one", "exit" => 1}, "red"], [red()])
      })
      |> then(
        &if Map.has_key?(&1.files, "register.json"),
          do: &1,
          else: rows(&1, "register.json", ~w(m1 m2 m3))
      )
      |> then(
        &if Map.has_key?(&1.files, "tagged.json"), do: &1, else: rows(&1, "tagged.json", ~w(m3))
      )

    root = "#{base}_#{id}"
    repo = Path.join(root, "repo")
    home = Path.join(root, "home")
    File.mkdir_p!(home)
    File.cp!(System.find_executable("sleep"), Path.join(home, fx.program))
    {_, 0} = System.cmd("cp", ["-a", base, repo])

    for {f, bytes} <- Map.put(fx.files, @list, Jason.encode!(fx.list, pretty: true)) do
      File.mkdir_p!(Path.dirname(Path.join(repo, f)))
      File.write!(Path.join(repo, f), bytes)
    end

    git!(repo, ["init", "-q"])
    git!(repo, ["add", "-A"])

    git!(repo, [
      "-c",
      "user.name=fx",
      "-c",
      "user.email=fx@example.invalid",
      "commit",
      "-qm",
      "fx"
    ])

    if fx[:dirt], do: File.write!(Path.join(repo, "uncommitted.txt"), "x")
    %{root: root, repo: repo, home: home, emfa: fx[:emfa] || false, program: fx.program}
  end

  # The harness build is only looked for, never run, so any file stands in for it.
  defp sweep(fx, args) do
    cores = if "--clean" in args, do: [], else: ["--cores", "4"]

    dir =
      if "--clean" in args or "--dir" in args or "--resume" in args,
        do: [],
        else: ["--dir", new_dir(fx)]

    # Its input is at an end, as under cron: Erlang's break menu would wait for an open one.
    System.cmd(
      "sh",
      ["-c", ~s(exec "$@" </dev/null), "-", "mix", "conformance.controls_sweep"] ++
        cores ++ dir ++ args,
      cd: fx.repo,
      env: [
        {"MIX_ENV", nil},
        {"HOME", fx.home},
        {"MIX_HOME", System.get_env("MIX_HOME") || Path.join(System.user_home!(), ".mix")},
        {"HEX_HOME", System.get_env("HEX_HOME") || Path.join(System.user_home!(), ".hex")},
        {"MES_HARNESS_DIST", Path.join(fx.repo, "mix.exs")},
        {"EMFA_DECOY", if(fx.emfa, do: @secret)}
      ],
      stderr_to_stdout: true
    )
  end

  defp new_dir(fx),
    do: Path.join(fx.root, "mes-controls-sweep-#{System.unique_integer([:positive])}")

  defp worktrees(fx) do
    fx.repo
    |> git!(["worktree", "list", "--porcelain"])
    |> String.split("\n")
    |> Enum.count(&(&1 =~ ~r/^worktree /))
  end

  # --- the fixture's list ------------------------------------------------------

  defp list(runs, known_red) do
    runs = Enum.map(runs, &to_run/1)
    {:ok, modes} = MCP.Conformance.ControlsSweep.modes(@stub_source)
    listed = Enum.map(runs, &(&1["mode"] || &1["args"]))

    %{
      "swap_audit" => %{"last_audited_commit" => nil},
      "scripts" => [
        %{
          "script" => Path.basename(@stub),
          "runs" => runs,
          "excluded" => for(m <- modes -- listed, do: %{"mode" => m, "why" => "not this case"})
        }
      ],
      "other_files" => [%{"file" => Path.basename(@list), "what" => "this list"}],
      "known_red" => known_red
    }
  end

  defp to_run(%{} = r), do: Map.put_new(r, "closing", "^CLOSED$")
  defp to_run(args), do: to_run(%{"args" => args})

  defp red do
    %{
      "script" => Path.basename(@stub),
      "owner" => "MES-1",
      "members" => ["m1", "m2"],
      "mask" => %{"file" => "register.json", "rows" => "rows", "key" => "key"},
      "modes" => [
        %{
          "args" => "red",
          "exit" => 1,
          "signature" => [%{"collect" => "^MISSING (.+)$", "expect" => "members"}]
        }
      ]
    }
  end

  defp only_runs(fx, runs), do: %{fx | list: list(runs, [])}

  defp also_run(fx, args) do
    edit_list(fx, fn l ->
      update_in(l, ["scripts", Access.at(0), "runs"], &(&1 ++ [to_run(args)]))
    end)
  end

  defp parts(fx) do
    run =
      &%{
        "args" => "part #{&1}",
        "mode" => "part <n>",
        "closing" => "^md5 (\\w+)$",
        "agree" => "halves"
      }

    only_runs(fx, [run.(1), run.(2)])
  end

  # Chosen by the system: a fixed one would collide with these cases run elsewhere.
  defp free_port do
    {:ok, socket} = :gen_tcp.listen(0, ip: {127, 0, 0, 1})
    {:ok, port} = :inet.port(socket)
    {port, socket}
  end

  # The same port written two ways, since the list may not hold one mode twice.
  defp serve(port, n),
    do: %{
      "args" => "serve #{String.duplicate("0", n)}#{port}",
      "mode" => "serve <port>",
      "port" => port
    }

  defp edit_list(fx, fun), do: %{fx | list: fun.(fx.list)}
  defp put_file(fx, path, bytes), do: put_in(fx.files[path], bytes)

  defp rows(fx, path, keys),
    do: put_file(fx, path, Jason.encode!(%{"rows" => for(k <- keys, do: %{"key" => k})}))

  defp edit_file(fx, path, from, to) do
    true = String.contains?(fx.files[path], from)
    put_file(fx, path, String.replace(fx.files[path], from, to, global: false))
  end

  # --- output ------------------------------------------------------------------

  defp git!(repo, args) do
    {out, 0} = System.cmd("git", args, cd: repo, stderr_to_stdout: true)
    out
  end

  defp finish(results) do
    held = Enum.count(results, & &1)
    IO.puts("\n  #{held}/#{length(results)} as expected.")
    if held != length(results), do: System.halt(1)
  end

  defp verdict(label, ok) do
    IO.puts("  #{if ok, do: "ok  ", else: "FAIL"}  #{label}")
    ok
  end

  defp header(t), do: IO.puts("\n== #{t} ==\n")
end

ControlsSweepControls.run(System.argv())
