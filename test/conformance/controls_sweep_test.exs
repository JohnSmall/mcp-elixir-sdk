defmodule MCP.Conformance.ControlsSweepTest do
  @moduledoc """
  `MCP.Conformance.ControlsSweep` (MES-259), decision by decision, and the committed list
  against the committed scripts.

  The first test is the one that matters between sprints: a control script that is added
  without being listed is red here, on its own ticket, and so is a mode that `modes/1` reads
  from the code, or a script it says it cannot read. It runs no control. The runs, the kills
  and the worktrees are shown by `conformance/controls/controls_sweep_controls.exs`.
  """

  use ExUnit.Case, async: true

  alias MCP.Conformance.ControlsSweep, as: S

  @dir "conformance/controls"

  defp run(overrides \\ %{}) do
    Map.merge(
      %{
        id: "x_controls a",
        script: "x_controls.exs",
        args: ["a"],
        exit: 0,
        closing: ~r/^(\d+)\/\1 hold$/m,
        agree: nil,
        prints_fail: false,
        known_red: nil
      },
      overrides
    )
  end

  defp list(overrides \\ %{}) do
    Map.merge(
      %{
        "swap_audit" => %{"last_audited_commit" => nil},
        "scripts" => [
          %{
            "script" => "x_controls.exs",
            "runs" => [
              %{"args" => "a", "closing" => "^done$"},
              %{"args" => "b", "closing" => "^done$"}
            ],
            "excluded" => [%{"mode" => "all", "why" => "runs a and b"}]
          }
        ],
        "other_files" => [%{"file" => "x_fixture.exs", "what" => "a fixture"}],
        "known_red" => []
      },
      overrides
    )
  end

  @source """
  defmodule X do
    def run(["a"]), do: :ok
    def run(["b"]), do: :ok
    def run(["all"]), do: :ok
    def run(_), do: System.halt(2)
  end

  X.run(System.argv())
  """

  @files ["x_controls.exs", "x_fixture.exs"]
  defp defects(list, files \\ @files, source \\ @source),
    do: S.inventory_defects(list, files, fn _ -> source end)

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "the committed list names the files in the controls directory and the modes read from each script" do
    assert S.inventory_defects(S.read_list!(), File.ls!(@dir), &File.read!(Path.join(@dir, &1))) ==
             []
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a script or a mode missing from the list is a defect, and so is a listed one that does not exist" do
    assert defects(list()) == []

    assert ["new_controls.exs: in #{@dir}/ and not in the list"] ==
             defects(list(), @files ++ ["new_controls.exs"])

    assert ["x_fixture.exs: listed, and not in #{@dir}/"] == defects(list(), ["x_controls.exs"])

    assert [~s(x_controls.exs: mode "c" is not in the list)] ==
             defects(
               list(),
               @files,
               String.replace(@source, "def run(_)", ~s|def run(["c"]), do: :ok\n  def run(_)|)
             )

    assert [~s(x_controls.exs: mode "b" is listed, and the script does not accept it)] ==
             defects(list(), @files, String.replace(@source, ~s|def run(["b"]), do: :ok|, ""))
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "an entry with no closing line, no reason to be left out, or no owner is a defect" do
    [script] = list()["scripts"]
    edit = fn changes -> defects(list(%{"scripts" => [Map.merge(script, changes)]})) end

    assert ["x_controls.exs b: has no closing line"] ==
             edit.(%{"runs" => [hd(script["runs"]), %{"args" => "b", "closing" => " "}]})

    assert [~s(x_controls.exs: "all" is excluded, no reason)] ==
             edit.(%{"excluded" => [%{"mode" => "all"}]})

    gate = String.replace(@source, ~s|["a"]), do: :ok|, ~s|["a"]), do: "conformance.oc_gate"|)
    ported = for r <- script["runs"], do: Map.put(r, "port", 3001)
    unported = "starts the conformance server and names no port"

    assert ["x_controls.exs a: #{unported}", "x_controls.exs b: #{unported}"] ==
             defects(list(), @files, gate)

    assert [] ==
             defects(list(%{"scripts" => [%{script | "runs" => ported}]}), @files, gate)

    red = %{
      "script" => "x_controls.exs",
      "owner" => "MES-245",
      "members" => ["m1"],
      "mask" => %{"file" => "f.json", "rows" => "rows", "key" => "key"},
      "modes" => [
        %{"args" => "a", "exit" => 1, "signature" => [%{"collect" => "x", "expect" => []}]}
      ]
    }

    assert [] == defects(list(%{"known_red" => [red]}))

    for {changes, why} <- [
          {%{"owner" => "later"}, "names no owning ticket"},
          {%{"modes" => []}, "names no mode"},
          {%{"modes" => [%{hd(red["modes"]) | "args" => "z"}]},
           "names a mode the list does not run"},
          {%{"modes" => [%{hd(red["modes"]) | "exit" => 0}]},
           "has a mode with no failure to match"},
          {%{"mask" => nil}, "has no mask, or no members to mask"},
          {%{"mask" => Map.delete(red["mask"], "key")}, "has no mask, or no members to mask"},
          {%{"members" => []}, "has no mask, or no members to mask"}
        ] do
      assert ["known red x_controls.exs: #{why}"] ==
               defects(list(%{"known_red" => [Map.merge(red, changes)]}))
    end
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "two runs on one port never overlap, and neither holds up the runs beside it" do
    [a, b, c] = for {id, port} <- [a: 3001, b: 3001, c: nil], do: run(%{id: id, port: port})

    assert {^a, {[^b, ^c], [3001]} = state} = S.take({[a, b, c], []})
    assert {^c, {[^b], [3001]} = state} = S.take(state)
    assert {:wait, ^state} = S.take(state)
    assert {^b, {[], [3001]}} = S.take({[b], []})
    assert {:done, _} = S.take({[], [3001]})
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "modes are read through a word-list guard, a dispatcher, a case, a value and no argument at all" do
    module = fn body, last -> "defmodule X do\n#{body}\nend\n#{last}" end

    for {source, modes} <- [
          {module.(~s|def run([m]) when m in ~w(a b), do: m|, "X.run(System.argv())"),
           ["a", "b"]},
          {module.(
             ~s|def run(argv), do: go(argv)\ndefp go(["a"]), do: 1\ndefp go(_), do: 2|,
             "X.run(System.argv())"
           ), ["a"]},
          {module.(
             ~s|def main(v) do\ncase v do\n["a", n] -> n\n_ -> 0\nend\nend|,
             "X.main(System.argv())"
           ), ["a <n>"]},
          {module.(~s|def run([]), do: 1\ndef run(["b"]), do: 2|, "X.run(System.argv())"),
           ["", "b"]},
          {module.(
             ~s|def run(["b"]), do: 2|,
             ~s|case System.argv() do\n["a"] -> 1\nv -> X.run(v)\nend|
           ), ["a", "b"]},
          {"IO.puts(1)", [""]}
        ] do
      assert {:ok, modes} == S.modes(source)
    end
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a guard, a pattern, a missing function and a read this does not follow are errors" do
    module = fn body -> "defmodule X do\n#{body}\nend\nX.run(System.argv())" end

    for source <- [
          module.(~s|def run([m]) when is_binary(m), do: m|),
          module.(~s|def run(["a" \|\| rest]), do: rest|),
          module.(~s|def other(_), do: 1|),
          "argv = System.argv()\nIO.inspect(argv)"
        ] do
      assert {:error, _} = S.modes(source)
    end
  end

  # In each of these four the reader used to answer ["a"] and say nothing about "hidden".
  @listed ~s|def run(["a"]), do: 1|
  defp module(body, last \\ "X.run(System.argv())"),
    do: "defmodule X do\n#{@listed}\n#{body}\nend\n#{last}"

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "arguments read inside a function are an error, in four spellings" do
    assert {:ok, ["a"]} = S.modes(module(""))

    for read <- [
          "System.argv()",
          "apply(System, :argv, [])",
          "(&System.argv/0).()",
          ":init.get_plain_arguments()"
        ] do
      hidden = ~s|def go, do: #{read} == ["hidden"] && 2|
      assert {:error, why} = S.modes(module(hidden))
      assert why =~ "read in 2 places"
      assert {:error, why} = S.modes(module(hidden, "X.go()"))
      assert why =~ "read inside a module"
    end
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a second read of the arguments at the top level is an error, on either side of the first" do
    call = "X.run(System.argv())"
    second = ~s|case System.argv() do\n["hidden"] -> 2\n_ -> 0\nend|

    for last <- ["#{call}\n#{second}", "#{second}\n#{call}"] do
      assert {:error, why} = S.modes(module("", last))
      assert why =~ "read in 2 places"
    end
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a catch-all clause that tests the arguments for a word is an error" do
    for clause <- [
          ~s|def run(argv), do: if("hidden" in argv, do: 2)|,
          ~s|def run(argv), do: argv == ["hidden"] && 2|,
          ~s|def run(argv) when argv == ["hidden"], do: 2|,
          ~s|def run(argv), do: argv \|> hd() \|> go()|
        ] do
      assert {:error, why} = S.modes(module(clause))
      assert why =~ "argv"
    end
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a catch-all clause that hands the arguments to a helper of two arguments is an error" do
    helper = ~s|def go(["hidden"], _), do: 2|

    for call <- [
          "go(argv, 1)",
          "X.go(argv, 1)",
          "(go(argv, 1); other(argv))"
        ] do
      body = ~s|#{helper}\ndef other(_), do: 0\ndef run(argv), do: #{call}|
      assert {:error, why} = S.modes(module(body))
      assert why =~ "not followed"
    end
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a clause that tests a value it bound is an error, and gate 5 is red for the script" do
    for clause <- [
          ~s|def run([mode]) do\ncase mode do\n"b" -> 1\n"c" -> 2\nend\nend|,
          ~s|def run(["b", how]), do: if(how == "fast", do: 1, else: 2)|,
          ~s|def run([mode]), do: mode in ["b", "c"] && 1|,
          ~s|def run([mode]), do: Map.fetch!(%{"b" => 1, "c" => 2}, mode)|,
          ~s|def run([mode]), do: apply(X, String.to_atom(mode), [])|
        ] do
      assert {:error, why} = S.modes(module(clause))
      assert why =~ "uses the value"
    end

    # The words are in the function the value is handed to: its clauses, a guard, its body.
    for helper <- [
          ~s|def go("b"), do: 1\ndef go(_), do: 2|,
          ~s|def go(m) when m in ["b", "c"], do: m|,
          ~s|def go(m), do: if(m == "b", do: 1)|,
          ~s|def go(m) do\ncase m do\n"b" -> 1\n_ -> 2\nend\nend|
        ] do
      assert {:error, why} = S.modes(module("def run([mode]), do: go(mode)\n" <> helper))
      assert why =~ "against a written word"
    end

    source = module(~s|def run([mode]) do\ncase mode do\n"b" -> 1\n"c" -> 2\nend\nend|)
    listed = [%{"args" => "b", "mode" => "<mode>", "closing" => "^x$"}]
    scripts = [%{"script" => "x_controls.exs", "runs" => listed, "excluded" => []}]

    files = ["x_controls.exs", "x_fixture.exs"]

    assert [defect] =
             S.inventory_defects(list(%{"scripts" => scripts}), files, fn _ -> source end)

    assert defect =~ "x_controls.exs: cannot tell which modes it accepts"
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a value that is printed, made a number, returned or handed on unread is a mode's value" do
    for body <- [
          ~S|IO.puts("part #{n}")|,
          ~s|go(String.to_integer(n))\ndef go(k), do: k|,
          ~s|if(File.exists?("x"), do: n, else: 0)|,
          ~s|go({:since, n})\ndef go({:since, sha}), do: sha =~ ~r/a/\ndef go(nil), do: 0|,
          ~s|go(n)\ndef go(dir), do: File.read!(dir)|
        ] do
      assert {:ok, ["a", "part <n>"]} == S.modes(module(~s|def run(["part", n]), do: | <> body))
    end
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "arguments that go to a module the script does not define are an error" do
    for {body, last} <- [
          {"", "MCP.Other.run(System.argv())"},
          {"", ":other.run(System.argv())"},
          {"def run(argv), do: MCP.Other.run(argv)", "X.run(System.argv())"}
        ] do
      assert {:error, why} = S.modes(module(body, last))
      assert why =~ "not its own" or why =~ "not followed"
    end

    onward = "def run(argv), do: __MODULE__.go(argv)\ndef go([\"b\"]), do: 1"
    assert {:ok, ["a", "b"]} == S.modes(module(onward))
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's classes); no OC check covers it"
  test "a pass needs exit 0 and the closing line; a wrong exit, a missing line or a printed FAIL fails" do
    assert {:pass, _} = S.classify(run(), {0, "3/3 hold\n"})
    assert {:fail, why} = S.classify(run(), {0, "2/3 hold\n"})
    assert why =~ "without its closing line"
    assert {:fail, _} = S.classify(run(), {0, "usage: a|b\n"})
    assert {:fail, "exit 1, expected 0"} = S.classify(run(), {1, "3/3 hold\n"})

    assert {:pass, ""} ==
             S.classify(run(), {0, "  FAIL-CLOSED  no host -> unrecorded\n3/3 hold\n"})

    printed = "  FAIL  a case\n3/3 hold\n"
    assert {:fail, "exit 0 after printing" <> _} = S.classify(run(), {0, printed})
    assert {:pass, _} = S.classify(run(%{prints_fail: true}), {0, printed})

    listed = run(%{exit: 1, closing: ~r/^refused$/m})
    assert {:expected_nonzero, _} = S.classify(listed, {1, "refused\n"})
    assert {:fail, _} = S.classify(listed, {0, "refused\n"})
    assert {:fail, _} = S.classify(listed, {1, "** (RuntimeError)\n"})
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's classes); no OC check covers it"
  test "a run that was killed, stopped or timed out is not run, whatever it exited with" do
    assert {:not_run, "killed by signal 9"} = S.classify(run(), {137, "3/3 hold\n"})
    assert {:not_run, _} = S.classify(run(), {124, "3/3 hold\n"})
    assert {:not_run, _} = S.classify(run(), {nil, "3/3 hold\n"})

    stopped = "1/3\n19:00:00.000 [notice] SIGTERM received - shutting down\n"
    assert {:not_run, _} = S.classify(run(), {0, stopped})
    assert {:not_run, _} = S.classify(run(%{exit: 1}), {1, stopped})
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's classes); no OC check covers it"
  test "a known red is known only while it fails exactly as recorded" do
    red = %{
      owner: "MES-245",
      exit: 1,
      signature: [%{collect: ~r/^MISSING (.+)$/m, expect: ["m1", "m2"]}]
    }

    r = run(%{known_red: red})
    assert {:known_red, why} = S.classify(r, {1, "MISSING m2\nMISSING m1\n"})
    assert why =~ "MES-245"

    assert {:fail, more} = S.classify(r, {1, "MISSING m1\nMISSING m2\nMISSING m3\n"})
    assert more =~ "fails differently" and more =~ "m3"
    assert {:fail, fewer} = S.classify(r, {1, "MISSING m1\n"})
    assert fewer =~ "m2"
    assert {:fail, _} = S.classify(r, {2, "MISSING m1\nMISSING m2\n"})
    assert {:fail, passed} = S.classify(r, {0, "3/3 hold\n"})
    assert passed =~ "no longer fails"
    assert {:not_run, _} = S.classify(r, {143, "MISSING m1\nMISSING m2\n"})
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's classes); no OC check covers it"
  test "the parts of a split check fail together when they carry different values" do
    r = fn id, value -> %{id: id, agree: "g", class: :pass, carried: value, why: ""} end
    lone = %{id: "z", agree: nil, class: :pass, carried: nil, why: ""}

    assert [:pass, :pass, :pass] ==
             [r.("a", "1"), r.("b", "1"), lone] |> S.join() |> Enum.map(& &1.class)

    assert [:fail, :fail, :pass] ==
             [r.("a", "1"), r.("b", "2"), lone] |> S.join() |> Enum.map(& &1.class)

    assert [:fail, :fail, :pass] ==
             [r.("a", "1"), r.("b", nil), lone] |> S.join() |> Enum.map(& &1.class)
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's exit status); no OC check covers it"
  test "exit 0 needs no failure and nothing unrun; an empty sweep is not a clean one" do
    status = fn classes -> classes |> Enum.map(&%{class: &1}) |> S.exit_status() end

    assert 0 == status.([:pass, :expected_nonzero, :known_red])
    assert 1 == status.([:pass, :fail, :not_run])
    assert 3 == status.([:pass, :not_run])
    assert 3 == status.([])
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "with no audited commit recorded the swap-audit is blocked, never run as if it had one" do
    swap = %{"args" => "swap-audit since {last_audited_commit}", "closing" => "^PASS"}
    scripts = [%{"script" => "x_controls.exs", "runs" => [swap]}]

    assert [%{blocked: why}] = S.runs(list(%{"scripts" => scripts}))
    assert why =~ "no audited commit is recorded"

    sha = String.duplicate("a", 40)
    recorded = list(%{"scripts" => scripts, "swap_audit" => %{"last_audited_commit" => sha}})
    assert [%{blocked: nil, args: ["swap-audit", "since", ^sha]}] = S.runs(recorded)
  end

  @tag oc: :none
  @tag oc_reason: "repository tooling (the control sweep's list); no OC check covers it"
  test "a masked known red runs every mode of its script a second time, with nothing excused" do
    red = %{
      "script" => "x_controls.exs",
      "owner" => "MES-245",
      "members" => ["m1"],
      "mask" => %{"file" => "f.json", "rows" => "rows", "key" => "key"},
      "modes" => [
        %{"args" => "a", "exit" => 1, "signature" => [%{"collect" => "x", "expect" => "members"}]}
      ]
    }

    runs = Map.new(S.runs(list(%{"known_red" => [red]})), &{&1.id, &1})

    assert Map.keys(runs) ==
             ["x_controls a", "x_controls a [masked]", "x_controls b", "x_controls b [masked]"]

    assert runs["x_controls a"].known_red.signature |> hd() |> Map.fetch!(:expect) == ["m1"]
    assert runs["x_controls b"].known_red == nil
    assert runs["x_controls a [masked]"].known_red == nil
    assert runs["x_controls a [masked]"].mask["members"] == ["m1"]
  end
end
