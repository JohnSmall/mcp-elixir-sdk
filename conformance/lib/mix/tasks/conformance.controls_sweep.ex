defmodule Mix.Tasks.Conformance.ControlsSweep do
  @shortdoc "Run the listed modes of the scripts in conformance/controls and class each result"

  @moduledoc """
  The control sweep (MES-259). `docs/procedure/end-of-sprint.md` step 7 runs it at the
  sprint's final tip.

      mix conformance.controls_sweep                        # the whole list
      mix conformance.controls_sweep --cores 24             # leave cores for something else
      mix conformance.controls_sweep --resume DIR           # finish an interrupted sweep
      mix conformance.controls_sweep --only origin_sync_controls
      mix conformance.controls_sweep --clean DIR            # remove a dead sweep's worktrees

  Start it from an environment with no `EMFA_*` name in it. It refuses otherwise, because
  the scripts would inherit the seat's credentials:

      /usr/bin/env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 /bin/bash --norc --noprofile \\
        -c 'mix conformance.controls_sweep'

  ## What it runs, and where

  The list is `conformance/controls/controls_sweep.json`. The task refuses to start when
  the list and the directory disagree, when the tree is dirty, or when `node` or the pinned
  harness build is missing. It prints the commit it runs at. No script runs in the calling
  tree: each lane has its own detached worktree of that commit under the run directory,
  restored before each run. Each run has a private `TMPDIR` (the scripts' temporary names
  repeat across VMs), a fixture git identity, and `MIX_ENV` only where the list sets it.

  Lanes times schedulers stays within `--cores`, by default the schedulers this VM has
  online. A script that runs several programs at once can still use more. Runs marked `quiet`
  in the list go last, on a quarter of the lanes.

  ## Options

    * `--cores N`: the cores to divide among the lanes.
    * `--lanes N`: runs side by side. Default: one per four cores, at most eight.
    * `--dir DIR`: the run directory. Default: a new one in the temporary directory.
    * `--resume DIR`: keep that run's results and run what it left unrun. It refuses at
      another commit.
    * `--only NAME`: this script, or this `script args`, and not the rest. May be repeated.
      With `--resume` it runs the named ones again; an earlier result is then named beside
      the new one, not forgotten.
    * `--clean DIR`: restore and remove the worktrees of a sweep that is not running. Its
      logs and results stay.

  ## Worktrees, and a sweep that was killed

  At the end each worktree is restored, then removed with a plain `git worktree remove`,
  without `--force`; one git will not remove is named and left. If the task itself is killed,
  its scripts are stopped with it, and its worktrees and results stay. The next sweep names
  that directory and leaves it alone; use `--resume` or `--clean` on it.

  What a signal to the task's VM does. One that ends the sweep before the summary leaves no
  COMPLETE line:

    * SIGTERM, SIGHUP, SIGQUIT: it says which one stopped it and exits 3. In the first moment,
      before this task has started, Erlang's own answer holds: exit 0 for SIGTERM and SIGQUIT.
    * SIGKILL: exit 137.
    * SIGINT (Ctrl-C): Erlang keeps this one for its break menu, and `System.trap_signal/2`
      does not offer it. While the menu waits for an answer the sweep stands still, and the
      scripts that are running are not stopped. `c` in the menu resumes the sweep, which then
      ends as usual. With `a`, or when there is no input to read, it ends with **exit 0** and
      no COMPLETE line. So exit 0 alone does not say that a sweep is clean: the COMPLETE line
      must be there too.

  ## What a script leaves running

  A script's own programs can outlive it: Erlang starts each in a session of its own. At
  the end of a run, at its time limit, and when this task is killed, what the script started
  is stopped, first with SIGTERM and after five seconds with SIGKILL. The shell that runs the
  script asks the kernel to hand it the orphans of its descendants, and stops its own children
  until it finds none. Of `/proc/PID/stat` it uses the pid, state and parent; it opens no
  other file of a process. It signals what it found to be its own child.

  What this can miss:

    * If that shell is itself killed with SIGKILL, or with any other signal it does not
      catch, what it was running goes on. It catches SIGTERM, SIGHUP, SIGINT and SIGQUIT,
      stops what it was running, and ends. Either way the run is `NOT RUN`. Killing this task
      does not kill the shell.
    * A process that starts a copy of itself and ends, over and over, faster than two looks
      0.2 seconds apart, can pass between them.
    * A process the kernel will not end (stuck in a device or a dead network mount) is given
      up on after about twenty seconds, and not reported.
    * A child that ends just after a look has its pid signalled a moment later. That would
      reach another process only if the kernel had gone round all its pids in between.

  ## Exit status

  `0`, with the summary line `controls-sweep: COMPLETE at ...`: each run on the list passed,
  exited non-zero as listed, or is a known red. `0` without that line is not a clean sweep
  (see SIGINT above). `1`: something failed. `2`: refused, and nothing was run. `3`: nothing
  failed and something was not run, or a signal stopped the sweep, whatever had failed by
  then. Without `--resume`, `--only` ends at 3 or 1 unless the names cover the list. `64`:
  usage error. The classes are in `MCP.Conformance.ControlsSweep`.
  """

  use Mix.Task

  alias MCP.Conformance.{Argv, ControlsSweep}

  @switches [
    cores: :integer,
    lanes: :integer,
    dir: :string,
    resume: :string,
    only: :keep,
    clean: :string
  ]
  @usage "mix conformance.controls_sweep [--cores N] [--lanes N] [--dir DIR | --resume DIR] " <>
           "[--only NAME]... | --clean DIR"
  @prefix "mes-controls-sweep-"
  # Erlang exits 0 on SIGTERM and SIGQUIT.
  @stopping [:sigterm, :sighup, :sigquit]
  @harness "/tmp/conf11/node_modules/@modelcontextprotocol/conformance/dist/index.js"
  @per_lane 4
  @min_limit 1800
  @identity [
    {"GIT_AUTHOR_NAME", "controls-sweep-fixture"},
    {"GIT_AUTHOR_EMAIL", "controls-sweep@example.invalid"},
    {"GIT_COMMITTER_NAME", "controls-sweep-fixture"},
    {"GIT_COMMITTER_EMAIL", "controls-sweep@example.invalid"}
  ]

  # Marks itself a child subreaper (`prctl` 36), then becomes the command it is given. From
  # then on the kernel hands it the orphans among its descendants, whatever session they are
  # in, unless a nearer ancestor has asked for them too. Python ignores SIGPIPE and SIGXFSZ,
  # and a command would inherit that.
  @adopt """
  import ctypes, os, signal, sys
  if ctypes.CDLL(None, use_errno=True).prctl(36, 1, 0, 0, 0) != 0:
      sys.exit("PR_SET_CHILD_SUBREAPER: " + os.strerror(ctypes.get_errno()))
  for s in (signal.SIGPIPE, signal.SIGXFSZ):
      signal.signal(s, signal.SIG_DFL)
  os.execvp(sys.argv[1], sys.argv[1:])
  """

  # Runs one script, then stops whatever it left. This shell is the subreaper, so what the
  # script started is a child of this shell or becomes one when its parent ends: it stops
  # children until it finds none. What that can miss is in the moduledoc. The port's stdin
  # closes when the VM dies by any means, so a killed sweep stops its scripts too.
  @wrapper """
  exec 3<&0
  trap 'stop; exit 1' TERM HUP INT QUIT
  log=$1; limit=$2; shift 2
  # The live children of this shell, less $1, into found. It uses pid, state and ppid.
  children() {
    local f line rest; found=()
    for f in /proc/[0-9]*/stat; do
      line=; IFS= read -r -d '' line 2>/dev/null <"$f"
      [ -n "$line" ] || continue
      rest=(${line##*) })
      [ "${rest[1]}" = $$ ] || continue
      [ "${rest[0]}" = Z ] || [ "${line%% *}" = "$1" ] || found+=("${line%% *}")
    done
  }
  # Two looks in a row must find nobody: a parent can end while the first is under way.
  stop() {
    local look none=0 signal=TERM
    for ((look = 1; look <= 100; look++)); do
      children "$1"
      if [ ${#found[@]} = 0 ]; then
        ((++none == 2)) && return
      else
        none=0; ((look > 25)) && signal=KILL; kill -$signal "${found[@]}" 2>/dev/null
      fi
      sleep 0.2
    done
  }
  timeout -k 10 "$limit" "$@" </dev/null >"$log" 2>&1 3<&- &
  pid=$!
  ( read -r _ <&3; stop $BASHPID ) >/dev/null 2>&1 &
  watcher=$!
  wait "$pid"; status=$?
  kill "$watcher" 2>/dev/null
  stop
  echo "status=$status"
  """

  @impl Mix.Task
  def run(argv) do
    {opts, _} = Argv.parse!("conformance.controls_sweep", argv, strict: @switches, usage: @usage)
    trap_signals()

    if opts[:clean], do: clean(Path.expand(opts[:clean])), else: sweep(opts)
  end

  # The handler ends the VM, so it never returns, which is all this turns off.
  @dialyzer {:no_return, trap_signals: 0}
  defp trap_signals do
    for signal <- @stopping, do: {:ok, _} = System.trap_signal(signal, fn -> stopped(signal) end)
  end

  # The scripts are stopped as when the VM is killed: each one's shell sees it end.
  @spec stopped(atom()) :: no_return()
  defp stopped(signal) do
    name = signal |> to_string() |> String.upcase()
    say("controls-sweep: STOPPED by #{name} before its end, so this is not a result")
    System.halt(3)
  end

  # --- the sweep ---------------------------------------------------------------

  defp sweep(opts) do
    no_credentials!()
    host!()
    sha = clean_tree!()
    list = list!()
    runs = ControlsSweep.runs(list)
    only = Keyword.get_values(opts, :only)
    selected = select!(runs, only)

    {cores, lanes, each} = lanes(opts)
    dir = run_dir!(opts, sha)
    kept = if opts[:resume], do: kept(dir, runs, only), else: %{}
    todo = for r <- runs, r.id in selected, is_nil(r.blocked), not Map.has_key?(kept, r.id), do: r

    say("controls-sweep: at #{sha}")

    say(
      "controls-sweep: #{length(runs)} runs listed, #{length(todo)} to run now, #{map_size(kept)} kept"
    )

    say("controls-sweep: #{lanes} lanes of #{each} schedulers (--cores #{cores})")
    say("controls-sweep: run directory #{dir}")
    leftovers(dir)

    started = System.monotonic_time(:second)

    try do
      trees = worktrees!(dir, sha, min(lanes, max(length(todo), 1)))
      ctx = %{dir: dir, sha: sha, each: each, started: started, total: length(todo)}
      {quiet, loud} = Enum.split_with(todo, & &1.quiet)
      counter = :counters.new(1, [])
      in_lanes(loud, trees, ctx, counter)
      in_lanes(quiet, Enum.take(trees, max(1, div(length(trees), 4))), ctx, counter)
    after
      remove_worktrees(dir, sha)
      File.rm_rf!(Path.join(dir, "tmp"))
      File.rm(Path.join(dir, "pid"))
    end

    results = runs |> Enum.map(&result(dir, &1, selected)) |> ControlsSweep.join()
    summary(results, list, sha, dir, System.monotonic_time(:second) - started)
    finish(ControlsSweep.exit_status(results))
  end

  defp finish(0), do: :ok
  defp finish(n), do: exit({:shutdown, n})

  # --- refusals, before anything runs ------------------------------------------

  defp no_credentials! do
    names = System.get_env() |> Map.keys() |> Enum.filter(&String.starts_with?(&1, "EMFA_"))

    if names != [] do
      refuse("""
      #{length(names)} EMFA_* name(s) are set, and the scripts would inherit them: #{Enum.join(Enum.sort(names), " ")}
      Start it like this:
        /usr/bin/env -i HOME="$HOME" PATH="$PATH" LANG=C.UTF-8 /bin/bash --norc --noprofile -c 'mix conformance.controls_sweep'\
      """)
    end
  end

  defp host! do
    for tool <- ~w(node bash timeout git python3), is_nil(System.find_executable(tool)) do
      refuse("no #{tool} on PATH: scripts would go red for the host's reason, not their own")
    end

    path = System.get_env("MES_HARNESS_DIST", @harness)
    File.regular?(path) || refuse("the pinned harness build is absent at #{path}")

    case System.cmd("python3", adopting(["true"]), stderr_to_stdout: true) do
      {_, 0} -> :ok
      {out, _} -> refuse("what a script leaves running could not be stopped: #{out}")
    end
  end

  defp clean_tree! do
    case git!(["status", "--porcelain"]) do
      "" -> git!(["rev-parse", "HEAD"])
      dirt -> refuse("the tree is dirty, so its commit is not what would be tested:\n#{dirt}")
    end
  end

  defp list! do
    list = ControlsSweep.read_list!()
    dir = ControlsSweep.controls_dir()

    case ControlsSweep.inventory_defects(list, File.ls!(dir), &File.read!(Path.join(dir, &1))) do
      [] -> list
      ds -> refuse("the list and #{dir}/ disagree:\n" <> Enum.map_join(ds, "\n", &"  #{&1}"))
    end
  end

  defp select!(runs, []), do: Enum.map(runs, & &1.id)

  defp select!(runs, only) do
    for name <- only, not Enum.any?(runs, &named?(&1, name)) do
      refuse("--only #{inspect(name)} names no run in the list")
    end

    for r <- runs, Enum.any?(only, &named?(r, &1)), do: r.id
  end

  defp named?(run, name), do: name in [run.id, run.script, Path.rootname(run.script)]

  defp refuse(why) do
    Mix.shell().error("controls-sweep: REFUSED, nothing was run. #{why}")
    exit({:shutdown, 2})
  end

  # --- cores -------------------------------------------------------------------

  defp lanes(opts) do
    cores = opts[:cores] || System.schedulers_online()
    cores >= 1 || refuse("--cores must be at least 1")
    lanes = opts[:lanes] || cores |> div(@per_lane) |> max(1) |> min(8)
    lanes in 1..cores || refuse("--lanes #{lanes} does not fit in #{cores} cores")
    {cores, lanes, min(@per_lane, div(cores, lanes))}
  end

  # --- the run directory -------------------------------------------------------

  defp run_dir!(opts, sha) do
    if opts[:dir] && opts[:resume], do: refuse("--dir and --resume exclude each other")

    dir =
      if opts[:resume],
        do: old_run!(Path.expand(opts[:resume]), sha),
        else: new_run!(Path.expand(opts[:dir] || new_dir(sha)), sha)

    File.write!(Path.join(dir, "pid"), identity_of(System.pid()))
    dir
  end

  defp old_run!(dir, sha) do
    idle!(dir)
    was = File.read(Path.join(dir, "commit"))
    was == {:ok, sha} || refuse("#{dir} is not a sweep of #{sha} (#{inspect(was)})")
    remove_worktrees(dir, sha)
    dir
  end

  defp new_run!(dir, sha) do
    File.exists?(dir) && refuse("#{dir} exists; --resume continues a sweep")
    String.starts_with?(Path.basename(dir), @prefix) || refuse("name it #{@prefix}SOMETHING")
    for d <- ~w(logs results), do: File.mkdir_p!(Path.join(dir, d))
    File.write!(Path.join(dir, "commit"), sha)
    dir
  end

  defp new_dir(sha) do
    stamp = Calendar.strftime(DateTime.utc_now(), "%Y%m%dT%H%M%SZ")
    Path.join(System.tmp_dir!(), "#{@prefix}#{String.slice(sha, 0, 7)}-#{stamp}")
  end

  # A pid is reused; a pid with its start time is not.
  defp identity_of(pid) do
    case File.read("/proc/#{pid}/stat") do
      {:ok, stat} ->
        "#{pid} #{stat |> String.split(") ") |> List.last() |> String.split() |> Enum.at(19)}"

      _ ->
        "#{pid} gone"
    end
  end

  defp running?(dir) do
    case File.read(Path.join(dir, "pid")) do
      {:ok, was} -> identity_of(was |> String.split() |> hd()) == was
      _ -> false
    end
  end

  defp idle!(dir), do: running?(dir) && refuse("the sweep in #{dir} is still running")

  defp leftovers(dir) do
    for other <- sweep_dirs(), other != dir do
      if running?(other) do
        say("controls-sweep: NOTE another sweep is running in #{other}; the two share the cores")
      else
        say(
          "controls-sweep: NOTE #{other} holds worktrees of a sweep that did not finish. " <>
            "--resume or --clean it; this run leaves it alone."
        )
      end
    end
  end

  defp sweep_dirs do
    for path <- worktree_paths(),
        dir = Path.dirname(path),
        String.starts_with?(Path.basename(dir), @prefix),
        uniq: true,
        do: dir
  end

  defp worktree_paths do
    for "worktree " <> path <- String.split(git!(["worktree", "list", "--porcelain"]), "\n"),
        do: path
  end

  # --- worktrees ---------------------------------------------------------------

  defp worktrees!(dir, sha, n) do
    for i <- 1..n do
      tree = Path.join(dir, "w#{i}")
      git!(["worktree", "add", "--quiet", "--detach", tree, sha])

      for d <- ~w(deps _build), File.dir?(d) do
        {_, 0} = System.cmd("cp", ["-a", d, tree])
      end

      tree
    end
  end

  defp restore!(tree, sha) do
    git!(["-C", tree, "reset", "--quiet", "--hard", sha])
    git!(["-C", tree, "clean", "-qfd"])
    "" = git!(["-C", tree, "status", "--porcelain"])
  end

  defp remove_worktrees(dir, sha) do
    for tree <- worktree_paths(), Path.dirname(tree) == dir do
      if File.dir?(tree), do: restore!(tree, sha)

      case System.cmd("git", ["worktree", "remove", tree], stderr_to_stdout: true) do
        {_, 0} -> :ok
        {out, _} -> say("controls-sweep: LEFT #{tree}: #{String.trim(out)}")
      end
    end
  end

  defp clean(dir) do
    idle!(dir)
    dir in sweep_dirs() || refuse("#{dir} holds no sweep worktree of this repository")
    remove_worktrees(dir, dir |> Path.join("commit") |> File.read!())
    File.rm_rf!(Path.join(dir, "tmp"))
    File.rm(Path.join(dir, "pid"))
    say("controls-sweep: worktrees of #{dir} removed; its logs and results stay")
  end

  # --- running -----------------------------------------------------------------

  defp in_lanes(runs, trees, ctx, counter) do
    {:ok, queue} = Agent.start_link(fn -> {runs, []} end)

    trees
    |> Enum.map(&Task.async(fn -> lane(queue, &1, ctx, counter) end))
    |> Task.await_many(:infinity)

    Agent.stop(queue)
  end

  defp lane(queue, tree, ctx, counter) do
    case Agent.get_and_update(queue, &ControlsSweep.take/1) do
      :done ->
        :ok

      :wait ->
        Process.sleep(500)
        lane(queue, tree, ctx, counter)

      run ->
        one(run, tree, ctx, counter)
        Agent.update(queue, fn {runs, ports} -> {runs, List.delete(ports, run.port)} end)
        lane(queue, tree, ctx, counter)
    end
  end

  defp one(run, tree, ctx, counter) do
    restore!(tree, ctx.sha)
    ready = with :ok <- mask(run, tree), do: port_free(run.port, 40)
    tmp = Path.join([ctx.dir, "tmp", slug(run)])
    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)
    before = git!(["-C", tree, "status", "--porcelain"])
    log = log_path(ctx.dir, run)

    from = System.monotonic_time(:second)

    {status, output, {class, why}} =
      case ready do
        :ok -> measure(run, tree, tmp, log, ctx.each)
        {_class, _why} = verdict -> {nil, "", verdict}
      end

    seconds = System.monotonic_time(:second) - from
    now = git!(["-C", tree, "status", "--porcelain"])
    File.rm_rf!(tmp)

    save(ctx.dir, run, %{
      "id" => run.id,
      "class" => class,
      "why" => why,
      "status" => status,
      "seconds" => seconds,
      "carried" => ControlsSweep.carried(run, output),
      "left_dirty" => if(now == before, do: nil, else: now)
    })

    :counters.add(counter, 1, 1)
    at = div(System.monotonic_time(:second) - ctx.started, 60)

    say(
      "[#{:counters.get(counter, 1)}/#{ctx.total}, #{at} min] #{label(class)} #{run.id} (#{seconds} s)" <>
        if(why == "", do: "", else: ": #{why}")
    )
  end

  defp measure(run, tree, tmp, log, each) do
    status = execute(run, tree, tmp, log, each)
    output = log |> File.read!() |> String.replace_invalid()
    {status, output, ControlsSweep.classify(run, {status, output})}
  end

  # The recorded members are taken out of the file that lists them, so what the
  # script checks besides them must hold. A member that is not there is a stale entry.
  defp mask(%{mask: nil}, _), do: :ok

  defp mask(%{mask: %{"file" => file, "rows" => rows, "key" => key, "members" => members}}, tree) do
    path = Path.join(tree, file)
    doc = path |> File.read!() |> Jason.decode!(objects: :ordered_objects)
    {gone, kept} = Enum.split_with(doc[rows], &(&1[key] in members))

    case members -- Enum.map(gone, & &1[key]) do
      [] ->
        values = List.keyreplace(doc.values, rows, 0, {rows, kept})
        File.write!(path, Jason.encode!(%{doc | values: values}, pretty: true))

      [absent | _] = all ->
        {:fail,
         "the known red names #{length(all)} member(s) #{file} does not hold, first #{inspect(absent)}"}
    end
  end

  # A script's server would lose a port that something else on the host already holds, and
  # the script would then measure that other server.
  defp port_free(nil, _), do: :ok

  defp port_free(port, 0),
    do: {:not_run, "port #{port} is in use by a process this sweep did not start"}

  defp port_free(port, tries) do
    case :gen_tcp.connect(~c"127.0.0.1", port, [:binary, active: false], 250) do
      # Only a refusal says nobody listens; a busy server can make the attempt time out.
      {:error, :econnrefused} ->
        :ok

      held ->
        with {:ok, socket} <- held, do: :gen_tcp.close(socket)
        Process.sleep(500)
        port_free(port, tries - 1)
    end
  end

  defp execute(run, tree, tmp, log, each) do
    limit = run.limit || max(@min_limit, 5 * run.seconds)
    script = Path.join(ControlsSweep.controls_dir(), run.script)

    env =
      @identity ++
        [
          {"TMPDIR", tmp},
          {"ELIXIR_ERL_OPTIONS", "+S #{each}:#{each}"},
          {"MIX_ENV", nil},
          {"MIX_BUILD_PATH", nil},
          {"MIX_DEPS_PATH", nil}
        ] ++ Map.to_list(run.env)

    args =
      [
        "bash",
        "--norc",
        "--noprofile",
        "-c",
        @wrapper,
        "sweep",
        log,
        "#{limit}",
        "mix",
        "run",
        script
      ] ++
        run.args

    port =
      Port.open({:spawn_executable, System.find_executable("python3")}, [
        :binary,
        :exit_status,
        args: adopting(args),
        cd: tree,
        env: for({k, v} <- env, do: {to_charlist(k), if(v, do: to_charlist(v), else: false)})
      ])

    await(port, "")
  end

  defp adopting(command), do: ["-I", "-S", "-c", @adopt | command]

  defp await(port, acc) do
    receive do
      {^port, {:data, data}} ->
        await(port, acc <> data)

      {^port, {:exit_status, _}} ->
        case Regex.run(~r/^status=(\d+)$/m, acc) do
          [_, n] -> String.to_integer(n)
          nil -> nil
        end
    end
  end

  # --- results -----------------------------------------------------------------

  defp slug(run), do: run.id |> String.replace(~r/[^A-Za-z0-9_-]+/, "-") |> String.trim("-")
  defp log_path(dir, run), do: Path.join([dir, "logs", slug(run) <> ".log"])
  defp result_path(dir, run), do: Path.join([dir, "results", slug(run) <> ".json"])

  defp save(dir, run, result) do
    path = result_path(dir, run)

    earlier =
      case read_result(path) do
        nil -> []
        old -> (old["earlier"] || []) ++ ["#{old["class"]} #{old["why"]}"]
      end

    File.write!(path, Jason.encode!(Map.put(result, "earlier", earlier)))
  end

  defp read_result(path) do
    with {:ok, bin} <- File.read(path), {:ok, doc} <- Jason.decode(bin), do: doc, else: (_ -> nil)
  end

  # What --resume does not run again: the results that are not a not-run, unless --only names
  # them.
  defp kept(dir, runs, only) do
    for r <- runs,
        old = read_result(result_path(dir, r)),
        old["class"] != "not_run",
        not Enum.any?(only, &named?(r, &1)),
        into: %{},
        do: {r.id, old}
  end

  defp result(dir, run, selected) do
    base = %{id: run.id, agree: run.agree, carried: nil, seconds: nil, earlier: [], dirty: nil}

    case read_result(result_path(dir, run)) do
      nil ->
        why =
          cond do
            run.blocked -> run.blocked
            run.id not in selected -> "not selected by --only"
            true -> "never started"
          end

        Map.merge(base, %{class: :not_run, why: why})

      doc ->
        %{
          base
          | carried: doc["carried"],
            seconds: doc["seconds"],
            earlier: doc["earlier"] || [],
            dirty: doc["left_dirty"]
        }
        |> Map.merge(%{class: String.to_existing_atom(doc["class"]), why: doc["why"]})
    end
  end

  # --- the summary -------------------------------------------------------------

  defp summary(results, list, sha, dir, seconds) do
    say("\n== the runs, by class ==")

    for class <- ControlsSweep.classes(),
        rs = Enum.filter(results, &(&1.class == class)),
        rs != [] do
      say("\n#{label(class)} (#{length(rs)})")
      for r <- Enum.sort_by(rs, & &1.id), do: say("  " <> line(r))
    end

    say("\nleft out by the list, with its reason:")

    for s <- list["scripts"], e <- s["excluded"] || [] do
      say("  #{Path.rootname(s["script"])} #{e["mode"]}: #{e["why"]}")
    end

    counts =
      Enum.map_join(ControlsSweep.classes(), ", ", fn c ->
        "#{Enum.count(results, &(&1.class == c))} #{String.downcase(label(c))}"
      end)

    verdict =
      case ControlsSweep.exit_status(results) do
        0 -> "COMPLETE"
        1 -> "FAILED"
        3 -> "INCOMPLETE"
      end

    say(
      "\ncontrols-sweep: #{verdict} at #{sha}: #{counts} (#{length(results)} runs, #{div(seconds, 60)} min)"
    )

    say("controls-sweep: logs in #{Path.join(dir, "logs")}")
  end

  defp line(r) do
    r.id <>
      if(r.seconds, do: " (#{r.seconds} s)", else: "") <>
      if(r.why == "", do: "", else: ": #{r.why}") <>
      if(r.earlier == [], do: "", else: " [run again; before: #{Enum.join(r.earlier, " | ")}]") <>
      if(r.dirty, do: " [left its worktree dirty: #{inspect(r.dirty)}]", else: "")
  end

  defp label(:pass), do: "PASS"
  defp label(:expected_nonzero), do: "EXPECTED NON-ZERO"
  defp label(:known_red), do: "KNOWN RED"
  defp label(:fail), do: "FAIL"
  defp label(:not_run), do: "NOT RUN"

  defp say(text), do: Mix.shell().info(text)

  defp git!(args) do
    case System.cmd("git", args, stderr_to_stdout: true) do
      {out, 0} -> String.trim_trailing(out)
      {out, n} -> Mix.raise("git #{Enum.join(args, " ")} exited #{n}: #{out}")
    end
  end
end
