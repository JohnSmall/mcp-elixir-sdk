defmodule MCP.Conformance.ControlsSweep do
  @moduledoc """
  The decisions of `mix conformance.controls_sweep` (MES-259), apart from the running.

  No gate runs the control scripts in `conformance/controls/`, and six of them went red
  without anybody seeing it. (Since MES-256 gate 5 runs one part of one: the mutation and
  guard cases of `etcc_attribution_controls.exs`. It also runs the planted controls that
  `string_citations_controls.exs` drives, from the module the two share.) The sweep runs the
  modes the list names at sprint end (`docs/procedure/end-of-sprint.md` step 7); the list says
  why it leaves a mode out. This module answers three questions for it:

    * **Is the list complete?** `inventory_defects/3` compares the list
      (`conformance/controls/controls_sweep.json`) with the directory, and each script's
      modes in the list with the ones `modes/1` reads from its code, both ways. It is as good
      as that reading. Gate 5 asks this and runs no control.
    * **What did one run show?** `classify/2` puts it in exactly one class.
    * **What may the sweep exit with?** `exit_status/1`: 0 when each run is in one of the
      first three classes below, and otherwise not.

  ## The classes

    * `:pass`: exit 0, and the script's own closing line.
    * `:expected_nonzero`: the listed non-zero exit, and the closing line. For a mode whose
      job is to exit non-zero.
    * `:known_red`: a failure recorded in the list under an owning ticket. The exit status is
      the recorded one, and so are the lines the entry's `signature` collects; other output
      is not compared. It has its own label in the summary.
    * `:fail`: anything else that ran to an end, including a known red that failed
      differently or has started to pass.
    * `:not_run`: killed, stopped, out of time, or never started.

  A `FAIL` line printed on the way to exit 0 is a failure too: not every script stops at one.
  A mode that prints one on purpose says so in the list (`prints_fail`).

  An exit status alone decides nothing. Erlang exits 0 on SIGTERM, and some scripts exit 0
  on a mode they do not know, so a run without its closing line is never a pass.
  """

  @list_path "conformance/controls/controls_sweep.json"
  @controls_dir "conformance/controls"
  @classes [:pass, :expected_nonzero, :known_red, :fail, :not_run]
  @sigterm ~r/SIGTERM received - shutting down/
  # The two tasks that start the conformance server, as a script names them to run them.
  @starts_server ~r/"conformance\.(oc_gate|run)"/
  # Not `FAIL-CLOSED`, a label one script puts on a result it wants.
  @failed_line ~r/^\s*FAIL\b(?!-).*$/m

  @type run :: map()
  @type class :: :pass | :expected_nonzero | :known_red | :fail | :not_run

  def list_path, do: @list_path
  def controls_dir, do: @controls_dir
  def classes, do: @classes

  @doc "Reads and decodes the list."
  def read_list!(path \\ @list_path), do: path |> File.read!() |> Jason.decode!()

  # --- the modes a script accepts, read from its code --------------------------

  @doc """
  The modes `source` accepts, as sorted strings: `""` for no argument, `"spec <dir>"` for
  one that takes a value.

  It reads the text of the code and runs nothing. It follows:

    * one read of `System.argv()`, at the top level: a `case` on it, or a call that hands it
      to a function of a module this script defines;
    * from there, clauses that match a list of words and names, with `name in ~w(...)` as
      the one guard, and a clause that takes the whole list and hands it to a `case` or to
      another function of the script;
    * for a name in such a list (a value, `<dir>`): putting it in a string with
      interpolation, `String.to_integer/1`, returning it as the whole body or branch, and
      handing it to a function of the script called by its bare name. That function's own
      clauses, and the comparisons and `case`s in its body, are searched for a written word
      that the value is held against. What it hands on is not.

  `{:error, why}` for the other forms it recognises: a second read of the arguments or one
  inside a module, a call to another module, another guard or pattern, another use of the
  whole list or of a value (a `case` or a comparison among them), and a word found by the
  search above. A form nobody thought of can still pass, with a mode missing from the answer.
  """
  @spec modes(String.t()) :: {:ok, [String.t()]} | {:error, String.t()}
  def modes(source) do
    ast = Code.string_to_quoted!(source)
    entry = entry(ast)

    case {argv_reads(ast), entry} do
      {0, nil} -> :ok
      {1, nil} -> throw({:cannot_tell, "the arguments are read inside a module"})
      {1, _} -> :ok
      {n, _} -> throw({:cannot_tell, "the arguments are read in #{n} places"})
    end

    case entry do
      nil -> {:ok, [""]}
      {:case, clauses} -> collect(clauses, ast)
      {:call, module, fun} -> ast |> own!(module) |> clauses_of(fun) |> collect(ast)
    end
    |> then(fn {:ok, ms} -> {:ok, ms |> Enum.uniq() |> Enum.sort()} end)
  catch
    {:cannot_tell, why} -> {:error, why}
  end

  # The mentions of the arguments in the code by one of these names: System.argv(), a
  # capture, an apply, an import, or Erlang's own. Text in a string is not code.
  @argv_names [:argv, :get_plain_arguments, :get_arguments, :get_argument]

  defp argv_reads(ast) do
    {_, n} =
      Macro.prewalk(ast, 0, fn
        {name, _, args} = node, n when name in @argv_names and is_list(args) -> {node, n + 1}
        name, n when name in @argv_names -> {name, n + 1}
        node, n -> {node, n}
      end)

    n
  end

  # The top-level expression that reads System.argv/0; `modes/1` has checked there is only
  # one. A script with none takes no mode.
  defp entry({:__block__, _, exprs}), do: exprs |> Enum.map(&entry/1) |> Enum.find(& &1)

  defp entry({:case, _, [argv, [do: clauses]]}),
    do: if(argv?(argv), do: {:case, Enum.map(clauses, &case_clause/1)})

  defp entry({:defmodule, _, _}), do: nil

  defp entry({{:., _, [module, fun]}, _, [arg]}) when is_atom(fun),
    do: if(argv?(arg), do: {:call, module, fun})

  defp entry(other) do
    {_, found} = Macro.prewalk(other, false, fn n, acc -> {n, acc or argv?(n)} end)
    if found, do: throw({:cannot_tell, "System.argv/0 is read as #{Macro.to_string(other)}"})
  end

  # The modes of a module this script does not define are not in its source.
  defp own!(ast, module) do
    if own?(ast, module),
      do: ast,
      else: throw({:cannot_tell, "the arguments go to #{Macro.to_string(module)}, not its own"})
  end

  defp own?(_, {:__MODULE__, _, _}), do: true

  defp own?(ast, {:__aliases__, _, name}) do
    {_, defined} =
      Macro.prewalk(ast, [], fn
        {:defmodule, _, [{:__aliases__, _, n}, _]} = node, acc -> {node, [n | acc]}
        node, acc -> {node, acc}
      end)

    name in defined
  end

  defp own?(_, _), do: false

  defp argv?({{:., _, [{:__aliases__, _, [:System]}, :argv]}, _, []}), do: true
  defp argv?(_), do: false

  defp case_clause({:->, _, [[{:when, _, [pattern, guard]}], body]}), do: {pattern, guard, body}
  defp case_clause({:->, _, [[pattern], body]}), do: {pattern, nil, body}

  defp clauses_of(ast, fun) do
    {_, found} =
      Macro.prewalk(ast, [], fn
        {d, _, [head, body]} = node, acc when d in [:def, :defp] ->
          {node, acc ++ def_clause(head, body, fun)}

        node, acc ->
          {node, acc}
      end)

    if found == [], do: throw({:cannot_tell, "no definition of #{fun}/1"}), else: found
  end

  defp def_clause({:when, _, [{fun, _, [p]}, guard]}, body, fun), do: [{p, guard, body}]
  defp def_clause({fun, _, [p]}, body, fun), do: [{p, nil, body}]
  defp def_clause(_, _, _), do: []

  # A catch-all is followed when it passes the arguments on, and is the usage text when
  # other clauses exist. Alone, it means the script ignores its arguments.
  defp collect(clauses, ast) do
    {lists, rest} = Enum.split_with(clauses, fn {p, _, _} -> is_list(p) end)
    listed = Enum.flat_map(lists, fn {p, guard, body} -> expand(p, guard, body, ast) end)
    onward = Enum.flat_map(rest, fn {p, guard, body} -> follow(p, guard, body, ast) end)

    case listed ++ onward do
      [] -> {:ok, [""]}
      ms -> {:ok, ms}
    end
  end

  defp follow(pattern, guard, _, _) when not is_nil(guard) do
    throw(
      {:cannot_tell, "a clause takes #{Macro.to_string(pattern)} when #{Macro.to_string(guard)}"}
    )
  end

  defp follow({name, _, ctx}, nil, body, ast) when is_atom(name) and is_atom(ctx) do
    {_, found} =
      Macro.prewalk(body, [], fn
        {:case, _, [{^name, _, c}, [do: clauses]]} = n, acc when is_atom(c) ->
          {n, acc ++ [Enum.map(clauses, &case_clause/1)]}

        {{:., _, [module, fun]}, _, [{^name, _, c}]} = n, acc when is_atom(c) ->
          {n, if(own?(ast, module), do: acc ++ [clauses_of(ast, fun)], else: acc)}

        {fun, _, [{^name, _, c}]} = n, acc when is_atom(fun) and is_atom(c) ->
          {n, acc ++ [clauses_of(ast, fun)]}

        n, acc ->
          {n, acc}
      end)

    # A use that is not followed can choose a mode: a test for a word, a second argument.
    if uses(body, name) != length(found),
      do: throw({:cannot_tell, "a clause uses #{name} in a way that is not followed"})

    Enum.flat_map(found, fn clauses ->
      {:ok, ms} = collect(clauses, ast)
      ms
    end)
  end

  defp follow(pattern, _, _, _),
    do: throw({:cannot_tell, "a clause takes #{Macro.to_string(pattern)}"})

  defp uses(body, name) do
    {_, n} =
      Macro.prewalk(body, 0, fn
        {^name, _, ctx} = node, n when is_atom(ctx) -> {node, n + 1}
        node, n -> {node, n}
      end)

    n
  end

  defp expand(pattern, guard, body, ast) do
    words = guard_words(guard)

    pattern
    |> Enum.map(fn
      word when is_binary(word) ->
        [word]

      {name, _, ctx} when is_atom(name) and is_atom(ctx) ->
        words[name] || value(name, body, ast)

      other ->
        throw({:cannot_tell, "a mode holds #{Macro.to_string(other)}"})
    end)
    |> Enum.reduce([[]], fn alts, acc -> for a <- acc, w <- alts, do: a ++ [w] end)
    |> Enum.map(&Enum.join(&1, " "))
  end

  # A value may be anything, unless the body picks words out of it: those would be modes.
  defp value(name, body, ast) do
    {_, seen} = Macro.prewalk({:do, body}, [], &{&1, passed(&1, name, ast) ++ &2})

    if length(seen) != uses(body, name),
      do: throw({:cannot_tell, "a clause uses the value #{name} in a way that is not followed"})

    for {fun, at} <- seen,
        clause <- functions(ast, fun),
        picks?(clause, at),
        do: throw({:cannot_tell, "#{fun} holds the value #{name} against a written word"})

    ["<#{name}>"]
  end

  # The uses of a value that do not look at what it is, one entry each: the
  # function of the script it is handed to and its place there, or nil.
  defp passed({key, v}, name, _) when key in [:do, :else], do: said(v, name)
  defp passed({{:., _, [Kernel, :to_string]}, _, [v]}, name, _), do: said(v, name)

  defp passed({{:., _, [{:__aliases__, _, [:String]}, :to_integer]}, _, [v]}, name, _),
    do: said(v, name)

  defp passed({fun, _, args}, name, ast) when is_atom(fun) and is_list(args) do
    for {arg, at} <- Enum.with_index(args),
        v <- in_tuple(arg),
        var?(v, name),
        functions(ast, fun) != [],
        do: {fun, at}
  end

  defp passed(_, _, _), do: []

  defp said(v, name), do: if(var?(v, name), do: [{nil, 0}], else: [])

  defp var?({name, _, ctx}, name) when is_atom(ctx), do: true
  defp var?(_, _), do: false

  defp in_tuple({:{}, _, parts}), do: parts
  defp in_tuple({a, b}), do: [a, b]
  defp in_tuple(arg), do: [arg]

  # The clauses of the script's own function `fun`, of any arity.
  defp functions(ast, fun) do
    {_, found} =
      Macro.prewalk(ast, [], fn
        {d, _, [{:when, _, [{^fun, _, ps}, guard]}, body]} = n, acc
        when d in [:def, :defp] and is_list(ps) ->
          {n, [{ps, guard, body} | acc]}

        {d, _, [{^fun, _, ps}, body]} = n, acc when d in [:def, :defp] and is_list(ps) ->
          {n, [{ps, nil, body} | acc]}

        n, acc ->
          {n, acc}
      end)

    found
  end

  defp picks?({params, guard, body}, at) do
    param = Enum.at(params, at)

    word?(param) or word?(guard) or
      Enum.any?(names(param), &held_against_word?(body, &1))
  end

  @comparisons [:==, :===, :!=, :!==, :in]

  defp held_against_word?(body, name) do
    any_node?(body, fn
      {op, _, [a, b]} when op in @comparisons ->
        (uses(a, name) > 0 and word?(b)) or (uses(b, name) > 0 and word?(a))

      {:case, _, [subject, [do: clauses]]} ->
        uses(subject, name) > 0 and Enum.any?(clauses, fn {:->, _, [head, _]} -> word?(head) end)

      _ ->
        false
    end)
  end

  defp names(pattern) do
    {_, found} =
      Macro.prewalk(pattern, [], fn
        {name, _, ctx} = n, acc when is_atom(name) and is_atom(ctx) -> {n, [name | acc]}
        n, acc -> {n, acc}
      end)

    found
  end

  defp word?(ast), do: any_node?(ast, &is_binary/1)

  defp any_node?(ast, test) do
    {_, found} = Macro.prewalk(ast, false, &{&1, &2 or test.(&1)})
    found
  end

  defp guard_words(nil), do: %{}

  defp guard_words({:in, _, [{name, _, ctx}, {:sigil_w, _, [{:<<>>, _, [text]}, []]}]})
       when is_atom(name) and is_atom(ctx),
       do: %{name => String.split(text)}

  defp guard_words(other), do: throw({:cannot_tell, "a guard is #{Macro.to_string(other)}"})

  # --- the list against the directory ------------------------------------------

  @doc """
  What is wrong with the list, as lines; `[]` when it is complete. `files` are the file
  names in the controls directory and `read` returns a file's source.
  """
  @spec inventory_defects(map(), [String.t()], (String.t() -> String.t())) :: [String.t()]
  def inventory_defects(list, files, read) do
    scripts = Enum.map(list["scripts"], & &1["script"])
    others = Enum.map(list["other_files"], & &1["file"])
    named = scripts ++ others

    for(f <- named -- Enum.uniq(named), do: "#{f}: listed twice") ++
      for(f <- files -- named, do: "#{f}: in #{@controls_dir}/ and not in the list") ++
      for(f <- Enum.uniq(named) -- files, do: "#{f}: listed, and not in #{@controls_dir}/") ++
      for(
        o <- list["other_files"],
        blank?(o["what"]),
        do: "#{o["file"]}: does not say what it is"
      ) ++
      Enum.flat_map(list["scripts"], fn s ->
        if s["script"] in files, do: script_defects(s, read.(s["script"])), else: []
      end) ++ known_red_defects(list)
  end

  defp script_defects(entry, source) do
    name = entry["script"]
    excluded = entry["excluded"] || []
    ids = Enum.map(entry["runs"], & &1["args"])
    listed = Enum.map(entry["runs"], &mode_of/1) ++ Enum.map(excluded, & &1["mode"])

    mode_defects =
      case modes(source) do
        {:ok, accepted} ->
          for(m <- accepted -- listed, do: "#{name}: mode #{inspect(m)} is not in the list") ++
            for(
              m <- Enum.uniq(listed) -- accepted,
              do: "#{name}: mode #{inspect(m)} is listed, and the script does not accept it"
            )

        {:error, why} ->
          ["#{name}: cannot tell which modes it accepts (#{why})"]
      end

    mode_defects ++
      for(a <- ids -- Enum.uniq(ids), do: "#{name}: #{inspect(a)} is listed twice") ++
      for(
        e <- excluded,
        blank?(e["why"]),
        do: "#{name}: #{inspect(e["mode"])} is excluded, no reason"
      ) ++
      for(r <- entry["runs"], d <- run_defects(r, source), do: "#{name} #{r["args"]}: #{d}")
  end

  defp run_defects(run, source) do
    closing =
      case Regex.compile(run["closing"] || "", "m") do
        {:ok, _} -> if blank?(run["closing"]), do: ["has no closing line"], else: []
        {:error, _} -> ["its closing line is not a regular expression"]
      end

    if source =~ @starts_server and not is_integer(run["port"]),
      do: closing ++ ["starts the conformance server and names no port"],
      else: closing
  end

  # A known red needs a ticket that owns it, a run it is about, a failure to match, and a
  # mask: without one nothing runs the script again to show what else fails in it.
  defp known_red_defects(list) do
    runs = for s <- list["scripts"], r <- s["runs"], do: {s["script"], r["args"]}

    for k <- list["known_red"],
        {bad?, why} <- [
          {not String.match?(k["owner"] || "", ~r/\AMES-\d+\z/), "names no owning ticket"},
          {k["modes"] in [nil, []], "names no mode"},
          {Enum.any?(k["modes"] || [], &({k["script"], &1["args"]} not in runs)),
           "names a mode the list does not run"},
          {Enum.any?(k["modes"] || [], &(&1["signature"] in [nil, []] or &1["exit"] in [nil, 0])),
           "has a mode with no failure to match"},
          {not masked?(k), "has no mask, or no members to mask"}
        ],
        bad?,
        do: "known red #{k["script"]}: #{why}"
  end

  defp masked?(k) do
    is_map(k["mask"]) and k["members"] not in [nil, []] and
      Enum.all?(~w(file rows key), &(not blank?(k["mask"][&1])))
  end

  # `args` is what is run; `mode` is the form the code accepts, when that differs.
  defp mode_of(run), do: run["mode"] || run["args"]

  defp blank?(s), do: String.trim(s || "") == ""

  # --- the runs ----------------------------------------------------------------

  @doc """
  The runs the list asks for, longest first, so side-by-side lanes finish together. A run
  the list cannot start yet carries `:blocked`, the reason. Each known red adds its
  script's runs again with the recorded members masked, to show what else fails in it. A run
  that changes the masked file itself is not shown that way (MES-245).
  """
  @spec runs(map()) :: [run()]
  def runs(list) do
    audited = get_in(list, ["swap_audit", "last_audited_commit"])

    red =
      for k <- list["known_red"],
          m <- k["modes"],
          into: %{},
          do: {{k["script"], m["args"]}, {k, m}}

    plain =
      for s <- list["scripts"], r <- s["runs"] do
        run = to_run(s["script"], r, audited)

        case red[{s["script"], r["args"]}] do
          nil -> run
          {k, m} -> %{run | known_red: known_red(k, m)}
        end
      end

    masked =
      for k <- list["known_red"], k["mask"], r <- plain, r.script == k["script"] do
        %{
          r
          | id: r.id <> " [masked]",
            known_red: nil,
            mask: Map.put(k["mask"], "members", k["members"])
        }
      end

    Enum.sort_by(plain ++ masked, &{-&1.seconds, &1.id})
  end

  @doc """
  The next run for a free lane, from the runs still waiting and the ports in use. Two runs
  that name the same port do not overlap: the second would measure the first's server.
  """
  @spec take({[run()], [pos_integer()]}) :: {run() | :wait | :done, {[run()], [pos_integer()]}}
  def take({[], ports}), do: {:done, {[], ports}}

  def take({runs, ports}) do
    case Enum.find(runs, &(&1.port not in ports)) do
      nil -> {:wait, {runs, ports}}
      %{port: nil} = run -> {run, {List.delete(runs, run), ports}}
      run -> {run, {List.delete(runs, run), [run.port | ports]}}
    end
  end

  defp to_run(script, r, audited) do
    blocked =
      if r["args"] =~ "{last_audited_commit}" and not is_binary(audited),
        do:
          "no audited commit is recorded: swap_audit.last_audited_commit in #{@list_path} is null"

    args = String.replace(r["args"], "{last_audited_commit}", audited || "{last_audited_commit}")

    %{
      id: String.trim("#{Path.rootname(script)} #{args}"),
      script: script,
      args: String.split(args),
      env: r["env"] || %{},
      exit: r["exit"] || 0,
      closing: Regex.compile!(r["closing"], "m"),
      seconds: r["seconds"] || 60,
      quiet: r["quiet"] || false,
      port: r["port"],
      limit: r["limit"],
      agree: r["agree"],
      prints_fail: r["prints_fail"] || false,
      blocked: blocked,
      known_red: nil,
      mask: nil
    }
  end

  defp known_red(k, m) do
    signature =
      for s <- m["signature"] do
        expect = if s["expect"] == "members", do: k["members"], else: s["expect"]
        %{collect: Regex.compile!(s["collect"], "m"), expect: Enum.sort(expect)}
      end

    %{owner: k["owner"], exit: m["exit"], signature: signature}
  end

  # --- one run's class ---------------------------------------------------------

  @doc """
  The class of a finished run and the reason, from its exit status and its output. `status`
  is the shell's: 124 is the runner's own time limit, above 128 is a signal.
  """
  @spec classify(run(), {non_neg_integer() | nil, String.t()}) :: {class(), String.t()}
  def classify(_run, {nil, _}), do: {:not_run, "its exit status was never reported"}
  def classify(_run, {124, _}), do: {:not_run, "stopped at its time limit"}

  def classify(_run, {status, _}) when status > 128,
    do: {:not_run, "killed by signal #{status - 128}"}

  def classify(run, {status, output}) do
    closed? = Regex.match?(run.closing, output)

    cond do
      not closed? and output =~ @sigterm -> {:not_run, "stopped by SIGTERM (exit #{status})"}
      run.known_red -> known(run.known_red, status, output)
      status != run.exit -> {:fail, "exit #{status}, expected #{run.exit}"}
      not closed? -> {:fail, unclosed(run, status)}
      status == 0 -> passed(run, output)
      true -> {:expected_nonzero, "exit #{status}, as listed"}
    end
  end

  defp unclosed(run, status),
    do: "exit #{status} without its closing line #{inspect(run.closing.source)}"

  defp passed(%{prints_fail: true}, _), do: {:pass, ""}

  defp passed(_, output) do
    case Regex.run(@failed_line, output) do
      nil -> {:pass, ""}
      [line] -> {:fail, "exit 0 after printing #{inspect(line)}"}
    end
  end

  defp known(red, 0, _),
    do: {:fail, "a known red (#{red.owner}) that no longer fails: remove its entry"}

  defp known(red, status, output) do
    wrong =
      for s <- red.signature,
          got =
            s.collect
            |> Regex.scan(output, capture: :all_but_first)
            |> List.flatten()
            |> Enum.sort(),
          got != s.expect,
          do: difference(s, got)

    cond do
      status != red.exit ->
        {:fail,
         "a known red (#{red.owner}) that fails differently: exit #{status}, recorded #{red.exit}"}

      wrong != [] ->
        {:fail, "a known red (#{red.owner}) that fails differently: #{Enum.join(wrong, "; ")}"}

      true ->
        {:known_red, "#{red.owner}: the recorded exit status and lines"}
    end
  end

  defp difference(s, got) do
    "#{inspect(s.collect.source)} new #{few(got -- s.expect)}, gone #{few(s.expect -- got)}"
  end

  defp few(items) when length(items) <= 5, do: inspect(items, printable_limit: 400)
  defp few(items), do: "#{length(items)}, first " <> few(Enum.take(items, 3))

  @doc "What a run's closing line carries for the runs it must agree with, or nil."
  def carried(%{agree: nil}, _), do: nil

  def carried(run, output) do
    case Regex.run(run.closing, output) do
      [_, value | _] -> value
      _ -> nil
    end
  end

  @doc """
  Fails every run of a group whose members passed but carried different values. A check
  split into parts proves each part alone; this is what joins them.
  """
  def join(results) do
    split =
      results
      |> Enum.filter(&(&1.agree && &1.class == :pass))
      |> Enum.group_by(& &1.agree, & &1.carried)
      |> Enum.filter(fn {_, values} -> length(Enum.uniq(values)) > 1 or nil in values end)
      |> Map.new()

    Enum.map(results, fn r ->
      if r.class == :pass and Map.has_key?(split, r.agree),
        do: %{
          r
          | class: :fail,
            why: "the parts of #{r.agree} disagree: this one carried #{inspect(r.carried)}"
        },
        else: r
    end)
  end

  @doc "0: nothing failed and nothing was left unrun. 1: something failed. 3: only unrun."
  @spec exit_status([%{class: class()}]) :: 0 | 1 | 3
  def exit_status(results) do
    classes = MapSet.new(results, & &1.class)

    cond do
      :fail in classes -> 1
      :not_run in classes or MapSet.size(classes) == 0 -> 3
      true -> 0
    end
  end
end
