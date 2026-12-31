defmodule MCP.Conformance.ETCCAttributionControlsTest do
  @moduledoc """
  Runs the mutation and guard cases of
  `conformance/controls/etcc_attribution_controls.exs` in gate 5 (MES-256, PO
  rulings of 2026-12-22 for the mutation cases and 2026-12-31 for the guards).

  From MES-229 to MES-246 the mutation mode was a broken control: a case's fixture
  anchor had left the prose, and no gate ran the script. The guard cases show
  `ETCCAttribution.build/1` refusing, and with its refusals taken out the rest of
  `test/conformance` stayed green. Here a case that does not behave as recorded is
  red on the ticket that causes it.

  The script runs itself, so only its module is evaluated here, from its own
  source, as `pinned_register_test.exs` does for `bucket_3_6_controls.exs`.
  """
  use ExUnit.Case, async: true

  @script "conformance/controls/etcc_attribution_controls.exs"

  setup_all do
    {:__block__, _, forms} = @script |> File.read!() |> Code.string_to_quoted!(file: @script)
    [module] = Enum.filter(forms, &match?({:defmodule, _, _}, &1))
    {{:module, control, _, _}, _} = Code.eval_quoted(module, [], file: @script)

    paths = MCP.Conformance.ETCCAttribution.paths()

    %{
      control: control,
      prose: File.read!(paths.prose),
      register: read(paths.register),
      enriched: read(paths.enriched)
    }
  end

  @tag oc: :none
  @tag oc_reason: "instrument unit (ET-CC attribution control cases, MES-256); no OC counterpart"
  test "the five mutation cases ran, and each behaved as recorded", c do
    results = c.control.mutation_cases(c.prose, c.register, c.enriched)

    # Written out, so that a case dropped from the script is red here.
    assert Enum.map(results, & &1.id) == ~w(P M1 M2 M3 M4)
    assert broken(results) == []
  end

  @tag oc: :none
  @tag oc_reason: "instrument unit (ET-CC attribution control cases, MES-256); no OC counterpart"
  test "a case whose anchor has left the prose is reported by name, and the others still run",
       c do
    # The same addresses in other bytes: the audit reads them alike, and the
    # anchors of M2 and M3 are gone.
    prose = String.replace(c.prose, "`:134,207,330,", "`:134, 207,330,")
    refute prose == c.prose

    results = c.control.mutation_cases(prose, c.register, c.enriched)

    assert Enum.map(results, & &1.id) == ~w(P M1 M2 M3 M4)
    assert [{"M2", m2}, {"M3", m3}] = broken(results)
    assert m2 =~ "is not in the prose"
    assert m3 =~ "is not in the prose"
  end

  @tag oc: :none
  @tag oc_reason: "instrument unit (ET-CC attribution control cases, MES-256); no OC counterpart"
  test "the sixteen guard cases ran, and each was refused in its own words", c do
    results = c.control.guard_cases()

    # Written out, so that a case dropped from the script is red here.
    assert Enum.map(results, & &1.id) == ~w(1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16)
    assert broken(results) == []
  end

  defp broken(results), do: for(r <- results, r.broken, do: {r.id, r.broken})

  defp read(path), do: path |> File.read!() |> Jason.decode!()
end
