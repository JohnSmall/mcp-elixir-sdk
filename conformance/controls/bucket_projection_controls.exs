# C2 (MES-98) — the controls on the bucket projections and their generator.
#
#     mix run conformance/controls/bucket_projection_controls.exs noop
#     mix run conformance/controls/bucket_projection_controls.exs movement
#     mix run conformance/controls/bucket_projection_controls.exs refusals
#     mix run conformance/controls/bucket_projection_controls.exs all
#     mix run conformance/controls/bucket_projection_controls.exs guard-mutation
#
# WHY THIS FILE EXISTS. C2's whole claim is that the ten views are PROJECTIONS
# of one matrix and not a second enumeration of it. That claim is unfalsifiable
# from the output alone: a hand-built view and a projected view of the same
# crosswalk are byte-identical. What distinguishes them is what happens when the
# MATRIX MOVES — so every mode below mutates the crosswalk and re-runs the real
# generator.
#
# THE DISCIPLINES
#
#   * A control never seen red is a claim (S8-3/S8-4). `noop` runs --check green
#     AND red, on a planted byte, a missing file and an extra file.
#   * Every movement asserts that EXACTLY ONE row moved, and that it moved to
#     the SPECIFIC correct view. Without the first clause a renderer that
#     reshuffled everything would pass (S9-18); without the second, any move
#     would do.
#   * Every refusal asserts the fragment the generator's own message carries.
#     "It raised" is not "the planted defect was caught" — six green `refused`
#     lines would pass on a generator that refused everything for one unrelated
#     reason.
#   * Every zero gets two controls: the unmutated build is the negative control
#     in the same run, and it is re-run AFTER the mutations as well as before.
#   * `guard-mutation` removes each guard in turn from `@guards` and re-runs the
#     input that guard catches, so each guard is shown ABLE to fail rather than
#     merely observed passing.
#
# NOTHING IS WRITTEN INTO THE REPO. Mutated crosswalks and projected output go
# to temp paths; the one mechanism mutation is an in-VM `Code.compile_string`
# restored in an `after`, so a seat death mid-run cannot leave the shared clone
# mutated (S8-14).

defmodule BucketProjectionControls do
  alias MCP.Conformance.BucketProjection

  @crosswalk "docs/conformance/crosswalk-2026-07-28.json"
  @bucket_zero "docs/conformance/bucket-0-2026-07-28.json"
  @committed "docs/conformance/buckets"
  @module_src "conformance/lib/mcp/conformance/bucket_projection.ex"

  @rev "2026-07-28"

  def run(["noop"]), do: noop()
  def run(["movement"]), do: movement()
  def run(["refusals"]), do: refusals()
  def run(["guard-mutation"]), do: guard_mutation()
  def run(["population"]), do: population()

  def run(["all"]) do
    noop()
    movement()
    refusals()
    population()
    guard_mutation()
    IO.puts("\n== ALL FIVE MODES GREEN ==\n")
  end

  def run(_) do
    IO.puts("usage: noop | movement | refusals | population | guard-mutation | all")
    System.halt(2)
  end

  # === noop — AC3, and it runs FIRST =======================================
  #
  # A byte-comparable regeneration is what makes every later diff mean
  # something. It is also the check most likely to be quietly vacuous, so it is
  # shown red three ways: a planted byte, a deleted file and an added one.

  defp noop do
    header("NO-OP — byte-comparable regeneration, green and then RED three ways (AC3)")

    {out, status} = os_check(@committed)
    IO.puts("  POSITIVE  --check against #{@committed}: exit #{status}")
    IO.puts("            #{first_line(out)}")
    verdict("the committed views regenerate byte-identically, at the OS exit status", status == 0)
    halt_unless(status == 0)

    scratch = copy_committed()

    try do
      planted = Path.join(scratch, "bucket-5a-#{@rev}.json")
      File.write!(planted, File.read!(planted) <> "\n")

      red("a planted byte in bucket-5a", scratch, [
        "differ from a fresh projection (1)",
        "bucket-5a"
      ])

      File.write!(planted, String.trim_trailing(File.read!(planted)) <> "\n")
      verdict("restored — the planted byte is gone", elem(os_check(scratch), 1) == 0)

      File.rm!(Path.join(scratch, "bucket-6-#{@rev}.json"))
      red("a DELETED view", scratch, ["expected and absent (1)", "bucket-6"])

      File.write!(Path.join(scratch, "bucket-7-#{@rev}.json"), "{}\n")
      red("an EXTRA view nobody projected", scratch, ["present and not expected (1)", "bucket-7"])
    after
      File.rm_rf!(scratch)
    end

    {_, status2} = os_check(@committed)
    verdict("RESTORED — --check is green again against the committed directory", status2 == 0)
    halt_unless(status2 == 0)
  end

  defp red(label, dir, expected) do
    {out, status} = os_check(dir)

    IO.puts("  RED       #{label}: exit #{status}")

    case Enum.reject(expected, &String.contains?(out, &1)) do
      [] when status == 1 ->
        IO.puts(
          "            #{String.trim(Enum.find(String.split(out, "\n"), "", &String.contains?(&1, hd(expected))))}"
        )

      missing ->
        IO.puts("            FAILED — exit #{status}, message missing #{inspect(missing)}")
        IO.puts(out)
        System.halt(1)
    end
  end

  defp copy_committed do
    dir = tmp_dir("noop")
    File.mkdir_p!(dir)
    File.cp_r!(@committed, dir)
    dir
  end

  # === movement — AC1 ======================================================
  #
  # The projection is a function of the matrix. Move a row in the crosswalk and
  # the row moves in the views — to the specific view its stored fields send it
  # to, and nothing else moves with it.

  defp movement do
    header("MOVEMENT — mutate the CROSSWALK, and the projection follows it (AC1)")

    doc = read(@crosswalk)
    base = placements(doc)

    # The expected row total is DERIVED from the crosswalk and A5's artefact, not
    # written down here: a hard-coded figure in a positive control is a figure
    # nothing re-derives (S9-11), and it would go stale the moment C1b lands.
    expect = expected_rows(doc)

    IO.puts("  POSITIVE  the unmutated crosswalk projects #{map_size(base)} rows across 12 views")
    IO.puts("            #{summary(base)}")

    verdict(
      "the baseline places every row of all five universes, claims included since MES-110 " <>
        "(#{expect} derived from the inputs)",
      map_size(base) == expect
    )

    halt_unless(map_size(base) == expect)

    five = index_of(doc, &(&1["bucket"] == "5"))
    four_a = index_of(doc, &(&1["bucket"] == "4a"))

    moved(
      "M1  a bucket-5 cell's oc_key[0]: client -> server",
      base,
      put_in(doc, ["cells", Access.at(five), "oc_key", Access.at(0)], "server"),
      [{key_at(doc, five), "5b", "5a"}],
      "The leg refinement is the half most at risk of being re-derived: 5a/5b are not in " <>
        "the ratified bucket function at all. Here the split follows a STORED field."
    )

    m2 = put_in(doc, ["cells", Access.at(five), "bucket"], "3")

    moved(
      "M2  a bucket-5 cell's stored bucket: \"5\" -> \"3\"",
      base,
      m2,
      [{key_at(doc, five), "5b", "3"}],
      "AC4's real content: bucket 3 renders empty because the DATA is empty, not because " <>
        "the renderer hard-codes it. Under this mutation it renders one row and its " <>
        "emptiness_reason disappears."
    )

    empties = emptiness_codes(m2)
    IO.puts("            bucket 3 emptiness_reason after M2: #{inspect(empties["3"])}")
    verdict("bucket 3 stops declaring itself empty", empties["3"] == nil)
    halt_unless(empties["3"] == nil)

    moved(
      "M3  a 4a cell's shape: contradicting -> partial, stored bucket LEFT at \"4a\"",
      base,
      put_in(doc, ["cells", Access.at(four_a), "shape"], "partial"),
      [],
      "A DEFERENCE control, and the ruling is deliberate. `bucket = f(verdicts, shape)` " <>
        "would send this row to 4b; C2 renders it on the STORED bucket and it does not " <>
        "move. Detecting the disagreement would mean a second copy of MatchKey.bucket/1 " <>
        "here — the two-records-that-can-disagree drift the single matrix exists to " <>
        "remove. Matrix consistency is C1's reconcile! and C3's guards."
    )

    m4(doc, base)
    m5(doc, base)

    after_base = placements(doc)
    verdict("RESTORED — the unmutated crosswalk projects the baseline again", after_base == base)
    halt_unless(after_base == base)
  end

  # M4 — give a bucket-1 member an edge. The coherent form of the mutation: a
  # member that acquires an edge is no longer declared unmatched, so its
  # declared_unmatched record goes too. Leaving it would be a crosswalk that
  # contradicts itself, which the member-partition guard refuses (and `refusals`
  # shows it doing).
  defp m4(doc, base) do
    member = doc["buckets"]["bucket_1"]["members"] |> Enum.sort() |> hd()
    template = Enum.find(doc["cells"], &(&1["bucket"] == "5"))

    cell =
      template
      |> put_in(["member", "register_key"], member)
      |> put_in(["claim"], template["claim"] <> " (M4)")

    mutated =
      doc
      |> update_in(["cells"], &(&1 ++ [cell]))
      |> update_in(["declared_unmatched"], fn rows ->
        Enum.reject(rows, &(&1["member"]["register_key"] == member))
      end)

    after_ = placements(mutated)
    {moved, added, removed} = diff(base, after_)

    show("M4  a bucket-1 member acquires an edge (and its declared_unmatched record goes)")
    print_diff(moved, added, removed)

    ok =
      moved == [] and
        added == [{[member, cell["claim"], cell["tag"]], "5b"}] and
        removed == [{member, "1"}]

    verdict("bucket 1 loses exactly that member, and exactly one new edge lands in 5b", ok)
    halt_unless(ok)

    # DERIVED from the mutated document, not written down: a hard-coded
    # `1(4) + members_with_edges(17)` was right for C1a's 21 members and went
    # stale the moment MES-104 took the population to 48. A control that has to
    # be re-typed when the population grows is one that will be re-typed wrong.
    eq = equations(mutated)
    members = length(mutated["population"]["members"])
    unmatched = length(mutated["declared_unmatched"])

    edged =
      mutated["cells"]
      |> Enum.map(&get_in(&1, ["member", "register_key"]))
      |> Enum.uniq()
      |> length()

    expected = "#{members} = 1(#{unmatched}) + members_with_edges(#{edged})"

    IO.puts("            #{eq["declared_members"]}")
    holds = String.contains?(eq["declared_members"], expected)
    verdict("the member equation re-balances at #{expected}", holds)
    halt_unless(holds)
  end

  # M5 — the check-side leg split, which M1 does not reach. Drop every edge of
  # one CLIENT check and it must enter 2b, not 2a.
  defp m5(doc, base) do
    tag = sole_edge_check(doc)
    dropped = Enum.find(doc["cells"], &(&1["tag"] == tag))

    # The crosswalk's OWN bucket 2 has to move with the cells, because MES-104's
    # check partition pins the projected bucket 2 against the stored one. A
    # mutation that dropped the edge and left the stored block alone would be
    # testing the pin rather than the movement — and it fires, which is the pin
    # working.
    mutated =
      doc
      |> update_in(["cells"], fn cs -> Enum.reject(cs, &(&1["tag"] == tag)) end)
      |> update_in(["buckets", "bucket_2", "checks"], &Enum.sort([tag | &1]))

    after_ = placements(mutated)
    {moved, added, removed} = diff(base, after_)

    show("M5  every edge of one CLIENT check dropped: #{short(tag)}")
    print_diff(moved, added, removed)

    ok =
      moved == [] and added == [{tag, "2b"}] and
        removed == [{edge_key(dropped), "5b"}]

    verdict("the check enters 2b and NOT 2a, and only its own edge leaves", ok)
    halt_unless(ok)

    # THE LEG SPLIT, which is what 2a and 2b ARE. The old assertion here read
    # "2a still declares itself empty; 2b no longer does" — true only while the
    # server leg was unadjudicated. MES-105 (C1c-i) put 16 server checks in 2a,
    # so 2a stopped being empty and a correct mutation started failing a
    # statement about the world rather than about the projector.
    #
    # What the mutation actually demonstrates survives that: a CLIENT check
    # losing its edges lands in 2b, 2a is untouched, and the two views are split
    # by LEG and not by which one happens to be populated. Asserted over the
    # membership of both, so it holds at every size including zero.
    legs = fn id, doc -> Enum.map(view_checks(id, doc), &(&1 |> String.split("/") |> hd())) end

    a2 = legs.("2a", mutated)
    b2 = legs.("2b", mutated)

    IO.puts("            2a: #{length(a2)} checks   2b: #{length(b2)} checks")

    split =
      Enum.all?(a2, &(&1 == "oc:server")) and Enum.all?(b2, &(&1 == "oc:client")) and
        view_checks("2a", mutated) == view_checks("2a", doc) and
        tag in view_checks("2b", mutated)

    verdict(
      "2a holds only server checks and 2b only client ones; 2a is UNCHANGED by a client " <>
        "mutation and 2b has gained exactly this check",
      split
    )

    halt_unless(split)
  end

  # The checks one bucket-2 view holds, rendered from a crosswalk document.
  defp view_checks(id, doc) do
    dir = project_to(doc)

    try do
      Path.join(dir, "bucket-#{id}-#{@rev}.json")
      |> File.read!()
      |> Jason.decode!()
      |> Map.get("rows", [])
      |> Enum.map(& &1["tag"])
      |> Enum.sort()
    after
      File.rm_rf!(dir)
    end
  end

  defp moved(label, base, mutated, expected, why) do
    after_ = placements(mutated)
    {moved, added, removed} = diff(base, after_)

    show(label)
    print_diff(moved, added, removed)

    ok = moved == expected and added == [] and removed == []
    verdict("exactly #{length(expected)} row(s) moved, to the specific expected view", ok)
    IO.puts("            #{indent(why)}")
    halt_unless(ok)
  end

  defp print_diff(moved, added, removed) do
    for {k, from, to} <- moved, do: IO.puts("            MOVED    #{from} -> #{to}   #{short(k)}")
    for {k, v} <- added, do: IO.puts("            ADDED    -> #{v}   #{short(k)}")
    for {k, v} <- removed, do: IO.puts("            REMOVED  #{v} ->   #{short(k)}")

    if moved == [] and added == [] and removed == [],
      do: IO.puts("            (no row moved, was added or was removed)")
  end

  defp diff(base, after_) do
    shared = base |> Map.keys() |> Enum.filter(&Map.has_key?(after_, &1))

    moved =
      shared
      |> Enum.filter(&(Map.fetch!(base, &1) != Map.fetch!(after_, &1)))
      |> Enum.map(&{&1, Map.fetch!(base, &1), Map.fetch!(after_, &1)})
      |> Enum.sort()

    added =
      after_ |> Map.drop(Map.keys(base)) |> Enum.sort()

    removed = base |> Map.drop(Map.keys(after_)) |> Enum.sort()

    {moved, added, removed}
  end

  # === refusals ============================================================

  defp refusals do
    header("REFUSALS — every guard, planted and shown to refuse, naming its own guard")

    doc = read(@crosswalk)

    positive("the unmutated crosswalk projects cleanly")

    cases = refusal_cases(doc)
    Enum.each(cases, fn {label, expected, mutated} -> refuses(label, expected, mutated) end)

    IO.puts("""

      #{length(cases)} refusals, each on the cheapest input that could carry that lie, against
      ONE unmutated positive control in the same run. Each asserts the fragment the
      generator's own message carries — #{length(cases)} green `refused` lines would otherwise pass on a
      generator that refused everything for one unrelated reason (S9-18).
    """)

    positive("RESTORED — the unmutated crosswalk still projects cleanly")
    matcher_control()
  end

  defp refusal_cases(doc) do
    five = index_of(doc, &(&1["bucket"] == "5"))

    [
      {"vacuum          an EMPTY matrix: no cells, every declared member unmatched",
       ["[vacuum]", "VACUUM — the crosswalk carries no cells"], empty_matrix(doc)},
      {"leg             a cell's oc_key[0] is `gateway`",
       ["[leg]", "LEG GUARD", "1 cells and 0 declared checks"],
       put_in(doc, ["cells", Access.at(five), "oc_key", Access.at(0)], "gateway")},
      # `population["checks"]` is the checks the cells ADDRESS; MES-104 made the
      # leg guard's subject the DECLARED ones, which is the set 2a/2b split. A
      # retag of the addressed list no longer reaches the guard — correctly, it
      # is not the set being split — so the mutation moves to the declared one,
      # and the stored bucket 2 with it, since the retagged check has no edge.
      {"leg             a DECLARED CHECK's token carries an unknown leg",
       ["[leg]", "LEG GUARD", "0 cells and 1 declared checks"],
       doc
       |> update_in(["population", "declared_checks"], fn [c | rest] -> [retag(c) | rest] end)
       |> update_in(["buckets", "bucket_2", "checks"], fn cs ->
         [retag(hd(doc["population"]["declared_checks"])) | cs]
       end)},
      {"edge_partition  a cell's stored bucket is `7` — a view nobody renders",
       ["[edge_partition]", "EDGE PARTITION", "cells that reach no view (1)"],
       put_in(doc, ["cells", Access.at(five), "bucket"], "7")},
      {"member_partition a cell names a member outside the declared population",
       ["[member_partition]", "MEMBER PARTITION", "outside the declared population (1)"],
       put_in(
         doc,
         ["cells", Access.at(five), "member", "register_key"],
         "MCP.NotDeclaredTest/test x"
       )},
      {"member_partition a declared_unmatched record dropped — bucket 1 without a record",
       ["[member_partition]", "MEMBER PARTITION", "no declared_unmatched record (1)"],
       update_in(doc["declared_unmatched"], &tl/1)},
      # MES-104 re-cut the check partition: a cell tagging an undeclared check
      # is now a NAMED state (addressed, not declared), so it no longer breaks
      # it. What the guard pins is the crosswalk's OWN stored bucket 2 against
      # the one the views project — two independently produced statements.
      {"check_partition  the stored bucket 2 disagrees with the projected one",
       [
         "[check_partition]",
         "CHECK PARTITION",
         "in 2a or 2b, not in the crosswalk's bucket 2 (1)"
       ], update_in(doc, ["buckets", "bucket_2", "checks"], &tl/1)},
      {"check_partition  the stored bucket 2 names a check that reaches no view",
       ["[check_partition]", "CHECK PARTITION", "in the crosswalk's bucket 2, in no view (1)"],
       update_in(doc, ["buckets", "bucket_2", "checks"], &["oc:client/s/c/Absent" | &1])},
      # MES-110 (rule B). One claim-level record moved onto a bucket-1 member —
      # a member with NO edge. Every other partition still holds (claims are in
      # no equation), so this guard is the only one that can see it.
      {"claim_unmatched a claim-level record on a member with no edge",
       ["[claim_unmatched]", "CLAIM-UNMATCHED", "1 claim-level unmatched records"],
       update_in(
         doc,
         ["claim_level_unmatched", "rows", Access.at(0), "member"],
         fn _ -> hd(doc["declared_unmatched"])["member"] end
       )},
      # CR-1 on MES-104. Both limbs the crosswalk can move; P3 and P4 are
      # module-level and are the `population` mode below.
      {"population_statement the crosswalk states nothing about what lies outside it",
       [
         "[population_statement]",
         "POPULATION STATEMENT",
         "population.outside_the_population.et_cc_members",
         "0 members and 0 checks are not_yet_adjudicated"
       ], update_in(doc, ["population"], &Map.delete(&1, "outside_the_population"))},
      {"population_statement a stated member_count its own member list contradicts",
       [
         "[population_statement]",
         "POPULATION STATEMENT",
         # DERIVED, not written. This was the literal pair (21, 48) until MES-108
         # moved the population to 68 — and a stale literal here does not make the
         # guard wrong, it makes the CONTROL stop attesting the guard, which is
         # worse because it stays green-shaped while proving nothing. `21` is kept
         # as the planted wrong value (any value the list contradicts will do);
         # what must track the tree is the figure the message reports back.
         "population.member_count: states 21, the list holds #{length(doc["population"]["members"])}"
       ], put_in(doc, ["population", "member_count"], 21)},
      {"(reused)        an EMPTY declared population — C1's own refusal-without-a-universe",
       [":empty_population"], put_in(doc, ["population", "members"], [])}
    ]
  end

  # A crosswalk with no edges satisfies every partition check here PERFECTLY:
  # every member falls into bucket 1, every declared check into 2a/2b, every set
  # comparison is equal and all three equations reconcile. That is S9-15's
  # vacuum in this artefact's own shape, and it is what `:vacuum` fires on.
  defp empty_matrix(doc) do
    unmatched =
      Enum.map(doc["population"]["members"], &%{"member" => %{"register_key" => &1}})

    doc
    |> Map.put("cells", [])
    |> Map.put("declared_unmatched", unmatched)
    |> put_in(["buckets", "bucket_2", "checks"], Enum.sort(doc["population"]["declared_checks"]))
  end

  defp retag(tag) do
    case String.split(tag, "/") do
      ["oc:" <> _leg | rest] -> Enum.join(["oc:gateway" | rest], "/")
      _ -> tag
    end
  end

  # The matcher's own control, driven as a subprocess because the limb being
  # demonstrated is the halt itself and a halt cannot be observed from inside
  # the run it ends.
  defp matcher_control do
    header("THE MATCHER'S OWN CONTROL — a refusal naming the WRONG guard must fail")

    {out, status} =
      System.cmd("mix", ["run", __ENV__.file, "wrong_reason"], stderr_to_stdout: true)

    IO.puts(filter(out, ~r/refused|WRONG|expected the message|DID NOT/))
    verdict("the control exits NONZERO when a refusal names a different guard", status == 1)
    halt_unless(status == 1)
  end

  def wrong_reason do
    header("WRONG REASON — the expectation matcher, shown refusing a real refusal")

    doc = read(@crosswalk)

    IO.puts("""
      The mutation below (an empty matrix) DOES refuse — `refusals` shows it refusing at
      [vacuum]. Here it is asserted to refuse at [check_partition] instead. A matcher that
      only checked "something was raised" would print `refused` and move on.
    """)

    refuses(
      "[check_partition] <- deliberately wrong: this input refuses at [vacuum]",
      ["[check_partition]"],
      empty_matrix(doc)
    )

    IO.puts("  DID NOT HALT — the matcher accepted a refusal naming a different guard.")
    System.halt(1)
  end

  # === guard-mutation ======================================================
  #
  # Five guards that all end in "no refusal" are equally consistent with five
  # guards that CANNOT refuse. So each one is removed from `@guards` in turn —
  # a single-line edit to the module source, recompiled in-VM — and the input it
  # catches is re-run. The refusal must stop naming it. What happens instead is
  # printed rather than assumed: some of these guards are layered, and one of
  # them is the only thing standing between this generator and a clean-looking
  # projection of an empty matrix.

  # === population — CR-1's defect put back, and caught ======================
  #
  # The two limbs a mutated CROSSWALK can fire are in `refusals`. These two are
  # MODULE-level: a population figure written as a literal (P3) and a figure
  # interpolated from the wrong place (P4). Neither can be reached by any
  # input, so the mechanism is mutated instead (the F4 method CR re-ran at its
  # own seat) — in the VM by `Code.compile_string`, restored in an `after`,
  # nothing written to disk, so a seat death mid-run cannot leave the shared
  # clone mutated (S8-14).
  #
  # The P3 mutation is not a synthetic one. It is C1a's ACTUAL banner, the
  # bytes twelve committed views carried at 2a92bba while the crosswalk beside
  # them said 48/29 — the defect CR-1 raised, put back verbatim.

  @c1a_banner """
  POPULATION: the declared 21-member / 14-check slice adjudicated by
  MES-97 (C1a). This is NOT the whole conformance picture. The full
  comparison is 281 ET-CC members and 173 in-denominator OC checks; the
  remaining 260 members and 159 checks are not_yet_adjudicated -- a third
  state, distinct from bucket 1 -- and are owned by C1b (MES-104, client
  leg) and C1c (MES-105, server leg + the 29 none_determinable).
  """

  defp population do
    header("POPULATION STATEMENT — CR-1's defect put back into the module, and caught")

    doc = read(@crosswalk)
    source = File.read!(@module_src)

    # POSITIVE CONTROL FIRST, and it is the one that says the scan reached
    # anything: `frozen_figures == []` over an EMPTY statement list is the same
    # green as over a clean one.
    statements = BucketProjection.statements(BucketProjection.sentinel_figures())
    figures = BucketProjection.figures(doc, read(@bucket_zero))

    IO.puts("  POSITIVE  #{length(statements)} statements scanned, #{map_size(figures)} figures")
    IO.puts("            #{inspect(Enum.take(Map.to_list(figures), 4))} ...")

    verdict(
      "the shipped templates carry no frozen figure, over a NON-EMPTY statement set",
      BucketProjection.frozen_figures(statements) == [] and length(statements) == 25
    )

    halt_unless(BucketProjection.frozen_figures(statements) == [] and length(statements) == 25)

    verdict(
      "every shipped statement states the figures THIS crosswalk holds",
      BucketProjection.missing_phrases(BucketProjection.statements(figures), figures) == []
    )

    try do
      red_source(
        "P3 — C1a's real banner, hard-coded, over a 48/29 crosswalk",
        source,
        &c1a_banner_back/1,
        doc,
        ["[population_statement]", "HARD-CODED", "banner: 21", "banner: 14", "banner: 260"]
      )

      red_source(
        "P4 — the banner interpolated from the MANIFEST count, not the member count",
        source,
        &wrong_figure/1,
        doc,
        ["[population_statement]", "do not state the figure this tree holds", "banner: expected"]
      )

      whole_instrument(source)
    after
      recompile!(source)
    end

    positive("RESTORED — the module is back and the unmutated crosswalk projects cleanly")
    halt_unless(match?({:ok, _}, project(doc)))
  end

  # The two above drive `project/3`. This drives the COMMAND the merge gate
  # runs. CR-1's objection was not that the banner was wrong — it was that
  # nothing went red against the TREE, because the unit compared the view to
  # the recorded constant and `--check` re-projected that same constant. So
  # the closing question is whether `mix conformance.buckets --check` itself
  # now fails with a stale banner over the committed crosswalk. It does.
  defp whole_instrument(source) do
    recompile!(c1a_banner_back(source))

    outcome =
      try do
        Mix.Task.rerun("conformance.buckets", ["--check", "-o", @committed])
        :green
      rescue
        e -> {:red, Exception.message(e)}
      end

    case outcome do
      {:red, message} ->
        IO.puts("  RED       `mix conformance.buckets --check`, with C1a's banner back")
        IO.puts("            #{first_line(message)}")

        verdict(
          "the COMMAND fails, not only the function — a stale banner is red against the tree",
          String.contains?(message, "[population_statement]")
        )

        halt_unless(String.contains?(message, "[population_statement]"))

      :green ->
        halt("`--check` PASSED over a hard-coded banner — the guard does not reach the command.")
    end
  end

  # C1a's banner put back as a literal `@banner_template`. It renders the same
  # bytes whatever the crosswalk says, which is precisely what P3 detects: the
  # numbers do not move under a sentinel render.
  defp c1a_banner_back(source) do
    anchor = "  @banner_template \"\"\"\n"

    unless String.contains?(source, anchor),
      do: halt("the @banner_template anchor is not in #{@module_src}")

    [head, rest] = String.split(source, anchor, parts: 2)
    [_old_body, tail] = String.split(rest, "\"\"\"\n", parts: 2)

    head <> anchor <> @c1a_banner <> "\"\"\"\n" <> tail
  end

  # One placeholder swapped for another REAL one. P3 cannot see this: 175 moves
  # under a sentinel render exactly as 48 does. Only the phrase pin catches it.
  defp wrong_figure(source) do
    old = "POPULATION: this projection covers {{declared_members}} declared"
    new = "POPULATION: this projection covers {{manifest_checks}} declared"

    unless String.contains?(source, old),
      do: halt("the banner's first figure is not #{inspect(old)} in #{@module_src}")

    String.replace(source, old, new)
  end

  defp red_source(label, source, mutate, doc, expected) do
    recompile!(mutate.(source))

    outcome = project(doc)

    case outcome do
      {:error, {guard, message}} ->
        IO.puts("  RED       #{label}")
        IO.puts("            [#{guard}] #{first_line(message)}")

        carried = Enum.reject(expected, &String.contains?("[#{guard}] " <> message, &1))

        verdict(
          "refused, and the message carries every fragment the defect implies",
          carried == []
        )

        halt_unless(carried == [])

      {:ok, _} ->
        IO.puts("  GREEN     #{label}")
        halt("THE MUTATION WAS NOT CAUGHT — #{label}. The guard is decoration.")
    end
  end

  defp project(doc) do
    BucketProjection.project(doc, read(@bucket_zero), %{"t" => "control"})
  end

  defp guard_mutation do
    header("GUARD MUTATION — each guard removed in turn, and shown to have been load-bearing")

    doc = read(@crosswalk)
    source = File.read!(@module_src)

    # Captured BEFORE the first recompile: after one, `BucketProjection.guards/0`
    # answers for the MUTATED module, and the anchor for the next removal would
    # be built from a list that no longer matches the source on disk.
    all = BucketProjection.guards()

    # EVERY refusal case that names a guard, not one per guard — `:leg` and
    # `:member_partition` each have two limbs, and a mode that picked one of
    # each would leave the other limb observed passing and never shown able to
    # fail.
    cases =
      Enum.filter(doc |> refusal_cases(), fn {_l, expected, _m} ->
        Enum.any?(all, &(hd(expected) == "[#{&1}]"))
      end)

    try do
      Enum.each(cases, &one_guard_removed(&1, source, all))
    after
      recompile!(source)
    end

    positive("RESTORED — the module is back and the unmutated crosswalk projects cleanly")
  end

  defp one_guard_removed({label, expected, mutated}, source, all) do
    guard = expected |> hd() |> String.trim_leading("[") |> String.trim_trailing("]")
    recompile!(without_guard(source, String.to_existing_atom(guard), all))

    outcome = outcome(mutated)

    IO.puts("  #{String.pad_trailing(to_string(guard), 21)}#{label}")
    IO.puts("      -> #{describe(outcome)}")

    still_named? = match?({:refused, m} when is_binary(m), outcome) and named?(outcome, guard)

    verdict(
      "removing :#{guard} stops the refusal naming it — the guard is what caught it",
      not still_named?
    )

    halt_unless(not still_named?)
  end

  defp named?({:refused, msg}, guard), do: String.contains?(msg, "[#{guard}]")
  defp named?(_, _), do: false

  defp describe(:projected),
    do: "PROJECTED CLEANLY — nothing else catches this. The guard is the only line of defence."

  defp describe({:refused, msg}),
    do: "still refuses, at a LATER guard: #{first_line(msg)}"

  # Matched as a REGION rather than as one exact line: `@guards` outgrew 98
  # columns when MES-104 added `:population_statement`, so `mix format` broke
  # it across lines and a literal anchor stopped resolving. The list the region
  # holds is then checked against `guards/0` before anything is replaced — an
  # anchor that matched the wrong text would otherwise remove a guard nobody
  # asked for and the mode would still read green.
  defp without_guard(source, guard, all) do
    anchor = ~r/\n  @guards \[[^\]]*\]/

    case Regex.run(anchor, source) do
      nil ->
        halt("the @guards anchor is not in #{@module_src} as a `@guards [...]` list")

      [region] ->
        found =
          Regex.scan(~r/:([a-z_]+)/, region)
          |> Enum.map(fn [_m, name] -> String.to_existing_atom(name) end)

        if found != all,
          do: halt("the @guards region holds #{inspect(found)}, not #{inspect(all)}")

        String.replace(source, anchor, "\n  @guards " <> inspect(all -- [guard]))
    end
  end

  defp recompile!(source) do
    Code.put_compiler_option(:ignore_module_conflict, true)
    Code.compile_string(source, @module_src)
  after
    Code.put_compiler_option(:ignore_module_conflict, false)
  end

  # === plumbing ============================================================

  # Read the projection back out of the files the real generator wrote: one map
  # from a row's own key to the view it landed in. Nothing here re-derives a
  # bucket — it reads where the generator PUT each row.
  defp placements(doc) do
    dir = project_to(doc)

    try do
      for name <- File.ls!(dir), reduce: %{} do
        acc ->
          view = Jason.decode!(File.read!(Path.join(dir, name)))
          id = view["bucket"] || view_id(name)

          if id == "roll-up",
            do: acc,
            else: Enum.reduce(view["rows"], acc, &Map.put(&2, row_key(id, &1), id))
      end
    after
      File.rm_rf!(dir)
    end
  end

  defp view_id("escalated-" <> _), do: "escalated"
  # MES-110 (rule B): the twelfth view. Its rows are CLAIMS, keyed by the same
  # (member, claim, tag) triple as an edge, so they cannot collide with one.
  defp view_id("claim-unmatched-" <> _), do: "claim-unmatched"
  defp view_id("roll-up-" <> _), do: "roll-up"

  defp row_key("0", row), do: row["key"]
  defp row_key("1", row), do: get_in(row, ["member", "register_key"])
  defp row_key(id, row) when id in ["2a", "2b"], do: row["tag"]
  defp row_key(_id, row), do: edge_key(row)

  defp edge_key(cell), do: [cell["member"]["register_key"], cell["claim"], cell["tag"]]

  defp emptiness_codes(doc) do
    dir = project_to(doc)

    try do
      Map.new(BucketProjection.bucket_ids(), fn id ->
        view = Jason.decode!(File.read!(Path.join(dir, "bucket-#{id}-#{@rev}.json")))
        {id, get_in(view, ["emptiness_reason", "code"])}
      end)
    after
      File.rm_rf!(dir)
    end
  end

  defp equations(doc) do
    dir = project_to(doc)

    try do
      dir
      |> Path.join("roll-up-#{@rev}.json")
      |> File.read!()
      |> Jason.decode!()
      |> Map.fetch!("equations")
      |> Map.new(fn e ->
        terms = Enum.map_join(e["terms"], " + ", &"#{&1["term"]}(#{&1["count"]})")
        {e["universe"], "#{e["universe"]}: #{e["total"]} = #{terms} [#{e["holds"]}]"}
      end)
    after
      File.rm_rf!(dir)
    end
  end

  defp project_to(doc) do
    path = write_tmp(doc)
    dir = tmp_dir("out")

    try do
      buckets(["--crosswalk", path, "-o", dir])
      dir
    after
      File.rm(path)
    end
  end

  defp outcome(doc) do
    dir = project_to(doc)
    File.rm_rf!(dir)
    :projected
  rescue
    e -> {:refused, Exception.message(e)}
  end

  defp refuses(label, expected, mutated) do
    case outcome(mutated) do
      :projected ->
        IO.puts("  DID NOT REFUSE  #{label}")
        System.halt(1)

      {:refused, msg} ->
        IO.puts("  refused  #{label}")
        IO.puts("           #{first_line(msg)}")

        case Enum.reject(expected, &String.contains?(msg, &1)) do
          [] ->
            :ok

          missing ->
            IO.puts("           REFUSED FOR THE WRONG REASON")
            IO.puts("           expected the message to carry: #{inspect(missing)}")
            System.halt(1)
        end
    end
  end

  defp positive(label) do
    dir = project_to(read(@crosswalk))
    n = dir |> File.ls!() |> length()
    File.rm_rf!(dir)
    IO.puts("  POSITIVE  #{label} (#{n} files)")
  end

  defp os_check(dir) do
    System.cmd("mix", ["conformance.buckets", "--check", "-o", dir], stderr_to_stdout: true)
  end

  defp buckets(args) do
    shell = Mix.shell()
    Mix.shell(Mix.Shell.Quiet)

    try do
      Mix.Task.rerun("conformance.buckets", ["--bucket-zero", @bucket_zero | args])
    after
      Mix.shell(shell)
    end
  end

  # edges + (declared members with no edge) + (declared checks with no edge) +
  # A5's out-of-denominator checks. Every term read off an input file.
  # MES-104: the bucket-2 universe is the DECLARED check population, not the
  # checks the cells address. The two were the same list while C1a derived one
  # from the other; they are not any more — 14 checks carry an edge and are
  # declared by no file — so taking `population["checks"]` here would expect 14
  # rows that 2a and 2b correctly do not contain.
  defp expected_rows(doc) do
    members = length(doc["population"]["members"])
    declared = doc["population"]["declared_checks"] || []
    with_edges = doc["cells"] |> Enum.map(&get_in(&1, ["member", "register_key"])) |> Enum.uniq()
    tagged = doc["cells"] |> Enum.map(& &1["tag"]) |> Enum.uniq()

    bucket_0 =
      @bucket_zero |> read() |> Map.fetch!("checks") |> Enum.count(&(not &1["matchable"]))

    # MES-110 (rule B): the claim-unmatched view is a fifth universe, CLAIMS.
    claims = length(get_in(doc, ["claim_level_unmatched", "rows"]) || [])

    length(doc["cells"]) + (members - length(with_edges)) +
      Enum.count(declared, &(&1 not in tagged)) + bucket_0 + claims
  end

  defp index_of(doc, pred), do: Enum.find_index(doc["cells"], pred)
  defp key_at(doc, i), do: doc["cells"] |> Enum.at(i) |> edge_key()

  # A check with exactly ONE edge, on the client leg, whose member carries other
  # edges — so dropping it moves the CHECK and leaves the member universe alone.
  # It has to be a DECLARED check as well as a client-leg one with a single
  # edge: MES-104 separated the bucket-2 universe from the checks the cells
  # address, and dropping the only edge of an ADDRESSED-but-undeclared check
  # takes it out of the views altogether rather than putting it in 2b. That is
  # correct — it is in no universe to be a complement within — and it is not
  # the movement this control is about. Sorted, so the choice is reproducible.
  defp sole_edge_check(doc) do
    tags = Enum.frequencies_by(doc["cells"], & &1["tag"])
    members = Enum.frequencies_by(doc["cells"], &get_in(&1, ["member", "register_key"]))
    declared = MapSet.new(doc["population"]["declared_checks"] || [])

    doc["cells"]
    |> Enum.filter(fn c ->
      tags[c["tag"]] == 1 and Enum.at(c["oc_key"], 0) == "client" and c["bucket"] == "5" and
        members[get_in(c, ["member", "register_key"])] > 1 and
        MapSet.member?(declared, c["tag"])
    end)
    |> Enum.sort_by(& &1["tag"])
    |> hd()
    |> Map.fetch!("tag")
  end

  defp summary(base) do
    base
    |> Enum.frequencies_by(fn {_k, v} -> v end)
    |> Enum.sort()
    |> Enum.map_join("  ", fn {v, n} -> "#{v}:#{n}" end)
  end

  defp short(key) when is_list(key), do: key |> List.last() |> short()
  defp short(key) when is_binary(key), do: String.slice(key, 0, 92)

  defp show(label), do: IO.puts("\n  #{label}")
  defp verdict(label, true), do: IO.puts("  ok    #{label}")
  defp verdict(label, false), do: IO.puts("  FAIL  #{label}")
  defp halt_unless(true), do: :ok
  defp halt_unless(false), do: System.halt(1)

  defp halt(why) do
    IO.puts("  FAIL  " <> why)
    System.halt(1)
  end

  defp tmp_dir(stem),
    do: Path.join(System.tmp_dir!(), "mes98-#{stem}-#{System.unique_integer([:positive])}")

  defp write_tmp(doc) do
    path =
      Path.join(System.tmp_dir!(), "mes98-crosswalk-#{System.unique_integer([:positive])}.json")

    File.write!(path, Jason.encode!(doc))
    path
  end

  defp read(path), do: path |> File.read!() |> Jason.decode!()
  defp first_line(msg), do: msg |> String.split("\n") |> Enum.reject(&(&1 == "")) |> List.first()

  defp filter(out, re),
    do: out |> String.split("\n") |> Enum.filter(&(&1 =~ re)) |> Enum.join("\n")

  defp indent(text), do: text |> String.split("\n") |> Enum.join("\n            ")
  defp header(t), do: IO.puts("\n== #{t} ==\n")
end

case System.argv() do
  ["wrong_reason"] -> BucketProjectionControls.wrong_reason()
  argv -> BucketProjectionControls.run(argv)
end

# The sprint-end sweep reads this line as "ran to its end": an exit status of 0 alone does not
# say that. A mode whose check halts does not reach it. One whose check prints FAIL and goes on
# does, and the sweep fails it for that FAIL line.
IO.puts("\nCLOSED bucket_projection_controls: ran to its end")
