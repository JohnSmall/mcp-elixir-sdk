defmodule MCP.Conformance.AdjudicationsTest do
  @moduledoc """
  **Guard 32 in gate 5**: the committed adjudication records audit clean
  against their views, the walk root is pinned, and the decision logic is
  tested unit by unit.

  The first describe block runs `Adjudications.audit/1` over the REAL tree.
  Everything after it drives `audit/1` over small synthetic inputs, because the
  real tree can only exhibit the cases it happens to contain. The end-to-end
  plants against the real record are in
  `conformance/controls/adjudications_controls.exs`.

  It moves the suite's unit population, which dirties condition (b) of the
  end-of-sprint boundary-liveness skip. Declared, not hidden.
  """

  use ExUnit.Case, async: true

  alias MCP.Conformance.Adjudications, as: A
  alias Mix.Tasks.Conformance.Adjudications, as: Render

  @d4a "docs/conformance/adjudications/adjudication-D4a-2026-07-28.json"
  @d4b "docs/conformance/adjudications/adjudication-D4b-2026-07-28.json"
  @v4b "docs/conformance/buckets/bucket-4b-2026-07-28.json"
  @d2b "docs/conformance/adjudications/adjudication-D2b-2026-07-28.json"
  @v2b "docs/conformance/buckets/bucket-2b-2026-07-28.json"
  @v5b "docs/conformance/buckets/bucket-5b-2026-07-28.json"
  @d2ai "docs/conformance/adjudications/adjudication-D2a-i-2026-07-28.json"
  @v2a "docs/conformance/buckets/bucket-2a-2026-07-28.json"
  # D2a-i's slice of bucket 2a, pinned literally (MES-129 brief: gate 5 pins the
  # selector and requires the section to EQUAL its result, both ways).
  @d2ai_selector %{"field" => "tag", "segment" => 1, "starts_with" => "input-required-result-"}
  @d2aii "docs/conformance/adjudications/adjudication-D2a-ii-2026-07-28.json"
  # D2a-ii's slice, the literal complement of D2a-i's (MES-130 brief; PM 29491).
  @d2aii_selector %{
    "field" => "tag",
    "segment" => 1,
    "not_starts_with" => "input-required-result-"
  }
  # D2a-ii's covered-elsewhere needle, pinned here and required to equal the
  # record's: the stimuli, headers and result members its checks send or read.
  @d2aii_needle ~r{ttlMs|cacheScope|prompts/get|resources/templates|completion/complete|send_progress|progressToken|notifications/progress|list_changed|listChanged|-32_021|-32021|-32_020|mcp-protocol-version|MCP-Protocol-Version|resources/subscribe|resources/unsubscribe|"origin"|"host"|blob|logLevel}
  @v4a "docs/conformance/buckets/bucket-4a-2026-07-28.json"
  @v5a "docs/conformance/buckets/bucket-5a-2026-07-28.json"
  @ves "docs/conformance/buckets/escalated-2026-07-28.json"
  @locator "docs/conformance/oc-emitting-sites-2026-07-28.json"
  @in_scope "docs/conformance/in-scope-2026-07-28.json"
  # The predicate bucket 2b's population sentence must be, verbatim (MES-111
  # point 1; the anchor is etcc-register.md §12, cited in the D2b record).
  @population_sentence "OC check with no ET-CC member match"

  # MES-135 K1-R2 (CR 29680): the AUDITED set of row pairs whose contents (every
  # field but member, claim, tag and echo) exchange and still audit CLEAN. At
  # MES-135 CR ran all 5778 pairs of the 108 committed rows through A.audit and
  # found 481 CLEAN pairs in 8 cliques. At MES-138 (R3-1) the literal below is
  # pasted from the output of `mix run conformance/controls/adjudications_controls.exs
  # swap-audit`, never from the unit's own computed set: all 9453 pairs of the
  # 138 committed rows, 0 no-ops, 482 CLEAN, exactly the pairs within these 9
  # cliques (30, 9, 3, 3, 2, 2, 2, 2, 2 rows: 435 + 36 + 3 + 3 + 5 * 1 = 482).
  # The one new pair is D1's two ExtensionsTest doctests of one directive. At
  # MES-141 `swap-audit touching` the D1-server-i record audited its 8892 pairs,
  # 0 no-ops, 55 CLEAN: one new clique of 11, the for-generated W-1 rows, which
  # share one generated test's window (the shared-anchor residual), appended as
  # printed; the 482 untouched pairs are kept (fixture − audited: 0). At
  # MES-145 `swap-audit touching` the D5b-i record audited its 10137 pairs, 0
  # no-ops, 7 CLEAN: three new cliques, of 3, 3 and 2 rows, each on one member
  # test and one shared http-standard-headers emitting site, whose recomputed
  # D5 evidence is identical (appended as printed; the 537 untouched pairs are
  # kept, fixture − audited: 0). Ids
  # are `{record basename, member, claim, tag}`, G32's row key under its record
  # (MES-146 Q9): D5b-ii's two ClientCustomHeaderOmitNull rows share member and
  # tag, so the earlier `{record basename, member, tag}` stopped naming rows.
  # The literal was converted mechanically from that form, each old id to the
  # one row it resolved to; the cliques are the set, written compactly.
  @k1r_stateless "MCP.Transport.StreamableHTTPStatelessTest/test initialize is gone → -32022; ping/logging.setLevel → -32601"
  @k1r_dispatch "MCP.Server.DispatchTest/test ping and logging/setLevel are removed → method not found (-32601)"
  @k1r_clean_cliques [
    [
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-basic-elicitation/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-basic-list-roots/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-basic-sampling/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-capability-check/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-ignore-extra-params/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-missing-input-response/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-multi-round/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-multiple-input-requests/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-non-tool-request/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-result-type/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-tampered-state/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-unsupported-methods/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-i-2026-07-28.json", nil, nil,
       "oc:server/input-required-result-validate-input/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/caching/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/completion-complete/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/prompts-get-embedded-resource/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/prompts-get-simple/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/prompts-get-with-args/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/prompts-get-with-image/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/prompts-list/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/resources-list/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/resources-read-binary/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/resources-read-text/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/resources-templates-read/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/sep-2164-resource-not-found/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/tools-call-audio/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/tools-call-error/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/tools-call-mixed-content/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/tools-call-with-progress/wire-schema-valid/WireSchemaValid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/tools-list/wire-schema-valid/WireSchemaValid"}
    ],
    [
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value array survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-array-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value empty array survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-empty-array-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value empty object survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-empty-object-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value empty string survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-empty-string-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value false survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-false-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value float survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-float-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value null survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-null-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value object survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-object-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value string survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-string-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value true survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-true-survives"},
      {"adjudication-D1-server-i-2026-07-28.json",
       "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value zero survives to the wire",
       nil, "oc:none/no-oc-scenario/structured-content-zero-survives"}
    ],
    [
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-charset/ClientRejectsInvalidTool_invalid_colon_in_name"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-charset/ClientRejectsInvalidTool_invalid_control_char_name"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-charset/ClientRejectsInvalidTool_invalid_non_ascii_name"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-charset/ClientRejectsInvalidTool_invalid_space_in_name"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-not-empty/ClientRejectsInvalidTool_invalid_empty_header"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-primitive-only/ClientRejectsInvalidTool_invalid_array_header"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-primitive-only/ClientRejectsInvalidTool_invalid_null_header"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-unique/ClientRejectsInvalidTool_invalid_duplicate_diff_case"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-unique/ClientRejectsInvalidTool_invalid_duplicate_same_case"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
       "the ControlChar argument's header is sentinel-SHAPED",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_ControlChar"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
       "the CrLf argument's header is sentinel-SHAPED",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_CrLf"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
       "the LeadingSpace argument is mirrored as its exact Base64 sentinel",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_LeadingSpace"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
       "the NonAscii argument is mirrored as its exact Base64 sentinel",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_NonAscii"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
       "the Tab argument's header is sentinel-SHAPED",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_Tab"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
       "the TrailingSpace argument is mirrored as its exact Base64 sentinel",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_TrailingSpace"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
       "the Whitespace argument is mirrored as its exact Base64 sentinel",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_Whitespace"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector every encoded value decodes back to exactly the body value",
       "the `Mcp-Param-ControlChar` header our client produced for the fixture's `control_char_val` decodes back to exactly that body value",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_ControlChar"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector every encoded value decodes back to exactly the body value",
       "the `Mcp-Param-CrLf` header our client produced for the fixture's `crlf_val` decodes back to exactly that body value",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_CrLf"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector every encoded value decodes back to exactly the body value",
       "the `Mcp-Param-NonAscii` header our client produced for the fixture's `non_ascii_val` decodes back to exactly that body value",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_NonAscii"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector every encoded value decodes back to exactly the body value",
       "the `Mcp-Param-Tab` header our client produced for the fixture's `tab_val` decodes back to exactly that body value",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_Tab"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector every encoded value decodes back to exactly the body value",
       "the `Mcp-Param-Whitespace` header our client produced for the fixture's `whitespace_val` decodes back to exactly that body value",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_Whitespace"}
    ],
    [
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/server-stateless/sep-2575-http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-client-capabilities"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/server-stateless/sep-2575-http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-meta"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/server-stateless/sep-2575-http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-protocol-version"}
    ],
    [
      {"adjudication-D4a-2026-07-28.json",
       "MCP.Transport.StreamableHTTPStatelessTest/test initialize is gone → -32022; ping/logging.setLevel → -32601",
       "a removed `initialize` over HTTP yields JSON-RPC error -32022",
       "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-initialize/HttpServerMethodNotFound404initialize"},
      {"adjudication-D4b-2026-07-28.json",
       "MCP.Transport.StreamableHTTPStatelessTest/test initialize is gone → -32022; ping/logging.setLevel → -32601",
       "a removed `logging/setLevel` over HTTP yields JSON-RPC error -32601",
       "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-logging-setlevel/HttpServerMethodNotFound404loggingsetLevel"},
      {"adjudication-D4b-2026-07-28.json",
       "MCP.Transport.StreamableHTTPStatelessTest/test initialize is gone → -32022; ping/logging.setLevel → -32601",
       "a removed `ping` over HTTP yields JSON-RPC error -32601",
       "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-ping/HttpServerMethodNotFound404ping"}
    ],
    [
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG1a — Mcp-Method on every POST a request carries the body method",
       "each POST's `mcp-method` header is the body's `method`, asserted over five methods sent down one transport",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpMethodHeader_prompts_list"},
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG1a — Mcp-Method on every POST a request carries the body method",
       "each POST's `mcp-method` header is the body's `method`, asserted over five methods sent down one transport",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpMethodHeader_resources_list"},
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG1a — Mcp-Method on every POST a request carries the body method",
       "each POST's `mcp-method` header is the body's `method`, asserted over five methods sent down one transport",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpMethodHeader_tools_list"}
    ],
    [
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG1b — Mcp-Name for the three name-bearing methods tools/call and prompts/get take params.name; resources/read takes params.uri",
       "the `mcp-name` header carries the body's name-source field, and WHICH field that is depends on the method",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpNameHeader_prompts_get"},
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG1b — Mcp-Name for the three name-bearing methods tools/call and prompts/get take params.name; resources/read takes params.uri",
       "the `mcp-name` header carries the body's name-source field, and WHICH field that is depends on the method",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpNameHeader_resources_read"},
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG1b — Mcp-Name for the three name-bearing methods tools/call and prompts/get take params.name; resources/read takes params.uri",
       "the `mcp-name` header carries the body's name-source field, and WHICH field that is depends on the method",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpNameHeader_tools_call"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector an integer becomes its decimal string, a boolean lowercase true/false",
       "the debug argument is mirrored as \"true\"",
       "oc:client/http-custom-headers/sep-2243-client-encode-values/ClientCustomHeader_Debug"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector an integer becomes its decimal string, a boolean lowercase true/false",
       "the priority argument is mirrored as \"42\"",
       "oc:client/http-custom-headers/sep-2243-client-encode-values/ClientCustomHeader_Priority"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector an integer becomes its decimal string, a boolean lowercase true/false",
       "the verbose argument is mirrored as \"false\"",
       "oc:client/http-custom-headers/sep-2243-client-encode-values/ClientCustomHeader_Verbose"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
       "on a real HTTP request, the mcp-param-nonascii argument arrives as \"=?base64?SGVsbG8sIOS4lueVjA==?=\"",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_NonAscii"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
       "on a real HTTP request, the mcp-param-priority argument arrives as \"42\"",
       "oc:client/http-custom-headers/sep-2243-client-encode-values/ClientCustomHeader_Priority"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
       "on a real HTTP request, the mcp-param-verbose argument arrives as \"false\"",
       "oc:client/http-custom-headers/sep-2243-client-encode-values/ClientCustomHeader_Verbose"}
    ],
    [
      {"adjudication-D1-nd-CU-2026-07-28.json",
       "MCP.Protocol.ExtensionsTest/doctest MCP.Protocol.Extensions.from_meta/1 (8)", nil,
       "oc:none/no-oc-scenario/extensions-doctest-inbound-read"},
      {"adjudication-D1-nd-CU-2026-07-28.json",
       "MCP.Protocol.ExtensionsTest/doctest MCP.Protocol.Extensions.from_meta/1 (9)", nil,
       "oc:none/no-oc-scenario/extensions-doctest-nil-envelope"}
    ],
    [
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-resources-subscribe/HttpServerMethodNotFound404resourcessubscribe"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-resources-unsubscribe/HttpServerMethodNotFound404resourcesunsubscribe"}
    ],
    [
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/server-stateless/sep-2575-request-meta-invalid-missing-client-capabilities/RequestMetaInvalid"},
      {"adjudication-D2a-ii-2026-07-28.json", nil, nil,
       "oc:server/server-stateless/sep-2575-request-meta-invalid-missing-protocol-version/RequestMetaInvalid"}
    ],
    [
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpMethodHeader_prompts_get"},
      {"adjudication-D2b-2026-07-28.json", nil, nil,
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpMethodHeader_resources_read"}
    ],
    [
      {"adjudication-D4b-2026-07-28.json",
       "MCP.Server.DispatchTest/test ping and logging/setLevel are removed → method not found (-32601)",
       "a dispatched `logging/setLevel` is answered with -32601 method-not-found",
       "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-logging-setlevel/HttpServerMethodNotFound404loggingsetLevel"},
      {"adjudication-D4b-2026-07-28.json",
       "MCP.Server.DispatchTest/test ping and logging/setLevel are removed → method not found (-32601)",
       "a dispatched `ping` is answered with -32601 method-not-found",
       "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-ping/HttpServerMethodNotFound404ping"}
    ],
    [
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
       "the mcp-method routing header rides the same request",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpMethodHeader_tools_call"},
      {"adjudication-D5b-i-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
       "the mcp-name routing header rides the same request",
       "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpNameHeader_tools_call"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/doctest MCP.Protocol.HeaderMirror.encode_value/1 (2)",
       "a non-ASCII value is carried as the Base64 sentinel",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_NonAscii"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/doctest MCP.Protocol.HeaderMirror.encode_value/1 (3)",
       "a value with leading and trailing whitespace is carried as the Base64 sentinel",
       "oc:client/http-custom-headers/sep-2243-client-base64-unsafe/ClientCustomHeader_Whitespace"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — omission and the sentinel's ambiguity rule a null value omits the header; so does an absent one",
       "a null-valued annotated parameter produces no header, while a non-null sibling still does",
       "oc:client/http-custom-headers/sep-2243-client-omit-null/ClientCustomHeaderOmitNull"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — omission and the sentinel's ambiguity rule a null value omits the header; so does an absent one",
       "an ABSENT annotated parameter also produces no header",
       "oc:client/http-custom-headers/sep-2243-client-omit-null/ClientCustomHeaderOmitNull"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector plain ASCII is sent as-is",
       "the method_val argument is mirrored plain",
       "oc:client/http-custom-headers/sep-2243-client-mirrors-designated-params/ClientCustomHeader_Method"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector plain ASCII is sent as-is",
       "the region argument is mirrored plain",
       "oc:client/http-custom-headers/sep-2243-client-mirrors-designated-params/ClientCustomHeader_Region"}
    ],
    [
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
       "on a real HTTP request, the mcp-param-emptyval argument arrives as \"\"",
       "oc:client/http-custom-headers/sep-2243-client-mirrors-designated-params/ClientCustomHeader_EmptyVal"},
      {"adjudication-D5b-ii-2026-07-28.json",
       "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
       "on a real HTTP request, the mcp-param-region argument arrives as \"us-west1\"",
       "oc:client/http-custom-headers/sep-2243-client-mirrors-designated-params/ClientCustomHeader_Region"}
    ]
  ]
  @crosswalk "docs/conformance/crosswalk-2026-07-28.json"

  setup_all do
    inputs = A.load()
    %{inputs: inputs, result: A.audit(inputs)}
  end

  describe "the committed tree" do
    test "audits clean", %{result: %{defects: defects}} do
      assert defects == [], Enum.map_join(defects, "\n", &A.format_defect/1)
    end

    # PM condition on MES-126 (29406): the walk root is PINNED, so a narrowed
    # walk cannot pass silently over records it no longer sees.
    test "the walk root is docs/conformance/adjudications/*.json" do
      assert A.walk_root() == {"docs/conformance/adjudications", "*.json"}
    end

    # The universe is read independently of the guard's own walk, so a walk that
    # drops a file differs from it.
    test "the walk visits every .json in the directory, read independently",
         %{inputs: inputs, result: %{report: r}} do
      independent =
        case File.ls("docs/conformance/adjudications") do
          {:ok, names} ->
            names
            |> Enum.filter(&String.ends_with?(&1, ".json"))
            |> Enum.map(&("docs/conformance/adjudications/" <> &1))
            |> Enum.sort()

          {:error, :enoent} ->
            []
        end

      assert inputs.walk == independent
      assert r["records_visited"] == length(independent)
    end

    test "once any record is visited, rows are visited too", %{result: %{report: r}} do
      if r["records_visited"] > 0, do: assert(r["rows_visited"] > 0)
    end

    # MES-126's per-ticket pin (cited in MES-135's body as :63-70; at :92-98 by
    # 91a3320). Since MES-135 a dropped section is refused by G32 itself
    # (owed_unadjudicated); this stays as the literal of D4a's two closures.
    test "D4a's record closes bucket 4a and the escalated view", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4a]

      assert for(s <- record["sections"], do: {s["view"], s["closure"]}) == [
               {"docs/conformance/buckets/bucket-4a-2026-07-28.json", "closed"},
               {"docs/conformance/buckets/escalated-2026-07-28.json", "closed"}
             ]
    end

    # MES-136: the PO's ruling (MES-126 comment 29509) made D4a's four PO rows
    # fix_sdk, each citing the ruling and its MES-43 comment 29510 bullet, and
    # resolved the decision_row. Per edge: disposition, root cause, questions.
    test "D4a's dispositions are the ruled ones, per edge", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4a]
      [%{"rows" => rows}, _escalated] = record["sections"]

      got =
        for r <- rows do
          ruling = r["ruling"]

          if ruling do
            assert {ruling["ruled_at"], ruling["answer"], ruling["owner"]} ==
                     {"MES-126 comment 29509", "YES", "MES-43"}

            assert ruling["owner_record"] =~ ~r/\AMES-43 comment 29510, the R[16] \/ Q/
          end

          {r["member"] |> String.split("/") |> hd(), r["tag"] |> String.split("/") |> List.last(),
           r["disposition"], r["root_cause"]["id"], ruling && ruling["questions"]}
        end

      assert got == [
               {"MCP.Server.DispatchTest", "HttpServerMethodNotFound404initialize", "fix_sdk",
                "R6", ["Q3"]},
               {"MCP.Transport.StreamableHTTPStatelessTest",
                "HttpServerMethodNotFound404initialize", "fix_sdk", "R6", ["Q3"]},
               {"MCP.Server.DispatchTest", "RequestMetaInvalid", "fix_sdk", "R1", ["Q1a", "Q1b"]},
               {"MCP.Transport.StreamableHTTPStatelessTest", "RequestMetaInvalid", "fix_sdk",
                "R1", ["Q1a", "Q1b"]},
               {"MCP.Transport.SubscriptionsStreamTest", "HttpServerMethodNotFound404", "fix_sdk",
                "R2", nil}
             ]

      resolved = record["decision_row"]["resolved"]

      assert {resolved["ruled_at"], resolved["answers"], resolved["disposition"],
              resolved["owner"]} ==
               {"MES-126 comment 29509", %{"Q2" => "YES", "Q3" => "YES"}, "fix_sdk", "MES-43"}
    end

    test "D4b's record closes bucket 4b", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]

      assert for(s <- record["sections"], do: {s["view"], s["closure"], s["owner"]}) == [
               {@v4b, "closed", "MES-127"}
             ]
    end

    # PM ratification on MES-127 (29430, Q1): extend_test where the unit reaches
    # the HTTP seam (StreamableHTTPStatelessTest), accept_bound below it.
    test "D4b's dispositions are the ratified ones, per edge", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]
      [%{"rows" => rows}] = record["sections"]

      by_module =
        rows
        |> Enum.map(&{&1["member"] |> String.split("/") |> hd(), &1["disposition"]})
        |> Enum.frequencies()

      assert by_module == %{
               {"MCP.Transport.StreamableHTTPStatelessTest", "extend_test"} => 2,
               {"MCP.Server.DispatchTest", "accept_bound"} => 2,
               {"MCP.Server.SubscriptionsDispatchTest", "accept_bound"} => 2
             }
    end

    # PM ratification on MES-127 (29430, Q4): R2 is REFERENCED, not re-routed.
    # Every D4b row points at a real D4a row that routes R2 as fix_sdk.
    test "each D4b row's R2 pointer resolves to D4a's fix_sdk row", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]
      [%{"rows" => rows}] = record["sections"]

      for r <- rows do
        ptr = r["root_cause"]["adjudicated_at"]
        assert r["root_cause"]["id"] == "R2"
        assert r["disposition"] != "fix_sdk"
        {:ok, target} = inputs.records[ptr["record"]]

        [hit] =
          for s <- target["sections"],
              s["view"] == ptr["view"],
              t <- s["rows"],
              A.key(t) == [ptr["member"], ptr["claim"], ptr["tag"]],
              do: t

        assert hit["disposition"] == "fix_sdk" and hit["disposition"] == ptr["disposition_there"]
        assert hit["root_cause"]["id"] == "R2"
      end
    end

    # PM ratification on MES-127 (29430, Q3): the standing (red, green, :full)
    # escalation, divergent_despite_agreement, is a record NEGATIVE. G32 does not
    # check it, so gate 5 RECOMPUTES it from the crosswalk: recorded == measured.
    test "D4b's divergent_despite_agreement zero is measured, not held", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]
      [neg] = Enum.filter(record["negatives"], &(&1["id"] == "divergent_despite_agreement"))
      crosswalk = @crosswalk |> File.read!() |> Jason.decode!()

      matching =
        Enum.count(crosswalk["cells"], fn c ->
          c["verdicts"]["oc"] == "red" and c["verdicts"]["et"] == "green" and c["shape"] == "full"
        end)

      escalated =
        Enum.count(
          crosswalk["escalations"]["rows"],
          &String.contains?(&1["escalation"], "divergent_despite_agreement")
        )

      assert neg["count"] == %{
               "cells_matching" => matching,
               "cells_in_universe" => length(crosswalk["cells"]),
               "escalation_rows_with_this_reason" => escalated
             }
    end

    test "D2b's record closes bucket 2b", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2b]

      assert for(s <- record["sections"], do: {s["view"], s["closure"], s["owner"]}) == [
               {@v2b, "closed", "MES-128"}
             ]
    end

    # PM ratification on MES-128 (29444, Q1): per check, the disposition and the
    # level the missing test would be built at.
    test "D2b's dispositions and build levels are the ratified ones, per check",
         %{inputs: inputs} do
      by_check =
        for r <- d2b_rows(inputs), into: %{} do
          {r["tag"] |> String.split("/") |> List.last(), {r["disposition"], r["build_level"]}}
        end

      nine =
        for c <- ~w(colon_in_name control_char_name non_ascii_name space_in_name empty_header
                    array_header null_header duplicate_diff_case duplicate_same_case),
            into: %{},
            do: {"ClientRejectsInvalidTool_invalid_" <> c, {"extend_to_match", "mock_transport"}}

      assert by_check ==
               Map.merge(nine, %{
                 "ClientMcpMethodHeader_prompts_get" => {"extend_to_match", "live_http"},
                 "ClientMcpMethodHeader_resources_read" => {"extend_to_match", "live_http"},
                 "ClientDeclaresElicitationCapability" => {"build_test", "pure_unit"},
                 "MRTRClientJsonRpcIdDifferent" => {"extend_to_match", "mock_transport"},
                 "MRTRClientParallelIsolation" => {"build_test", "mock_transport"},
                 "DefaultResultTypeComplete" => {"build_test", "mock_transport"}
               })
    end

    # PM ratification on MES-128 (29444, Q2 (b)): the substitute echo. G32's
    # citation_drift holds the bytes; this holds what they SAY: the cited name is
    # the row's check and its status at the accepted run was SUCCESS. It guards
    # the adjudication's premise, not the view (the record says so).
    test "each D2b row cites its own check as SUCCESS at the accepted run", %{inputs: inputs} do
      rows = d2b_rows(inputs)
      assert rows != []

      for r <- rows do
        c = r["oc_status_at_accepted_run"]
        assert c["file"] == @in_scope
        assert A.verify(c, inputs.source_fun) == :ok
        name = r["tag"] |> String.split("/") |> List.last()

        assert Regex.run(~r/"name": "([^"]+)",\s*"status": "([A-Z]+)"/, c["bytes"],
                 capture: :all_but_first
               ) == [name, "SUCCESS"],
               name
      end
    end

    test "the D2b substitute-echo pin refuses another check's line and a non-SUCCESS status",
         %{inputs: inputs} do
      [r1, r2 | _] = d2b_rows(inputs)
      swapped = Map.put(r1, "oc_status_at_accepted_run", r2["oc_status_at_accepted_run"])
      name = r1["tag"] |> String.split("/") |> List.last()
      [cited, _] = status_echo(swapped)
      refute cited == name

      failed =
        update_in(
          r1,
          ["oc_status_at_accepted_run", "bytes"],
          &String.replace(&1, "SUCCESS", "FAILURE")
        )

      assert status_echo(failed) == [name, "FAILURE"]
    end

    # MES-111 point 1, owned by MES-128: bucket 2b's population sentence is the
    # predicate verbatim, and the record never renders a check here as lacking a
    # test (a check may be covered outside ET-CC). Quoted `bytes` are exempt:
    # they are other files' text, and the anchor itself quotes the rule.
    test "rendering guard: D2b's, D2a-i's and D2a-ii's population sentences are the predicate verbatim",
         %{inputs: inputs} do
      for f <- [@d2b, @d2ai] do
        {:ok, record} = inputs.records[f]
        assert rendering_defects(record) == [], f
        assert A.verify(record["rendering_guard"]["anchor"], inputs.source_fun) == :ok
        assert record["rendering_guard"]["anchor"]["bytes"] =~ @population_sentence
      end

      # D2a-ii keeps D2a-i's anchor by reference (PM 29491, F3) and cites the
      # view's own title, whose wording it records rather than resolves.
      {:ok, ii} = inputs.records[@d2aii]
      assert rendering_defects(ii) == []
      assert ii["rendering_guard"]["anchor_ref"] =~ "D2a-i's rendering_guard.anchor"
      assert A.verify(ii["rendering_guard"]["view_title"], inputs.source_fun) == :ok
    end

    test "rendering guard: goes red on 'untested', and on a paraphrase", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2b]

      at = fn rec, sentence ->
        put_in(rec, ["sections", Access.at(0), "population_sentence"], sentence)
      end

      assert rendering_defects(at.(record, "OC check with no ET-CC member match (untested)")) !=
               []

      assert rendering_defects(at.(record, "Untested OC checks")) != []
      assert rendering_defects(at.(record, "OC checks with no ET-CC test")) != []

      prose = put_in(record, ["what_bucket_2b_is"], "These checks are UNTESTED.")
      assert rendering_defects(prose) != []

      quoted = put_in(record, ["rendering_guard", "anchor", "bytes"], "never \"untested\"")
      assert rendering_defects(quoted) == []
    end

    # A2d: the matched client checks reconcile with 5b and the escalations, by
    # arithmetic AND by set comparison, over a universe read from the locator,
    # not from the 2b view. recorded == measured.
    test "D2b's client-universe negative is measured, not held", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2b]
      [neg] = Enum.filter(record["negatives"], &(&1["id"] == "client_universe_reconciles"))

      universe =
        for r <- json(@locator)["rows"], r["leg"] == "client", do: r["token"]

      cells = for c <- json(@crosswalk)["cells"], client?(c["tag"]), do: c["tag"]
      matched = MapSet.new(cells)
      in_2b = for r <- json(@v2b)["rows"], do: r["tag"]
      rows_5b = for r <- json(@v5b)["rows"], do: r["tag"]
      esc = for r <- json(@ves)["rows"], client?(r["tag"]), do: r["tag"]
      set_2b = MapSet.new(in_2b)
      set_5b = MapSet.new(rows_5b)
      set_u = MapSet.new(universe)

      assert length(universe) == MapSet.size(set_u)

      assert neg["count"] == %{
               "client_universe" => length(universe),
               "bucket_2b" => length(in_2b),
               "matched_client_checks" => MapSet.size(matched),
               "client_cells" => length(cells),
               "bucket_5b_rows" => length(rows_5b),
               "bucket_5b_distinct_checks" => MapSet.size(set_5b),
               "escalated_client_rows" => length(esc),
               "escalated_client_checks" => esc |> MapSet.new() |> MapSet.size()
             }

      relations = %{
        "bucket_2b_and_matched_disjoint" => MapSet.disjoint?(set_2b, matched),
        "bucket_2b_union_matched_equals_universe" => MapSet.union(set_2b, matched) == set_u,
        "matched_equals_bucket_5b_checks" => matched == set_5b,
        "escalated_client_checks_within_bucket_5b" => MapSet.subset?(MapSet.new(esc), set_5b)
      }

      assert neg["set_relations"] == relations
      assert Enum.all?(Map.values(relations))
      assert length(rows_5b) + length(esc) == length(cells)
      assert length(in_2b) + MapSet.size(matched) == length(universe)
    end

    # The two MRTR negatives' universe: every resolver-configured unit under
    # test/. A new one moves this and forces the negatives to be re-examined.
    test "D2b's MRTR negatives' universe is measured, by file", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2b]

      [neg] =
        Enum.filter(
          record["negatives"],
          &(&1["id"] == "no_unit_runs_a_concurrent_call_beside_an_mrtr_flow")
        )

      # Built, not written, so this file does not count itself.
      needle = "on_input_required" <> ":"

      measured =
        for f <- Path.wildcard("test/**/*.exs"),
            n = f |> File.read!() |> String.split(needle) |> length() |> Kernel.-(1),
            n > 0,
            into: %{},
            do: {f, n}

      assert neg["universe_by_file"] == measured
      assert length(neg["units"]) == measured |> Map.values() |> Enum.sum()
    end

    # --- D2a-i (MES-129): the MRTR slice of bucket 2a, an OPEN section ---

    test "D2a-i's record holds one OPEN section on bucket 2a, owned by MES-130", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]

      assert for(s <- record["sections"], do: {s["view"], s["closure"], s["owner"]}) == [
               {@v2a, "open", "MES-130"}
             ]
    end

    # The brief: the slice is declared by a selector over the view, so the
    # D2a-i / D2a-ii partition is checkable and not hand-listed. G32 cannot see
    # a selector; this holds it, both ways.
    test "D2a-i's selector is the pinned one, and its rows EQUAL the selector's result",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]
      assert Map.take(record["selector"], ~w(field segment starts_with)) == @d2ai_selector
      assert selector_equality(d2ai_rows(inputs), json(@v2a)["rows"], @d2ai_selector) == :ok
    end

    test "the selector equality refuses a non-MRTR 2a row and a dropped MRTR row",
         %{inputs: inputs} do
      rows = d2ai_rows(inputs)
      view_rows = json(@v2a)["rows"]
      [other | _] = Enum.reject(view_rows, &(&1 in selected(view_rows, @d2ai_selector)))
      planted = rows ++ [%{"member" => nil, "claim" => nil, "tag" => other["tag"]}]

      assert {:error, {:rows_differ, [[nil, nil, tag]], []}} =
               selector_equality(planted, view_rows, @d2ai_selector)

      assert tag == other["tag"]
      refute String.starts_with?(Enum.at(String.split(tag, "/"), 1), "input-required-result-")

      [first | rest] = rows

      assert {:error, {:rows_differ, [], [dropped]}} =
               selector_equality(rest, view_rows, @d2ai_selector)

      assert dropped == A.key(first)
    end

    # PM ratification on MES-129 (29460, Q1 and Q3): per check, the disposition
    # and the level.
    test "D2a-i's dispositions and build levels are the ratified ones, per check",
         %{inputs: inputs} do
      by_check =
        for r <- d2ai_rows(inputs), into: %{} do
          [_, scenario, _, name] = String.split(r["tag"], "/")
          {{scenario, name}, {r["disposition"], r["build_level"]}}
        end

      ir = &("input-required-result-" <> &1)
      extend = {"extend_to_match", "plug"}
      blocked = {"blocked_on_sdk_gap", "plug"}

      green_wsv =
        for s <- ~w(basic-elicitation basic-list-roots basic-sampling capability-check
                    ignore-extra-params missing-input-response multi-round
                    multiple-input-requests result-type tampered-state
                    unsupported-methods validate-input),
            into: %{},
            do: {{ir.(s), "WireSchemaValid"}, extend}

      assert by_check ==
               Map.merge(green_wsv, %{
                 {ir.("basic-elicitation"), "InputRequiredResultElicitationIncomplete"} => extend,
                 {ir.("basic-elicitation"), "InputRequiredResultElicitationComplete"} => extend,
                 {ir.("basic-sampling"), "InputRequiredResultSamplingIncomplete"} => extend,
                 {ir.("basic-sampling"), "InputRequiredResultSamplingComplete"} => extend,
                 {ir.("basic-list-roots"), "InputRequiredResultListRootsIncomplete"} => extend,
                 {ir.("basic-list-roots"), "InputRequiredResultListRootsComplete"} => extend,
                 {ir.("multiple-input-requests"), "InputRequiredResultMultipleInputsIncomplete"} =>
                   extend,
                 {ir.("multiple-input-requests"), "InputRequiredResultMultipleInputsComplete"} =>
                   extend,
                 {ir.("multi-round"), "InputRequiredResultMultiRoundR2"} => extend,
                 {ir.("multi-round"), "InputRequiredResultMultiRoundR3"} => extend,
                 {ir.("capability-check"), "RespectClientCapabilities"} => extend,
                 {ir.("unsupported-methods"), "NotOnUnsupportedRequests"} =>
                   {"extend_to_match", "pure_unit"},
                 {ir.("non-tool-request"), "InputRequiredResultNonToolIncomplete"} => blocked,
                 {ir.("non-tool-request"), "WireSchemaValid"} => blocked,
                 {ir.("tampered-state"), "RejectTamperedState"} => blocked,
                 {ir.("missing-input-response"), "InputRequiredResultMissingResponseRerequests"} =>
                   blocked,
                 {ir.("validate-input"), "ValidateInputResponses"} => blocked,
                 {ir.("validate-input"), "ErrorOnProtocolError"} => blocked
               })
    end

    # The substitute echo, as D2b's, with the window widened to the scenario line
    # because the name and status lines recur (WireSchemaValid, once per
    # scenario). The FAILURE rows are exactly the non-tool pair, both blocked.
    test "each D2a-i row cites its own check's status at the accepted run", %{inputs: inputs} do
      rows = d2ai_rows(inputs)
      assert length(rows) == 30

      statuses =
        for r <- rows do
          c = r["oc_status_at_accepted_run"]
          assert c["file"] == @in_scope
          assert A.verify(c, inputs.source_fun) == :ok
          [_, scenario, _, name] = String.split(r["tag"], "/")
          assert [^scenario, ^name, status] = census_echo(r), r["tag"]
          {scenario, name, status, r["disposition"]}
        end

      failed = for {s, n, "FAILURE", d} <- statuses, do: {s, n, d}

      assert Enum.sort(failed) == [
               {"input-required-result-non-tool-request", "InputRequiredResultNonToolIncomplete",
                "blocked_on_sdk_gap"},
               {"input-required-result-non-tool-request", "WireSchemaValid", "blocked_on_sdk_gap"}
             ]

      assert Enum.frequencies_by(statuses, &elem(&1, 2)) == %{"SUCCESS" => 28, "FAILURE" => 2}
    end

    test "the D2a-i status pin refuses another scenario's window and a changed status",
         %{inputs: inputs} do
      rows = d2ai_rows(inputs)
      wsv = Enum.filter(rows, &String.ends_with?(&1["tag"], "/WireSchemaValid"))
      [w1, w2 | _] = wsv
      swapped = Map.put(w1, "oc_status_at_accepted_run", w2["oc_status_at_accepted_run"])
      [scenario, "WireSchemaValid", _] = census_echo(swapped)
      refute scenario == Enum.at(String.split(w1["tag"], "/"), 1)

      flipped =
        update_in(
          w1,
          ["oc_status_at_accepted_run", "bytes"],
          &String.replace(&1, "SUCCESS", "FAILURE")
        )

      assert [_, _, "FAILURE"] = census_echo(flipped)
    end

    # PM ratification on MES-129 (29460, Q2): why_green is REQUIRED where the
    # status is SUCCESS and the disposition is blocked_on_sdk_gap.
    test "why_green is present, and holds its bytes, on every SUCCESS blocked row",
         %{inputs: inputs} do
      owed = Enum.filter(d2ai_rows(inputs), &why_green_owed?/1)

      assert owed |> Enum.map(&(&1["tag"] |> String.split("/") |> List.last())) |> Enum.sort() ==
               ~w(ErrorOnProtocolError InputRequiredResultMissingResponseRerequests RejectTamperedState ValidateInputResponses)

      assert why_green_defects(d2ai_rows(inputs), inputs.source_fun) == []
    end

    test "the why_green pin refuses a SUCCESS blocked row without it", %{inputs: inputs} do
      rows = d2ai_rows(inputs)
      [r | _] = Enum.filter(rows, &why_green_owed?/1)
      planted = Enum.map(rows, &if(&1 == r, do: Map.delete(&1, "why_green"), else: &1))
      assert why_green_defects(planted, inputs.source_fun) == [r["tag"]]
    end

    # PM ruling on MES-129 (29468, B1, superseding 29460's set): every row
    # whose remedy cannot land until D4a's inputRequests object-shape fix lands
    # points at D4a's ONE fix_sdk row, by its derived key, so the fix is counted
    # once. Every row that does not carry it has its reading recorded, so the
    # criterion and the set are held against each other in both directions.
    test "each D2a-i depends_on_fix resolves to D4a's fix_sdk row, on exactly the pinned rows",
         %{inputs: inputs} do
      rows = d2ai_rows(inputs)
      {carrying, rest} = Enum.split_with(rows, &Map.has_key?(&1, "depends_on_fix"))
      name = &(&1["tag"] |> String.split("/") |> List.last())

      names = carrying |> Enum.map(name) |> Enum.frequencies()

      assert names == %{
               "WireSchemaValid" => 13,
               "InputRequiredResultElicitationIncomplete" => 1,
               "InputRequiredResultElicitationComplete" => 1,
               "InputRequiredResultMultiRoundR2" => 1,
               "InputRequiredResultMultiRoundR3" => 1,
               "RejectTamperedState" => 1,
               "InputRequiredResultSamplingIncomplete" => 1,
               "InputRequiredResultSamplingComplete" => 1,
               "InputRequiredResultListRootsIncomplete" => 1,
               "InputRequiredResultListRootsComplete" => 1,
               "InputRequiredResultMultipleInputsIncomplete" => 1,
               "InputRequiredResultMultipleInputsComplete" => 1
             }

      {:ok, record} = inputs.records[@d2ai]
      not_carrying = record["depends_on_fix_statement"]["not_carrying"]
      assert rest |> Enum.map(name) |> Enum.sort() == not_carrying |> Map.keys() |> Enum.sort()
      assert Enum.all?(Map.values(not_carrying), &(is_binary(&1) and &1 != ""))

      for r <- carrying do
        ptr = r["depends_on_fix"]
        assert r["disposition"] != "fix_sdk"
        {:ok, target} = inputs.records[ptr["record"]]

        [hit] =
          for s <- target["sections"],
              s["view"] == ptr["view"],
              t <- s["rows"],
              A.key(t) == [ptr["member"], ptr["claim"], ptr["tag"]],
              do: t

        assert hit["disposition"] == "fix_sdk" and ptr["disposition_there"] == "fix_sdk"
        assert hit["root_cause"]["id"] == ptr["root_cause_there"]
      end
    end

    # PM ratification on MES-129 (29460, Q1, the tightening): each gap is owned
    # by MES-43 and cited in this tree by address and bytes.
    test "each blocked D2a-i row names MES-43 and cites its gap's record here", %{inputs: inputs} do
      for r <- d2ai_rows(inputs), r["disposition"] == "blocked_on_sdk_gap" do
        gap = r["sdk_gap"]
        assert gap["owner"] == "MES-43"
        assert gap["owner_record"] =~ ~r/^MES-43 (body|comment 29459)/
        assert A.verify(gap["record"], inputs.source_fun) == :ok

        assert gap["record"]["file"] in ~w(docs/sprint_4_issues.md conformance/request_state.ex)
      end
    end

    # CR findings B2 (29467) and B3 (29471) on MES-129, both accepted by the PM
    # (29468, 29472): the continuation-drop fix alone unblocks neither
    # ErrorOnProtocolError nor ValidateInputResponses, because MES-43 comment
    # 29464's validator covers a null AND a malformed inputResponses. Each row
    # names BOTH MES-43 records and its remedy states both preconditions.
    test "D2a-i's ErrorOnProtocolError and ValidateInputResponses name both MES-43 gaps",
         %{inputs: inputs} do
      suffixes = ["/ErrorOnProtocolError", "/ValidateInputResponses"]
      rows = for r <- d2ai_rows(inputs), String.ends_with?(r["tag"], suffixes), do: r
      assert length(rows) == length(suffixes)

      for r <- rows do
        assert r["sdk_gap"]["owner_record"] =~ "comment 29459"
        assert r["sdk_gap"]["owner_record"] =~ "comment 29464"
        assert r["remedy"] =~ "29459"
        assert r["remedy"] =~ "29464"
      end
    end

    # The closure rule (PM, MES-129 comment 29472): every landing condition a
    # remedy states is one of the records the row cites, and every cited record
    # is a condition the remedy states. lands_when is derived here from the
    # cited records alone, then held against the record's lands_when and against
    # the remedy's tokens, both ways.
    test "D2a-i's remedies state exactly the landing conditions their rows cite",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]
      conds = record["landing_conditions"]["conditions"]
      rows = d2ai_rows(inputs)

      for r <- rows do
        assert r["lands_when"] == d2ai_derived(r, conds), r["tag"]

        for {id, c} <- conds do
          assert String.contains?(r["remedy"], c["remedy_token"]) == id in r["lands_when"],
                 "#{r["tag"]}: #{id}"
        end
      end

      # The population the rule governs: every blocked row and every
      # depends_on_fix row, and no other.
      governed =
        for r <- rows,
            r["disposition"] == "blocked_on_sdk_gap" or Map.has_key?(r, "depends_on_fix"),
            do: r["tag"]

      assert Enum.sort(governed) == Enum.sort(for r <- rows, r["lands_when"] != [], do: r["tag"])

      # No condition in the catalog is dead.
      used = rows |> Enum.flat_map(& &1["lands_when"]) |> MapSet.new()
      assert used == MapSet.new(Map.keys(conds))
    end

    # CR finding B5 (29477) on MES-129, accepted by the PM (29478): the closure
    # unit above derives through the record's own catalogue, so the catalogue
    # is pinned here literally, as the selector is. A condition added to the
    # record, with rows and remedies to match, fails this pin until it is edited.
    test "D2a-i's landing-condition catalogue is exactly the pinned one", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]

      pinned =
        for {id, c} <- record["landing_conditions"]["conditions"],
            into: %{},
            do: {id, {c["owner_record_phrase"], c["remedy_token"]}}

      assert pinned == %{
               "mes43_gap1" => {"'Gap 1 —", "(MES-43 body, Gap 1)"},
               "mes43_gap2" => {"'Gap 2 —", "(MES-43 body, Gap 2)"},
               "mes43_29459_first_bullet" =>
                 {"comment 29459, first bullet", "(MES-43 comment 29459, first bullet)"},
               "mes43_29464" => {"comment 29464", "(MES-43 comment 29464)"},
               "d4a_fix_sdk" => {nil, "depends_on_fix"}
             }
    end

    # CR finding B4 (29477) on MES-129 and PM ruling 29478, option (i): the
    # owning measurement attributes NonToolIncomplete to Gap 1 alone, and the
    # non-tool generic validator's remedy bypasses complete/1, so the overwrite
    # is its root_cause_record and not one of its landing conditions.
    test "D2a-i's non-tool pair lands on Gap 1, not on the resultType overwrite",
         %{inputs: inputs} do
      by_name = Map.new(d2ai_rows(inputs), &{&1["tag"], &1})
      ir = &"oc:server/input-required-result-non-tool-request/#{&1}"

      nt = by_name[ir.("sep-2322-non-tool-incomplete/InputRequiredResultNonToolIncomplete")]
      ws = by_name[ir.("wire-schema-valid/WireSchemaValid")]

      assert nt["lands_when"] == ["mes43_gap1"]
      assert ws["lands_when"] == ["d4a_fix_sdk", "mes43_gap1"]

      rcr = ws["root_cause"]["root_cause_record"]
      assert rcr["owner_record"] =~ "comment 29459, second bullet"
      assert A.verify(rcr["record"], inputs.source_fun) == :ok
      assert A.verify(rcr["code"], inputs.source_fun) == :ok
    end

    # The generic validator's rows are one validator repeated, reported apart
    # from the substantive ones, grouped by the emitting site the LOCATOR
    # records for each check.
    test "D2a-i's emitting-site grouping is measured from the locator", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]
      tags = MapSet.new(d2ai_rows(inputs), & &1["tag"])
      sites = for r <- json(@locator)["rows"], r["token"] in tags, do: {r["token"], r["sites"]}
      assert length(sites) == MapSet.size(tags)

      {generic, substantive} =
        Enum.split_with(sites, fn {_, ss} ->
          Enum.map(ss, & &1["byte_span"]) == [[325_368, 325_721]]
        end)

      e = record["emitting_sites"]
      assert e["repeated_generic_validator"]["site_byte_span"] == [325_368, 325_721]
      assert e["repeated_generic_validator"]["rows"] == length(generic)
      assert Enum.all?(generic, fn {t, _} -> String.ends_with?(t, "/WireSchemaValid") end)
      assert e["substantive"]["rows"] == length(substantive)

      assert e["substantive"]["scenarios"] ==
               substantive
               |> Enum.map(fn {t, _} -> Enum.at(String.split(t, "/"), 1) end)
               |> Enum.uniq()
               |> length()
    end

    # A7: a green a null server also earns is not evidence. Recomputed from the
    # null-implementation control: a check passed the null run iff it is not
    # among the scenario's failed checks, the scenario's SUCCESS count is its
    # total less its failures, and it is the generic validator or the scenario
    # failed nothing (a check emitted only after another passes cannot be the
    # unnamed SUCCESS where that other failed).
    test "the D2a-i rows carrying null_passability are exactly those the null control passes",
         %{inputs: inputs} do
      null = json("docs/conformance/server-2026-07-28-null-control.json")["scenarios"]

      passed? = fn scenario, name ->
        [sc] =
          Enum.filter(null, &String.starts_with?(&1["artefact_dir"] || "", "server-#{scenario}-"))

        failed = for f <- sc["failed_checks"] || [], do: f["name"]
        c = sc["checks"]

        c["SUCCESS"] >= 1 and c["SUCCESS"] == c["total"] - length(failed) and name not in failed and
          (name == "WireSchemaValid" or failed == [])
      end

      rows = d2ai_rows(inputs)

      for r <- rows do
        [_, scenario, _, name] = String.split(r["tag"], "/")
        assert Map.has_key?(r, "null_passability") == passed?.(scenario, name), r["tag"]

        if c = get_in(r, ["null_passability", "null_control"]) do
          assert A.verify(c, inputs.source_fun) == :ok
          assert c["bytes"] =~ ~s("artefact_dir": "server-#{scenario}-)
        end
      end

      assert Enum.count(rows, &Map.has_key?(&1, "null_passability")) == 16
    end

    # A2d: the MRTR universe from the LOCATOR (not the 2a view) is this slice
    # and the checks carrying an edge, disjointly. recorded == measured.
    test "D2a-i's MRTR-universe negative is measured, not held", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]
      [neg] = Enum.filter(record["negatives"], &(&1["id"] == "mrtr_universe_reconciles"))

      universe =
        for r <- json(@locator)["rows"],
            r["leg"] == "server",
            String.starts_with?(r["scenario"], "input-required-result-"),
            do: r["token"]

      slice = MapSet.new(d2ai_rows(inputs), & &1["tag"])

      edged =
        for c <- json(@crosswalk)["cells"], c["tag"] in universe, into: MapSet.new(), do: c["tag"]

      escalated =
        for r <- json(@ves)["rows"], r["tag"] in universe, into: MapSet.new(), do: r["tag"]

      set_u = MapSet.new(universe)
      assert length(universe) == MapSet.size(set_u)

      assert neg["count"] == %{
               "mrtr_universe" => length(universe),
               "slice" => MapSet.size(slice),
               "matched" => MapSet.size(edged),
               "matched_escalated" => MapSet.size(escalated)
             }

      relations = %{
        "slice_and_matched_disjoint" => MapSet.disjoint?(slice, edged),
        "slice_union_matched_equals_universe" => MapSet.union(slice, edged) == set_u
      }

      assert neg["set_relations"] == relations
      assert Enum.all?(Map.values(relations))
      assert MapSet.subset?(escalated, edged)
    end

    # The covered_elsewhere universe, recomputed from the register: every
    # non-ET-CC row whose test body touches MRTR. A new such unit moves this
    # and forces the "none" readings to be re-examined.
    test "D2a-i's covered-elsewhere universe is measured from the register", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]
      [neg] = Enum.filter(record["negatives"], &(&1["id"] == "covered_elsewhere_universe"))
      assert neg["units"] == mrtr_non_etcc_units()
      assert neg["units"] != []

      for r <- d2ai_rows(inputs),
          u <- r["covered_elsewhere"]["units"] || [],
          do: assert(u["register_key"] in neg["units"])
    end

    # PM ratification on MES-129 (29460, condition (b)): the check the harness
    # emits only after the non-tool incomplete check passes is absent from the
    # population, and the record says so.
    test "InputRequiredResultNonToolComplete is in neither the locator nor bucket 2a",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2ai]

      assert Enum.any?(
               record["negatives"],
               &(&1["id"] == "non_tool_complete_is_not_in_the_population")
             )

      absent = "InputRequiredResultNonToolComplete"
      refute Enum.any?(json(@locator)["rows"], &(&1["name"] == absent))
      refute Enum.any?(json(@v2a)["rows"], &String.ends_with?(&1["tag"], "/" <> absent))
    end

    # --- D2a-ii (MES-130): the rest of bucket 2a, a CLOSED section ---

    test "D2a-ii's record holds one CLOSED section on bucket 2a", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      assert for(s <- record["sections"], do: {s["view"], s["closure"]}) == [{@v2a, "closed"}]
    end

    # The MES-130 brief: the slice is declared by the complement of D2a-i's
    # selector, pinned literally, and the section EQUALS its result both ways.
    test "D2a-ii's selector is the pinned one, and its rows EQUAL the selector's result",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      assert Map.take(record["selector"], ~w(field segment not_starts_with)) == @d2aii_selector
      assert selector_equality(d2aii_rows(inputs), json(@v2a)["rows"], @d2aii_selector) == :ok
    end

    # The two selectors PARTITION the view: computed over the view, disjoint,
    # with union equal to the view. And no tag can satisfy both, because they
    # test the same segment against the same prefix, one negated.
    test "the D2a-i and D2a-ii selectors partition bucket 2a, and the sections meet them",
         %{inputs: inputs} do
      view_rows = json(@v2a)["rows"]
      assert partition(d2ai_rows(inputs), d2aii_rows(inputs), view_rows) == :ok

      i = selected(view_rows, @d2ai_selector) |> MapSet.new(&A.key/1)
      ii = selected(view_rows, @d2aii_selector) |> MapSet.new(&A.key/1)
      assert MapSet.disjoint?(i, ii)
      assert MapSet.union(i, ii) == MapSet.new(view_rows, &A.key/1)
      assert MapSet.size(i) == 30 and MapSet.size(ii) == 48

      assert @d2ai_selector["starts_with"] == @d2aii_selector["not_starts_with"]
      assert @d2ai_selector["segment"] == @d2aii_selector["segment"]
      assert @d2ai_selector["field"] == @d2aii_selector["field"]
    end

    test "the partition refuses a row planted into both slices, and a view row in neither",
         %{inputs: inputs} do
      view_rows = json(@v2a)["rows"]
      i = d2ai_rows(inputs)
      [ii_first | ii_rest] = ii = d2aii_rows(inputs)

      assert partition(i ++ [ii_first], ii, view_rows) == {:error, {:overlap, [A.key(ii_first)]}}
      assert partition(i, ii_rest, view_rows) == {:error, {:gap, [A.key(ii_first)]}}

      # ...and each selector-equality unit names the same row.
      assert {:error, {:rows_differ, [k], []}} =
               selector_equality(i ++ [ii_first], view_rows, @d2ai_selector)

      assert k == A.key(ii_first)

      assert {:error, {:rows_differ, [], [^k]}} =
               selector_equality(ii_rest, view_rows, @d2aii_selector)
    end

    # PM ratification on MES-130 (29491): per check, the disposition and the level.
    test "D2a-ii's dispositions and build levels are the ratified ones, per check",
         %{inputs: inputs} do
      got =
        for r <- d2aii_rows(inputs), into: %{} do
          [_ | rest] = String.split(r["tag"], "/")
          {Enum.join(rest, "/"), {r["disposition"], r["build_level"]}}
        end

      ss = &("server-stateless/sep-2575-" <> &1)
      blocked = {"blocked_on_sdk_gap", "plug"}
      # MES-136: the PO's ruling (MES-126 29509) moved the seven PO rows to
      # blocked_on_sdk_gap, plug where R2 is a condition (PM ratification 29534, Q2).
      ruled_unit = {"blocked_on_sdk_gap", "pure_unit"}
      ext = &{"extend_to_match", &1}
      build = &{"build_test", &1}

      wsv =
        for {s, level} <- [
              {"caching", "plug"},
              {"completion-complete", "mock_transport"},
              {"prompts-get-embedded-resource", "mock_transport"},
              {"prompts-get-simple", "mock_transport"},
              {"prompts-get-with-args", "mock_transport"},
              {"prompts-get-with-image", "mock_transport"},
              {"prompts-list", "mock_transport"},
              {"resources-list", "mock_transport"},
              {"resources-read-binary", "plug"},
              {"resources-read-text", "plug"},
              {"resources-templates-read", "plug"},
              {"sep-2164-resource-not-found", "mock_transport"},
              {"tools-call-audio", "mock_transport"},
              {"tools-call-error", "mock_transport"},
              {"tools-call-mixed-content", "mock_transport"},
              {"tools-list", "plug"}
            ],
            into: %{},
            do: {s <> "/wire-schema-valid/WireSchemaValid", ext.(level)}

      assert got ==
               wsv
               |> Map.merge(%{
                 "tools-call-with-progress/wire-schema-valid/WireSchemaValid" => build.("plug"),
                 ss.("http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-meta") =>
                   blocked,
                 ss.(
                   "http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-protocol-version"
                 ) => blocked,
                 ss.(
                   "http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-client-capabilities"
                 ) => blocked,
                 ss.("request-meta-invalid-missing-protocol-version/RequestMetaInvalid") =>
                   ruled_unit,
                 ss.("request-meta-invalid-missing-client-capabilities/RequestMetaInvalid") =>
                   ruled_unit,
                 ss.("server-unsupported-version-error/ServerUnsupportedVersionError") =>
                   ruled_unit,
                 ss.("http-server-unsupported-version-400/HttpServerUnsupportedVersion400") =>
                   blocked,
                 ss.(
                   "http-server-method-not-found-404-resources-subscribe/HttpServerMethodNotFound404resourcessubscribe"
                 ) => blocked,
                 ss.(
                   "http-server-method-not-found-404-resources-unsubscribe/HttpServerMethodNotFound404resourcesunsubscribe"
                 ) => blocked,
                 ss.("missing-capability-http-400/MissingCapabilityHttp400") => blocked,
                 ss.("server-rejects-undeclared-capability/ServerRejectsUndeclaredCapability") =>
                   blocked,
                 ss.("http-server-header-mismatch-400/HttpServerHeaderMismatch400") => blocked,
                 "sep-2164-resource-not-found/sep-2164-data-uri/ResourcesNotFoundDataUri" =>
                   {"blocked_on_sdk_gap", "mock_transport"},
                 "caching/sep-2549-prompts-list-caching-hints/PromptsListCachingHints" =>
                   ext.("plug"),
                 "caching/sep-2549-resources-list-caching-hints/ResourcesListCachingHints" =>
                   ext.("plug"),
                 "caching/sep-2549-resources-templates-list-caching-hints/ResourcesTemplatesListCachingHints" =>
                   ext.("plug"),
                 "caching/sep-2549-resources-read-caching-hints/ResourcesReadCachingHints" =>
                   ext.("plug"),
                 "dns-rebinding-protection/localhost-host-valid-accepted/LocalhostHostAccepted" =>
                   ext.("plug"),
                 "prompts-get-with-args/prompts-get-with-args/PromptsGetWithArgs" =>
                   ext.("mock_transport"),
                 "resources-read-binary/resources-read-binary/ResourcesReadBinary" =>
                   ext.("mock_transport"),
                 "resources-templates-read/resources-templates-read/ResourcesTemplateRead" =>
                   ext.("mock_transport"),
                 "sep-2164-resource-not-found/sep-2164-no-empty-contents/ResourcesNotFoundNoEmptyContents" =>
                   ext.("mock_transport"),
                 "server-sse-multiple-streams/server-accepts-multiple-post-streams/ServerAcceptsMultiplePostStreams" =>
                   ext.("live_http"),
                 "server-sse-multiple-streams/server-sse-streams-functional/ServerSSEStreamsFunctional" =>
                   build.("live_http"),
                 ss.(
                   "http-server-no-independent-requests-on-stream/HttpServerNoIndependentRequestsOnStream"
                 ) => build.("plug"),
                 ss.("server-declares-prompts-in-discover/ServerDeclaresPromptsInDiscover") =>
                   ext.("pure_unit"),
                 ss.("server-no-log-without-loglevel/ServerNoLogWithoutLogLevel") =>
                   build.("plug"),
                 ss.(
                   "server-sends-prompts-list-changed-on-subscription/ServerSendsPromptsListChangedOnSubscription"
                 ) => ext.("live_http"),
                 ss.(
                   "server-sends-tools-list-changed-on-subscription/ServerSendsToolsListChangedOnSubscription"
                 ) => ext.("live_http"),
                 "tools-call-with-progress/tools-call-with-progress/ToolsCallWithProgress" =>
                   build.("plug"),
                 "tools-list/tools-name-format/ToolsNameFormat" => ext.("plug")
               })
    end

    # The status premise: the census window from the scenario line through the
    # status line (the discriminator line inside it when the tag carries one).
    # The red rows are exactly the blocked rows; DataUri is the WARNING.
    test "each D2a-ii row cites its own check's status at the accepted run", %{inputs: inputs} do
      rows = d2aii_rows(inputs)
      assert length(rows) == 48

      statuses =
        for r <- rows do
          c = r["oc_status_at_accepted_run"]
          assert c["file"] == @in_scope
          assert A.verify(c, inputs.source_fun) == :ok
          [_, scenario, _, name_disc] = String.split(r["tag"], "/")
          [name | disc] = String.split(name_disc, "#")
          assert [^scenario, ^name, status] = census_echo(r), r["tag"]
          for d <- disc, do: assert(c["bytes"] =~ ~s("#{d}"\n), r["tag"])
          {r["disposition"], status}
        end

      assert Enum.frequencies(statuses) == %{
               {"blocked_on_sdk_gap", "FAILURE"} => 12,
               {"blocked_on_sdk_gap", "WARNING"} => 1,
               {"extend_to_match", "SUCCESS"} => 30,
               {"build_test", "SUCCESS"} => 5
             }

      [warn] = for r <- rows, List.last(census_echo(r)) == "WARNING", do: r["tag"]
      assert String.ends_with?(warn, "/ResourcesNotFoundDataUri")
    end

    # The brief: for every SUCCESS, record whether the SDK earned it or the
    # adapter did (why_green). A null-passable green says so and is no evidence.
    test "every SUCCESS D2a-ii row carries why_green, and its citations hold", %{inputs: inputs} do
      rows = d2aii_rows(inputs)
      green = Enum.filter(rows, &(List.last(census_echo(&1)) == "SUCCESS"))
      assert length(green) == 35
      assert d2aii_why_green_defects(rows, inputs.source_fun) == []

      assert green |> Enum.map(& &1["why_green"]["earned_by"]) |> Enum.frequencies() ==
               %{"sdk" => 10, "adapter" => 8, "none_null_passable" => 17}

      for r <- green,
          r["why_green"]["earned_by"] == "none_null_passable",
          do: assert(Map.has_key?(r, "null_passability"), r["tag"])
    end

    test "the D2a-ii why_green pin refuses a SUCCESS row without it, or with an unknown earner",
         %{inputs: inputs} do
      rows = d2aii_rows(inputs)
      [r | _] = Enum.filter(rows, &(List.last(census_echo(&1)) == "SUCCESS"))
      dropped = Enum.map(rows, &if(&1 == r, do: Map.delete(&1, "why_green"), else: &1))
      assert d2aii_why_green_defects(dropped, inputs.source_fun) == [r["tag"]]

      renamed =
        Enum.map(rows, &if(&1 == r, do: put_in(&1, ["why_green", "earned_by"], "luck"), else: &1))

      assert d2aii_why_green_defects(renamed, inputs.source_fun) == [r["tag"]]
    end

    # MES-130 29500, B1: ServerSSEStreamsFunctional was committed as earned_by
    # sdk with an adapter citation only, and the pin above admitted it. Every
    # SDK green now cites lib/; the committed shape is planted back and refused.
    test "an SDK-earned green must cite code under lib/, and SSEFunctional as committed is refused",
         %{inputs: inputs} do
      rows = d2aii_rows(inputs)
      sdk = Enum.filter(rows, &(get_in(&1, ["why_green", "earned_by"]) == "sdk"))
      assert length(sdk) == 10

      for r <- sdk,
          do: assert(Enum.any?(A.collect(r["why_green"]), &(&1["file"] =~ ~r/^lib\//)), r["tag"])

      [r] = Enum.filter(sdk, &String.ends_with?(&1["tag"], "/ServerSSEStreamsFunctional"))
      as_committed = Map.update!(r, "why_green", &Map.take(&1, ~w(earned_by statement adapter)))

      assert A.collect(as_committed["why_green"]) |> Enum.map(& &1["file"]) == [
               "conformance/server_adapter.exs"
             ]

      planted = Enum.map(rows, &if(&1 == r, do: as_committed, else: &1))
      assert d2aii_why_green_defects(planted, inputs.source_fun) == [r["tag"]]
    end

    # PM ratification on MES-130 (29491, Q1 and Q2): the R2 criterion, stated
    # once and applied to every row. The carrying rows point at D4a's ONE
    # fix_sdk R2 row by derived key, and every other row is read in not_carrying.
    test "each D2a-ii depends_on_fix resolves to D4a's fix_sdk R2 row, on exactly the pinned rows",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      rows = d2aii_rows(inputs)
      {carrying, rest} = Enum.split_with(rows, &Map.has_key?(&1, "depends_on_fix"))
      name = &(&1["tag"] |> String.split("/") |> List.last())

      assert carrying |> Enum.map(name) |> Enum.sort() ==
               Enum.sort(~w(
                 HttpServerMetaInvalid400#missing-meta
                 HttpServerMetaInvalid400#missing-protocol-version
                 HttpServerMetaInvalid400#missing-client-capabilities
                 HttpServerUnsupportedVersion400
                 HttpServerMethodNotFound404resourcessubscribe
                 HttpServerMethodNotFound404resourcesunsubscribe
                 MissingCapabilityHttp400
                 HttpServerHeaderMismatch400
               ))

      statement = record["depends_on_fix_statement"]
      not_carrying = statement["not_carrying"]

      assert rest |> Enum.map(& &1["tag"]) |> Enum.sort() ==
               not_carrying |> Map.keys() |> Enum.sort()

      assert Enum.all?(Map.values(not_carrying), &(is_binary(&1) and &1 != ""))
      assert statement["input_requests_criterion"]["carrying"] == []

      for r <- carrying do
        ptr = r["depends_on_fix"]
        assert r["disposition"] != "fix_sdk"
        {:ok, target} = inputs.records[ptr["record"]]

        [hit] =
          for s <- target["sections"],
              s["view"] == ptr["view"],
              t <- s["rows"],
              A.key(t) == [ptr["member"], ptr["claim"], ptr["tag"]],
              do: t

        assert hit["disposition"] == "fix_sdk" and ptr["disposition_there"] == "fix_sdk"
        assert hit["root_cause"]["id"] == "R2" and ptr["root_cause_there"] == "R2"
      end
    end

    # MES-136: the PO ruled Q1a, Q1b, Q2 and Q3 YES (MES-126 comment 29509), and
    # MES-43 carries the fixes (comment 29510). Each ruled row records the
    # ruling by address and still points at D4a's R1 rows by derived key, now
    # fix_sdk there, or at D4a's decision_row, now resolved there. Its
    # owner_record is its sdk_gap's.
    test "each D2a-ii ruled row cites the ruling, and its pointer resolves in D4a's record",
         %{inputs: inputs} do
      {:ok, d4a} = inputs.records[@d4a]
      ruled = for r <- d2aii_rows(inputs), Map.has_key?(r, "ruling"), do: r
      assert length(ruled) == 7

      qs =
        for r <- ruled, into: %{} do
          p = r["ruling"]
          assert r["disposition"] == "blocked_on_sdk_gap"

          assert {p["ruled_at"], p["answer"], p["owner"]} ==
                   {"MES-126 comment 29509", "YES", "MES-43"}

          assert p["owner_record"] == r["sdk_gap"]["owner_record"]
          assert p["owner_record"] =~ ~r/\AMES-43 comment 29510, the R[13] \/ Q/

          for ptr <- p["rows"] || [] do
            [hit] =
              for s <- d4a["sections"],
                  s["view"] == ptr["view"],
                  t <- s["rows"],
                  A.key(t) == [ptr["member"], ptr["claim"], ptr["tag"]],
                  do: t

            assert hit["disposition"] == "fix_sdk" and ptr["disposition_there"] == "fix_sdk"
            assert hit["ruling"]["ruled_at"] == p["ruled_at"]
            assert hit["root_cause"]["id"] == "R1" and ptr["root_cause_there"] == "R1"
          end

          if dr = p["decision_row"] do
            assert dr["record"] == @d4a and dr["field"] == "decision_row"
            assert dr["citation"] == d4a["decision_row"]["stated_at"]
            assert A.verify(dr["citation"], inputs.source_fun) == :ok
            resolved = d4a["decision_row"]["resolved"]
            assert {resolved["ruled_at"], resolved["disposition"]} == {p["ruled_at"], "fix_sdk"}
            assert resolved["answers"]["Q2"] == "YES"
          end

          assert (p["rows"] || []) != [] or p["decision_row"] != nil

          {r["tag"] |> String.split("/") |> Enum.drop(2) |> Enum.join("/"),
           {p["questions"], p["either"] == true}}
        end

      assert qs == %{
               "sep-2575-http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-meta" =>
                 {["Q1a", "Q1b"], true},
               "sep-2575-http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-protocol-version" =>
                 {["Q1a"], false},
               "sep-2575-http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-client-capabilities" =>
                 {["Q1b"], false},
               "sep-2575-request-meta-invalid-missing-protocol-version/RequestMetaInvalid" =>
                 {["Q1a"], false},
               "sep-2575-request-meta-invalid-missing-client-capabilities/RequestMetaInvalid" =>
                 {["Q1b"], false},
               "sep-2575-server-unsupported-version-error/ServerUnsupportedVersionError" =>
                 {["Q2"], false},
               "sep-2575-http-server-unsupported-version-400/HttpServerUnsupportedVersion400" =>
                 {["Q2"], false}
             }
    end

    # PM ratification on MES-130 (29491, Q2, Q3 and the R5/DataUri ruling): the
    # owners, and each gap cited in this tree by address and bytes.
    test "each blocked D2a-ii row names its ratified owner and cites its gap's record here",
         %{inputs: inputs} do
      owners =
        for r <- d2aii_rows(inputs), r["disposition"] == "blocked_on_sdk_gap", into: %{} do
          gap = r["sdk_gap"]
          assert A.verify(gap["record"], inputs.source_fun) == :ok

          {r["tag"] |> String.split("/") |> Enum.drop(2) |> Enum.join("/"),
           {gap["owner"], gap["record"]["file"]}}
        end

      # Keyed on the tag after its scenario, not its last segment: the two
      # RequestMetaInvalid rows share the last segment (MES-136, 29534).
      ss = &("sep-2575-" <> &1)
      sprint4 = {"MES-43", "docs/sprint_4_issues.md"}
      discover = {"MES-43", "lib/mcp/server/dispatch.ex"}

      assert owners == %{
               ss.(
                 "http-server-method-not-found-404-resources-subscribe/HttpServerMethodNotFound404resourcessubscribe"
               ) => sprint4,
               ss.(
                 "http-server-method-not-found-404-resources-unsubscribe/HttpServerMethodNotFound404resourcesunsubscribe"
               ) => sprint4,
               ss.("missing-capability-http-400/MissingCapabilityHttp400") => sprint4,
               ss.("server-rejects-undeclared-capability/ServerRejectsUndeclaredCapability") =>
                 sprint4,
               "sep-2164-data-uri/ResourcesNotFoundDataUri" => sprint4,
               ss.("http-server-header-mismatch-400/HttpServerHeaderMismatch400") =>
                 {"MES-62", "docs/conformance/report-2026-07-28.md"},
               ss.("http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-meta") =>
                 discover,
               ss.(
                 "http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-protocol-version"
               ) => discover,
               ss.(
                 "http-server-meta-invalid-400/HttpServerMetaInvalid400#missing-client-capabilities"
               ) => discover,
               ss.("http-server-unsupported-version-400/HttpServerUnsupportedVersion400") =>
                 discover,
               ss.("request-meta-invalid-missing-protocol-version/RequestMetaInvalid") =>
                 discover,
               ss.("request-meta-invalid-missing-client-capabilities/RequestMetaInvalid") =>
                 discover,
               ss.("server-unsupported-version-error/ServerUnsupportedVersionError") => discover
             }
    end

    # The closure rule, applied to D2a-ii with its own catalogue. lands_when is
    # derived from the cited records alone (sdk_gap.owner_record, read with the
    # row's ruling where a condition names ruled questions, and depends_on_fix),
    # then held against lands_when and the remedy's tokens, both
    # ways; every comment an owner_record names must be a catalogued phrase, and
    # every catalogued phrase it names must derive a condition for the row.
    test "D2a-ii's remedies state exactly the landing conditions their rows cite",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      conds = record["landing_conditions"]["conditions"]
      assert d2aii_closure_defects(d2aii_rows(inputs), conds) == []
    end

    test "D2a-ii's landing-condition catalogue is exactly the pinned one", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]

      pinned =
        for {id, c} <- record["landing_conditions"]["conditions"],
            into: %{},
            do:
              {id,
               {c["owner_record_phrase"], c["depends_on_fix_tag"], c["ruled_questions"],
                c["either"] == true, c["remedy_token"]}}

      r2 =
        "oc:server/server-stateless/sep-2575-http-server-method-not-found-404/HttpServerMethodNotFound404"

      assert pinned == %{
               "d4a_fix_sdk_r2" =>
                 {"comment 29410 (a)", r2, nil, false, "(D4a fix_sdk R2, depends_on_fix)"},
               "mes43_29490" => {"comment 29490", nil, nil, false, "(MES-43 comment 29490)"},
               "mes62_r4" => {"MES-62 body", nil, nil, false, "(MES-62 body, R4)"},
               "mes43_29510_q1a" =>
                 {"comment 29510", nil, ["Q1a"], false, "(MES-43 29510, R1 / Q1a)"},
               "mes43_29510_q1b" =>
                 {"comment 29510", nil, ["Q1b"], false, "(MES-43 29510, R1 / Q1b)"},
               "mes43_29510_q1a_or_q1b" =>
                 {"comment 29510", nil, ["Q1a", "Q1b"], true, "(MES-43 29510, R1 / Q1a or Q1b)"},
               "mes43_29510_q2" =>
                 {"comment 29510", nil, ["Q2"], false, "(MES-43 29510, R3 / Q2)"}
             }
    end

    # MES-136, the dead-condition rule (MES-129 round 3): the four PO-question
    # ids lost their users to the ruling (MES-126 29509) and left the catalogue.
    # Each, reinstated as it stood at 5794619, is refused as unused. The entries
    # are held byte-exact from that commit's record (git show
    # 5794619:docs/conformance/adjudications/adjudication-D2a-ii-2026-07-28.json,
    # landing_conditions.conditions), statement included (CR 29538 N1).
    @retired_po_conditions %{
      "po_q1a" => %{
        "owner" => "PO",
        "po_questions" => ["Q1a"],
        "remedy_token" => "(PO Q1a, MES-126 29420)",
        "statement" =>
          "The PO answers Q1a YES or discover-only: a missing _meta or protocolVersion is -32602 on server/discover."
      },
      "po_q1b" => %{
        "owner" => "PO",
        "po_questions" => ["Q1b"],
        "remedy_token" => "(PO Q1b, MES-126 29420)",
        "statement" =>
          "The PO answers Q1b YES or discover-only: a missing clientCapabilities is -32602 on server/discover."
      },
      "po_q1a_or_q1b" => %{
        "owner" => "PO",
        "po_questions" => ["Q1a", "Q1b"],
        "either" => true,
        "remedy_token" => "(PO Q1a or Q1b, MES-126 29420)",
        "statement" =>
          "The PO answers Q1a or Q1b affirmatively: either makes a request with no _meta a rejection."
      },
      "po_q2" => %{
        "owner" => "PO",
        "po_questions" => ["Q2"],
        "remedy_token" => "(PO Q2, MES-126 29407)",
        "statement" =>
          "The PO answers Q2 YES: server/discover rejects an unsupported version with -32022 carrying data.supported and data.requested."
      }
    }

    test "each retired PO-question condition is refused as unused once reinstated",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      conds = record["landing_conditions"]["conditions"]
      rows = d2aii_rows(inputs)

      for {id, c} <- @retired_po_conditions do
        refute Map.has_key?(conds, id)

        assert d2aii_closure_defects(rows, Map.put(conds, id, c)) == [
                 {:catalogue, {:unused, [id]}}
               ],
               id
      end
    end

    # MES-136 (PM ratification 29534, Q1 (a)): the four 29510 conditions share
    # one owner_record phrase, so derives?/3 tells them apart by the row's
    # ruling. A row whose ruling names Q1a while lands_when says the Q1b id is
    # refused: the ruling derives the Q1a id. The unplanted row is the control.
    test "the D2a-ii closure refuses a ruling that disagrees with lands_when", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      conds = record["landing_conditions"]["conditions"]
      rows = d2aii_rows(inputs)

      [q1b] =
        for r <- rows,
            String.ends_with?(r["tag"], "missing-client-capabilities/RequestMetaInvalid"),
            do: r

      assert q1b["lands_when"] == ["mes43_29510_q1b"]
      planted = put_in(q1b, ["ruling", "questions"], ["Q1a"])
      got = d2aii_closure_defects([planted], conds)

      assert {q1b["tag"], {:lands_when, ["mes43_29510_q1a"], ["mes43_29510_q1b"]}} in got
      assert d2aii_closure_defects([q1b], Map.take(conds, ["mes43_29510_q1b"])) == []
    end

    # MES-136 (PM ratification 29534, Q1 (b)): the missing-meta row, whose
    # ruling is Q1a and Q1b with either, derives only the either-id, never the
    # single-question ids.
    test "the missing-meta row derives only the either-id of the 29510 conditions",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      conds = record["landing_conditions"]["conditions"]

      [meta] =
        for r <- d2aii_rows(inputs),
            String.ends_with?(r["tag"], "HttpServerMetaInvalid400#missing-meta"),
            do: r

      assert derived_conditions(meta, conds) == ["d4a_fix_sdk_r2", "mes43_29510_q1a_or_q1b"]
    end

    # MES-136 correction round 1 (CR 29538 B1, PM 29539): an owner_record that
    # names a catalogued phrase must derive a condition carrying it, so the
    # ruled_questions clause cannot let a row cite 29510 and land on none of its
    # conditions. P0 is row 25 unchanged, the control; P1 deletes its ruling and
    # strips its Q1b id and token; P2 sets its ruling's questions to [Q3], which
    # no condition names. Held at the closure unit's own entry point.
    test "the D2a-ii closure refuses an owner_record phrase that derives no condition",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      conds = record["landing_conditions"]["conditions"]
      rows = d2aii_rows(inputs)

      [row25] =
        for r <- rows,
            String.ends_with?(r["tag"], "HttpServerMetaInvalid400#missing-client-capabilities"),
            do: r

      assert row25["lands_when"] == ["d4a_fix_sdk_r2", "mes43_29510_q1b"]
      assert row25["sdk_gap"]["owner_record"] =~ "comment 29510"

      stripped =
        row25
        |> Map.put("lands_when", ["d4a_fix_sdk_r2"])
        |> Map.update!("remedy", &String.replace(&1, "(MES-43 29510, R1 / Q1b)", ""))

      p1 = Map.delete(stripped, "ruling")
      p2 = put_in(stripped, ["ruling", "questions"], ["Q3"])
      plant = fn p -> Enum.map(rows, &if(&1 == row25, do: p, else: &1)) end

      assert d2aii_closure_defects(plant.(row25), conds) == []

      for p <- [p1, p2] do
        assert d2aii_closure_defects(plant.(p), conds) == [
                 {row25["tag"], {:owner_record_not_derived, "comment 29510"}}
               ]
      end
    end

    # PM 29539: the owner_record clause over EVERY adjudication record. A record
    # with a catalogue runs it through its own derivation; a record without one
    # must cite no sdk_gap, or its owner_records would escape the rule. The
    # (row, catalogued phrase) pairs checked are counted and pinned per record.
    test "every owner_record phrase in every record derives a condition", %{inputs: inputs} do
      derivations = %{
        @d2ai => &d2ai_derived/2,
        @d2aii => &derived_conditions/2
      }

      checked =
        for f <- records_in_dir("."), into: %{} do
          {:ok, record} = inputs.records[f]

          gapped =
            for s <- record["sections"],
                r <- s["rows"],
                is_binary(get_in(r, ["sdk_gap", "owner_record"])),
                do: r

          case get_in(record, ["landing_conditions", "conditions"]) do
            nil ->
              assert gapped == [], f
              {f, 0}

            conds ->
              derive = Map.fetch!(derivations, f)

              pairs =
                for r <- gapped do
                  owner_record = r["sdk_gap"]["owner_record"]

                  assert owner_record_not_derived(owner_record, conds, derive.(r, conds)) == [],
                         r["tag"]

                  conds
                  |> Enum.map(fn {_, c} -> c["owner_record_phrase"] end)
                  |> Enum.filter(&(is_binary(&1) and String.contains?(owner_record, &1)))
                  |> Enum.uniq()
                  |> length()
                end

              {f, Enum.sum(pairs)}
          end
        end

      # Pinned for the records that carry landing conditions; every other record
      # is walked with no edit here and must check nothing (MES-135 N3).
      assert Map.take(checked, [@d2ai, @d2aii]) == %{@d2ai => 8, @d2aii => 13}
      assert checked |> Map.drop([@d2ai, @d2aii]) |> Map.values() |> Enum.uniq() == [0]
      assert Map.keys(checked) == inputs.walk
    end

    # Deliverable (4): each new catalogue entry is refused once removed, and the
    # closure refuses an owner_record naming an uncatalogued record and a remedy
    # missing its token. Each plant names the row it reddens.
    test "the D2a-ii closure refuses a removed condition, an uncatalogued record, a missing token",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      conds = record["landing_conditions"]["conditions"]
      rows = d2aii_rows(inputs)

      for id <- Map.keys(conds) do
        users = for r <- rows, id in r["lands_when"], do: r["tag"]
        assert users != [], id
        got = d2aii_closure_defects(rows, Map.delete(conds, id))

        assert Enum.sort(Enum.uniq(for {t, _} <- got, t != :catalogue, do: t)) == Enum.sort(users),
               id
      end

      [blocked | _] =
        for r <- rows,
            is_binary(get_in(r, ["sdk_gap", "owner_record"])),
            r["sdk_gap"]["owner_record"] =~ "comment 29490",
            do: r

      stray =
        Enum.map(rows, fn r ->
          if r == blocked,
            do:
              update_in(
                r,
                ["sdk_gap", "owner_record"],
                &(&1 <> " See also MES-43 comment 29999.")
              ),
            else: r
        end)

      assert {blocked["tag"], {:uncatalogued, ["comment 29999"]}} in d2aii_closure_defects(
               stray,
               conds
             )

      tokenless =
        Enum.map(rows, fn r ->
          if r == blocked,
            do: Map.update!(r, "remedy", &String.replace(&1, "(MES-43 comment 29490)", "")),
            else: r
        end)

      assert {blocked["tag"], {:token, "mes43_29490"}} in d2aii_closure_defects(tokenless, conds)

      unused = Map.put(conds, "dead_condition", %{"remedy_token" => "(nobody)"})
      assert {:catalogue, {:unused, ["dead_condition"]}} in d2aii_closure_defects(rows, unused)
    end

    test "D2a-ii's emitting-site grouping is measured from the locator", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      tags = MapSet.new(d2aii_rows(inputs), & &1["tag"])
      sites = for r <- json(@locator)["rows"], r["token"] in tags, do: {r["token"], r["sites"]}
      assert length(sites) == MapSet.size(tags)

      {generic, substantive} =
        Enum.split_with(sites, fn {_, ss} ->
          Enum.map(ss, & &1["byte_span"]) == [[325_368, 325_721]]
        end)

      e = record["emitting_sites"]
      assert e["repeated_generic_validator"]["site_byte_span"] == [325_368, 325_721]
      assert e["repeated_generic_validator"]["rows"] == length(generic)
      assert Enum.all?(generic, fn {t, _} -> String.ends_with?(t, "/WireSchemaValid") end)
      assert e["substantive"]["rows"] == length(substantive)

      assert e["substantive"]["scenarios"] ==
               substantive
               |> Enum.map(fn {t, _} -> Enum.at(String.split(t, "/"), 1) end)
               |> Enum.uniq()
               |> length()
    end

    # A7, by the amended rule (PM ratification on MES-130, 29491, Q5), over BOTH
    # slices: D2a-i's 16 come out unchanged, and every emission reading is used
    # by a scenario the counts alone cannot place, and by no other.
    test "null_passability over both slices is exactly what the amended rule computes",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      readings = record["null_control_statement"]["emission_readings"]
      null = json("docs/conformance/server-2026-07-28-null-control.json")["scenarios"]
      loc = for r <- json(@locator)["rows"], r["leg"] == "server", do: r

      {placed, needs_reading} = null_placements(null, loc, readings)

      assert needs_reading |> MapSet.new() == readings |> Map.keys() |> MapSet.new()

      for {rows, want} <- [{d2ai_rows(inputs), 16}, {d2aii_rows(inputs), 21}] do
        for r <- rows do
          [_, scenario, _, name_disc] = String.split(r["tag"], "/")
          [name | _] = String.split(name_disc, "#")
          passed = name in Map.fetch!(placed, scenario)
          assert Map.has_key?(r, "null_passability") == passed, r["tag"]

          if c = get_in(r, ["null_passability", "null_control"]) do
            assert A.verify(c, inputs.source_fun) == :ok
            assert c["bytes"] =~ ~s("artefact_dir": "server-#{scenario}-)
          end
        end

        assert Enum.count(rows, &Map.has_key?(&1, "null_passability")) == want
      end
    end

    test "the amended null rule refuses a reading that does not reconcile, and a missing one",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      readings = record["null_control_statement"]["emission_readings"]
      null = json("docs/conformance/server-2026-07-28-null-control.json")["scenarios"]
      loc = for r <- json(@locator)["rows"], r["leg"] == "server", do: r

      {placed, _} = null_placements(null, loc, readings)
      assert "WireSchemaValid" in placed["caching"]

      # Without caching's reading, its SUCCESS cannot be placed: no claim at all.
      {bare, _} = null_placements(null, loc, Map.delete(readings, "caching"))
      assert bare["caching"] == []

      # A reading that moves the SKIPPED onto the validator places the wrong row.
      wrong = put_in(readings, ["caching", "not_success"], %{"WireSchemaValid" => "SKIPPED"})
      {moved, _} = null_placements(null, loc, wrong)
      assert moved["caching"] == ["ResourcesReadCachingHints"]

      # A reading whose counts do not reconcile is no placement.
      skew = put_in(readings, ["tools-list", "not_emitted"], [])
      {skewed, _} = null_placements(null, loc, skew)
      assert skewed["tools-list"] == []
    end

    # A2d: the server universe from the LOCATOR (not a bucket view) reconciles
    # with bucket 2a and the matched checks, by arithmetic AND by set.
    test "D2a-ii's server-universe negative is measured, not held", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      [neg] = Enum.filter(record["negatives"], &(&1["id"] == "server_universe_reconciles"))

      u =
        for r <- json(@locator)["rows"], r["leg"] == "server", into: MapSet.new(), do: r["token"]

      server = fn view ->
        for r <- json(view)["rows"],
            String.starts_with?(r["tag"], "oc:server/"),
            into: MapSet.new(),
            do: r["tag"]
      end

      [a4, b4, a5, esc, two] = Enum.map([@v4a, @v4b, @v5a, @ves, @v2a], server)
      matched = Enum.reduce([a4, b4, a5, esc], &MapSet.union/2)

      cells =
        for c <- json(@crosswalk)["cells"],
            String.starts_with?(c["tag"], "oc:server/"),
            into: MapSet.new(),
            do: c["tag"]

      i = MapSet.new(d2ai_rows(inputs), & &1["tag"])
      ii = MapSet.new(d2aii_rows(inputs), & &1["tag"])

      assert neg["count"] == %{
               "server_universe" => MapSet.size(u),
               "bucket_2a" => MapSet.size(two),
               "d2a_i" => MapSet.size(i),
               "d2a_ii" => MapSet.size(ii),
               "matched" => MapSet.size(matched),
               "bucket_4a" => MapSet.size(a4),
               "bucket_4b" => MapSet.size(b4),
               "bucket_5a" => MapSet.size(a5),
               "escalated" => MapSet.size(esc),
               "overlap_4a_4b" => MapSet.size(MapSet.intersection(a4, b4))
             }

      assert MapSet.size(u) == MapSet.size(two) + MapSet.size(matched)

      assert MapSet.size(matched) ==
               MapSet.size(a4) + MapSet.size(b4) + MapSet.size(a5) + MapSet.size(esc) -
                 MapSet.size(MapSet.intersection(a4, b4))

      relations = %{
        "bucket_2a_and_matched_disjoint" => MapSet.disjoint?(two, matched),
        "bucket_2a_union_matched_equals_universe" => MapSet.union(two, matched) == u,
        "matched_equals_crosswalk_server_cells" => matched == cells,
        "slices_partition_bucket_2a" => MapSet.union(i, ii) == two and MapSet.disjoint?(i, ii)
      }

      assert neg["set_relations"] == relations
      assert Enum.all?(Map.values(relations))
      assert neg["overlap"] == a4 |> MapSet.intersection(b4) |> Enum.sort()
    end

    # The covered_elsewhere universe, recomputed from the register with the
    # needle pinned HERE, not read from the record it checks.
    @tag oc: :none
    @tag oc_reason:
           "instrument unit (conformance artefact check, pinned ET-CC register, MES-231); no OC counterpart"
    test "D2a-ii's covered-elsewhere universe is measured from the register", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d2aii]
      [neg] = Enum.filter(record["negatives"], &(&1["id"] == "covered_elsewhere_universe"))
      assert neg["needle"] == Regex.source(@d2aii_needle)
      # Pinned (MES-231): D2a-ii was measured over the 579-row register, so its
      # universe is re-derived from MCP.Conformance.PinnedRegister. Removed, or made
      # permanent, by MES-244.
      pinned_units =
        MCP.Conformance.PinnedRegister.decode!()["rows"]
        |> Enum.group_by(& &1["file"])
        |> Enum.flat_map(fn {file, rows} -> non_etcc_units(file, rows, @d2aii_needle) end)
        |> Enum.sort()

      assert neg["units"] == pinned_units
      assert length(neg["units"]) == 36

      for r <- d2aii_rows(inputs),
          u <- r["covered_elsewhere"]["units"] || [] do
        assert u["register_key"] in neg["units"]
        assert A.verify(u["test"], inputs.source_fun) == :ok
      end
    end

    # MES-120's K1: a record under docs/conformance/ is inside G31, and a file
    # added after G31's baseline may carry no pending figure.
    # MES-135 N3: derived from the directory, so a new record is walked here
    # without anyone editing a list.
    for record <-
          "docs/conformance/adjudications"
          |> File.ls!()
          |> Enum.filter(&String.ends_with?(&1, ".json"))
          |> Enum.map(&("docs/conformance/adjudications/" <> &1))
          |> Enum.sort() do
      test "#{Path.basename(record)} is hand_authored to G31 and has no pending figure" do
        universe = "conformance/figures/universe.json" |> File.read!() |> Jason.decode!()
        ledger = "conformance/figures/ledger.json" |> File.read!() |> Jason.decode!()

        assert universe["files"][unquote(record)] == "hand_authored"
        assert Enum.filter(ledger["pending"], &(&1["file"] == unquote(record))) == []

        assert Enum.any?(
                 ledger["entries"],
                 &(&1["file"] == unquote(record) and &1["class"] == "measured")
               )
      end
    end

    # MES-135 (29433(a); PM Q4) moved this into G32: it now walks every
    # citation in the whole record, so the gate-5 unit that held the top-level
    # ones (MES-127) is entailed and re-cut. What stays is the population.
    # MES-138 added one outside the rows: the claim-unmatched section's
    # handed_over_from.view_label. MES-139 adds none outside the rows; inside
    # them, 35 et_test (repository) and 39 harness (12 oc_counterpart sites,
    # 12 predicates, 15 near misses). MES-140 adds none outside the rows;
    # inside them, 36 et_test and 1 doctest_body (repository) and 15 harness
    # (3 oc_counterpart sites, 3 predicates, 9 near misses). MES-141 adds,
    # outside the rows, 1 repository (unscored_server_scenarios.listed_at) and
    # 12 harness (5 in unscored_server_scenarios.sites, 7 in
    # wire_schema_valid.sites; both from correction round 1, 29914); inside
    # them, 39 et_test (repository) and 190 harness (137 in oc_counterpart: 35
    # sites, 35 predicates, 32 probes and 35 inside `also`; 44 in oc_unscored;
    # 2 near misses; 7 in unscored_near_miss). MES-142 adds, outside the rows,
    # 1 repository (known_limits.at) and 8 harness (unscored_server_scenarios.sites);
    # inside them, 37 et_test (repository) and 100 harness (94 in oc_counterpart:
    # 22 sites, 22 predicates, 20 probes and 30 inside `also`; 4 in oc_unscored;
    # 2 near misses). MES-143 adds, outside the rows, 2 harness
    # (unscored_server_scenarios.sites); inside them, 27 et_test (repository) and
    # 80 harness (62 in oc_counterpart: 14 sites, 14 predicates, 10 probes and 24
    # inside `also`; 5 near misses; 13 in unscored_near_miss). MES-144 has no
    # rows and adds, outside them, 13 repository (question: 2 asked, 2 answer
    # and 2 premise; mechanism: 2 gate_5.exclusion_site and 2
    # stored_et_verdict.read_at; excluded_tests.tagged: 3) and no harness.
    # MES-145 adds none outside the rows; inside them, 31 et_test (repository)
    # and 31 harness (check.emitted_at, one per row). MES-146 adds, outside the
    # rows, 6 harness (aggregation_sweep: 3 limbs[].condition_at, P2s, Sunann and
    # Snull; 3 findings[].at, F1-F3); inside them, 39 et_test and doctest_body
    # (repository: 36 et_test, 3 doctest_body) and 81 harness (36 emitted_at,
    # 9 locator_site, 36 condition_at).
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the counts of repository and harness citations in the records, not SDK wire behaviour, so no OC check corresponds"
    test "G32 walks the citations outside the rows: 26 repository and 36 harness at this tip",
         %{inputs: inputs, result: %{report: r}} do
      outside =
        for {_, {:ok, doc}} <- inputs.records,
            c <-
              A.collect(%{doc | "sections" => Enum.map(doc["sections"], &Map.delete(&1, "rows"))}),
            do: c

      assert Enum.count(outside, &Map.has_key?(&1, "lines")) == 26
      assert Enum.count(outside, &Map.has_key?(&1, "harness_sha256")) == 36

      # MES-161: 110 are prose anchors; 157 read at `at` (MES-155 +1; MES-163 +9 at 36a5082; MES-165 +20 at 3a9db47).
      # MES-250 -1: extensions-offer-result-identical is re-adjudicated at main, its et_test no longer read at bd99a39.
      assert r["repo_citations_anchored"] == 156

      assert r["repo_citations_found"] == 820 and
               r["harness_citations_not_verified_in_gate_5"] == 829
    end

    test "G32 refuses a drifted top-level citation, with no edge key", %{inputs: inputs} do
      {:ok, doc} = inputs.records[@d4a]
      [c | _] = A.collect(Map.delete(doc, "sections")) |> Enum.filter(&Map.has_key?(&1, "lines"))
      shifted = %{c | "lines" => Enum.map(c["lines"], &(&1 + 1))}

      planted =
        put_in(
          inputs.records[@d4a],
          {:ok, Map.new(doc, fn {k, v} -> {k, replace_citation(v, c, shifted)} end)}
        )

      assert [%{kind: :citation_drift, file: @d4a, key: nil}] = A.audit(planted).defects
    end

    # MES-135 K1 moved MES-127's gate-5 ownership check into G32
    # (et_test_foreign), so the gate-5 copy and its skip pin are re-cut: G32
    # now requires, of EVERY row, that a member row's et_test lies inside the
    # member's own test and that a member-less row carries `et_test: null`.
    # What stays here is the population the tie runs over, at this tip.
    # MES-138 added 30 member rows (21 bucket-1, 9 claim-unmatched); MES-139
    # adds 35 (bucket-1); MES-140 adds 36 (bucket-1); MES-141 adds 39 (bucket-1,
    # eleven of them for-generated, owned under Q-C); MES-142 adds 37 (bucket-1);
    # MES-143 adds 27 (bucket-1); MES-145 adds 31 (bucket-5b); MES-146 adds 36
    # (bucket-5b).
    test "the et_test tie's population: 286 member rows, 93 member-less rows with et_test null",
         %{inputs: inputs} do
      rows = for {_, {:ok, doc}} <- inputs.records, s <- doc["sections"], r <- s["rows"], do: r
      {owned, memberless} = Enum.split_with(rows, &is_binary(&1["member"]))

      assert length(owned) == 286 and length(memberless) == 93
      assert Enum.all?(memberless, &is_nil(&1["et_test"]))
      assert Enum.all?(owned, &(A.et_test_owner(&1, inputs.source_fun) == :ok))
    end

    # MES-135 K1-R (CR 29672): a KNOWN RESIDUAL, pinned so that a later
    # tightening of the check tie turns this unit red and is seen. On a
    # bucket-2 row the check tie is the only tie (no member, so et_test null;
    # echo {}; no R<n> root cause), and check_foreign accepts ANY locator site
    # of the token, which sites are shared. So two D2a-ii rows can exchange
    # every field but member, claim, tag and echo, and G32 audits CLEAN.
    test "KNOWN RESIDUAL: two bucket-2 rows exchanging every field but the key and echo audit CLEAN",
         %{inputs: inputs} do
      tags = ~w(oc:server/caching/wire-schema-valid/WireSchemaValid
                oc:server/tools-call-with-progress/wire-schema-valid/WireSchemaValid)

      keep = ~w(member claim tag echo)
      rows = d2aii_rows(inputs)
      [a, b] = Enum.map(tags, fn t -> Enum.find(rows, &(&1["tag"] == t)) end)

      # Not a no-op: the two rows differ on what is exchanged.
      assert {a["disposition"], b["disposition"]} == {"extend_to_match", "build_test"}
      differs = for k <- Map.keys(a) -- keep, a[k] != b[k], do: k

      assert differs ==
               ~w(check disposition extend_target null_passability oc_status_at_accepted_run remedy root_cause why_green)

      assert Enum.all?(
               [a, b],
               &(is_nil(&1["member"]) and is_nil(&1["et_test"]) and &1["echo"] == %{})
             )

      swap = fn x, y -> Map.merge(y, Map.take(x, keep)) end

      planted =
        update_in(inputs.records[@d2aii], fn {:ok, doc} ->
          {:ok,
           update_in(doc, ["sections", Access.at(0), "rows"], fn rs ->
             Enum.map(rs, fn
               ^a -> swap.(a, b)
               ^b -> swap.(b, a)
               r -> r
             end)
           end)}
        end)

      assert planted.records[@d2aii] != inputs.records[@d2aii]
      assert A.audit(planted).defects == []
    end

    # The figures the moduledoc's K1-R/K1-R2 residual states, measured here so
    # that they cannot go stale silently: a moved figure means the moduledoc
    # moves. The CLEAN-swap set is computed by its predicate, over EVERY
    # committed row: (a) the check tie does not separate them (each row's check
    # spans overlap a site of the other's token, or both rows are `oc:none/`),
    # and (b) the et_test tie does not separate them (both nil, or each row's
    # et_test is owned by the other's member). It is asserted EQUAL, as a set
    # of pairs, to the audited set @k1r_clean_cliques records. Auditing each
    # exchange here instead (all 9453 pairs at MES-138) takes about 14 minutes
    # at 32-way, so that sweep runs off gate 5, as the controls' `swap-audit`
    # mode, and the predicate is what gate 5 re-runs. Any row, tie or wording
    # change that moves the set turns this red, whichever side it moves, and
    # the failure prints the difference both ways.
    test "K1-R/K1-R2's figures: 11 of 143 sites shared, 82 of 173 tokens only on shared sites, 106 rows (48 bucket-2) tie only through one; the CLEAN-swap set equals the audited 585 pairs (477 bucket-2 + 108 member)",
         %{inputs: inputs} do
      {:ok, loc} = inputs.locator
      ov = fn [p, q], [r, t] -> max(p, r) < min(q, t) end

      by_site =
        for {t, ss} <- loc, s <- ss, reduce: %{} do
          acc -> Map.update(acc, s, MapSet.new([t]), &MapSet.put(&1, t))
        end

      shared = for {s, ts} <- by_site, MapSet.size(ts) > 1, into: MapSet.new(), do: s
      assert {MapSet.size(shared), map_size(by_site)} == {11, 143}

      assert {Enum.count(loc, fn {_, ss} -> ss != [] and Enum.all?(ss, &(&1 in shared)) end),
              map_size(loc)} == {82, 173}

      spans = fn r ->
        for c <- A.collect(r["check"]), Map.has_key?(c, "harness_sha256"), do: c["byte_span"]
      end

      rows = k1r_rows(inputs)

      only_shared =
        for {v, _, r} <- rows,
            sites =
              Enum.filter(Map.get(loc, r["tag"], []), fn st ->
                Enum.any?(spans.(r), &ov.(&1, st))
              end),
            sites != [] and Enum.all?(sites, &(&1 in shared)),
            do: v

      assert length(rows) == 379 and Enum.count(rows, &(elem(&1, 0) =~ "/bucket-2")) == 93
      assert {length(only_shared), Enum.count(only_shared, &(&1 =~ "/bucket-2"))} == {106, 48}

      # The ids name rows uniquely, so a pair of ids is a pair of rows.
      ids = Enum.map(rows, &elem(&1, 1))
      assert length(Enum.uniq(ids)) == 379

      mutual = k1r_mutual(inputs, rows, true)
      computed = for {pair, true} <- mutual, into: MapSet.new(), do: pair

      audited = k1r_audited()
      # Every audited id is a committed row: a typo cannot shrink the set silently.
      assert Enum.all?(List.flatten(@k1r_clean_cliques), &(&1 in ids))
      assert MapSet.size(audited) == 585
      # On failure, the difference both ways, not the two whole sets (R3-1 (b)).
      assert {MapSet.difference(computed, audited), MapSet.difference(audited, computed)} ==
               {MapSet.new(), MapSet.new()}

      # MES-139's 35 oc:none rows pair through (a) with the 30 oc:none rows
      # before them and with each other: 35 * 30 + C(35, 2) = 1645 more mutual
      # pairs (986 -> 2631), every one separated by the et_test tie, so the
      # CLEAN set stays 482 (swap-audit touching the record: 5425 pairs, 0 CLEAN).
      # MES-140's 36 add 36 * 65 + C(36, 2) = 2970 more (2631 -> 5601), every
      # one separated by the et_test tie: its one doctest's directive line is
      # shared by no committed row, so the CLEAN set stays 482. MES-141's 39 add
      # 39 * 101 + C(39, 2) = 4680 more (5601 -> 10281); the et_test tie
      # separates all but the 55 within the eleven for-generated W-1 rows, which
      # share one window (482 -> 537). MES-142's 37 add 37 * 140 + C(37, 2) = 5846
      # more (10281 -> 16127), every one separated by the et_test tie (no two of
      # its members share a test window), so the CLEAN set stays 537. MES-143's 27
      # add 27 * 177 + C(27, 2) = 5130 more (16127 -> 21257), every one separated
      # by the et_test tie (no two of its members share a test window), so the
      # CLEAN set stays 537. MES-145's 31 D5 rows add 184 more (21257 -> 21441):
      # the et_test tie separates 176, the D5 tie (c) alone separates 1 (W6's
      # ClientRejectsInvalidTool_invalid_object_header and ClientKeepsValidTool
      # rows, one member test and one site, whose recomputed null outcomes
      # differ), and 7 are CLEAN, the three cliques swap-audit measured
      # (537 -> 544). MES-146's 36 D5 rows add 239 more (21441 -> 21680), 41 of
      # them CLEAN: the eight cliques swap-audit measured (7, 5, 3, 3, 2, 2, 2, 2
      # rows), each one member test on shared http-custom-headers sites, all
      # inside the D5b-ii record (544 -> 585). One of the 41 is a no-op, the two
      # ClientCustomHeaderOmitNull rows, identical outside member, claim, tag and
      # echo (MES-146 Q12).
      assert {length(mutual), length(mutual) - MapSet.size(computed)} == {21_680, 21_095}

      member_pairs = Enum.filter(computed, fn p -> Enum.all?(p, &is_binary(elem(&1, 1))) end)

      assert {MapSet.size(computed) - length(member_pairs), length(member_pairs)} == {477, 108}
      member_rows = member_pairs |> Enum.flat_map(&MapSet.to_list/1) |> Enum.uniq()

      assert {length(member_rows), Enum.frequencies(Enum.map(member_rows, &elem(&1, 0))),
              member_rows |> Enum.map(&elem(&1, 1)) |> Enum.uniq() |> Enum.sort()} ==
               {52,
                %{
                  "adjudication-D1-nd-CU-2026-07-28.json" => 2,
                  "adjudication-D1-server-i-2026-07-28.json" => 11,
                  "adjudication-D4a-2026-07-28.json" => 1,
                  "adjudication-D4b-2026-07-28.json" => 4,
                  "adjudication-D5b-i-2026-07-28.json" => 8,
                  "adjudication-D5b-ii-2026-07-28.json" => 26
                },
                Enum.sort([
                  @k1r_stateless,
                  @k1r_dispatch,
                  "MCP.Transport.RoutingHeadersTest/test T-CG1a — Mcp-Method on every POST a request carries the body method",
                  "MCP.Transport.RoutingHeadersTest/test T-CG1b — Mcp-Name for the three name-bearing methods tools/call and prompts/get take params.name; resources/read takes params.uri",
                  "MCP.Transport.RoutingHeadersTest/test T-CG7enc — Mcp-Param-* mirroring, driven end to end through MCP.Client an annotated tool's arguments are mirrored, unannotated ones are not",
                  "MCP.Protocol.ExtensionsTest/doctest MCP.Protocol.Extensions.from_meta/1 (8)",
                  "MCP.Protocol.ExtensionsTest/doctest MCP.Protocol.Extensions.from_meta/1 (9)",
                  "MCP.Protocol.HeaderMirrorTest/doctest MCP.Protocol.HeaderMirror.encode_value/1 (2)",
                  "MCP.Protocol.HeaderMirrorTest/doctest MCP.Protocol.HeaderMirror.encode_value/1 (3)",
                  "MCP.Protocol.HeaderMirrorTest/test value encoding — omission and the sentinel's ambiguity rule a null value omits the header; so does an absent one",
                  "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector an integer becomes its decimal string, a boolean lowercase true/false",
                  "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector every encoded value decodes back to exactly the body value",
                  "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector non-ASCII, padded, control and CRLF values are Base64 sentinels",
                  "MCP.Protocol.HeaderMirrorTest/test value encoding — the fixture's own 16-value vector plain ASCII is sent as-is"
                  | for(
                      l <-
                        ~w(false true zero float string array object null) ++
                          ["empty string", "empty array", "empty object"],
                      do:
                        "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value " <>
                          l <> " survives to the wire"
                    )
                ])}
    end

    # MES-146 Q9: the fixture's ids were re-keyed from `{record basename,
    # member, tag}` to `{record basename, member, claim, tag}` by a mechanical
    # conversion. Each id, its claim dropped, is the old id; this holds every
    # one of them to resolving to exactly one committed row, the row it names,
    # so the conversion neither merged nor re-pointed an id. The old form's
    # collisions are pinned too: D5b-ii's two ClientCustomHeaderOmitNull rows
    # are the only ones. The 74 converted ids all predate D5b-ii; D5b-ii's 26
    # were printed by the swap-audit under the new key (MES-146 hop D), and the
    # two OmitNull rows are among them as the Q12 no-op pair, so they are the
    # only fixture ids an old id cannot name, and exactly those.
    test "the K1-R fixture is the 3-tuple fixture re-keyed: each old id resolves to exactly the one row it now names",
         %{inputs: inputs} do
      rows = k1r_rows(inputs)
      old = fn {rec, mem, _claim, tag} -> {rec, mem, tag} end
      by_old = Enum.group_by(rows, &old.(elem(&1, 1)), &elem(&1, 1))

      collisions = for {o, [_, _ | _] = ids} <- by_old, into: %{}, do: {o, length(ids)}

      assert collisions == %{
               {"adjudication-D5b-ii-2026-07-28.json",
                "MCP.Protocol.HeaderMirrorTest/test value encoding — omission and the sentinel's ambiguity rule a null value omits the header; so does an absent one",
                "oc:client/http-custom-headers/sep-2243-client-omit-null/ClientCustomHeaderOmitNull"} =>
                 2
             }

      fixture = List.flatten(@k1r_clean_cliques)
      assert fixture != [] and length(Enum.uniq(fixture)) == length(fixture)

      assert Enum.count(fixture, &(elem(&1, 0) != "adjudication-D5b-ii-2026-07-28.json")) == 74

      assert Enum.sort(Enum.reject(fixture, &(Map.get(by_old, old.(&1)) == [&1]))) ==
               Enum.sort(Map.fetch!(by_old, hd(Map.keys(collisions))))
    end

    # MES-146 Q12 (PM 30145): the swap-audit reports a NO-OP pair (two rows
    # identical outside member, claim, tag and echo, whose exchange changes
    # nothing) by name and counts it CLEAN rather than halting. G32 cannot see
    # such an exchange by construction, so this pins which pairs they are:
    # exactly D5b-ii's two ClientCustomHeaderOmitNull rows ("null omits",
    # "absent omits"), measured over every committed row.
    test "the swap-audit's no-op pairs are exactly D5b-ii's ClientCustomHeaderOmitNull pair",
         %{inputs: inputs} do
      noops =
        k1r_rows(inputs)
        |> Enum.group_by(fn {_, _, r} -> Map.drop(r, ~w(member claim tag echo)) end, &elem(&1, 1))
        |> Map.values()
        |> Enum.flat_map(fn ids -> for i <- ids, j <- ids, i < j, do: {i, j} end)

      rec = "adjudication-D5b-ii-2026-07-28.json"

      member =
        "MCP.Protocol.HeaderMirrorTest/test value encoding — omission and the sentinel's ambiguity rule a null value omits the header; so does an absent one"

      tag = "oc:client/http-custom-headers/sep-2243-client-omit-null/ClientCustomHeaderOmitNull"

      assert [{{^rec, ^member, c1, ^tag}, {^rec, ^member, c2, ^tag}}] = noops
      assert c1 != c2
    end

    # MES-135 K1-R2 (CR 29680): the member half of the residual, pinned like
    # K1-R's. The et_test tie asks only that the window lie in the row's OWN
    # member's test; D4a's initialize row and D4b's ping row share one member
    # test, and their check ties are mutual, so the cross-record exchange of
    # every field but the key and echo audits CLEAN.
    test "KNOWN RESIDUAL: D4a's initialize row and D4b's ping row, on one member test, exchange every field but the key and echo across records and audit CLEAN",
         %{inputs: inputs} do
      keep = ~w(member claim tag echo)

      init =
        "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-initialize/HttpServerMethodNotFound404initialize"

      ping =
        "oc:server/server-stateless/sep-2575-http-server-method-not-found-404-ping/HttpServerMethodNotFound404ping"

      find = fn file, tag ->
        {:ok, doc} = inputs.records[file]

        [r] =
          for s <- doc["sections"],
              r <- s["rows"],
              r["member"] == @k1r_stateless and r["tag"] == tag,
              do: r

        r
      end

      {a, b} = {find.(@d4a, init), find.(@d4b, ping)}

      # Not a no-op: the two rows differ on what is exchanged.
      assert {a["disposition"], b["disposition"]} == {"fix_sdk", "extend_test"}
      differs = for k <- Enum.uniq(Map.keys(a) ++ Map.keys(b)) -- keep, a[k] != b[k], do: k
      assert Enum.all?(~w(check disposition et_test root_cause), &(&1 in differs))

      swap = fn x, y -> Map.merge(y, Map.take(x, keep)) end

      put = fn inputs, file, from, to ->
        update_in(inputs.records[file], fn {:ok, doc} ->
          {:ok,
           update_in(doc["sections"], fn ss ->
             Enum.map(ss, fn s ->
               Map.update!(s, "rows", fn rs -> Enum.map(rs, &if(&1 == from, do: to, else: &1)) end)
             end)
           end)}
        end)
      end

      planted = inputs |> put.(@d4a, a, swap.(a, b)) |> put.(@d4b, b, swap.(b, a))

      assert planted.records[@d4a] != inputs.records[@d4a]
      assert planted.records[@d4b] != inputs.records[@d4b]
      assert A.audit(planted).defects == []
    end

    test "G32 refuses a member-less row that keeps an et_test, planted into D4a (et_test_foreign)",
         %{inputs: inputs} do
      planted =
        update_in(inputs.records[@d4a], fn {:ok, doc} ->
          {:ok,
           update_in(doc, ["sections", Access.at(0), "rows"], fn [r | rest] ->
             [Map.put(r, "member", nil) | rest]
           end)}
        end)

      kinds = planted |> A.audit() |> Map.fetch!(:defects) |> Enum.map(& &1.kind)
      assert :et_test_foreign in kinds
    end

    # G32's et_test_foreign supersedes this one (it requires the window to
    # lie inside the member's own test, compared by equality on the qualified
    # name). Kept as the literal form of the ratified wording, D4b only; its
    # `ends_with?` is a suffix match, not equality (CR N1).
    test "every D4b row's et_test quotes the member's test line itself", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]
      [%{"rows" => rows}] = record["sections"]

      for r <- rows do
        [_, name] = Regex.run(~r/^\s*test "((?:[^"\\]|\\.)*)"/m, r["et_test"]["bytes"])
        assert String.ends_with?(r["member"], name)
      end
    end

    test "the et_test self-check refuses a row whose member is a sibling test",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]
      [%{"rows" => [r1, _, r3 | _]}] = record["sections"]

      assert A.et_test_owner(r1, inputs.source_fun) == :ok
      swapped = Map.put(r1, "member", r3["member"])
      assert {:error, _} = A.et_test_owner(swapped, inputs.source_fun)
      renamed = Map.update!(r1, "member", &(&1 <> " (renamed)"))
      assert {:error, _} = A.et_test_owner(renamed, inputs.source_fun)
    end

    # CR's P5 probe (MES-127 review 29435, B1): a window past the owning test's
    # `end` quotes no test code, and was admitted as the preceding test before
    # the self-check found the test's own closing line.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that an et_test window running past its test's end is refused, not SDK wire behaviour, so no OC check corresponds"
    test "the et_test self-check refuses a window past the owning test's end",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]
      [%{"rows" => [r1, _, r3 | _]}] = record["sections"]

      for {r, file, [from, to]} <- [
            {r1, "test/mcp/transport/streamable_http_stateless_test.exs", [124, 129]},
            {r3, "test/mcp/server/dispatch_test.exs", [124, 126]}
          ] do
        {:ok, src} = inputs.source_fun.(file)
        bytes = src |> String.split("\n") |> Enum.slice((from - 1)..(to - 1)) |> Enum.join("\n")
        refute bytes =~ ~r/^\s*test "/m
        plant = put_in(r, ["et_test"], %{"file" => file, "lines" => [from, to], "bytes" => bytes})

        assert {:error, {:window_outside_test, last}} = A.et_test_owner(plant, inputs.source_fun)
        assert last < to
      end
    end

    test "the et_test self-check refuses a window straddling two tests", %{inputs: inputs} do
      {:ok, record} = inputs.records[@d4b]
      [%{"rows" => [r1 | _]}] = record["sections"]
      plant = put_in(r1, ["et_test", "lines"], [88, 100])

      assert A.et_test_owner(plant, inputs.source_fun) == {:error, :window_crosses_a_test}
    end

    test "the et_test self-check ends a nested test at its own `end`, a one-line test at its line" do
      src = """
      defmodule M do
        describe "d" do
          test "block" do
            fn -> :x end
          end
        end

        test "one", do: assert(true)
        @tag :x
      end
      """

      source_fun = fn "test/src.exs" -> {:ok, src} end

      at = fn member, lines ->
        A.et_test_owner(
          %{
            "member" => "M/" <> member,
            "et_test" => %{"file" => "test/src.exs", "lines" => lines, "bytes" => ""}
          },
          source_fun
        )
      end

      assert at.("test d block", [4, 5]) == :ok
      assert at.("test d block", [4, 6]) == {:error, {:window_outside_test, 5}}
      assert at.("test one", [8, 8]) == :ok
      assert at.("test one", [8, 9]) == {:error, {:window_outside_test, 8}}
    end

    # MES-138: a doctest member's window is its `doctest Target` directive line.
    test "the et_test self-check owns a doctest member by its directive line, and nothing else" do
      src = """
      defmodule M do
        use ExUnit.Case
        doctest Some.Target, import: true
        doctest Other.Target

        test "t" do
          assert true
        end
      end
      """

      source_fun = fn "test/src.exs" -> {:ok, src} end

      at = fn member, lines ->
        A.et_test_owner(
          %{
            "member" => member,
            "et_test" => %{"file" => "test/src.exs", "lines" => lines, "bytes" => ""}
          },
          source_fun
        )
      end

      dt = "M/doctest Some.Target.f/1 (3)"
      assert at.(dt, [3, 3]) == :ok
      assert at.("M/doctest Other.Target.g/2 (1)", [4, 4]) == :ok
      # Another directive's line, a two-line window, the wrong module, a test line.
      assert at.(dt, [4, 4]) == {:error, {:not_the_directive, "Some.Target"}}
      assert at.(dt, [3, 4]) == {:error, :doctest_window_is_one_line}
      assert at.("N/doctest Some.Target.f/1 (3)", [3, 3]) == {:error, :module}
      assert at.(dt, [6, 6]) == {:error, {:not_the_directive, "Some.Target"}}
      # A test member is still owned by its test, never by a directive.
      assert at.("M/test t", [7, 7]) == :ok
      assert {:error, _} = at.("M/test t", [3, 3])
    end

    # MES-141 Q-C ([authored 29813 | ratified 29816]): a test generated by
    # `for {label, _} <- [LITERAL list]` whose name interpolates the label is
    # owned under each name the literal list expands to, and under no other.
    # Every refusal names its guard.
    test "the et_test self-check owns a for-generated test under each expanded name, and refuses the rest by name" do
      src = ~S"""
      defmodule M do
        describe "d" do
          for {label, v} <- [{"a", 1}, {"b c", 2}] do
            test "#{label} ok", _ctx do
              assert unquote(v) > 0
            end
          end

          for {label, v} <- @cases do
            test "#{label} attr" do
              assert unquote(v)
            end
          end

          for {label, v} <- [{"a", 1}] do
            test "fixed name" do
              assert unquote(v)
            end
          end

          for {label, v} <- [{"a", 1}] do
            test "#{label} #{v} both" do
              assert true
            end
          end

          for {label, v} <- [{"a", 1}, {label_var(), 2}] do
            test "#{label} computed" do
              assert unquote(v)
            end
          end
        end

        for {label, _} <- [{"top", 1}] do
          test "#{label} level" do
            assert true
          end
        end
      end
      """

      source_fun = fn "test/src.exs" -> {:ok, src} end

      at = fn member, lines ->
        A.et_test_owner(
          %{
            "member" => "M/" <> member,
            "et_test" => %{"file" => "test/src.exs", "lines" => lines, "bytes" => ""}
          },
          source_fun
        )
      end

      # The positive case: both expanded names, qualified by the describe; and
      # a top-level generator, qualified by nothing.
      assert at.("test d a ok", [4, 6]) == :ok
      assert at.("test d b c ok", [4, 6]) == :ok
      assert at.("test top level", [35, 37]) == :ok
      # A label absent from the literal list: the expansion is named.
      assert at.("test d z ok", [4, 6]) == {:error, {:names, ["test d a ok", "test d b c ok"]}}
      # The unexpanded template is not a name either.
      assert {:error, {:names, _}} = at.(~S"test d #{label} ok", [4, 6])
      # A non-literal generator: a module attribute, and a list with a computed label.
      assert at.("test d a attr", [10, 12]) == {:error, :generator_not_literal}
      assert at.("test d a computed", [28, 30]) == {:error, :generator_not_literal}
      # A name without the interpolation, and one interpolating another binding.
      assert at.("test d fixed name", [16, 18]) == {:error, :name_does_not_interpolate_label}
      assert at.("test d a 1 both", [22, 24]) == {:error, :name_interpolates_other_than_label}
      # The window rules are unchanged: past the test's own `end` is refused.
      assert at.("test d a ok", [4, 7]) == {:error, {:window_outside_test, 6}}
    end

    # MES-126 ratified the first five; MES-127 (29430, Q1) added extend_test and
    # accept_bound; MES-128 (29444, Q1) added extend_to_match and build_test;
    # MES-129 (29460, Q1) added blocked_on_sdk_gap; MES-138 (29693, Q1) added
    # the D1 family; MES-145 (30077, Q1) added the D5 family.
    test "the closed disposition set is the one MES-126, MES-127, MES-128, MES-129, MES-138 and MES-145 ratified" do
      assert A.dispositions() ==
               ~w(fix_sdk fix_conformance_adapter keep_design_publish_bound po_decision_required suite_defect_upstream extend_test accept_bound extend_to_match build_test blocked_on_sdk_gap genuine_extra_coverage redundant not_a_conformance_claim wrong_against_spec discriminating vacuous_oc vacuous_et vacuous_both not_established)

      assert A.build_levels() == ~w(pure_unit mock_transport plug live_http)
    end

    # MES-138 (29693, Q1-Q4): the D1 catalogues are pinned here, not declared
    # by the records they govern (MES-129 rule 3).
    test "the D1 catalogues are pinned: the family, its views, its routes, the echo fields, the view schemas" do
      assert A.d1_dispositions() ==
               ~w(genuine_extra_coverage redundant not_a_conformance_claim wrong_against_spec)

      assert A.d1_dispositions() -- A.dispositions() == []

      assert A.d1_views() == [
               "docs/conformance/buckets/bucket-1-2026-07-28.json",
               "docs/conformance/buckets/claim-unmatched-2026-07-28.json"
             ]

      assert A.routes() == %{"redundant" => "A3", "not_a_conformance_claim" => "A2"}

      assert A.echo_fields() ==
               ~w(shape verdicts bucket escalation_reason escalation_cause cg search_id the_search_that_found_none)

      assert A.view_schemas() == ~w(bucket-view/1 escalated-view/1 claim-unmatched-view/1)

      # Each D1 view is a real view file whose schema the guard admits.
      for v <- A.d1_views(), do: assert(json(v)["schema"] in A.view_schemas())
    end
  end

  # MES-135 K2 + N3: the universe of views owed a record, declared from the
  # bucket views directory, never from the records.
  describe "the universe of views owed a record" do
    @owed_views ~w(bucket-1 bucket-2a bucket-2b bucket-3 bucket-4a bucket-4b bucket-5a bucket-5b bucket-6 claim-unmatched escalated)
    # MES-138 closed claim-unmatched and deleted its @pending line; MES-143
    # closed bucket-1 and deleted its; MES-144 closed bucket-3 and bucket-6.
    @closed_views ~w(bucket-1 bucket-2a bucket-2b bucket-3 bucket-4a bucket-4b bucket-5b bucket-6 claim-unmatched escalated)

    test "the anchor, the exclusions, the pending catalogue and the scan skip are pinned" do
      assert A.anchor() == {"docs/conformance/buckets", "*.json"}

      assert A.not_owed() |> Map.keys() |> Enum.sort() == [
               "docs/conformance/buckets/bucket-0-2026-07-28.json",
               "docs/conformance/buckets/roll-up-2026-07-28.json"
             ]

      assert Enum.all?(Map.values(A.not_owed()), &(is_binary(&1) and &1 != ""))

      assert A.pending() == %{
               "docs/conformance/buckets/bucket-5a-2026-07-28.json" => "MES-148"
             }

      assert A.scan_population() == ~w(ls-files -z --cached --others --exclude-standard)
      # The file owed_unadjudicated's message tells an adding ticket to edit (B2).
      assert File.regular?(A.source_path())

      assert A.module_info(:compile)[:source]
             |> to_string()
             |> String.ends_with?("/" <> A.source_path())

      assert A.policy() == %{not_owed: A.not_owed(), pending: A.pending()}
    end

    test "the anchor listing is the directory, read independently of the guard",
         %{inputs: inputs} do
      {:ok, names} = File.ls("docs/conformance/buckets")

      independent =
        names
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.map(&("docs/conformance/buckets/" <> &1))
        |> Enum.sort()

      assert inputs.anchor == independent
      assert length(independent) == 13
    end

    # Held both ways: the listing minus the exclusions EQUALS closed ∪ pending,
    # and the two are disjoint.
    test "owed = listing − exclusions = closed ⊔ pending, at this tip",
         %{inputs: inputs, result: %{report: r}} do
      short = fn v -> v |> Path.basename("-2026-07-28.json") end
      owed = inputs.anchor -- Map.keys(A.not_owed())

      assert Enum.map(owed, short) == @owed_views
      assert r["owed"] == length(owed)
      assert Enum.map(r["closed"], short) == @closed_views
      assert r["pending"] == A.pending()
      assert MapSet.disjoint?(MapSet.new(r["closed"]), MapSet.new(Map.keys(r["pending"])))
      assert Enum.sort(r["closed"] ++ Map.keys(r["pending"])) == owed
    end

    # The printed figure is asserted, not just printed.
    test "the task prints owed 11 — closed 10, pending 1, with each pending view's ticket",
         %{result: %{report: r}} do
      assert Render.views(r) ==
               "owed 11 — closed 10, pending 1: bucket-5a (MES-148)"

      assert Render.render(r, []) =~ "views         " <> Render.views(r)
    end

    test "no record lies outside the walk and nothing strays in the walk root",
         %{inputs: inputs} do
      assert inputs.outside == {:ok, []}
      assert inputs.strays == []
    end

    test "in a copied tree: a fifteenth record is walked; a dropped section, a record outside the walk, a wrong schema and a stray are refused",
         %{} do
      tmp = copied_tree()
      on_exit(fn -> File.rm_rf!(tmp) end)

      real = A.load().source_fun
      load = fn -> %{A.load(root: tmp) | source_fun: real} end

      kinds = fn ->
        load.() |> A.audit() |> Map.fetch!(:defects) |> Enum.map(&{&1.kind, &1.file})
      end

      assert kinds.() == []
      assert records_in_dir(tmp) == records_in_dir(".")

      sixth = "docs/conformance/adjudications/adjudication-Z-2026-07-28.json"

      File.write!(
        Path.join(tmp, sixth),
        Jason.encode!(%{
          "schema" => A.schema(),
          "authored_by_hand" => true,
          "ticket" => "MES-148",
          "sections" => [
            %{
              "view" => "docs/conformance/buckets/bucket-5a-2026-07-28.json",
              "closure" => "open",
              "owner" => "MES-148",
              "rows" => []
            }
          ]
        })
      )

      assert kinds.() == []
      assert load.() |> A.audit() |> get_in([:report, "records_visited"]) == 15
      assert sixth in records_in_dir(tmp)
      File.rm!(Path.join(tmp, sixth))

      # W2: D4a's escalated section dropped.
      d4a = Path.join(tmp, @d4a)
      original = File.read!(d4a)
      doc = Jason.decode!(original)

      File.write!(
        d4a,
        Jason.encode!(
          Map.update!(doc, "sections", &Enum.reject(&1, fn s -> s["view"] =~ "escalated" end))
        )
      )

      assert kinds.() == [{:owed_unadjudicated, @ves}]
      File.write!(d4a, original)

      outside = "docs/conformance/adjudication-D4a-copy.json"
      File.write!(Path.join(tmp, outside), original)
      assert kinds.() == [{:record_outside_walk, outside}]
      File.rm!(Path.join(tmp, outside))

      wrong = "docs/conformance/adjudications/adjudication-W-2026-07-28.json"

      File.write!(
        Path.join(tmp, wrong),
        Jason.encode!(Map.put(doc, "schema", "adjudication-record/0"))
      )

      assert kinds.() == [{:bad_record, wrong}]
      File.rm!(Path.join(tmp, wrong))

      nested = "docs/conformance/adjudications/nested"
      File.mkdir_p!(Path.join(tmp, nested))
      File.write!(Path.join([tmp, nested, "adjudication-N.json"]), original)
      stray = "docs/conformance/adjudications/adjudication-S.jsn"
      File.write!(Path.join(tmp, stray), original)

      assert kinds.() == [
               {:stray_in_walk_root, "docs/conformance/adjudications/adjudication-S.jsn"},
               {:stray_in_walk_root, nested},
               {:record_outside_walk, nested <> "/adjudication-N.json"}
             ]
    end

    # MES-135 B1: the scan population is the files git would commit. A record
    # under a git-ignored path is not committed unless force-added, so while it
    # is only ignored it is not refused (CR 29671's plant, which went red at one
    # seat only); force-added, it is tracked, and scanned and refused. An
    # untracked-and-not-ignored record, and a tracked one, are still refused.
    # A root git cannot list is refused, not skipped.
    test "record_outside_walk scans the files git would commit: ignored is not scanned, untracked and tracked are refused, no work tree is refused",
         %{} do
      tmp = copied_tree()
      on_exit(fn -> File.rm_rf!(tmp) end)
      real = A.load().source_fun
      kinds = fn root -> %{A.load(root: root) | source_fun: real} |> A.audit() |> kinds_of() end
      {:ok, d4b} = File.read(@d4b)

      assert kinds.(tmp) == []

      ignored = "tmp/MCP.Conformance.SomeTest/leftover/record.json"
      File.mkdir_p!(Path.join(tmp, Path.dirname(ignored)))
      File.write!(Path.join(tmp, ignored), d4b)
      assert {"", 0} = System.cmd("git", ["-C", tmp, "check-ignore", "-q", ignored])
      assert kinds.(tmp) == []

      untracked = "docs/conformance/adjudication-D4b-copy.json"
      File.write!(Path.join(tmp, untracked), d4b)
      assert kinds.(tmp) == [{:record_outside_walk, untracked}]

      {_, 0} = System.cmd("git", ["-C", tmp, "add", untracked])

      assert {^untracked <> "\n", 0} =
               System.cmd("git", ["-C", tmp, "ls-files", "--cached", untracked])

      assert kinds.(tmp) == [{:record_outside_walk, untracked}]

      File.rm_rf!(Path.join(tmp, ".git"))

      assert [%{kind: :record_outside_walk, file: ".", detail: detail}] =
               %{A.load(root: tmp) | source_fun: real} |> A.audit() |> Map.fetch!(:defects)

      assert detail =~ "cannot be listed"
      assert detail =~ "refused, not skipped"

      sub = Path.join(tmp, "docs")
      {_, 0} = System.cmd("git", ["init", "-q", tmp])
      assert {:error, why} = A.outside(sub)
      assert why =~ "is not the top level of a git work tree"
    end
  end

  # A copy of the adjudications and buckets directories, the locator and the
  # .gitignore, OUTSIDE the clone (seats share one checkout), made a git work
  # tree of its own with nothing committed: the committed tree's files are
  # untracked-and-not-ignored there, which the scan population includes.
  defp copied_tree do
    tmp = Path.join(System.tmp_dir!(), "mes135-g32-#{System.unique_integer([:positive])}")

    for d <- ["docs/conformance/adjudications", "docs/conformance/buckets"] do
      File.mkdir_p!(Path.join(tmp, d))
      File.cp_r!(d, Path.join(tmp, d))
    end

    File.cp!(A.locator_path(), Path.join(tmp, A.locator_path()))

    # MES-145: a D5 row is recomputed from the censuses @d5_legs names and from
    # bucket-0, so a tree holding D5b-i's record carries them, or G32 refuses
    # every one as `unreadable` (fail-closed, as a D5 input must be).
    d5_inputs =
      for {_, leg} <- A.d5_legs(),
          p <- [leg["measurement"], leg["probe"] | leg["nulls"]],
          p != nil,
          uniq: true,
          do: p

    for p <- [A.bucket_zero_path() | d5_inputs] do
      File.cp!(p, Path.join(tmp, p))
    end

    File.cp!(".gitignore", Path.join(tmp, ".gitignore"))
    {_, 0} = System.cmd("git", ["init", "-q", tmp])
    tmp
  end

  defp kinds_of(%{defects: ds}), do: Enum.map(ds, &{&1.kind, &1.file})

  defp d2b_rows(inputs) do
    {:ok, record} = inputs.records[@d2b]
    [%{"rows" => rows}] = record["sections"]
    rows
  end

  defp d2ai_rows(inputs) do
    {:ok, record} = inputs.records[@d2ai]
    [%{"rows" => rows}] = record["sections"]
    rows
  end

  defp d2aii_rows(inputs) do
    {:ok, record} = inputs.records[@d2aii]
    [%{"rows" => rows}] = record["sections"]
    rows
  end

  # :ok, or the keys in BOTH slices, or the view keys in NEITHER. Computed over
  # the view, so a row the view does not project cannot hide in either answer.
  defp partition(i_rows, ii_rows, view_rows) do
    i = MapSet.new(i_rows, &A.key/1)
    ii = MapSet.new(ii_rows, &A.key/1)
    view = MapSet.new(view_rows, &A.key/1)

    cond do
      not MapSet.disjoint?(i, ii) ->
        {:error, {:overlap, i |> MapSet.intersection(ii) |> Enum.sort()}}

      MapSet.union(i, ii) != view ->
        {:error, {:gap, view |> MapSet.difference(MapSet.union(i, ii)) |> Enum.sort()}}

      true ->
        :ok
    end
  end

  @earners ~w(sdk adapter none_null_passable)

  # The tags of SUCCESS rows whose why_green is absent, names no known earner,
  # carries no statement, or (for an SDK or adapter green) carries no citation
  # that holds its bytes. An SDK green must also cite code under lib/: a claim
  # that the SDK earned it is a claim about the SDK's bytes (MES-130 29500, B1).
  defp d2aii_why_green_defects(rows, source_fun) do
    for r <- rows,
        List.last(census_echo(r)) == "SUCCESS",
        not d2aii_why_green_ok?(r["why_green"], source_fun),
        do: r["tag"]
  end

  defp d2aii_why_green_ok?(%{"earned_by" => e, "statement" => s} = w, source_fun)
       when e in @earners and is_binary(s) and s != "" do
    cites = A.collect(w)

    Enum.all?(cites, &(A.verify(&1, source_fun) == :ok)) and
      (e == "none_null_passable" or cites != []) and
      (e != "sdk" or Enum.any?(cites, &String.starts_with?(&1["file"] || "", "lib/")))
  end

  defp d2aii_why_green_ok?(_, _), do: false

  # The closure rule over a catalogue: [{tag, why}] for every row whose derived
  # conditions differ from lands_when, whose remedy's tokens differ from
  # lands_when, whose owner_record names a comment no catalogue phrase is, whose
  # owner_record names a catalogued phrase none of whose conditions is derived
  # (so the derivation cannot ignore an owner_record: 29491 Q2, kept true by
  # MES-136 correction round 1 after CR 29538 B1), or that is governed
  # (blocked, po or depends_on_fix) exactly when lands_when is empty; plus
  # {:catalogue, {:unused, ids}} for conditions no row uses.
  defp d2aii_closure_defects(rows, conds) do
    used = rows |> Enum.flat_map(& &1["lands_when"]) |> MapSet.new()
    unused = for id <- Map.keys(conds), id not in used, do: id
    catalogue = if unused == [], do: [], else: [{:catalogue, {:unused, Enum.sort(unused)}}]
    Enum.flat_map(rows, &closure_row_defects(&1, conds)) ++ catalogue
  end

  defp closure_row_defects(r, conds) do
    owner_record = get_in(r, ["sdk_gap", "owner_record"])
    lw = r["lands_when"]

    derived = derived_conditions(r, conds)

    tokens =
      for {id, c} <- conds,
          String.contains?(r["remedy"] || "", c["remedy_token"]) != id in lw,
          do: {r["tag"], {:token, id}}

    uncat = uncatalogued(owner_record, conds)

    not_derived =
      for p <- owner_record_not_derived(owner_record, conds, derived),
          do: {r["tag"], {:owner_record_not_derived, p}}

    governed =
      r["disposition"] in ~w(blocked_on_sdk_gap po_decision_required) or
        Map.has_key?(r, "depends_on_fix")

    List.flatten([
      if(Enum.sort(derived) == lw,
        do: [],
        else: [{r["tag"], {:lands_when, Enum.sort(derived), lw}}]
      ),
      tokens,
      if(uncat == [], do: [], else: [{r["tag"], {:uncatalogued, uncat}}]),
      not_derived,
      if(governed == (lw != []), do: [], else: [{r["tag"], :ungoverned}])
    ])
  end

  # Every comment an owner_record names must be some condition's phrase.
  defp uncatalogued(nil, _conds), do: []

  defp uncatalogued(owner_record, conds) do
    phrases = for {_, c} <- conds, do: c["owner_record_phrase"]

    ~r/comment \d+(?: \([a-z]\))?/
    |> Regex.scan(owner_record)
    |> List.flatten()
    |> Enum.reject(&(&1 in phrases))
  end

  # D2a-i's derivation (MES-129 29472): phrase containment, and d4a_fix_sdk by
  # the depends_on_fix pointer.
  defp d2ai_derived(r, conds) do
    Enum.sort(
      for {id, c} <- conds,
          (c["owner_record_phrase"] && r["sdk_gap"] &&
             String.contains?(r["sdk_gap"]["owner_record"], c["owner_record_phrase"])) ||
            (id == "d4a_fix_sdk" and Map.has_key?(r, "depends_on_fix")),
          do: id
    )
  end

  # The catalogued phrases an owner_record names for which no condition carrying
  # that phrase is derived. Phrase containment derived every such condition
  # until ruled_questions narrowed it (MES-136); this restores "the derivation
  # cannot ignore an owner_record" for any record's catalogue and derivation.
  defp owner_record_not_derived(nil, _conds, _derived), do: []

  defp owner_record_not_derived(owner_record, conds, derived) do
    conds
    |> Enum.filter(fn {_, c} ->
      is_binary(c["owner_record_phrase"]) and
        String.contains?(owner_record, c["owner_record_phrase"])
    end)
    |> Enum.group_by(fn {_, c} -> c["owner_record_phrase"] end, &elem(&1, 0))
    |> Enum.reject(fn {_, ids} -> Enum.any?(ids, &(&1 in derived)) end)
    |> Enum.map(&elem(&1, 0))
    |> Enum.sort()
  end

  defp derived_conditions(r, conds) do
    owner_record = get_in(r, ["sdk_gap", "owner_record"])

    conds
    |> Enum.filter(fn {_, c} -> derives?(r, c, owner_record) end)
    |> Enum.map(&elem(&1, 0))
    |> Enum.sort()
  end

  # A condition naming ruled_questions shares its owner_record phrase with its
  # siblings (MES-136: four ids on MES-43 comment 29510), so the phrase derives
  # it only on a row whose ruling names exactly those questions, either or not.
  defp derives?(r, c, owner_record) do
    ruling = r["ruling"]

    (is_binary(c["owner_record_phrase"]) and is_binary(owner_record) and
       String.contains?(owner_record, c["owner_record_phrase"]) and
       (not is_list(c["ruled_questions"]) or
          (is_map(ruling) and ruling["questions"] == c["ruled_questions"] and
             ruling["either"] == true == (c["either"] == true)))) or
      (is_binary(c["depends_on_fix_tag"]) and
         get_in(r, ["depends_on_fix", "tag"]) == c["depends_on_fix_tag"])
  end

  # The amended null rule (MES-130, 29491 Q5): {scenario => the checks the null
  # run passed, scenarios the counts cannot place without a reading}. A reading
  # that does not reconcile with the census places nothing.
  defp null_placements(null, loc, readings) do
    results =
      json(@v2a)["rows"]
      |> Enum.map(&Enum.at(String.split(&1["tag"], "/"), 1))
      |> Enum.uniq()
      |> Enum.map(&null_placement(&1, null, loc, Map.get(readings, &1, %{})))

    {Map.new(results, fn {s, p, _} -> {s, p} end), for({s, _, true} <- results, do: s)}
  end

  defp null_placement(s, null, loc, rd) do
    [sc] = Enum.filter(null, &String.starts_with?(&1["artefact_dir"] || "", "server-#{s}-"))
    names = for r <- loc, r["scenario"] == s, do: r["name"]
    failed = for f <- sc["failed_checks"] || [], do: f["name"]
    placed = place(sc["checks"], names, failed, rd["not_emitted"] || [], rd["not_success"] || %{})
    {s, placed || [], place(sc["checks"], names, failed, [], %{}) == nil}
  end

  defp place(c, names, failed, not_emitted, not_success) do
    candidates = ((names -- failed) -- not_emitted) -- Map.keys(not_success)
    other = for k <- ~w(SKIPPED INFO), c[k] > 0, into: %{}, do: {k, c[k]}

    if length(names) - length(not_emitted) == c["total"] and
         length(failed) == c["FAILURE"] + c["WARNING"] and
         Enum.frequencies(Map.values(not_success)) == other and
         length(candidates) == c["SUCCESS"],
       do: Enum.uniq(candidates)
  end

  defp selected(view_rows, %{"field" => f, "segment" => i, "starts_with" => p}) do
    Enum.filter(view_rows, fn r ->
      r[f] |> String.split("/") |> Enum.at(i) |> Kernel.||("") |> String.starts_with?(p)
    end)
  end

  defp selected(view_rows, %{"field" => f, "segment" => i, "not_starts_with" => p}) do
    Enum.reject(view_rows, fn r ->
      r[f] |> String.split("/") |> Enum.at(i) |> Kernel.||("") |> String.starts_with?(p)
    end)
  end

  defp selector_equality(rows, view_rows, selector) do
    got = rows |> Enum.map(&A.key/1) |> Enum.sort()
    want = view_rows |> selected(selector) |> Enum.map(&A.key/1) |> Enum.sort()

    if got == want,
      do: :ok,
      else: {:error, {:rows_differ, got -- want, want -- got}}
  end

  # [scenario, name, status] read out of the cited census window.
  defp census_echo(row) do
    b = row["oc_status_at_accepted_run"]["bytes"]
    # The window opens on the key's scenario line.
    [scenario] = Regex.run(~r/\A\s*"([^"]+)",/, b, capture: :all_but_first)

    [name, status] =
      Regex.run(~r/"name": "([^"]+)",\s*"status": "([A-Z]+)"/, b, capture: :all_but_first)

    [scenario, name, status]
  end

  defp why_green_owed?(r) do
    r["disposition"] == "blocked_on_sdk_gap" and List.last(census_echo(r)) == "SUCCESS"
  end

  # The tags of owed rows whose why_green is absent, carries no statement, or
  # carries no citation that holds its bytes.
  defp why_green_defects(rows, source_fun) do
    for r <- rows, why_green_owed?(r), not why_green_ok?(r["why_green"], source_fun), do: r["tag"]
  end

  defp why_green_ok?(%{"statement" => s} = w, source_fun) when is_binary(s) and s != "" do
    cites = A.collect(w)
    cites != [] and Enum.all?(cites, &(A.verify(&1, source_fun) == :ok))
  end

  defp why_green_ok?(_, _), do: false

  @mrtr_needle ~r/input_required|inputRequests|requestState|inputResponses|RequestState|on_input_required/

  # Non-ET-CC register rows whose body (its line to the next register row in
  # the same file) matches the needle. Sorted keys.
  defp mrtr_non_etcc_units, do: non_etcc_units(@mrtr_needle)

  defp non_etcc_units(needle) do
    json("docs/conformance/etcc-register.json")["rows"]
    |> Enum.group_by(& &1["file"])
    |> Enum.flat_map(fn {file, rows} -> non_etcc_units(file, rows, needle) end)
    |> Enum.sort()
  end

  defp non_etcc_units(file, rows, needle) do
    src = file |> File.read!() |> String.split("\n")
    starts = rows |> Enum.map(& &1["line"]) |> Enum.sort()

    for r <- rows,
        r["label"] != "ET-CC",
        stop = Enum.find(starts, length(src) + 1, &(&1 > r["line"])) - 1,
        body = src |> Enum.slice((r["line"] - 1)..(stop - 1)//1) |> Enum.join("\n"),
        Regex.match?(needle, body),
        do: r["key"]
  end

  defp status_echo(row),
    do:
      Regex.run(
        ~r/"name": "([^"]+)",\s*"status": "([A-Z]+)"/,
        row["oc_status_at_accepted_run"]["bytes"],
        capture: :all_but_first
      )

  # The section's population sentence must EQUAL the predicate, and no prose leaf
  # of the record may say "untested" (case-insensitive). Leaves under a `bytes`
  # key are quotations of other files and are exempt.
  defp rendering_defects(record) do
    sentence =
      for s <- record["sections"],
          s["population_sentence"] != @population_sentence,
          do: {:population_sentence, s["population_sentence"]}

    sentence ++ for leaf <- prose_leaves(record), leaf =~ ~r/untested/i, do: {:untested, leaf}
  end

  defp prose_leaves(m) when is_map(m),
    do: Enum.flat_map(m, fn {k, v} -> if k == "bytes", do: [], else: prose_leaves(v) end)

  defp prose_leaves(l) when is_list(l), do: Enum.flat_map(l, &prose_leaves/1)
  defp prose_leaves(s) when is_binary(s), do: [s]
  defp prose_leaves(_), do: []

  defp json(path), do: path |> File.read!() |> Jason.decode!()

  defp replace_citation(c, c, new), do: new

  defp replace_citation(m, c, new) when is_map(m),
    do: Map.new(m, fn {k, v} -> {k, replace_citation(v, c, new)} end)

  defp replace_citation(l, c, new) when is_list(l), do: Enum.map(l, &replace_citation(&1, c, new))
  defp replace_citation(x, _c, _new), do: x

  # Every record in the directory, listed independently of the guard's walk
  # (MES-135 N3). The per-record G31 units list it inline, at compile time.
  defp records_in_dir(root) do
    dir = Path.join(root, "docs/conformance/adjudications")

    dir
    |> File.ls!()
    |> Enum.filter(&String.ends_with?(&1, ".json"))
    |> Enum.map(&("docs/conformance/adjudications/" <> &1))
    |> Enum.sort()
  end

  defp client?(tag), do: String.starts_with?(tag, "oc:client/")

  # --- synthetic inputs ---------------------------------------------------------

  @view "docs/conformance/buckets/bucket-x.json"
  @rec "docs/conformance/adjudications/adjudication-X.json"
  @src "test/src.exs"
  # The members' own tests, for K1's et_test tie: "M/test a" and "M/test e".
  @owner_src "test/owner.exs"
  @owner_body """
  defmodule M do
    test "a" do
      assert x == 1
    end

    test "e" do
      assert e == 1
    end
  end
  """
  @owner_lines %{"M/test a" => [3, 3], "M/test e" => [7, 7]}
  @owner_bytes %{"M/test a" => "assert x == 1", "M/test e" => "assert e == 1"}
  # The synthetic locator: each synthetic tag is emitted at [0, 10].
  @locator %{"oc:t1" => [[0, 10]], "oc:e" => [[0, 10]]}
  @harness %{"harness_sha256" => "abc", "byte_span" => [0, 5], "bytes" => "x"}

  defp view_row(member, claim, tag, extra \\ %{}) do
    Map.merge(
      %{
        "member" => %{"register_key" => member},
        "claim" => claim,
        "tag" => tag,
        "shape" => "contradicting",
        "verdicts" => %{"et" => "green", "oc" => "red"},
        "bucket" => "x"
      },
      extra
    )
  end

  defp row(vr, overrides \\ %{}) do
    Map.merge(
      %{
        "member" => vr["member"]["register_key"],
        "claim" => vr["claim"],
        "tag" => vr["tag"],
        "echo" => A.echo(vr),
        "et_test" => %{
          "file" => @owner_src,
          "lines" => @owner_lines[vr["member"]["register_key"]],
          "bytes" => @owner_bytes[vr["member"]["register_key"]]
        },
        "check" => %{"requires" => "x", "predicate" => @harness},
        "root_cause" => "R0",
        "if_conformance_fixed" => [],
        "disposition" => "fix_sdk",
        "rationale" => "r"
      },
      overrides
    )
  end

  defp inputs(view_rows, sections, opts \\ []) do
    %{
      walk: [@rec],
      records: %{
        @rec =>
          Keyword.get(
            opts,
            :record,
            {:ok,
             %{
               "schema" => "adjudication-record/1",
               "authored_by_hand" => true,
               "ticket" => "MES-1",
               "sections" => sections
             }}
          )
      },
      anchor: [@view],
      strays: [],
      outside: {:ok, []},
      locator: {:ok, @locator},
      views: %{
        @view =>
          {:ok,
           %{"schema" => Keyword.get(opts, :view_schema, "bucket-view/1"), "rows" => view_rows}}
      },
      source_fun: fn
        @src -> {:ok, "line one\n  assert   x == 1\nline three\n"}
        @owner_src -> {:ok, @owner_body}
        _ -> {:error, :enoent}
      end
    }
  end

  @rec2 "docs/conformance/adjudications/adjudication-Y.json"

  defp two_records(view_rows, sections1, sections2) do
    base = inputs(view_rows, sections1)

    rec = fn ss ->
      {:ok,
       %{
         "schema" => "adjudication-record/1",
         "authored_by_hand" => true,
         "ticket" => "MES-1",
         "sections" => ss
       }}
    end

    %{base | walk: [@rec, @rec2], records: %{@rec => rec.(sections1), @rec2 => rec.(sections2)}}
  end

  defp section(rows, closure \\ "closed", extra \\ %{}),
    do: Map.merge(%{"view" => @view, "closure" => closure, "rows" => rows}, extra)

  # The synthetic view is owed. Unless a closed section binds it, it is pending
  # on MES-1, the synthetic records' ticket, so the units below exercise the
  # set and row clauses and the universe clauses have units of their own.
  defp audit(inputs) do
    closed? =
      Enum.any?(inputs.records, fn
        {_, {:ok, %{"sections" => ss}}} when is_list(ss) ->
          Enum.any?(ss, &(is_map(&1) and &1["view"] == @view and &1["closure"] == "closed"))

        _ ->
          false
      end)

    A.audit(inputs, %{not_owed: %{}, pending: if(closed?, do: %{}, else: %{@view => "MES-1"})})
  end

  defp kinds(inputs), do: inputs |> audit() |> Map.fetch!(:defects) |> Enum.map(& &1.kind)

  defp a, do: view_row("M/test a", "claim a", "oc:t1")
  defp b, do: view_row("M/test a", "claim b", "oc:t1")

  describe "the key" do
    test "is the same triple from a view row and from a record row" do
      assert A.key(a()) == ["M/test a", "claim a", "oc:t1"]
      assert A.key(row(a())) == A.key(a())
    end

    test "a component the row does not carry is nil" do
      assert A.key(%{"tag" => "oc:t"}) == [nil, nil, "oc:t"]
    end

    test "two edges sharing a member are two keys" do
      refute A.key(a()) == A.key(b())
    end
  end

  describe "set equality, both ways" do
    test "positive: every edge adjudicated once is clean" do
      assert kinds(inputs([a(), b()], [section([row(a()), row(b())])])) == []
    end

    test "missing: a closed section that omits an edge" do
      assert kinds(inputs([a(), b()], [section([row(a())])])) == [:missing]
    end

    test "an open section may omit an edge, and must name an owner" do
      assert kinds(inputs([a(), b()], [section([row(a())], "open", %{"owner" => "MES-1"})])) == []
      assert kinds(inputs([a(), b()], [section([row(a())], "open")])) == [:open_without_owner]
    end

    test "missing fires when ANY bound section is closed" do
      sections = [section([row(a())], "open", %{"owner" => "MES-1"}), section([], "closed")]
      assert kinds(inputs([a(), b()], sections)) == [:missing]
    end

    test "phantom: an edge the view does not project, even in an open section" do
      ghost = row(a(), %{"claim" => "no such claim"})

      assert :phantom in kinds(
               inputs([a()], [section([row(a()), ghost], "open", %{"owner" => "MES-1"})])
             )
    end

    test "duplicate: one edge adjudicated twice across sections" do
      sections = [
        section([row(a())], "open", %{"owner" => "MES-1"}),
        section([row(a())], "open", %{"owner" => "MES-1"})
      ]

      assert kinds(inputs([a()], sections)) == [:duplicate]
    end

    # MES-135 K3: two records each closing a disjoint half of one view pass
    # duplicate (the halves are disjoint) and missing (the union is complete).
    test "closure_not_exclusive: two closed sections over disjoint halves, naming both files" do
      two = two_records([a(), b()], [section([row(a())])], [section([row(b())])])
      %{defects: ds} = audit(two)

      assert Enum.map(ds, &{&1.kind, &1.file}) == [
               {:closure_not_exclusive, @rec},
               {:closure_not_exclusive, @rec2}
             ]

      assert Enum.all?(ds, &(&1.detail =~ @rec and &1.detail =~ @rec2))
    end

    test "closure_not_exclusive: one closed section and an open one is the split view, clean" do
      two =
        two_records([a(), b()], [section([row(a())], "open", %{"owner" => "MES-1"})], [
          section([row(b())])
        ])

      assert audit(two).defects == []
    end

    # MES-135 F7: set defects were attributed to the view's FIRST section's file.
    test "missing is attributed to the closing section's file, not the first section's" do
      two =
        two_records([a(), b()], [section([row(a())], "open", %{"owner" => "MES-1"})], [
          section([])
        ])

      assert [%{kind: :missing, file: @rec2}] = audit(two).defects
    end

    test "duplicate is attributed to every file holding the key" do
      two =
        two_records([a()], [section([row(a())], "open", %{"owner" => "MES-1"})], [
          section([row(a())])
        ])

      assert Enum.map(audit(two).defects, &{&1.kind, &1.file}) == [
               {:duplicate, @rec},
               {:duplicate, @rec2}
             ]
    end

    test "view_key_collision: a view whose rows do not key uniquely is refused" do
      assert kinds(inputs([a(), a()], [section([row(a())])])) == [:view_key_collision]
    end

    test "unknown_view: a section bound to something that is not a view" do
      assert kinds(inputs([a()], [section([row(a())])], view_schema: "other/1")) == [
               :unknown_view
             ]
    end
  end

  describe "the universe, unit by unit (MES-135 K2)" do
    @v0 "docs/conformance/buckets/bucket-0.json"
    @vo "docs/conformance/buckets/bucket-o.json"
    @none %{not_owed: %{}, pending: %{}}

    defp u_kinds(inputs, policy),
      do: inputs |> A.audit(policy) |> Map.fetch!(:defects) |> Enum.map(&{&1.kind, &1.file})

    test "owed_unadjudicated: an owed view no closed section binds, not pending" do
      i = %{inputs([a()], [section([row(a())])]) | anchor: [@view, @vo]}
      assert u_kinds(i, @none) == [{:owed_unadjudicated, @vo}]
      assert u_kinds(i, %{@none | pending: %{@vo => "MES-9"}}) == []
      assert u_kinds(i, %{@none | not_owed: %{@vo => "why"}}) == []
    end

    test "an owed view bound only by an OPEN section is still owed" do
      i = inputs([a()], [section([row(a())], "open", %{"owner" => "MES-1"})])
      assert u_kinds(i, @none) == [{:owed_unadjudicated, @view}]
    end

    test "pending_but_closed: a closed view still named in @pending" do
      i = inputs([a()], [section([row(a())])])
      assert u_kinds(i, %{@none | pending: %{@view => "MES-1"}}) == [{:pending_but_closed, @rec}]
    end

    test "catalogue_names_absent_view: either catalogue naming a view the listing lacks" do
      i = inputs([a()], [section([row(a())])])

      assert u_kinds(i, %{@none | not_owed: %{@v0 => "why"}}) == [
               {:catalogue_names_absent_view, @v0}
             ]

      assert u_kinds(i, %{@none | pending: %{@v0 => "MES-9"}}) == [
               {:catalogue_names_absent_view, @v0}
             ]
    end

    test "catalogue_names_absent_view: @pending naming an excluded view" do
      i = %{inputs([a()], [section([row(a())])]) | anchor: [@view, @v0]}
      policy = %{not_owed: %{@v0 => "why"}, pending: %{@v0 => "MES-9"}}
      assert u_kinds(i, policy) == [{:catalogue_names_absent_view, @v0}]
    end

    test "bound_to_excluded: a section binding a view that is not owed" do
      i = inputs([a()], [section([row(a())])])
      assert u_kinds(i, %{@none | not_owed: %{@view => "why"}}) == [{:bound_to_excluded, @rec}]
    end

    test "bound_outside_anchor: a section binding a view the listing lacks" do
      i = %{inputs([a()], [section([row(a())])]) | anchor: [@vo]}
      policy = %{@none | pending: %{@vo => "MES-9"}}
      assert u_kinds(i, policy) == [{:bound_outside_anchor, @rec}]
    end

    test "owner_mismatch: an open section owned by a ticket that does not close its view" do
      open = fn owner -> section([row(a())], "open", %{"owner" => owner}) end
      pending = %{@none | pending: %{@view => "MES-1"}}

      assert u_kinds(inputs([a()], [open.("MES-1")]), pending) == []
      assert u_kinds(inputs([a()], [open.("MES-2")]), pending) == [{:owner_mismatch, @rec}]

      # Once closed, the owner is the closing record's ticket.
      closed = two_records([a(), b()], [open.("MES-1")], [section([row(b())])])
      assert u_kinds(closed, @none) == []

      assert u_kinds(
               put_in(
                 closed.records[@rec2],
                 {:ok, put_in(elem(closed.records[@rec2], 1), ["ticket"], "MES-7")}
               ),
               @none
             ) ==
               [{:owner_mismatch, @rec}]
    end

    test "owner_mismatch: a closing record with no ticket is judged, not skipped" do
      closed =
        two_records([a(), b()], [section([row(a())], "open", %{"owner" => "MES-1"})], [
          section([row(b())])
        ])

      {:ok, doc} = closed.records[@rec2]
      untick = put_in(closed.records[@rec2], {:ok, Map.delete(doc, "ticket")})
      assert u_kinds(untick, @none) == [{:owner_mismatch, @rec}]
    end

    test "empty_closure_unwarranted: a closed empty section over an empty view that does not say why" do
      # Each echoed faithfully (MES-144), so the echo is not what refuses.
      empty = fn view ->
        put_in(
          inputs([], [section([], "closed", %{"emptiness" => A.emptiness(view)})]).views[@view],
          {:ok, view}
        )
      end

      stated = %{
        "schema" => "bucket-view/1",
        "rows" => [],
        "count" => 0,
        "emptiness_reason" => %{"code" => "by_construction"}
      }

      # A zero-row closure is still a visited record with no rows, so reach fires too.
      assert u_kinds(empty.(stated), @none) == [{:reach, ""}]

      for bad <- [
            Map.delete(stated, "emptiness_reason"),
            %{stated | "emptiness_reason" => %{}},
            %{stated | "count" => 3}
          ] do
        assert u_kinds(empty.(bad), @none) == [{:empty_closure_unwarranted, @rec}, {:reach, ""}]
      end
    end

    # MES-144 (authored 30052, ratified 30055, Q1 and Q2).
    @stated_empty %{
      "schema" => "bucket-view/1",
      "rows" => [],
      "count" => 0,
      "emptiness_reason" => %{"code" => "by_construction", "measured" => "0 of 163"},
      "universe" => %{"count" => 163, "name" => "edges"},
      "projected_from" => %{"crosswalk" => %{"sha256" => "aa"}}
    }

    defp closed_empty(view, extra),
      do: put_in(inputs([], [section([], "closed", extra)]).views[@view], {:ok, view})

    test "the emptiness echo is count, emptiness_reason and universe; not projected_from" do
      assert A.emptiness_fields() == ~w(count emptiness_reason universe)
      assert A.emptiness(@stated_empty) == Map.drop(@stated_empty, ~w(schema rows projected_from))
    end

    test "emptiness_unechoed: a closed empty section over an empty view with no echo" do
      assert u_kinds(closed_empty(@stated_empty, %{}), @none) == [
               {:emptiness_unechoed, @rec},
               {:reach, ""}
             ]

      echoed = %{"emptiness" => A.emptiness(@stated_empty)}
      assert u_kinds(closed_empty(@stated_empty, echoed), @none) == [{:reach, ""}]
    end

    test "emptiness_unechoed is not judged over a view that projects rows" do
      # A split view's closing section with no rows of its own claims no zero.
      two =
        two_records([a()], [section([row(a())], "open", %{"owner" => "MES-1"})], [section([])])

      assert u_kinds(two, @none) == []
      # A lone closed empty section over a view with a row is missing's.
      assert u_kinds(inputs([a()], [section([])]), @none) == [{:missing, @rec}, {:reach, ""}]
    end

    test "emptiness_drift: each echoed field moved in the view, alone" do
      echoed = %{"emptiness" => A.emptiness(@stated_empty)}

      drift = [{:emptiness_drift, @rec}, {:reach, ""}]

      for {moved, want} <- [
            # a rows-less view whose count is not 0 is empty_closure_unwarranted's too
            {%{@stated_empty | "count" => 1}, [{:empty_closure_unwarranted, @rec} | drift]},
            {put_in(@stated_empty, ["emptiness_reason", "measured"], "0 of 170"), drift},
            {put_in(@stated_empty, ["universe", "count"], 170), drift},
            {Map.delete(@stated_empty, "universe"), drift}
          ] do
        assert u_kinds(closed_empty(moved, echoed), @none) == want
      end

      # projected_from is not echoed: moving it alone is clean.
      pf = put_in(@stated_empty, ["projected_from", "crosswalk", "sha256"], "bb")
      assert u_kinds(closed_empty(pf, echoed), @none) == [{:reach, ""}]
    end

    test "emptiness_drift: an echo with a field the view lacks, or not a map" do
      extra = %{"emptiness" => Map.put(A.emptiness(@stated_empty), "bucket", "3")}

      assert u_kinds(closed_empty(@stated_empty, extra), @none) == [
               {:emptiness_drift, @rec},
               {:reach, ""}
             ]

      for junk <- ["0", nil, []] do
        assert u_kinds(closed_empty(@stated_empty, %{"emptiness" => junk}), @none) == [
                 {:emptiness_drift, @rec},
                 {:reach, ""}
               ]
      end
    end

    test "emptiness_drift: an echo on a section that claims no zero" do
      echo = %{"emptiness" => A.emptiness(@stated_empty)}
      open = inputs([a()], [section([row(a())], "open", Map.put(echo, "owner", "MES-1"))])
      assert u_kinds(open, %{@none | pending: %{@view => "MES-1"}}) == [{:emptiness_drift, @rec}]

      assert u_kinds(inputs([a()], [section([row(a())], "closed", echo)]), @none) == [
               {:emptiness_drift, @rec}
             ]
    end

    test "a row re-projected into a closed empty view: missing AND emptiness_drift" do
      echoed = %{"emptiness" => A.emptiness(@stated_empty)}
      grown = %{@stated_empty | "rows" => [a()], "count" => 1}

      assert grown
             |> closed_empty(echoed)
             |> A.audit(@none)
             |> Map.fetch!(:defects)
             |> Enum.map(& &1.kind) ==
               [:missing, :emptiness_drift, :reach]
    end

    test "not entailed, both ways: each case is caught by exactly one clause" do
      # A view contradicting itself, echoed faithfully: empty_closure_unwarranted alone.
      bad = %{@stated_empty | "count" => 3}

      assert u_kinds(closed_empty(bad, %{"emptiness" => A.emptiness(bad)}), @none) == [
               {:empty_closure_unwarranted, @rec},
               {:reach, ""}
             ]

      # The premise moved at zero rows: emptiness_drift alone.
      r2 = put_in(@stated_empty, ["emptiness_reason", "measured"], "0 of 170")

      assert u_kinds(closed_empty(r2, %{"emptiness" => A.emptiness(@stated_empty)}), @none) == [
               {:emptiness_drift, @rec},
               {:reach, ""}
             ]
    end

    test "stray_in_walk_root and record_outside_walk are refused from the inputs" do
      i = %{
        inputs([a()], [section([row(a())])])
        | strays: ["x/y.jsn"],
          outside: {:ok, ["z.json"]}
      }

      assert u_kinds(i, @none) == [
               {:stray_in_walk_root, "x/y.jsn"},
               {:record_outside_walk, "z.json"}
             ]
    end
  end

  describe "content tied to the key, unit by unit (MES-135 K1)" do
    test "et_test_foreign: a member row citing another test, or no citation" do
      other =
        row(a(), %{
          "et_test" => %{"file" => @owner_src, "lines" => [7, 7], "bytes" => "assert e == 1"}
        })

      assert kinds(inputs([a()], [section([other])])) == [:et_test_foreign]

      prose = row(a(), %{"et_test" => "the test that sends x"})
      assert kinds(inputs([a()], [section([prose])])) == [:et_test_foreign]

      none = row(a(), %{"et_test" => nil})
      assert kinds(inputs([a()], [section([none])])) == [:et_test_foreign]
    end

    test "et_test_foreign: a member-less row must carry et_test null" do
      m = view_row(nil, nil, "oc:t1") |> Map.delete("member")
      ok = row(m, %{"member" => nil, "et_test" => nil})
      assert kinds(inputs([m], [section([ok])])) == []

      kept =
        row(m, %{
          "member" => nil,
          "et_test" => %{"file" => @owner_src, "lines" => [3, 3], "bytes" => "assert x == 1"}
        })

      assert kinds(inputs([m], [section([kept])])) == [:et_test_foreign]
    end

    test "check_foreign: no harness span under check overlaps the tag's own sites" do
      far = row(a(), %{"check" => %{"predicate" => %{@harness | "byte_span" => [20, 30]}}})
      assert kinds(inputs([a()], [section([far])])) == [:check_foreign]

      prose = row(a(), %{"check" => %{"requires" => "x", "predicate" => "the validator"}})
      assert kinds(inputs([a()], [section([prose])])) == [:check_foreign]

      # Touching is not overlapping: spans are half-open.
      touch = row(a(), %{"check" => %{"predicate" => %{@harness | "byte_span" => [10, 12]}}})
      assert kinds(inputs([a()], [section([touch])])) == [:check_foreign]
    end

    test "check_foreign: a tag that is not a locator token" do
      t = view_row("M/test a", "claim a", "oc:t9")
      assert kinds(inputs([t], [section([row(t)])])) == [:check_foreign]
    end

    test "check_foreign: an oc:none/ row cites no harness span under check" do
      n = view_row("M/test a", "claim a", "oc:none/x/CG1")
      assert kinds(inputs([n], [section([row(n, %{"check" => %{"requires" => "x"}})])])) == []
      assert kinds(inputs([n], [section([row(n)])])) == [:check_foreign]
    end

    test "root_cause_foreign: an R<n> whose stated_at does not carry **R<n>**" do
      cite = fn b -> %{"file" => @src, "lines" => [2, 2], "bytes" => b} end
      stated = %{"file" => @src, "lines" => [2, 2], "bytes" => "assert x == 1"}
      src = fn -> {:ok, "line one\n| **R6** the cause |\nline three\n"} end

      i = fn rc ->
        base = inputs([a()], [section([row(a(), %{"root_cause" => rc})])])

        %{
          base
          | source_fun: fn
              @src -> src.()
              f -> base.source_fun.(f)
            end
        }
      end

      assert kinds(i.(%{"id" => "R6", "stated_at" => cite.("| **R6** the cause |")})) == []

      assert kinds(i.(%{"id" => "R1", "stated_at" => cite.("| **R6** the cause |")})) == [
               :root_cause_foreign
             ]

      assert kinds(i.(%{"id" => "R1"})) == [:root_cause_foreign]

      assert kinds(i.(%{"id" => "R1", "stated_at" => "the report says so"})) == [
               :root_cause_foreign
             ]

      # A cause that is not an R<n> has nothing to tie to.
      assert kinds(i.(%{"id" => "suite_slug", "stated_at" => stated})) == [:citation_drift]
      assert kinds(i.(%{"id" => "suite_slug"})) == []
    end

    test "the ties' anchors are pinned" do
      assert A.locator_path() == "docs/conformance/oc-emitting-sites-2026-07-28.json"
      assert A.no_oc_prefix() == "oc:none/"
      assert Regex.source(A.r_id()) == "\\AR[0-9]+\\z"

      assert A.echo(%{"cg" => "CG1", "tag" => "t", "shape" => "s"}) == %{
               "cg" => "CG1",
               "shape" => "s"
             }
    end

    test "echo holds cg: a bucket-1-shaped view row re-projected under an unchanged key" do
      n = view_row("M/test a", "claim a", "oc:none/x/CG1", %{"cg" => "CG1"})
      r = row(n, %{"check" => %{"requires" => "x"}})
      moved = %{n | "cg" => "CG2"}
      assert kinds(inputs([n], [section([r])])) == []
      assert kinds(inputs([moved], [section([r])])) == [:echo_drift]
    end

    test "an unreadable locator is refused, and every OC row fails to tie" do
      i = %{inputs([a()], [section([row(a())])]) | locator: {:error, "gone"}}
      assert kinds(i) == [:unreadable, :check_foreign]
    end
  end

  describe "rows" do
    test "disposition_outside_set" do
      assert kinds(inputs([a()], [section([row(a(), %{"disposition" => "wontfix"})])])) ==
               [:disposition_outside_set]
    end

    test "extend_test and accept_bound are in the set" do
      assert kinds(inputs([a()], [section([row(a(), %{"disposition" => "extend_test"})])])) == []

      bounded = row(a(), %{"disposition" => "accept_bound", "bound" => "code only, at this seam"})
      assert kinds(inputs([a()], [section([bounded])])) == []
    end

    # MES-127 (29430, Q2): an accept_bound row states its bound as one line.
    test "bound_missing: an accept_bound row without a single-line, non-empty bound" do
      for bound <- [:absent, nil, "", "   ", "two\nlines", "a\r\nb", 7] do
        r = row(a(), %{"disposition" => "accept_bound"})
        r = if bound == :absent, do: r, else: Map.put(r, "bound", bound)
        assert kinds(inputs([a()], [section([r])])) == [:bound_missing], inspect(bound)
      end
    end

    test "extend_to_match and build_test are in the set, with a level and a remedy" do
      built = %{"build_level" => "mock_transport", "remedy" => "add one assertion"}
      target = %{"extend_target" => %{"reading" => "the unit"}}

      assert kinds(
               inputs([a()], [
                 section([row(a(), Map.merge(built, %{"disposition" => "build_test"}))])
               ])
             ) == []

      assert kinds(
               inputs([a()], [
                 section([
                   row(
                     a(),
                     built |> Map.merge(target) |> Map.put("disposition", "extend_to_match")
                   )
                 ])
               ])
             ) == []
    end

    # MES-128 (29444, Q1): both bucket-2 codes carry build_level and a one-line
    # remedy; extend_to_match also names the unit it extends. Shape only.
    test "build_level_missing: a bucket-2 row without a level, a remedy or a target" do
      good = %{
        "build_level" => "pure_unit",
        "remedy" => "one line",
        "extend_target" => %{"reading" => "the unit"}
      }

      for disp <- ~w(extend_to_match build_test),
          {field, bad} <- [
            {"build_level", :absent},
            {"build_level", "unit"},
            {"build_level", nil},
            {"remedy", :absent},
            {"remedy", ""},
            {"remedy", "two\nlines"},
            {"remedy", 7}
          ] do
        r = row(a(), Map.put(good, "disposition", disp))
        r = if bad == :absent, do: Map.delete(r, field), else: Map.put(r, field, bad)

        assert kinds(inputs([a()], [section([r])])) == [:build_level_missing],
               "#{disp} #{field}=#{inspect(bad)}"
      end

      no_target =
        row(a(), good |> Map.delete("extend_target") |> Map.put("disposition", "extend_to_match"))

      assert kinds(inputs([a()], [section([no_target])])) == [:build_level_missing]

      # build_test needs no target, and no other code needs a level.
      assert kinds(
               inputs([a()], [
                 section([
                   row(a(), %{
                     "disposition" => "build_test",
                     "build_level" => "plug",
                     "remedy" => "x"
                   })
                 ])
               ])
             ) == []

      assert kinds(inputs([a()], [section([row(a(), %{"disposition" => "fix_sdk"})])])) == []
    end

    # MES-129 (29460, Q1): a blocked_on_sdk_gap row carries a level, a remedy
    # and an sdk_gap naming the owning ticket, its record there, and a citation
    # of the gap here. Shape only.
    defp gap,
      do: %{
        "owner" => "MES-43",
        "owner_record" => "MES-43 body, Gap 1",
        "record" => %{"file" => @src, "lines" => [2, 2], "bytes" => "assert x == 1"}
      }

    defp blocked(extra \\ %{}) do
      row(
        a(),
        Map.merge(
          %{
            "disposition" => "blocked_on_sdk_gap",
            "build_level" => "plug",
            "remedy" => "build the unit with the fix",
            "sdk_gap" => gap()
          },
          extra
        )
      )
    end

    test "blocked_on_sdk_gap is in the set, with a level, a remedy and an sdk_gap" do
      assert kinds(inputs([a()], [section([blocked()])])) == []
    end

    test "sdk_gap_missing: a blocked row without a well-shaped sdk_gap" do
      for bad <- [
            :absent,
            nil,
            "MES-43",
            Map.delete(gap(), "owner"),
            Map.put(gap(), "owner", "mes-43"),
            Map.put(gap(), "owner", "MES-43 and more"),
            Map.delete(gap(), "owner_record"),
            Map.put(gap(), "owner_record", ""),
            Map.put(gap(), "owner_record", "two\nlines"),
            Map.delete(gap(), "record"),
            Map.put(gap(), "record", "docs/sprint_4_issues.md:4410")
          ] do
        r =
          if bad == :absent,
            do: Map.delete(blocked(), "sdk_gap"),
            else: blocked(%{"sdk_gap" => bad})

        assert kinds(inputs([a()], [section([r])])) == [:sdk_gap_missing], inspect(bad)
      end
    end

    test "a blocked row's sdk_gap record is a citation, held by citation_drift" do
      # A record with no line window is refused by shape AND, being a
      # malformed citation, by citation_drift: neither masks the other.
      no_lines = Map.put(gap(), "record", %{"file" => @src, "bytes" => "x"})

      assert kinds(inputs([a()], [section([blocked(%{"sdk_gap" => no_lines})])])) ==
               [:sdk_gap_missing, :citation_drift]

      stale = put_in(gap(), ["record", "lines"], [3, 3])

      assert kinds(inputs([a()], [section([blocked(%{"sdk_gap" => stale})])])) == [
               :citation_drift
             ]
    end

    test "build_level_missing extends to blocked_on_sdk_gap; an sdk_gap on another code is not required" do
      assert kinds(inputs([a()], [section([Map.delete(blocked(), "build_level")])])) ==
               [:build_level_missing]

      assert kinds(inputs([a()], [section([Map.delete(blocked(), "remedy")])])) ==
               [:build_level_missing]

      assert kinds(inputs([a()], [section([Map.delete(blocked(), "extend_target")])])) == []
      assert kinds(inputs([a()], [section([row(a(), %{"disposition" => "fix_sdk"})])])) == []
    end

    test "a bound on a row that is not accept_bound is not required" do
      assert kinds(inputs([a()], [section([row(a(), %{"disposition" => "fix_sdk"})])])) == []
    end

    test "bad_row: a missing field is named" do
      [d] =
        inputs([a()], [section([Map.delete(row(a()), "rationale")])])
        |> audit()
        |> Map.get(:defects)

      assert d.kind == :bad_row and d.detail =~ "rationale"
    end

    test "echo_drift: the view's verdict moved under an unchanged key" do
      moved = Map.put(a(), "verdicts", %{"et" => "green", "oc" => "green"})
      assert kinds(inputs([moved], [section([row(a())])])) == [:echo_drift]
    end

    test "an escalated row needs whose_defect and a cause_slug naming the view's cause" do
      esc =
        view_row("M/test e", "c", "oc:e", %{
          "escalation_reason" => "r",
          "escalation_cause" => "slug"
        })

      ok =
        row(esc, %{
          "whose_defect" => "suite",
          "cause_slug" => %{"view" => "slug", "verdict" => "confirmed"}
        })

      assert kinds(inputs([esc], [section([ok])])) == []

      assert kinds(inputs([esc], [section([row(esc)])])) == [:bad_row, :bad_row, :bad_row]

      wrong = put_in(ok, ["cause_slug", "view"], "other")
      assert kinds(inputs([esc], [section([wrong])])) == [:echo_drift]

      corrected = put_in(ok, ["cause_slug", "verdict"], "corrected")
      assert kinds(inputs([esc], [section([corrected])])) == [:bad_row]
    end
  end

  # --- the D1-nd+CU record (MES-138) --------------------------------------------
  #
  # MES-129's rules, applied from the start: the derived set is held to its
  # criterion both ways over the whole view; the counts are the rows'
  # enumeration; the routes equal the routed rows both ways; and every assert
  # the record says it read resolves to an assert at that line.

  @d1 "docs/conformance/adjudications/adjudication-D1-nd-CU-2026-07-28.json"
  @d1ci "docs/conformance/adjudications/adjudication-D1-client-i-2026-07-28.json"
  @d1cii "docs/conformance/adjudications/adjudication-D1-client-ii-2026-07-28.json"
  @d1si "docs/conformance/adjudications/adjudication-D1-server-i-2026-07-28.json"
  @d1sii "docs/conformance/adjudications/adjudication-D1-server-ii-2026-07-28.json"
  @d1siii "docs/conformance/adjudications/adjudication-D1-server-iii-2026-07-28.json"
  @v1 "docs/conformance/buckets/bucket-1-2026-07-28.json"
  @vcu "docs/conformance/buckets/claim-unmatched-2026-07-28.json"
  @assert_word ~r/\b(assert|refute|assert_receive|refute_receive)\b/

  defp d1_section(inputs, view) do
    {:ok, record} = inputs.records[@d1]
    Enum.find(record["sections"], &(&1["view"] == view))
  end

  describe "the D1-nd+CU record (MES-138)" do
    test "bucket-1's section EQUALS the view rows whose member is none_determinable, over all 195; the 174 others are on a leg",
         %{inputs: inputs} do
      leg =
        for r <- json("docs/conformance/etcc-attribution.json")["rows"],
            into: %{},
            do: {r["key"], r["leg"]}

      {:ok, view} = inputs.views[@v1]
      assert length(view["rows"]) == 195

      {nd, others} =
        Enum.split_with(view["rows"], &(leg[&1["member"]["register_key"]] == "none_determinable"))

      section = d1_section(inputs, @v1)
      assert {section["closure"], section["owner"]} == {"open", "MES-143"}
      assert MapSet.new(section["rows"], &A.key/1) == MapSet.new(nd, &A.key/1)
      assert length(section["rows"]) == 21

      # The rows outside the slice, each with its recorded reading: a leg.
      assert Enum.frequencies_by(others, &leg[&1["member"]["register_key"]]) ==
               %{"server" => 103, "client" => 71}
    end

    test "the claim-unmatched section closes the view and records the hand-over from MES-133",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@vcu]
      section = d1_section(inputs, @vcu)

      assert {section["closure"], section["owner"]} == {"closed", "MES-138"}
      assert MapSet.new(section["rows"], &A.key/1) == MapSet.new(view["rows"], &A.key/1)
      assert length(section["rows"]) == 9

      h = section["handed_over_from"]
      assert h["ticket"] == "MES-133" and h["why"] =~ "29609 Q4"
      assert h["view_label"]["file"] == @vcu
      assert h["view_label"]["bytes"] =~ ~s|"adjudication_owner": "MES-133 (D1)"|
      assert view["adjudication_owner"] == "MES-133 (D1)"
    end

    test "every row is one of the D1 family; the counts are the rows' enumeration, per section",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1]

      for {name, view} <- [{"bucket_1_none_determinable", @v1}, {"claim_unmatched", @vcu}] do
        rows = d1_section(inputs, view)["rows"]
        assert Enum.all?(rows, &(&1["disposition"] in A.d1_dispositions()))

        enumerated =
          rows
          |> Enum.group_by(& &1["disposition"], & &1["tag"])
          |> Map.new(fn {d, tags} -> {d, %{"count" => length(tags), "tags" => tags}} end)

        assert record["counts"][name] == enumerated, name
      end

      counts =
        for {name, c} <- record["counts"],
            into: %{},
            do: {name, Map.new(c, fn {d, v} -> {d, v["count"]} end)}

      # Per verdict, negatives included: no redundant row and, since the N5
      # ruling [authored 29707 N5 | ratified 29708], no wrong_against_spec row,
      # in either section.
      assert counts == %{
               "bucket_1_none_determinable" => %{
                 "genuine_extra_coverage" => 17,
                 "not_a_conformance_claim" => 4
               },
               "claim_unmatched" => %{
                 "genuine_extra_coverage" => 3,
                 "not_a_conformance_claim" => 6
               }
             }
    end

    test "the routes equal the routed rows, both ways, and the unused route is named",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1]
      rows = for s <- record["sections"], r <- s["rows"], do: r
      routed = Enum.filter(rows, &Map.has_key?(&1, "routed_to"))

      # Every routed row is a routed disposition, and every such row is routed.
      assert Enum.all?(routed, &Map.has_key?(A.routes(), &1["disposition"]))

      assert Enum.filter(rows, &Map.has_key?(A.routes(), &1["disposition"])) == routed

      by_owner = Enum.frequencies_by(routed, &{&1["routed_to"]["owner"], &1["routed_to"]["to"]})

      assert by_owner ==
               Map.new(record["routing"], &{{&1["owner"], &1["to"]}, &1["rows"]})

      assert by_owner == %{{"MES-153", "A2"} => 10}

      # MES-153 comment 29700 lists the four rows routed at a361a0f as items
      # 1-4, in record order. The six the N5 ruling re-routed (29708) are
      # items 1-6 of MES-153 comment 29716, in record order; its item 7 was
      # withdrawn (MES-153 comment 29722) when the claim-grain ruling
      # [authored 29721 B-A | ratified 29723] made that row genuine.
      second = &"MES-153 comment 29716, item #{&1}"

      assert Enum.map(routed, &{&1["tag"], &1["routed_to"]["owner_record"]}) == [
               {"oc:none/no-oc-scenario/extensions-and-experimental-stay-separate", second.(1)},
               {"oc:none/no-oc-scenario/extensions-inbound-not-validated", second.(2)},
               {"oc:none/no-oc-scenario/notification-framing-encode", second.(3)},
               {"oc:none/no-oc-scenario/sse-codec-round-trip", second.(4)},
               {"oc:none/no-oc-scenario/CG7-exclusion-is-logged",
                "MES-153 comment 29700, item 1"},
               {"oc:none/no-oc-scenario/CG7-non-tools-call-carries-no-headers-opt",
                "MES-153 comment 29700, item 2"},
               {"oc:none/no-oc-scenario/CG1-no-mcp-name-without-a-name-target", second.(5)},
               {"oc:none/no-oc-scenario/MES-115-retry-identity-re-resolved", second.(6)},
               {"oc:none/no-oc-scenario/MES-117-default-caching-policy-values",
                "MES-153 comment 29700, item 3"},
               {"oc:none/no-axis-contact/AC7-identity-factory-not-invoked-on-rejected-origin",
                "MES-153 comment 29700, item 4"}
             ]

      assert [%{"owner" => "MES-152", "to" => "A3"}] =
               Enum.map(record["unused_routes"], &Map.take(&1, ~w(owner to)))

      refute Enum.any?(routed, &(&1["routed_to"]["owner"] == "MES-152"))
    end

    # PM 29708, item B1: the N5 ruling [authored 29707 N5 | ratified 29708]
    # decides not_a_conformance_claim against wrong_against_spec by ONE
    # counterfactual, applied to every row. The both-ways equality of the
    # not-a-claim set and the firing set runs over EVERY D1 record since
    # MES-139 ("every D1 record in the directory", below); MES-138's own
    # figures stay here.
    test "MES-138's figures: 30 rows, 10 of them firing, none wrong_against_spec; its unit covers its two views",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1]
      rows = for s <- record["sections"], r <- s["rows"], do: r
      assert length(rows) == 30
      assert Enum.count(rows, & &1["counterfactual"]["conforming_sdk_can_fail"]) == 10
      refute Enum.any?(rows, &(&1["disposition"] == "wrong_against_spec"))

      # PM 29717: host values are the recorded alternative grain.
      assert is_map(record["counterfactual"]["fires_on_another_grain"])

      # PM 29723: the claim-unmatched view asks of the claim alone.
      unit = record["counterfactual"]["unit"]
      assert Map.keys(unit) == Enum.sort([@v1, @vcu])
      assert unit[@vcu] =~ ~r/\Athe claim: /
    end

    test "every assert a row says it read is an assert at that line; a whole-test window lists them all",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1]

      for s <- record["sections"], r <- s["rows"] do
        assert r["asserts_read"] != [], r["tag"]

        read =
          for entry <- r["asserts_read"],
              [_, file, line, text] <- [Regex.run(~r/\A(test\/[^:]+):(\d+) — (.*)\z/s, entry)] do
            {:ok, src} = inputs.source_fun.(file)

            at =
              src |> String.split("\n") |> Enum.at(String.to_integer(line) - 1) |> String.trim()

            assert at == text and at =~ @assert_word, entry
            {file, String.to_integer(line)}
          end

        # A generator pattern filters what it cannot match: nothing may be dropped.
        assert length(read) == length(r["asserts_read"]) or
                 match?(%{"lines" => [l, l]}, r["et_test"]),
               r["tag"]

        case r["et_test"] do
          %{"lines" => [l, l]} ->
            # A doctest: its body is the @doc example, cited in doctest_body.
            assert r["doctest_body"]["file"] == "lib/mcp/protocol/extensions.ex"
            assert read == []

          %{"file" => f, "lines" => [from, to]} ->
            {:ok, src} = inputs.source_fun.(f)

            in_window =
              for {line, i} <- src |> String.split("\n") |> Enum.with_index(1),
                  i in from..to,
                  line =~ @assert_word,
                  do: {f, i}

            # Every assert in the cited window was read; a bucket-1 window is
            # the whole test, so there the two are equal.
            assert in_window -- read == [], r["tag"]
            if s["view"] == @v1, do: assert(read == in_window, r["tag"])
        end
      end
    end
  end

  # --- the D1-client-i record (MES-139; authored 29729, ratified 29731) -------
  #
  # The slice is declared by a JOIN selector, not a hand list: a view row's leg
  # is not a field of the row but of the member's etcc-attribution.json row, so
  # D2a-ii's field selector cannot express it (29731, Q4). Pinned literally here,
  # and held both ways over the whole view.

  @d1ci_selector %{
    "join" => "docs/conformance/etcc-attribution.json",
    "on" => "member.register_key",
    "leg" => "client",
    "module_in" => ["MCP.ClientTest", "MCP.ClientToolSchemasTest"]
  }

  defp d1ci_rows(inputs) do
    {:ok, record} = inputs.records[@d1ci]
    [section] = record["sections"]
    section["rows"]
  end

  defp leg_of do
    for r <- json("docs/conformance/etcc-attribution.json")["rows"],
        into: %{},
        do: {r["key"], r["leg"]}
  end

  defp join_selected(view_rows, legs, %{"leg" => leg, "module_in" => mods}) do
    Enum.filter(
      view_rows,
      &(legs[&1["member"]["register_key"]] == leg and &1["member"]["module"] in mods)
    )
  end

  # MES-140 (29765 Q1, ratified 29766): the complement, so a client test module
  # added later falls in a slice rather than outside both.
  defp join_selected(view_rows, legs, %{"leg" => leg, "module_not_in" => mods}) do
    Enum.filter(
      view_rows,
      &(legs[&1["member"]["register_key"]] == leg and &1["member"]["module"] not in mods)
    )
  end

  defp join_equality(section_rows, view_rows, selector) do
    want = view_rows |> join_selected(leg_of(), selector) |> MapSet.new(&A.key/1)
    got = MapSet.new(section_rows, &A.key/1)

    if want == got,
      do: :ok,
      else: {:error, {MapSet.difference(got, want), MapSet.difference(want, got)}}
  end

  describe "the D1-client-i record (MES-139)" do
    test "the section EQUALS the join selector's rows, both ways, over all 195; the 160 others carry a leg and module",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1ci]
      [section] = record["sections"]
      {:ok, view} = inputs.views[@v1]
      assert length(view["rows"]) == 195

      assert {section["view"], section["closure"], section["owner"]} == {@v1, "open", "MES-143"}
      assert section["slice"]["selector"] == @d1ci_selector
      assert join_equality(section["rows"], view["rows"], @d1ci_selector) == :ok
      assert length(section["rows"]) == 35

      # The rows outside the slice, each with its recorded reading.
      legs = leg_of()
      inside = join_selected(view["rows"], legs, @d1ci_selector)
      others = view["rows"] -- inside

      assert Enum.frequencies_by(inside, & &1["member"]["module"]) ==
               %{"MCP.ClientTest" => 24, "MCP.ClientToolSchemasTest" => 11}

      assert Enum.frequencies_by(others, &legs[&1["member"]["register_key"]]) ==
               %{"server" => 103, "none_determinable" => 21, "client" => 36}
    end

    test "the join equality refuses one added non-slice row and one dropped slice row",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      rows = d1ci_rows(inputs)
      inside = join_selected(view["rows"], leg_of(), @d1ci_selector)
      [other | _] = view["rows"] -- inside

      assert {:error, {added, none}} =
               join_equality(
                 rows ++ [%{other | "member" => other["member"]["register_key"]}],
                 view["rows"],
                 @d1ci_selector
               )

      assert {MapSet.to_list(added), none} == {[A.key(other)], MapSet.new()}

      [first | rest] = rows
      assert {:error, {none, dropped}} = join_equality(rest, view["rows"], @d1ci_selector)
      assert {none, MapSet.to_list(dropped)} == {MapSet.new(), [A.key(first)]}
    end

    test "every row is one of the D1 family; the counts are the rows' enumeration, negatives included",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1ci]
      rows = d1ci_rows(inputs)
      assert Enum.all?(rows, &(&1["disposition"] in A.d1_dispositions()))

      enumerated =
        rows
        |> Enum.group_by(& &1["disposition"], & &1["tag"])
        |> Map.new(fn {d, tags} -> {d, %{"count" => length(tags), "tags" => tags}} end)

      assert record["counts"] == %{"bucket_1_client_i" => enumerated}

      assert Map.new(enumerated, fn {d, v} -> {d, v["count"]} end) == %{
               "genuine_extra_coverage" => 9,
               "redundant" => 12,
               "not_a_conformance_claim" => 13,
               "wrong_against_spec" => 1
             }
    end

    test "the routes equal the routed rows, both ways; both routes are used",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1ci]
      rows = d1ci_rows(inputs)
      routed = Enum.filter(rows, &Map.has_key?(&1, "routed_to"))

      assert Enum.filter(rows, &Map.has_key?(A.routes(), &1["disposition"])) == routed

      by_owner = Enum.frequencies_by(routed, &{&1["routed_to"]["owner"], &1["routed_to"]["to"]})
      assert by_owner == Map.new(record["routing"], &{{&1["owner"], &1["to"]}, &1["rows"]})
      assert by_owner == %{{"MES-152", "A3"} => 12, {"MES-153", "A2"} => 13}
      assert record["unused_routes"] == []

      # The PM's routing comments (29750): MES-152 comment 29747 lists the 12
      # redundant rows as items 1-12, and MES-153 comment 29748 the 13
      # not-a-claim rows as items 1-13, each in record order.
      a3 = &"MES-152 comment 29747, item #{&1}"
      a2 = &"MES-153 comment 29748, item #{&1}"

      assert Enum.map(routed, &{&1["tag"], &1["routed_to"]["owner_record"]}) == [
               {"oc:none/no-oc-fixture-case/mrtr-no-resolver-returns-result-as-is", a2.(1)},
               {"oc:none/no-oc-scenario/client-discover-probe-error-path", a2.(2)},
               {"oc:none/no-oc-scenario/CG2-non-struct-caps-discarded", a3.(1)},
               {"oc:none/no-oc-scenario/CG2-bad-caps-does-not-kill-client", a2.(3)},
               {"oc:none/no-oc-scenario/CG2-declared-extension-stamped", a3.(2)},
               {"oc:none/no-oc-scenario/CG2-stamped-into-discover-probe", a3.(3)},
               {"oc:none/no-oc-scenario/CG2-key-omitted-when-nothing-declared", a3.(4)},
               {"oc:none/no-oc-scenario/CG2-malformed-advertisement-verbatim", a2.(4)},
               {"oc:none/no-oc-scenario/CG2-invalid-identifier-dropped", a3.(5)},
               {"oc:none/no-oc-scenario/CG2-unencodable-settings-dropped", a3.(6)},
               {"oc:none/no-oc-scenario/client-transport-close-notifies-pending", a2.(5)},
               {"oc:none/no-oc-scenario/client-request-timeout", a2.(6)},
               {"oc:none/no-oc-scenario/client-notification-to-fun-handler", a2.(7)},
               {"oc:none/no-oc-scenario/client-notification-to-pid-handler", a2.(8)},
               {"oc:none/no-oc-scenario/CG7-cache-miss-warn-once", a3.(7)},
               {"oc:none/no-oc-scenario/client-32020-only-on-tools-call", a2.(9)},
               {"oc:none/no-oc-fixture-case/CG7-header-mismatch-recovery", a3.(8)},
               {"oc:none/no-oc-scenario/client-32020-failed-refresh-surfaces-original", a2.(10)},
               {"oc:none/no-oc-scenario/client-32020-recovery-is-one-shot", a2.(11)},
               {"oc:none/no-oc-scenario/client-survives-malformed-tools-list", a2.(12)},
               {"oc:none/no-oc-scenario/CG7-malformed-tools-list-result", a3.(9)},
               {"oc:none/no-oc-scenario/CG7-malformed-refresh-result", a3.(10)},
               {"oc:none/no-oc-fixture-case/CG7-tools-list-pagination", a3.(11)},
               {"oc:none/no-oc-fixture-case/CG7-tools-list-pagination", a3.(12)},
               {"oc:none/no-axis-contact/CG7-excluded-tool-called-anyway-mirrors-nothing",
                a2.(13)}
             ]

      # The wrong_against_spec row carries no route (29735): its remedy is
      # remediation's, recorded by the PM in the register.
      assert [w] = Enum.filter(rows, &(&1["disposition"] == "wrong_against_spec"))
      refute Map.has_key?(w, "routed_to")
    end

    test "every assert a row says it read is an assert at that line, and each whole-test window lists them all",
         %{inputs: inputs} do
      for r <- d1ci_rows(inputs) do
        %{"file" => f, "lines" => [from, to]} = r["et_test"]
        {:ok, src} = inputs.source_fun.(f)
        lines = String.split(src, "\n")

        read =
          for entry <- r["asserts_read"],
              [_, file, line, text] <- [Regex.run(~r/\A(test\/[^:]+):(\d+) — (.*)\z/s, entry)] do
            at = lines |> Enum.at(String.to_integer(line) - 1) |> String.trim()
            assert file == f and at == text and at =~ @assert_word, entry
            {file, String.to_integer(line)}
          end

        assert length(read) == length(r["asserts_read"]) and read != [], r["tag"]

        in_window =
          for {line, i} <- Enum.with_index(lines, 1),
              i in from..to,
              line =~ @assert_word,
              do: {f, i}

        assert read == in_window, r["tag"]
      end
    end

    # Q5-Q7 [authored 29733/29734 | ratified 29735]: a member asserting an
    # axis of an in-scope check, directly or by entailment, is redundant, and
    # its counterpart is the full match where there is one.
    test "the redundant rows: each counterpart and its predicate, the entailed four, and the two that do not fire",
         %{inputs: inputs} do
      red = Enum.filter(d1ci_rows(inputs), &(&1["disposition"] == "redundant"))
      short = &(&1["tag"] |> String.split("/") |> List.last())

      by_token =
        red
        |> Enum.group_by(& &1["oc_counterpart"]["token"], short)
        |> Map.new(fn {t, tags} -> {t |> String.split("/") |> List.last(), Enum.sort(tags)} end)

      assert by_token == %{
               "ClientPopulatesMeta" =>
                 Enum.sort(~w(CG2-non-struct-caps-discarded CG2-declared-extension-stamped
                    CG2-stamped-into-discover-probe CG2-key-omitted-when-nothing-declared
                    CG2-invalid-identifier-dropped CG2-unencodable-settings-dropped)),
               "ClientCustomHeader_Region" =>
                 Enum.sort(~w(CG7-cache-miss-warn-once CG7-header-mismatch-recovery
                    CG7-malformed-tools-list-result CG7-malformed-refresh-result)),
               "ClientSupportsCustomHeaders" => [
                 "CG7-tools-list-pagination",
                 "CG7-tools-list-pagination"
               ]
             }

      predicates = %{
        "ClientPopulatesMeta" =>
          "let s=i?.[`io.modelcontextprotocol/clientInfo`],c=i?.[`io.modelcontextprotocol/clientCapabilities`],l=a&&c",
        "ClientCustomHeader_Region" => "this.checkParamHeader(e,`Region`,i.region,`string`)",
        "ClientSupportsCustomHeaders" =>
          "Object.keys(e.headers).some(e=>e.startsWith(`mcp-param-`))"
      }

      for r <- red do
        oc = r["oc_counterpart"]
        name = oc["token"] |> String.split("/") |> List.last()
        assert oc["predicate"]["bytes"] == predicates[name], short.(r)

        assert byte_size(oc["predicate"]["bytes"]) ==
                 Enum.reduce(oc["predicate"]["byte_span"], &-/2)

        # Q7: a Region row also names ClientSupportsCustomHeaders.
        if name == "ClientCustomHeader_Region",
          do: assert(oc["why_a3_missed"] =~ "ClientSupportsCustomHeaders", short.(r))
      end

      # Q6: the entailed four cite the crosswalk's own entailment precedent.
      entailed =
        for r <- red,
            r["oc_counterpart"]["why_a3_missed"] =~ "entails its presence",
            do: short.(r)

      assert Enum.sort(entailed) ==
               Enum.sort(~w(CG2-declared-extension-stamped CG2-stamped-into-discover-probe
                  CG2-invalid-identifier-dropped CG2-unencodable-settings-dropped))

      # Each cites the two precedent lines, and each cited line carries the
      # precedent it is cited for.
      xw = "conformance/data/crosswalk-edges-client.json" |> File.read!() |> String.split("\n")

      for r <- red, short.(r) in entailed do
        cited =
          Regex.scan(~r/crosswalk-edges-client\.json:(\d+)/, r["oc_counterpart"]["why_a3_missed"],
            capture: :all_but_first
          )
          |> Enum.map(fn [n] -> Enum.at(xw, String.to_integer(n) - 1) end)

        assert length(cited) == 2, short.(r)
        assert Enum.at(cited, 0) =~ ~s("evidence": "client_test.exs:153 — )
        assert Enum.at(cited, 1) =~ ~s("evidence": "capabilities_test.exs:98 — )
        assert Enum.all?(cited, &(&1 =~ "entail")), short.(r)
      end

      # Q5: the reading is recorded honestly; two redundant rows do not fire.
      quiet = for r <- red, not r["counterfactual"]["conforming_sdk_can_fail"], do: r["member"]
      assert length(quiet) == 2

      assert Enum.at(quiet, 0) =~
               ~r/a string result likewise, and it leaves the tool caches untouched\z/

      assert Enum.at(quiet, 1) =~
               ~r/a cursor-BEARING page MERGES, so paging does not discard earlier pages\z/
    end

    test "the one wrong_against_spec row cancels an id the client never issued",
         %{inputs: inputs} do
      [w] = Enum.filter(d1ci_rows(inputs), &(&1["disposition"] == "wrong_against_spec"))
      assert w["tag"] == "oc:none/no-oc-scenario/client-sends-cancelled-notification"

      assert w["spec"] == %{
               "url" =>
                 "https://modelcontextprotocol.io/specification/2026-07-28/basic/patterns/cancellation",
               "quote" => "Cancellation notifications **MUST** only reference requests that:"
             }

      # The id cancelled, and the first id the client issues.
      assert w["et_test"]["bytes"] =~ "Client.cancel(client, 42, "
      {:ok, client} = inputs.source_fun.("lib/mcp/client.ex")
      assert client |> String.split("\n") |> Enum.at(270) == "      next_id: 1,"
    end

    test "the genuine rows each say which ground they hold, and the record carries the Q5 and Q8 rulings",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1ci]
      genuine = Enum.filter(d1ci_rows(inputs), &(&1["disposition"] == "genuine_extra_coverage"))

      grounds =
        Enum.frequencies_by(genuine, fn r ->
          {r["protects"] =~ "OC's null-passable ground",
           r["protects"] =~ "behaviour the client suite never drives"}
        end)

      assert grounds == %{{true, false} => 8, {false, true} => 1}

      cf = record["counterfactual"]

      assert cf["incidental_traffic"]["provenance"] ==
               "[authored 29733/29734 | ratified 29735, Q8]"

      assert cf["precedence"]["provenance"] == "[authored 29733/29734 | ratified 29735, Q5]"
    end
  end

  # --- the D1-client-ii record (MES-140; plan 29764/29765, ratified 29766) -----
  #
  # The slice is the COMPLEMENT of MES-139's modules on the client leg
  # (module_not_in, Q1 of 29765, ratified 29766), pinned literally and held
  # both ways over the whole view. Together the two selectors must PARTITION
  # the view's client-leg rows; a refusal control shows the partition check
  # naming an overlap and a gap.

  @d1cii_selector %{
    "join" => "docs/conformance/etcc-attribution.json",
    "on" => "member.register_key",
    "leg" => "client",
    "module_not_in" => ["MCP.ClientTest", "MCP.ClientToolSchemasTest"]
  }

  defp d1cii_rows(inputs) do
    {:ok, record} = inputs.records[@d1cii]
    [section] = record["sections"]
    section["rows"]
  end

  # `:ok` when the slices are pairwise disjoint and their union is `universe`;
  # otherwise the first failure, naming the keys.
  defp partition(slices, universe) do
    keys = Enum.map(slices, &MapSet.new(&1, fn r -> A.key(r) end))
    all = MapSet.new(universe, &A.key/1)

    overlap =
      for {a, i} <- Enum.with_index(keys),
          {b, j} <- Enum.with_index(keys),
          i < j,
          k <- MapSet.intersection(a, b),
          into: MapSet.new(),
          do: k

    union = Enum.reduce(keys, MapSet.new(), &MapSet.union/2)

    cond do
      overlap != MapSet.new() ->
        {:error, {:overlap, overlap}}

      MapSet.difference(all, union) != MapSet.new() ->
        {:error, {:gap, MapSet.difference(all, union)}}

      MapSet.difference(union, all) != MapSet.new() ->
        {:error, {:outside, MapSet.difference(union, all)}}

      true ->
        :ok
    end
  end

  describe "the D1-client-ii record (MES-140)" do
    test "the section EQUALS the complement selector's rows, both ways, over all 195; the 159 others carry a leg and module",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1cii]
      [section] = record["sections"]
      {:ok, view} = inputs.views[@v1]
      assert length(view["rows"]) == 195

      assert {section["view"], section["closure"], section["owner"]} == {@v1, "open", "MES-143"}
      assert section["slice"]["selector"] == @d1cii_selector
      assert join_equality(section["rows"], view["rows"], @d1cii_selector) == :ok
      assert length(section["rows"]) == 36 and section["slice"]["rows"] == 36

      legs = leg_of()
      inside = join_selected(view["rows"], legs, @d1cii_selector)
      others = view["rows"] -- inside

      assert Enum.frequencies_by(inside, & &1["member"]["module"]) == %{
               "MCP.Transport.SSETest" => 10,
               "MCP.Protocol.HeaderMirrorTest" => 6,
               "MCP.Protocol.CapabilitiesTest" => 5,
               "MCP.ClientDefectsTest" => 4,
               "MCP.ProtocolTest" => 3,
               "MCP.Transport.RoutingHeadersTest" => 3,
               "MCP.ClientConformanceTest" => 2,
               "MCP.Protocol.ErrorTest" => 2,
               "MCP.Protocol.Messages.DiscoverTest" => 1
             }

      assert Enum.frequencies_by(others, &legs[&1["member"]["register_key"]]) ==
               %{"server" => 103, "none_determinable" => 21, "client" => 35}
    end

    test "the join equality refuses one added non-slice row and one dropped slice row",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      rows = d1cii_rows(inputs)
      inside = join_selected(view["rows"], leg_of(), @d1cii_selector)

      # A client row of MES-139's slice: the one kind a complement could wrongly admit.
      [other | _] = join_selected(view["rows"], leg_of(), @d1ci_selector)
      refute other in inside

      assert {:error, {added, none}} =
               join_equality(
                 rows ++ [%{other | "member" => other["member"]["register_key"]}],
                 view["rows"],
                 @d1cii_selector
               )

      assert {MapSet.to_list(added), none} == {[A.key(other)], MapSet.new()}

      [first | rest] = rows
      assert {:error, {none, dropped}} = join_equality(rest, view["rows"], @d1cii_selector)
      assert {none, MapSet.to_list(dropped)} == {MapSet.new(), [A.key(first)]}
    end

    test "MES-139's and MES-140's selectors, and their two sections, PARTITION the view's 71 client-leg rows",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      legs = leg_of()
      client = Enum.filter(view["rows"], &(legs[&1["member"]["register_key"]] == "client"))
      assert length(client) == 71

      i = join_selected(view["rows"], legs, @d1ci_selector)
      ii = join_selected(view["rows"], legs, @d1cii_selector)
      assert {length(i), length(ii)} == {35, 36}
      assert partition([i, ii], client) == :ok

      # The committed sections, not only the selectors.
      assert partition([d1ci_rows(inputs), d1cii_rows(inputs)], client) == :ok
    end

    test "the partition check names an overlap, a gap and a row outside the leg",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      legs = leg_of()
      client = Enum.filter(view["rows"], &(legs[&1["member"]["register_key"]] == "client"))
      [i, ii] = [d1ci_rows(inputs), d1cii_rows(inputs)]

      # Positive limb on these inputs, so each refusal below is the plant's.
      assert partition([i, ii], client) == :ok

      [x | _] = ii
      assert partition([i ++ [x], ii], client) == {:error, {:overlap, MapSet.new([A.key(x)])}}

      [y | rest] = i
      assert partition([rest, ii], client) == {:error, {:gap, MapSet.new([A.key(y)])}}

      [z | _] = Enum.filter(view["rows"], &(legs[&1["member"]["register_key"]] == "server"))
      z = %{z | "member" => z["member"]["register_key"]}
      assert partition([i, ii ++ [z]], client) == {:error, {:outside, MapSet.new([A.key(z)])}}
    end

    test "every row is one of the D1 family; the counts are the rows' enumeration, negatives included",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1cii]
      rows = d1cii_rows(inputs)
      assert Enum.all?(rows, &(&1["disposition"] in A.d1_dispositions()))

      enumerated =
        rows
        |> Enum.group_by(& &1["disposition"], & &1["tag"])
        |> Map.new(fn {d, tags} -> {d, %{"count" => length(tags), "tags" => tags}} end)

      assert record["counts"] == %{"bucket_1_client_ii" => enumerated}

      assert Map.new(enumerated, fn {d, v} -> {d, v["count"]} end) == %{
               "genuine_extra_coverage" => 21,
               "redundant" => 3,
               "not_a_conformance_claim" => 11,
               "wrong_against_spec" => 1
             }
    end

    test "the routes equal the routed rows, both ways; both routes are used",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1cii]
      rows = d1cii_rows(inputs)
      routed = Enum.filter(rows, &Map.has_key?(&1, "routed_to"))

      assert Enum.filter(rows, &Map.has_key?(A.routes(), &1["disposition"])) == routed

      by_owner = Enum.frequencies_by(routed, &{&1["routed_to"]["owner"], &1["routed_to"]["to"]})
      assert by_owner == Map.new(record["routing"], &{{&1["owner"], &1["to"]}, &1["rows"]})
      assert by_owner == %{{"MES-152", "A3"} => 3, {"MES-153", "A2"} => 11}
      assert record["unused_routes"] == []

      # The PM's routing comments (29776): MES-152 comment 29774 lists the 3
      # redundant rows as items 1-3, and MES-153 comment 29775 the 8
      # not-a-claim rows as items 1-8, each in record order. The correction
      # round's three (B1 of 29796, ratified 29799) are MES-153 comment 29798's
      # items 1-3, in record order.
      a3 = &"MES-152 comment 29774, item #{&1}"
      a2 = &"MES-153 comment 29775, item #{&1}"
      b1 = &"MES-153 comment 29798, item #{&1}"

      assert Enum.map(routed, &{&1["tag"], &1["routed_to"]["owner_record"]}) == [
               {"oc:none/no-oc-scenario/CG2-outbound-meta", a3.(1)},
               {"oc:none/no-axis-contact/D-3-no-retry-when-no-offered-version-is-supported",
                a2.(1)},
               {"oc:none/no-axis-contact/D-3-no-retry-when-supported-data-is-unusable", a2.(2)},
               {"oc:none/no-axis-contact/D-3-no-retry-on-a-non-32022-error", a2.(3)},
               {"oc:none/no-axis-contact/D-3-retry-completes-after-32022", a3.(2)},
               {"oc:none/no-oc-scenario/CG2-encode-keeps-the-two-apart", a2.(4)},
               {"oc:none/no-oc-fixture-case/CG7-static-reachability", b1.(1)},
               {"oc:none/no-oc-fixture-case/CG7-integer-safe-range", a2.(5)},
               {"oc:none/no-oc-fixture-case/CG7-non-map-arguments", a2.(6)},
               {"oc:none/no-oc-fixture-case/CG7-nested-path-exact", b1.(2)},
               {"oc:none/no-oc-fixture-case/CG7-no-raw-crlf-across-all-headers", b1.(3)},
               {"oc:none/no-oc-fixture-case/CG1-notification-carries-mcp-method", a2.(7)},
               {"oc:none/no-oc-fixture-case/CG7-cache-miss-no-mirroring", a3.(3)},
               {"oc:none/no-oc-scenario/sse-decode-all-fields", a2.(8)}
             ]

      # The wrong_against_spec row carries no route (29735): its remedy is
      # remediation's, recorded by the PM in the register.
      assert [w] = Enum.filter(rows, &(&1["disposition"] == "wrong_against_spec"))
      refute Map.has_key?(w, "routed_to")
    end

    test "every assert a row says it read is an assert at that line, each whole-test window lists them all, and the doctest cites its body",
         %{inputs: inputs} do
      for r <- d1cii_rows(inputs) do
        %{"file" => f, "lines" => [from, to]} = r["et_test"]
        {:ok, src} = inputs.source_fun.(f)
        lines = String.split(src, "\n")

        read =
          for entry <- r["asserts_read"],
              [_, file, line, text] <- [Regex.run(~r/\A(test\/[^:]+):(\d+) — (.*)\z/s, entry)] do
            at = lines |> Enum.at(String.to_integer(line) - 1) |> String.trim()
            assert file == f and at == text and at =~ @assert_word, entry
            {file, String.to_integer(line)}
          end

        in_window =
          for {line, i} <- Enum.with_index(lines, 1),
              i in from..to,
              line =~ @assert_word,
              do: {f, i}

        if from == to do
          # The one doctest: its window is the directive, its body the @doc
          # example, and its expected value is the assertion.
          assert r["member"] ==
                   "MCP.Protocol.HeaderMirrorTest/doctest MCP.Protocol.HeaderMirror.encode_value/1 (4)"

          assert {read, in_window} == {[], []}

          assert %{"file" => "lib/mcp/protocol/header_mirror.ex", "lines" => [169, 170]} =
                   r["doctest_body"]

          assert r["asserts_read"] == [
                   "lib/mcp/protocol/header_mirror.ex:169-170 — the doctest example (its expected value is the assertion)"
                 ]
        else
          assert length(read) == length(r["asserts_read"]) and read != [], r["tag"]
          assert read == in_window, r["tag"]
        end
      end
    end

    # Q5-Q7 [authored 29733/29734 | ratified 29735]: a member asserting an
    # axis of an in-scope check, directly or by entailment, is redundant, and
    # its counterpart is the full match where there is one.
    @tag oc: :none
    @tag oc_reason:
           "instrument test over the D1-client-ii record and the crosswalk artefact; no wire behaviour"
    test "the redundant rows: each counterpart and its predicate, the one entailed, and all three fire",
         %{inputs: inputs} do
      red = Enum.filter(d1cii_rows(inputs), &(&1["disposition"] == "redundant"))
      short = &(&1["tag"] |> String.split("/") |> List.last())

      assert Map.new(red, &{short.(&1), &1["oc_counterpart"]["token"]}) == %{
               "CG2-outbound-meta" =>
                 "oc:client/request-metadata/sep-2575-client-populates-meta/ClientPopulatesMeta",
               "D-3-retry-completes-after-32022" =>
                 "oc:client/request-metadata/sep-2575-client-populates-meta/ClientPopulatesMeta",
               "CG7-cache-miss-no-mirroring" =>
                 "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpNameHeader_tools_call"
             }

      predicates = %{
        "CG2-outbound-meta" =>
          "let s=i?.[`io.modelcontextprotocol/clientInfo`],c=i?.[`io.modelcontextprotocol/clientCapabilities`],l=a&&c",
        "D-3-retry-completes-after-32022" =>
          "let i=r.params?._meta,a=i?.[`io.modelcontextprotocol/protocolVersion`]",
        "CG7-cache-miss-no-mirroring" => "a?a!==i&&o.push(`Mcp-Name header value"
      }

      for r <- red do
        oc = r["oc_counterpart"]
        assert oc["predicate"]["bytes"] == predicates[short.(r)], short.(r)

        assert byte_size(oc["predicate"]["bytes"]) ==
                 Enum.reduce(oc["predicate"]["byte_span"], &-/2)

        # Redundant takes precedence (Q5); each reading is recorded, and all fire.
        assert r["counterfactual"]["conforming_sdk_can_fail"], short.(r)
      end

      # Q6: the entailed one cites the crosswalk's two precedent lines, and each
      # cited line carries the precedent it is cited for.
      [entailed] =
        for r <- red, r["oc_counterpart"]["why_a3_missed"] =~ "entails its presence", do: r

      assert short.(entailed) == "CG2-outbound-meta"
      xw = "conformance/data/crosswalk-edges-client.json" |> File.read!() |> String.split("\n")

      cited =
        Regex.scan(
          ~r/crosswalk-edges-client\.json:(\d+)/,
          entailed["oc_counterpart"]["why_a3_missed"],
          capture: :all_but_first
        )
        |> Enum.map(fn [n] -> Enum.at(xw, String.to_integer(n) - 1) end)

      assert length(cited) == 2
      assert Enum.at(cited, 0) =~ ~s("evidence": "client_test.exs:153 — )
      assert Enum.at(cited, 1) =~ ~s("evidence": "capabilities_test.exs:98 — )
      assert Enum.all?(cited, &(&1 =~ "entail"))

      # Q7: the Mcp-Name row is a FULL match, and the crosswalk carries its
      # sibling's identical claim as an edge at routing_headers_test.exs:391.
      [name] = Enum.filter(red, &(short.(&1) == "CG7-cache-miss-no-mirroring"))
      assert name["rationale"] =~ "both agree, the full match"

      assert File.read!("conformance/data/crosswalk-edges-client.json") =~
               ~s("evidence": "routing_headers_test.exs:391 — `assert headers[\\"mcp-name\\"] == \\"test_custom_headers\\"`)
    end

    test "the one wrong_against_spec row POSTs a JSON-RPC response, which the client MUST NOT send",
         %{inputs: inputs} do
      [w] = Enum.filter(d1cii_rows(inputs), &(&1["disposition"] == "wrong_against_spec"))
      assert w["tag"] == "oc:none/no-oc-scenario/CG1-methodless-carries-no-routing-headers"

      assert w["spec"] == %{
               "url" =>
                 "https://modelcontextprotocol.io/specification/2026-07-28/basic/transports/streamable-http",
               "quote" => "The client **MUST NOT** send JSON-RPC _responses_."
             }

      # The message sent carries an id and a result and no method: a response.
      assert w["et_test"]["bytes"] =~
               ~s(:ok = HTTPClient.send_message(transport, %{"jsonrpc" => "2.0", "id" => 1, "result" => %{}}\))
    end

    test "the genuine rows each say which ground they hold",
         %{inputs: inputs} do
      genuine = Enum.filter(d1cii_rows(inputs), &(&1["disposition"] == "genuine_extra_coverage"))

      grounds =
        Enum.frequencies_by(genuine, fn r ->
          cond do
            r["protects"] =~ "no in-scope check scores our SSE parser" -> :sse_parser_unscored
            r["protects"] =~ "OC's null-passable ground" -> :null_passable
            true -> :unreached_input
          end
        end)

      assert grounds == %{sse_parser_unscored: 9, null_passable: 10, unreached_input: 2}
    end
  end

  # --- the D1-server-i record (MES-141; plan 29806/29807, ratified 29808) ------
  #
  # The first of three server-leg slices. MES-141 pins all three selectors now
  # (Q2 of 29807, ratified 29808): MES-142's by module, MES-143's as the
  # complement of the other two's modules. Together they must PARTITION the
  # view's 103 server-leg rows at 39/37/27; a refusal control names an
  # overlap, a gap and a row outside the leg, and a module moved across the
  # selectors is shown red.

  @d1si_selector %{
    "join" => "docs/conformance/etcc-attribution.json",
    "on" => "member.register_key",
    "leg" => "server",
    "module_in" => ["MCP.Server.ExtensionsNegotiationTest", "MCP.Server.JsonSchema202012Test"]
  }

  @d1sii_selector %{
    "join" => "docs/conformance/etcc-attribution.json",
    "on" => "member.register_key",
    "leg" => "server",
    "module_in" => [
      "MCP.Server.SubscriptionsDispatchTest",
      "MCP.Transport.SSETest",
      "MCP.Transport.StreamableHTTPStatelessTest",
      "MCP.Transport.SubscriptionsStreamTest"
    ]
  }

  @d1siii_selector %{
    "join" => "docs/conformance/etcc-attribution.json",
    "on" => "member.register_key",
    "leg" => "server",
    "module_not_in" => [
      "MCP.Server.ExtensionsNegotiationTest",
      "MCP.Server.JsonSchema202012Test",
      "MCP.Server.SubscriptionsDispatchTest",
      "MCP.Transport.SSETest",
      "MCP.Transport.StreamableHTTPStatelessTest",
      "MCP.Transport.SubscriptionsStreamTest"
    ]
  }

  defp d1si_rows(inputs) do
    {:ok, record} = inputs.records[@d1si]
    [section] = record["sections"]
    section["rows"]
  end

  defp server_rows(view_rows, legs),
    do: Enum.filter(view_rows, &(legs[&1["member"]["register_key"]] == "server"))

  describe "the D1-server-i record (MES-141)" do
    test "the section EQUALS the join selector's rows, both ways, over all 195; the 156 others carry a leg and module",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1si]
      [section] = record["sections"]
      {:ok, view} = inputs.views[@v1]
      assert length(view["rows"]) == 195

      assert {section["view"], section["closure"], section["owner"]} == {@v1, "open", "MES-143"}
      assert section["slice"]["selector"] == @d1si_selector
      assert join_equality(section["rows"], view["rows"], @d1si_selector) == :ok
      assert length(section["rows"]) == 39 and section["slice"]["rows"] == 39

      # Every one held: the Q-C admission leaves nothing outside the record.
      refute Map.has_key?(record, "not_yet_held")

      legs = leg_of()
      inside = join_selected(view["rows"], legs, @d1si_selector)
      others = view["rows"] -- inside

      assert Enum.frequencies_by(inside, & &1["member"]["module"]) ==
               %{
                 "MCP.Server.JsonSchema202012Test" => 23,
                 "MCP.Server.ExtensionsNegotiationTest" => 16
               }

      assert Enum.frequencies_by(others, &legs[&1["member"]["register_key"]]) ==
               %{"server" => 64, "none_determinable" => 21, "client" => 71}
    end

    test "the join equality refuses one added non-slice row and one dropped slice row",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      rows = d1si_rows(inputs)
      inside = join_selected(view["rows"], leg_of(), @d1si_selector)

      # A server row of MES-142's slice: the kind a leg-only selector would admit.
      [other | _] = join_selected(view["rows"], leg_of(), @d1sii_selector)
      refute other in inside

      assert {:error, {added, none}} =
               join_equality(
                 rows ++ [%{other | "member" => other["member"]["register_key"]}],
                 view["rows"],
                 @d1si_selector
               )

      assert {MapSet.to_list(added), none} == {[A.key(other)], MapSet.new()}

      [first | rest] = rows
      assert {:error, {none, dropped}} = join_equality(rest, view["rows"], @d1si_selector)
      assert {none, MapSet.to_list(dropped)} == {MapSet.new(), [A.key(first)]}
    end

    test "the three pinned selectors PARTITION the view's 103 server-leg rows at 39/37/27, and MES-141's section meets its own",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      legs = leg_of()
      server = server_rows(view["rows"], legs)
      assert length(server) == 103

      [i, ii, iii] =
        for sel <- [@d1si_selector, @d1sii_selector, @d1siii_selector],
            do: join_selected(view["rows"], legs, sel)

      assert {length(i), length(ii), length(iii)} == {39, 37, 27}
      assert partition([i, ii, iii], server) == :ok

      # The complement is of exactly the other two selectors' modules.
      assert @d1siii_selector["module_not_in"] ==
               Enum.sort(@d1si_selector["module_in"] ++ @d1sii_selector["module_in"])

      # SSETest also has client and none_determinable rows: the leg conjunct
      # is load-bearing in MES-142's selector, and dropping it admits them.
      sse = Enum.filter(view["rows"], &(&1["member"]["module"] == "MCP.Transport.SSETest"))

      assert Enum.frequencies_by(sse, &legs[&1["member"]["register_key"]]) ==
               %{"server" => 8, "client" => 10, "none_determinable" => 1}

      # The committed section, not only the selector.
      assert partition([d1si_rows(inputs), ii, iii], server) == :ok
    end

    test "the server partition check names an overlap, a gap and a row outside the leg, and a moved module goes red",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      legs = leg_of()
      server = server_rows(view["rows"], legs)
      sel = &join_selected(view["rows"], legs, &1)
      [i, ii, iii] = Enum.map([@d1si_selector, @d1sii_selector, @d1siii_selector], sel)

      # Positive limb on these inputs, so each refusal below is the plant's.
      assert partition([i, ii, iii], server) == :ok

      [x | _] = ii

      assert partition([i ++ [x], ii, iii], server) ==
               {:error, {:overlap, MapSet.new([A.key(x)])}}

      [y | rest] = iii
      assert partition([i, ii, rest], server) == {:error, {:gap, MapSet.new([A.key(y)])}}

      [z | _] = Enum.filter(view["rows"], &(legs[&1["member"]["register_key"]] == "client"))
      z = %{z | "member" => z["member"]["register_key"]}

      assert partition([i ++ [z], ii, iii], server) ==
               {:error, {:outside, MapSet.new([A.key(z)])}}

      # Move one module across: SSETest copied into MES-141's selector overlaps
      # MES-142's; taken out of MES-142's and left out of the complement, it is
      # a gap; moved wholesale, the partition survives but the pinned counts do not.
      mod = "MCP.Transport.SSETest"
      sse = MapSet.new(Enum.filter(ii, &(&1["member"]["module"] == mod)), &A.key/1)
      i_plus = sel.(%{@d1si_selector | "module_in" => [mod | @d1si_selector["module_in"]]})
      ii_minus = sel.(%{@d1sii_selector | "module_in" => @d1sii_selector["module_in"] -- [mod]})

      assert partition([i_plus, ii, iii], server) == {:error, {:overlap, sse}}
      assert partition([i, ii_minus, iii], server) == {:error, {:gap, sse}}
      assert partition([i_plus, ii_minus, iii], server) == :ok
      refute {length(i_plus), length(ii_minus), length(iii)} == {39, 37, 27}
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "every row is one of the D1 family; the counts are the rows' enumeration, negatives included",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1si]
      rows = d1si_rows(inputs)
      assert Enum.all?(rows, &(&1["disposition"] in A.d1_dispositions()))

      enumerated =
        rows
        |> Enum.group_by(& &1["disposition"], & &1["tag"])
        |> Map.new(fn {d, tags} -> {d, %{"count" => length(tags), "tags" => tags}} end)

      assert record["counts"] == %{"bucket_1_server_i" => enumerated}

      assert Map.new(enumerated, fn {d, v} -> {d, v["count"]} end) == %{
               "genuine_extra_coverage" => 2,
               "redundant" => 35,
               "not_a_conformance_claim" => 2
             }
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "the routes equal the routed rows, both ways, numbered in record order; no wrong row remains (MES-250)",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1si]
      rows = d1si_rows(inputs)
      routed = Enum.filter(rows, &Map.has_key?(&1, "routed_to"))

      assert Enum.filter(rows, &Map.has_key?(A.routes(), &1["disposition"])) == routed

      by_owner = Enum.frequencies_by(routed, &{&1["routed_to"]["owner"], &1["routed_to"]["to"]})
      assert by_owner == Map.new(record["routing"], &{{&1["owner"], &1["to"]}, &1["rows"]})
      assert by_owner == %{{"MES-152", "A3"} => 35, {"MES-153", "A2"} => 2}
      assert record["unused_routes"] == []

      # The PM's routing comments (29889): MES-152 comment 29887 lists the 35
      # redundant rows as items 1-35, and MES-153 comment 29888 the one
      # not-a-claim row as item 1, each in record order. MES-250 (PO 2026-12-20
      # Q1, PM 37422) re-adjudicated the wrong row at main: MES-153 comment
      # 37441 routes it, item MES-141/1.
      a3 = &"MES-152 comment 29887, item #{&1}"
      a2 = &"MES-153 comment 29888, item #{&1}"
      b2 = &"MES-153 comment 37441, item MES-141/#{&1}"

      assert Enum.map(routed, &{&1["tag"], &1["routed_to"]["owner_record"]}) == [
               {"oc:none/no-oc-scenario/extensions-offer-result-identical", b2.(1)},
               {"oc:none/no-oc-scenario/extensions-offer-no-error", a3.(1)},
               {"oc:none/no-oc-scenario/extensions-offer-discover-unaffected", a3.(2)},
               {"oc:none/no-oc-scenario/extensions-offer-tools-list-unaffected", a3.(3)},
               {"oc:none/no-oc-scenario/extensions-offer-malformed-declaration", a2.(1)},
               {"oc:none/no-oc-scenario/extensions-config-non-object-value", a3.(4)},
               {"oc:none/no-oc-scenario/extensions-config-unencodable-dropped", a3.(5)},
               {"oc:none/no-oc-scenario/extensions-config-non-object-encoding-dropped", a3.(6)},
               {"oc:none/no-oc-scenario/extensions-config-valid-declaration-silent", a3.(7)},
               {"oc:none/no-oc-scenario/extensions-absent-by-default", a3.(8)},
               {"oc:none/no-oc-scenario/extensions-empty-declaration-absent", a3.(9)},
               {"oc:none/no-oc-scenario/extensions-declared-appears-verbatim", a3.(10)},
               {"oc:none/no-oc-scenario/extensions-invalid-identifier-dropped", a3.(11)},
               {"oc:none/no-oc-scenario/extensions-declaration-fixed-at-build", a3.(12)},
               {"oc:none/no-oc-scenario/content-list-is-never-injected-into", a3.(13)},
               {"oc:none/no-oc-scenario/extras-camelcase-key-named-not-silent", a3.(14)},
               {"oc:none/no-oc-scenario/extras-non-boolean-is-error-named", a3.(15)},
               {"oc:none/no-oc-scenario/structured-content-present-nil-is-json-null", a3.(16)},
               {"oc:none/no-oc-scenario/structured-content-absent-stays-absent", a3.(17)},
               {"oc:none/no-oc-scenario/structured-content-array-survives", a3.(18)},
               {"oc:none/no-oc-scenario/structured-content-empty-array-survives", a3.(19)},
               {"oc:none/no-oc-scenario/structured-content-empty-object-survives", a3.(20)},
               {"oc:none/no-oc-scenario/structured-content-empty-string-survives", a3.(21)},
               {"oc:none/no-oc-scenario/structured-content-false-survives", a3.(22)},
               {"oc:none/no-oc-scenario/structured-content-float-survives", a3.(23)},
               {"oc:none/no-oc-scenario/structured-content-null-survives", a3.(24)},
               {"oc:none/no-oc-scenario/structured-content-object-survives", a3.(25)},
               {"oc:none/no-oc-scenario/structured-content-string-survives", a3.(26)},
               {"oc:none/no-oc-scenario/structured-content-true-survives", a3.(27)},
               {"oc:none/no-oc-scenario/structured-content-zero-survives", a3.(28)},
               {"oc:none/no-oc-server-check/schema-2020-12-explicit-dialect-carried", a3.(29)},
               {"oc:none/no-oc-server-check/schema-2020-12-composition-keywords", a3.(30)},
               {"oc:none/no-oc-server-check/schema-2020-12-conditional-keywords", a3.(31)},
               {"oc:none/no-oc-server-check/schema-2020-12-reference-keywords", a3.(32)},
               {"oc:none/no-oc-server-check/schema-2020-12-whole-fixture-intact", a3.(33)},
               {"oc:none/no-oc-server-check/schema-2020-12-validation-keywords", a3.(34)},
               {"oc:none/no-oc-scenario/tool-arguments-delivered-unchanged", a3.(35)}
             ]

      assert [] = Enum.filter(rows, &(&1["disposition"] == "wrong_against_spec"))
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that each row's asserts_read are the asserts in its et_test window, not SDK wire behaviour, so no OC check corresponds"
    test "every assert a row says it read is an assert at that line, and each window lists them all",
         %{inputs: inputs} do
      for r <- d1si_rows(inputs) do
        %{"file" => f, "lines" => [from, to]} = r["et_test"]
        # An anchored et_test (MES-161) is read at its `at`, with its asserts.
        {:ok, src} = A.cited_source(r["et_test"], inputs.source_fun)
        lines = String.split(src, "\n")

        read =
          for entry <- r["asserts_read"],
              [_, file, line, text] <- [Regex.run(~r/\A(test\/[^:]+):(\d+) — (.*)\z/s, entry)] do
            at = lines |> Enum.at(String.to_integer(line) - 1) |> String.trim()
            assert file == f and at == text and at =~ @assert_word, entry
            {file, String.to_integer(line)}
          end

        in_window =
          for {line, i} <- Enum.with_index(lines, 1),
              i in from..to,
              line =~ @assert_word,
              do: {f, i}

        assert length(read) == length(r["asserts_read"]) and read != [], r["tag"]
        assert read == in_window, r["tag"]
      end
    end

    # Q-C [authored 29813 | ratified 29816]: the generated W-1 members are held,
    # one row per label of the literal list, all sharing the one generated
    # test's window (the shared-anchor residual the swap audit records).
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that the generated W-1 rows carry the literal list's labels and name one firing line, not SDK wire behaviour, so no OC check corresponds"
    test "the eleven generated W-1 rows are the literal list's labels, one window, each firing at :234",
         %{inputs: inputs} do
      prefix =
        "MCP.Server.JsonSchema202012Test/test W-1 — a handler can emit structuredContent, and it may be any JSON value "

      gen = Enum.filter(d1si_rows(inputs), &(&1["et_test"]["lines"] == [226, 236]))

      assert gen |> Enum.map(&String.trim_leading(&1["member"], prefix)) |> Enum.sort() ==
               Enum.sort(
                 for l <-
                       ~w(false true zero float string array object null) ++
                         ["empty string", "empty array", "empty object"],
                     do: l <> " survives to the wire"
               )

      for r <- gen do
        assert A.et_test_owner(r, inputs.source_fun) == :ok
        assert r["disposition"] == "redundant"
        assert r["counterfactual"]["reading"] =~ "fails at json_schema_2020_12_test.exs:234."
      end
    end

    # M9 (hop A figure 32, corrected at hop B): the measured figure is the 39
    # less the rows it names as not red, and those are exactly the rows whose
    # reading does not cite basic/index.mdx:380-382.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "M9's measured figure equals the rows whose reading cites the -32602 gate, both ways",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1si]
      rows = d1si_rows(inputs)
      [m9] = Enum.filter(record["mutations"], &(&1["id"] == "M9"))
      m = m9["measured"]

      # M9 is retired (MES-214): its figure describes the record's tree, where
      # the row MES-250 re-adjudicated at main still read the gate.
      cites =
        for r <- rows,
            r["counterfactual"]["reading"] =~ "basic/index.mdx:380-382" or
              get_in(r, ["reread_at_main", "was"]) == "wrong_against_spec",
            do: r["tag"]

      not_red = for r <- rows, r["tag"] not in cites, do: r["tag"]

      assert Enum.sort(m["slice_members_not_red"]) == Enum.sort(not_red)
      assert m["slice_members_red"] == length(cites)
      assert {m["slice_members_red"], m["slice_members"]} == {33, 39}
      assert m["slice_members_red"] + length(m["slice_members_not_red"]) == length(rows)
    end
  end

  # --- the D1-server-ii record (MES-142; plan 29941/29943/29944, ratified 29945) --
  #
  # The second of three server-leg slices, declared by the selector MES-141
  # pinned for it (@d1sii_selector). Verdicts as measured at hop A and made the
  # hop-B contract by 29950 (Q6), then moved by correction round 1 (PM 29962,
  # Q-R1: the listen-request-parses member is not a claim under M18):
  # 22 redundant, 15 not_a_conformance_claim, 0 genuine_extra_coverage,
  # 0 wrong_against_spec.

  defp d1sii_rows(inputs) do
    {:ok, record} = inputs.records[@d1sii]
    [section] = record["sections"]
    section["rows"]
  end

  defp d1sii_mutation(record, id) do
    [m] = Enum.filter(record["mutations"], &(&1["id"] == id))
    m
  end

  # The one `<name>_test.exs:N` a firing reading names, as "<basename>:N".
  defp fired_at(row) do
    [[base, n]] =
      Regex.scan(~r/\b([\w-]+_test\.exs):(\d+)\b/, row["counterfactual"]["reading"],
        capture: :all_but_first
      )

    "#{base}:#{n}"
  end

  # The line of the innermost `for ... do` or `capture_log(fn ->` inside
  # [from, line) whose block is still open at `line`; nil when there is none.
  defp enclosing_block(lines, from, line) do
    openers =
      for {l, i} <- Enum.with_index(lines, 1),
          i >= from and i < line,
          l =~ ~r/^\s*for .* do$/ or l =~ ~r/capture_log\(fn ->$/,
          do: {i, l |> String.length() |> Kernel.-(String.length(String.trim_leading(l)))}

    openers
    |> Enum.filter(fn {i, indent} ->
      close =
        Enum.find_value(Enum.with_index(lines, 1), fn {l, j} ->
          (j > i and l =~ ~r/^\s*end\)?$/ and
             String.length(l) - String.length(String.trim_leading(l)) == indent) && j
        end)

      close > line
    end)
    |> Enum.map(&elem(&1, 0))
    |> List.last()
  end

  # MES-141's @assert_word, plus `assert_raise`: the no-residue member's
  # firing line (:311) is one, and the word boundary in @assert_word stops at
  # its underscore.
  @d1sii_assert_word ~r/\b(assert|refute|assert_receive|refute_receive|assert_raise)\b/

  # Pinned here, not declared by the record: report §7's five limits this slice
  # has no member of, each with the terms searched for it (case-insensitive).
  @absent_limits %{
    "MRTR `tools/call`-only" => ["input_required", "requestState", "mrtr"],
    "4xx JSON-RPC error discarded by the client" => ["discard"],
    "no server-side `Mcp-Param-*` validation" => ["mcp-param"],
    "HTTP/2 exposure" => ["http2", "http/2"],
    "`accept-encoding: identity`" => ["accept-encoding"]
  }

  describe "the D1-server-ii record (MES-142)" do
    test "the section EQUALS the join selector's rows, both ways, over all 195; the 158 others carry a leg and module",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      [section] = record["sections"]
      {:ok, view} = inputs.views[@v1]
      assert length(view["rows"]) == 195

      assert {section["view"], section["closure"], section["owner"]} == {@v1, "open", "MES-143"}
      assert section["slice"]["selector"] == @d1sii_selector
      assert join_equality(section["rows"], view["rows"], @d1sii_selector) == :ok
      assert length(section["rows"]) == 37 and section["slice"]["rows"] == 37
      refute Map.has_key?(record, "not_yet_held")

      legs = leg_of()
      inside = join_selected(view["rows"], legs, @d1sii_selector)
      others = view["rows"] -- inside

      assert Enum.frequencies_by(inside, & &1["member"]["module"]) == %{
               "MCP.Server.SubscriptionsDispatchTest" => 11,
               "MCP.Transport.StreamableHTTPStatelessTest" => 9,
               "MCP.Transport.SubscriptionsStreamTest" => 9,
               "MCP.Transport.SSETest" => 8
             }

      assert Enum.frequencies_by(others, &legs[&1["member"]["register_key"]]) ==
               %{"server" => 66, "none_determinable" => 21, "client" => 71}

      # The same four modules' rows the leg conjunct excludes, enumerated.
      excluded =
        for r <- others,
            r["member"]["module"] in @d1sii_selector["module_in"],
            do: {r["member"]["module"], legs[r["member"]["register_key"]]}

      assert Enum.frequencies(excluded) == %{
               {"MCP.Transport.SSETest", "client"} => 10,
               {"MCP.Transport.SSETest", "none_determinable"} => 1,
               {"MCP.Transport.SubscriptionsStreamTest", "none_determinable"} => 1
             }
    end

    test "the join equality refuses one added non-slice row and one dropped slice row",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      rows = d1sii_rows(inputs)
      inside = join_selected(view["rows"], leg_of(), @d1sii_selector)

      # A server row of MES-141's slice: the kind a leg-only selector would admit.
      [other | _] = join_selected(view["rows"], leg_of(), @d1si_selector)
      refute other in inside

      assert {:error, {added, none}} =
               join_equality(
                 rows ++ [%{other | "member" => other["member"]["register_key"]}],
                 view["rows"],
                 @d1sii_selector
               )

      assert {MapSet.to_list(added), none} == {[A.key(other)], MapSet.new()}

      [first | rest] = rows
      assert {:error, {none, dropped}} = join_equality(rest, view["rows"], @d1sii_selector)
      assert {none, MapSet.to_list(dropped)} == {MapSet.new(), [A.key(first)]}
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that the record's counts equal its rows' enumeration, and which readings do not fire, not SDK wire behaviour, so no OC check corresponds"
    test "every row is one of the D1 family; the counts are the rows' enumeration, negatives included",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      rows = d1sii_rows(inputs)
      assert Enum.all?(rows, &(&1["disposition"] in A.d1_dispositions()))

      enumerated =
        Map.new(A.d1_dispositions(), fn d ->
          tags = for r <- rows, r["disposition"] == d, do: r["tag"]
          {d, %{"count" => length(tags), "tags" => tags}}
        end)

      assert record["counts"] == %{"bucket_1_server_ii" => enumerated}

      assert Map.new(enumerated, fn {d, v} -> {d, v["count"]} end) == %{
               "genuine_extra_coverage" => 1,
               "redundant" => 22,
               "not_a_conformance_claim" => 14,
               "wrong_against_spec" => 0
             }

      # The readings that do not fire: two redundant rows' (redundant takes
      # precedence, 29735 Q5) and the one genuine row. The hop-A genuine row
      # (29961 Q-R1) fired under M18 until MES-161; at main M18 sends this
      # SDK's reply byte for byte, so it is genuine again (MES-250; PO
      # 2026-12-20 Q2, PM 37422, reversing PM 29962 Q-R1).
      assert for(r <- rows, !r["counterfactual"]["conforming_sdk_can_fail"], do: r["tag"]) == [
               "oc:none/no-oc-scenario/absent-notifications--32602",
               "oc:none/no-oc-scenario/listen-id-echoed-uncoerced",
               "oc:none/no-oc-scenario/listen-request-parses"
             ]

      assert Enum.all?(
               rows,
               &(&1["counterfactual"]["conforming_sdk_can_fail"] or
                   &1["disposition"] in ["redundant", "genuine_extra_coverage"])
             )

      [lr] = Enum.filter(rows, &(&1["tag"] == "oc:none/no-oc-scenario/listen-request-parses"))
      assert lr["disposition"] == "genuine_extra_coverage"
      assert lr["counterfactual"]["reading"] =~ ~r/\ANone can: /
      assert is_binary(lr["protects"])
      refute Map.has_key?(lr, "routed_to")
      assert lr["reread_at_main"]["ruling"] == "[PO 2026-12-20 Q2 | PM 37422]"
      assert lr["reread_at_main"]["was"] == "not_a_conformance_claim"
      assert "subscriptions_dispatch_test.exs:95" in d1sii_mutation(record, "M18")["reddens"]
      assert d1sii_mutation(record, "M18")["reading_collapsed"]["by"] == "MES-250"
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "the routes equal the routed rows, both ways, numbered in record order; every row but the genuine one is routed",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      rows = d1sii_rows(inputs)
      routed = Enum.filter(rows, &Map.has_key?(&1, "routed_to"))

      assert Enum.filter(rows, &Map.has_key?(A.routes(), &1["disposition"])) == routed

      by_owner = Enum.frequencies_by(routed, &{&1["routed_to"]["owner"], &1["routed_to"]["to"]})
      assert by_owner == Map.new(record["routing"], &{{&1["owner"], &1["to"]}, &1["rows"]})
      assert by_owner == %{{"MES-152", "A3"} => 22, {"MES-153", "A2"} => 14}
      assert record["unused_routes"] == []

      # The PM's routing comments (29956): MES-152 comment 29954 lists the 22
      # redundant rows as items 1-22, in record order, and stands. Correction
      # round 1 (29962) added the listen-request-parses member to MES-153 in its
      # record position; MES-153 comment 29973 supersedes 29955 in full and
      # lists the 15 not-a-claim rows as items 1-15, in record order (29974).
      a3 = &"MES-152 comment 29954, item #{&1}"
      # MES-250 (PO 2026-12-20 Q2, PM 37422): MES-153 comment 37441 supersedes
      # 29973 in full, items 1-14, the listen-request-parses member gone.
      a2 = &"MES-153 comment 37441, item MES-142/#{&1}"

      assert Enum.map(routed, &{&1["tag"], &1["routed_to"]["owner_record"]}) == [
               {"oc:none/no-oc-scenario/absent-notifications--32602", a3.(1)},
               {"oc:none/no-oc-scenario/empty-filter-is-legal", a2.(1)},
               {"oc:none/no-oc-scenario/close-response-shape", a2.(2)},
               {"oc:none/no-oc-scenario/listen-id-echoed-uncoerced", a3.(2)},
               {"oc:none/no-oc-scenario/ack-omits-refused-type", a3.(3)},
               {"oc:none/no-oc-scenario/ack-equals-enforced-set", a3.(4)},
               {"oc:none/no-oc-scenario/uri-filter-key-style", a3.(5)},
               {"oc:none/no-oc-scenario/ack-omits-unauthorized-uri", a3.(6)},
               {"oc:none/no-oc-scenario/handler-refusal--32603", a3.(7)},
               {"oc:none/no-oc-scenario/refusals-above-the-handler", a3.(8)},
               {"oc:none/no-oc-scenario/sse-frame-all-fields", a2.(3)},
               {"oc:none/no-oc-scenario/sse-frame-empty-data", a2.(4)},
               {"oc:none/no-oc-scenario/sse-frame-event-type-and-data", a2.(5)},
               {"oc:none/no-oc-scenario/sse-frame-data-only", a2.(6)},
               {"oc:none/no-oc-scenario/sse-frame-multiline-folding", a2.(7)},
               {"oc:none/no-oc-scenario/sse-message-frame", a2.(8)},
               {"oc:none/no-oc-scenario/sse-message-event-id", a2.(9)},
               {"oc:none/no-oc-scenario/sse-message-custom-event-type", a2.(10)},
               {"oc:none/no-oc-scenario/verb-405-allow-POST", a2.(11)},
               {"oc:none/no-oc-scenario/collector-start-failure", a3.(9)},
               {"oc:none/no-oc-scenario/identity-factory-raises-yields-500", a3.(10)},
               {"oc:none/no-oc-server-check/McpName-vs-params-name", a3.(11)},
               {"oc:none/no-oc-scenario/malformed-body--32700", a2.(12)},
               {"oc:none/no-oc-scenario/no-residue-after-raise", a3.(12)},
               {"oc:none/no-oc-server-check/McpMethod-vs-method", a3.(13)},
               {"oc:none/no-oc-server-check/McpName-vs-params-uri", a3.(14)},
               {"oc:none/no-oc-scenario/two-instance-round-robin", a3.(15)},
               {"oc:none/no-oc-scenario/stream-start-failure", a3.(16)},
               {"oc:none/no-oc-scenario/no-cross-instance-delivery", a3.(17)},
               {"oc:none/no-oc-scenario/close-asymmetry-response-first", a3.(18)},
               {"oc:none/no-oc-scenario/close-frame-decision", a2.(13)},
               {"oc:none/no-oc-scenario/idle-stream-emits-comments", a3.(19)},
               {"oc:none/no-oc-scenario/sse-comment-is-a-bare-colon", a2.(14)},
               {"oc:none/no-oc-scenario/collector-lifetime-ends-first", a3.(20)},
               {"oc:none/no-oc-scenario/listen-refused-above-handler", a3.(21)},
               {"oc:none/no-oc-scenario/sse-response-headers", a3.(22)}
             ]

      # MES-250: listen-request-parses is genuine at main and carries no route.
      assert routed == Enum.reject(rows, &(&1["disposition"] == "genuine_extra_coverage"))
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that each row's asserts_read are the asserts in its et_test window, not SDK wire behaviour, so no OC check corresponds"
    test "every assert a row says it read is an assert at that line, and each window lists them all",
         %{inputs: inputs} do
      for r <- d1sii_rows(inputs) do
        %{"file" => f, "lines" => [from, to]} = r["et_test"]
        # An anchored et_test (MES-161) is read at its `at`, with its asserts.
        {:ok, src} = A.cited_source(r["et_test"], inputs.source_fun)
        lines = String.split(src, "\n")

        read =
          for entry <- r["asserts_read"],
              [_, file, line, text] <- [Regex.run(~r/\A(test\/[^:]+):(\d+) — (.*)\z/s, entry)] do
            at = lines |> Enum.at(String.to_integer(line) - 1) |> String.trim()
            assert file == f and at == text and at =~ @d1sii_assert_word, entry
            {file, String.to_integer(line)}
          end

        in_window =
          for {line, i} <- Enum.with_index(lines, 1),
              i in from..to,
              line =~ @d1sii_assert_word,
              # A comment is not an assert (the round-robin member's :350).
              not String.starts_with?(String.trim_leading(line), "#"),
              do: {f, i}

        assert length(read) == length(r["asserts_read"]) and read != [], r["tag"]
        assert read == in_window, r["tag"]
      end
    end

    # Every firing line was MEASURED (29938 item 3): the line a firing reading
    # names is an assert in the row's window and is among the lines its
    # mutation reddened, as the record lists them. Where ExUnit reports the
    # (test) frame at an enclosing `for` or capture_log, the reading names the
    # failing assert inside it, and the row says so in `exunit_frame`: the set
    # of rows carrying it EQUALS the set whose named line is so enclosed.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that each firing line is an assert some mutation reddened, and that the enclosed-frame rows say so, not SDK wire behaviour, so no OC check corresponds"
    test "each firing line is an assert its mutation reddened; the enclosed-frame rows are exactly the rows that say so",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      rows = d1sii_rows(inputs)
      firing = Enum.filter(rows, & &1["counterfactual"]["conforming_sdk_can_fail"])
      assert length(firing) == 34

      reddened =
        for m <- record["mutations"],
            l <- (m["reddens"] || []) ++ (m["also_reddens_in_slice"] || []),
            [at] = Regex.run(~r/\A[\w-]+_test\.exs:\d+/, l),
            into: MapSet.new(),
            do: at

      enclosed =
        for r <- firing, into: %{} do
          %{"lines" => [from, to]} = r["et_test"]
          {:ok, src} = A.cited_source(r["et_test"], inputs.source_fun)
          lines = String.split(src, "\n")
          [_, n] = String.split(fired_at(r), ":")
          n = String.to_integer(n)

          assert n in from..to and Enum.at(lines, n - 1) =~ @d1sii_assert_word, r["tag"]

          assert fired_at(r) in reddened,
                 "#{r["tag"]}: #{fired_at(r)} was reddened by no mutation"

          {r["tag"], {enclosing_block(lines, from, n), n}}
        end

      said =
        for r <- firing, f = r["counterfactual"]["exunit_frame"], into: %{} do
          {r["tag"], {f["reported_at"], f["failing_assert"]}}
        end

      assert said == Map.reject(enclosed, fn {_, {at, _}} -> is_nil(at) end)

      assert said == %{
               "oc:none/no-oc-scenario/verb-405-allow-POST" => {326, 333},
               # anchored at bd99a39 (MES-161): its et_test is read there
               "oc:none/no-oc-scenario/stream-start-failure" => {559, 566},
               "oc:none/no-oc-scenario/collector-lifetime-ends-first" => {631, 636}
             }

      # And the enclosing kind is the opener's.
      for r <- firing, f = r["counterfactual"]["exunit_frame"] do
        {:ok, src} = A.cited_source(r["et_test"], inputs.source_fun)
        opener = src |> String.split("\n") |> Enum.at(f["reported_at"] - 1)
        kind = if opener =~ "capture_log", do: "capture_log", else: "for"
        assert f["enclosing"] == kind, r["tag"]
      end
    end

    @tag oc: :none
    @tag oc_reason:
           "a unit over two test files: it asserts that the enclosed-frame detector sees a capture_log and a for, and nothing after either closes, not SDK wire behaviour, so no OC check corresponds"
    test "the enclosed-frame detector sees a capture_log and a for, and not a line after either closes",
         %{inputs: inputs} do
      {:ok, src} = inputs.source_fun.("test/mcp/transport/subscriptions_stream_test.exs")
      lines = String.split(src, "\n")
      assert enclosing_block(lines, 624, 636) == 631
      # :659 is after the capture_log closes at :653.
      assert enclosing_block(lines, 624, 659) == nil

      {:ok, src} = inputs.source_fun.("test/mcp/transport/streamable_http_stateless_test.exs")
      lines = String.split(src, "\n")
      assert enclosing_block(lines, 321, 333) == 326
      assert enclosing_block(lines, 340, 348) == nil
    end

    # PM 29945 Q2: M9 stays MES-141's; M9h and M9f are their own mutations, and
    # #27 cites each mutation's line under its own name, never one merged line.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that the M9 family's figures equal the rows each mutation reddened, and that M10 is marked retired, not SDK wire behaviour, so no OC check corresponds"
    test "the M9 family's measured figures equal the rows whose firing line each reddened",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      rows = d1sii_rows(inputs)
      [m9, m9h, m9f, m10] = Enum.map(~w(M9 M9h M9f M10), &d1sii_mutation(record, &1))

      line_under = fn r, id ->
        (r["counterfactual"]["firing_lines_by_mutation"] || %{})[id] || fired_at(r)
      end

      red_under = fn m ->
        for r <- rows,
            r["counterfactual"]["conforming_sdk_can_fail"],
            r["counterfactual"]["reading"] =~ "basic/index.mdx:380-382",
            line_under.(r, m["id"]) in m["reddens"],
            do: r["tag"]
      end

      for {m, n} <- [{m9, 14}, {m9h, 19}, {m9f, 20}] do
        assert length(red_under.(m)) == n and m["measured"]["slice_members_red"] == n, m["id"]
        assert length(m["reddens"]) == n, m["id"]
      end

      # M9's not-red list is the complement, both ways.
      assert Enum.sort(m9["measured"]["slice_members_not_red"]) ==
               Enum.sort(Enum.map(rows, & &1["tag"]) -- red_under.(m9))

      # Each widening is a superset: M9 < M9h < M9f, and M9f adds only #23.
      assert red_under.(m9) -- red_under.(m9h) == []
      assert red_under.(m9h) -- red_under.(m9f) == []

      assert red_under.(m9f) -- red_under.(m9h) == [
               "oc:none/no-oc-server-check/McpName-vs-params-name"
             ]

      [uri] =
        Enum.filter(rows, &(&1["tag"] == "oc:none/no-oc-server-check/McpName-vs-params-uri"))

      assert uri["counterfactual"]["firing_lines_by_mutation"] == %{
               "M9" => "streamable_http_stateless_test.exs:157",
               "M9h" => "streamable_http_stateless_test.exs:156",
               "M9f" => "streamable_http_stateless_test.exs:153",
               "M10" => "streamable_http_stateless_test.exs:156"
             }

      for {id, at} <- uri["counterfactual"]["firing_lines_by_mutation"] do
        assert at in d1sii_mutation(record, id)["reddens"], id
      end

      # M10 (Q3): a second reading on exactly the rows it reddens, owned by
      # MES-155, and every one of them already redundant.
      m10_rows =
        for r <- rows, s <- r["second_readings"] || [], s["mutation"] == "M10", do: {r, s}

      assert length(m10_rows) == 13 and m10["measured"]["slice_members_red"] == 13

      assert Enum.sort(
               for {r, s} <- m10_rows,
                   do: "#{Path.basename(r["et_test"]["file"])}:#{s["fails_at"]}"
             ) ==
               Enum.sort(m10["reddens"])

      assert Enum.all?(m10_rows, fn {r, s} ->
               r["disposition"] == "redundant" and s["remediation_owner"] == "MES-155"
             end)

      # MES-188: M10 went a no-op at 58cb0c0 (MES-155 made the Plug require
      # the headers itself), so it is retired by marking, not deleted [PM
      # 33328]. Its `retired` carries the re-measurement at the parent, the
      # merge and the tip; the parent's red count is the record's own (the
      # measurement reproduced before it went stale); every M10 second
      # reading is marked.
      retired = m10["retired"]
      assert is_map(retired), "M10 carries no `retired` (MES-188)"

      assert retired["by"] == "MES-188" and
               retired["made_stale_by"] == %{"commit" => "58cb0c0", "ticket" => "MES-155"},
             "M10's `retired` names the wrong ticket or merge"

      assert retired["scope_of_record"] =~ "the record's tree, not main",
             "M10's `retired` does not qualify the kept reddens and second readings [PM 33328 Q4]"

      assert for(m <- retired["measured"], do: {m["commit"], m["module_tests"]}) ==
               [{"bb68d9f", 46}, {"58cb0c0", 46}, {"148f76d", 47}],
             "M10's `retired` is not measured at bb68d9f, 58cb0c0 and 148f76d"

      [parent, merge, tip] = Enum.map(retired["measured"], & &1["module_tests_red"])

      assert parent == m10["measured"]["module_tests_red"] and merge == 0 and tip == 0,
             "M10's `retired` measurement is not red at the parent and green from the merge on"

      for {r, s} <- m10_rows do
        assert s["retired_by"] == "MES-188",
               "#{r["tag"]}: its M10 second reading carries no retired_by (MES-188)"
      end
    end

    # CR 29960 B1, PM 29962: M18 enforces basic/index.mdx:380-382 in the filter
    # parser. It reddens the listen-request-parses member at :95 (its firing
    # line), the empty-filter member at :180 (a second reading), and otherwise
    # only redundant rows' own M9 lines.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that M18's figures equal its recorded lines, and that each line is in one row's window, not SDK wire behaviour, so no OC check corresponds"
    test "M18's figures equal its lines; beyond its two readings it reddens only redundant rows' M9 lines",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      rows = d1sii_rows(inputs)
      [m9, m18] = Enum.map(~w(M9 M18), &d1sii_mutation(record, &1))

      assert m18["reddens"] == ["subscriptions_dispatch_test.exs:95"]
      red = m18["reddens"] ++ m18["also_reddens_in_slice"]
      assert length(red) == m18["measured"]["slice_members_red"]
      assert m18["measured"]["slice_members_red"] == 13
      assert m18["measured"]["module_tests_red"] == 42

      at = fn r, n -> "#{Path.basename(r["et_test"]["file"])}:#{n}" end

      # Each reddened line is inside exactly one row's window.
      owners =
        for l <- red do
          [base, n] = String.split(l, ":")
          n = String.to_integer(n)

          [r] =
            Enum.filter(rows, fn r ->
              %{"file" => f, "lines" => [from, to]} = r["et_test"]
              Path.basename(f) == base and n in from..to
            end)

          {r, l}
        end

      [{lr, _}, {ef, _} | rest] = owners
      assert lr["tag"] == "oc:none/no-oc-scenario/listen-request-parses"
      assert ef["tag"] == "oc:none/no-oc-scenario/empty-filter-is-legal"
      assert [%{"mutation" => "M18", "fails_at" => 180}] = ef["second_readings"]
      assert at.(ef, 180) in m18["also_reddens_in_slice"]

      for {r, l} <- rest do
        assert r["disposition"] == "redundant" and l in m9["reddens"], r["tag"]
      end
    end

    # N3 (CR 29961; PM 29962, answering 29945 Q2's "with its diff"): every
    # recorded mutation carries its exact edits, each `old` still occurs
    # exactly once in its lib/ file at this tree, and M9's edits are MES-141's
    # byte for byte. MES-141's record carries its M9 only as prose, so its edits
    # are pinned here from the spec MES-141 ran (/tmp/mes141m/m9all.json, the
    # file CR compared in 29961 item 2).
    @mes141_m9_edits [
      %{
        "file" => "lib/mcp/server/dispatch.ex",
        "old" =>
          "    handle_request(method, id, params, seal_stream_sink(ctx, method), config)\n",
        "new" =>
          "    meta = (is_map(params) && params[\"_meta\"]) || %{}\n\n" <>
            "    if not (is_map(meta) and Map.has_key?(meta, \"io.modelcontextprotocol/protocolVersion\") and\n" <>
            "              Map.has_key?(meta, \"io.modelcontextprotocol/clientCapabilities\")),\n" <>
            "       do: reply(id, Error.invalid_params(\"missing required _meta field\"), config),\n" <>
            "       else: handle_request(method, id, params, seal_stream_sink(ctx, method), config)\n"
      }
    ]

    test "every recorded mutation carries its exact edits, and M9's are MES-141's byte for byte",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      ms = record["mutations"]

      assert Enum.map(ms, & &1["id"]) ==
               ~w(M9 M9h M9f M10 M11 M12 M13 M14 M15 M16 M17 M18)

      for m <- ms do
        assert m["edits"] != [], m["id"]

        for %{"file" => f, "old" => old, "new" => new} = e <- m["edits"] do
          assert map_size(e) == 3 and String.starts_with?(f, "lib/"), m["id"]
          assert old != new, m["id"]
          # The file `lib` names is the file the edits change.
          assert String.contains?(m["lib"], f), m["id"]
          {:ok, src} = inputs.source_fun.(f)
          assert length(String.split(src, old)) == 2, "#{m["id"]}: #{f}"
        end
      end

      assert d1sii_mutation(record, "M9")["edits"] == @mes141_m9_edits

      # M9h and M9f are M9 widened: their first edit is M9's.
      for id <- ~w(M9h M9f) do
        assert hd(d1sii_mutation(record, id)["edits"]) == hd(@mes141_m9_edits), id
      end
    end

    test "report §7's limits: two have members, named on their rows; the other five have none, by a search that reaches §7",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1sii]
      rows = d1sii_rows(inputs)
      kl = record["known_limits"]
      assert kl["at"]["file"] == "docs/conformance/report-2026-07-28.md"
      assert kl["at"]["lines"] == [326, 326]
      section7 = kl["at"]["bytes"]

      with_limit = for r <- rows, r["known_limit"], do: {r["tag"], r["known_limit"]["limit"]}

      assert with_limit == [
               {"oc:none/no-oc-scenario/refusals-above-the-handler",
                "`subscriptions/listen` server-HTTP-only"},
               {"oc:none/no-oc-scenario/two-instance-round-robin", "`server/discover` ungated"}
             ]

      for {_, limit} <- with_limit, do: assert(section7 =~ limit)

      for r <- rows, l = r["known_limit"] do
        assert l["at"] == "docs/conformance/report-2026-07-28.md:326"
        %{"lines" => [from, to]} = r["et_test"]

        for [n] <- Regex.scan(~r/_test\.exs:(\d+)/, l["member_part"], capture: :all_but_first),
            do: assert(String.to_integer(n) in from..to, r["tag"])
      end

      # The record's search catalogue is the pinned one.
      assert kl["absent_limit_search"] == @absent_limits

      hits =
        for {limit, terms} <- @absent_limits, into: %{} do
          re = Regex.compile!(Enum.map_join(terms, "|", &Regex.escape/1), "i")
          # Reach: the terms find the §7 row they stand for.
          assert section7 =~ re, limit
          {limit, for(r <- rows, r["et_test"]["bytes"] =~ re, do: r["tag"])}
        end

      # The two hits, hand-checked, and neither is the limit: a comment that
      # our SSE parser discards comment lines (subscriptions_stream_test.exs:388)
      # and a driver discarding a notification, logged (:623). No client
      # discards a 4xx in either.
      assert hits == %{
               "MRTR `tools/call`-only" => [],
               "4xx JSON-RPC error discarded by the client" => [
                 "oc:none/no-oc-scenario/idle-stream-emits-comments",
                 "oc:none/no-oc-scenario/collector-lifetime-ends-first"
               ],
               "no server-side `Mcp-Param-*` validation" => [],
               "HTTP/2 exposure" => [],
               "`accept-encoding: identity`" => []
             }

      refute Enum.any?(rows, &(&1["et_test"]["bytes"] =~ ~r/initialize/i))
      assert section7 =~ ~r/initialize/i
    end
  end

  # --- the D1-server-iii record (MES-143; plan 29987/29989/29990, ratified 29991) --
  #
  # The third and last server-leg slice, declared by the complement selector
  # MES-141 pinned for it (@d1siii_selector). Verdicts as measured at hop A
  # and made the hop-B contract by 30000 (QA1, QA2): 14 redundant,
  # 6 genuine_extra_coverage, 7 not_a_conformance_claim, 0 wrong_against_spec.
  # Correction round 1 (CR 30023 B2, ruled to stand by PM 30028, superseding
  # QA2) moved the two decoder rows to not_a_conformance_claim: 14 / 4 / 9 / 0.

  defp d1siii_rows(inputs) do
    {:ok, record} = inputs.records[@d1siii]
    [section] = record["sections"]
    section["rows"]
  end

  # "<basename>:N" from a mutation's `reddens` entry, dropping any
  # "(reported at ...)" suffix.
  defp reddened_line(entry) do
    [at] = Regex.run(~r/\A[\w-]+_test\.exs:\d+/, entry)
    at
  end

  describe "the D1-server-iii record (MES-143)" do
    test "the section EQUALS the join selector's rows, both ways, over all 195; the 168 others carry a leg and module",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      [section] = record["sections"]
      {:ok, view} = inputs.views[@v1]
      assert length(view["rows"]) == 195

      # The closing section (hop C): closed, owner the record's own ticket.
      assert {section["view"], section["closure"], section["owner"]} == {@v1, "closed", "MES-143"}
      assert record["ticket"] == "MES-143"
      assert section["slice"]["selector"] == @d1siii_selector
      assert join_equality(section["rows"], view["rows"], @d1siii_selector) == :ok
      assert length(section["rows"]) == 27 and section["slice"]["rows"] == 27
      refute Map.has_key?(record, "not_yet_held")

      legs = leg_of()
      inside = join_selected(view["rows"], legs, @d1siii_selector)
      others = view["rows"] -- inside

      assert Enum.frequencies_by(inside, & &1["member"]["module"]) == %{
               "MCP.Server.ToolOrderTest" => 6,
               "MCP.Transport.SelfCompatibilityTest" => 4,
               "MCP.Protocol.Types.ToolTest" => 3,
               "MCP.Protocol.CapabilitiesTest" => 2,
               "MCP.Protocol.MetaTest" => 2,
               "MCP.ProtocolTest" => 2,
               "MCP.Transport.StreamableHTTP.ACTest" => 2,
               "MCP.Protocol.HeaderMirrorTest" => 1,
               "MCP.Protocol.Types.ContentTest" => 1,
               "MCP.Server.CapabilityHonestyTest" => 1,
               "MCP.Server.DispatchTest" => 1,
               "MCP.Server.NotificationCollectorTest" => 1,
               "MCP.Transport.StreamableHTTPCacheScopeWarningTest" => 1
             }

      assert Enum.frequencies_by(others, &legs[&1["member"]["register_key"]]) ==
               %{"server" => 76, "none_determinable" => 21, "client" => 71}
    end

    test "the join equality refuses one added non-slice row and one dropped slice row",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      rows = d1siii_rows(inputs)
      inside = join_selected(view["rows"], leg_of(), @d1siii_selector)

      # A server row of MES-142's slice: the kind a leg-only selector would admit.
      [other | _] = join_selected(view["rows"], leg_of(), @d1sii_selector)
      refute other in inside

      assert {:error, {added, none}} =
               join_equality(
                 rows ++ [%{other | "member" => other["member"]["register_key"]}],
                 view["rows"],
                 @d1siii_selector
               )

      assert {MapSet.to_list(added), none} == {[A.key(other)], MapSet.new()}

      [first | rest] = rows
      assert {:error, {none, dropped}} = join_equality(rest, view["rows"], @d1siii_selector)
      assert {none, MapSet.to_list(dropped)} == {MapSet.new(), [A.key(first)]}
    end

    # The Q2 partition unit (MES-141) holds the three SELECTORS; this holds the
    # three committed SECTIONS, so the server leg is covered by records.
    test "the three committed server sections partition the view's 103 server-leg rows",
         %{inputs: inputs} do
      {:ok, view} = inputs.views[@v1]
      server = server_rows(view["rows"], leg_of())
      slices = [d1si_rows(inputs), d1sii_rows(inputs), d1siii_rows(inputs)]

      assert Enum.map(slices, &length/1) == [39, 37, 27]
      assert partition(slices, server) == :ok

      # Positive limb above; a dropped row of this section is a gap.
      [y | rest] = d1siii_rows(inputs)

      assert partition([d1si_rows(inputs), d1sii_rows(inputs), rest], server) ==
               {:error, {:gap, MapSet.new([A.key(y)])}}
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "every row is one of the D1 family; the counts are the rows' enumeration, negatives included",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      rows = d1siii_rows(inputs)
      assert Enum.all?(rows, &(&1["disposition"] in A.d1_dispositions()))

      enumerated =
        Map.new(A.d1_dispositions(), fn d ->
          tags = for r <- rows, r["disposition"] == d, do: r["tag"]
          {d, %{"count" => length(tags), "tags" => tags}}
        end)

      assert record["counts"] == %{"bucket_1_server_iii" => enumerated}

      assert Map.new(enumerated, fn {d, v} -> {d, v["count"]} end) == %{
               "genuine_extra_coverage" => 5,
               "redundant" => 14,
               "not_a_conformance_claim" => 8,
               "wrong_against_spec" => 0
             }

      # The readings that do not fire are exactly the genuine rows, and only
      # they say what they protect.
      assert for(r <- rows, !r["counterfactual"]["conforming_sdk_can_fail"], do: r["tag"]) ==
               enumerated["genuine_extra_coverage"]["tags"]

      for r <- rows do
        genuine? = r["disposition"] == "genuine_extra_coverage"
        assert is_binary(r["protects"]) == genuine?, r["tag"]
      end
    end

    # CR 30023 B2, ruled to stand by PM 30028 (superseding QA2 of 30000): the
    # decoder rows fire under M30', a decoder that enforces
    # basic/index.mdx:380-382 and keeps the id, the #5/M19 standard. The
    # id-losing M30 that QA2 rested on is gone from the record.
    # MES-250 (PO 2026-12-20 Q4, PM 37422): at main the tools/call decoder row
    # is genuine, its M30' reply this SDK's code, status and id; the ping row
    # still fires.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "the string-id decoder row fires under M30' and is not a conformance claim; the other is genuine at main; M30 is dropped",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]

      [dr] =
        Enum.filter(d1siii_rows(inputs), &(&1["tag"] == "oc:none/no-oc-scenario/decode-request"))

      assert dr["disposition"] == "genuine_extra_coverage"
      refute dr["counterfactual"]["conforming_sdk_can_fail"]
      assert dr["counterfactual"]["reading"] =~ ~r/\ANone can: .*M30'.*\[PO 2026-12-20 Q4\]/
      assert is_binary(dr["protects"]) and not Map.has_key?(dr, "routed_to")
      assert dr["reread_at_main"]["was"] == "not_a_conformance_claim"

      for {tag, sdk} <- [
            {"oc:none/no-oc-scenario/decode-request-string-id", "-32601"}
          ] do
        [r] = Enum.filter(d1siii_rows(inputs), &(&1["tag"] == tag))
        reading = r["counterfactual"]["reading"]
        assert r["disposition"] == "not_a_conformance_claim"
        assert r["counterfactual"]["conforming_sdk_can_fail"]
        refute Map.has_key?(r, "protects")

        for phrase <- ["basic/index.mdx:380-382", "basic/index.mdx:103", "M30'", sdk],
            do: assert(reading =~ phrase, "#{tag}: #{phrase}")

        assert r["rationale"] =~ "[CR 30023 B2 | PM 30028, superseding QA2 of 30000]"
        refute reading =~ "is not conforming"
      end

      assert for(m <- record["mutations"], m["id"] == "M30", do: m) == []
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "the routes equal the routed rows, both ways, numbered in record order; no genuine row is routed",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      rows = d1siii_rows(inputs)
      routed = Enum.filter(rows, &Map.has_key?(&1, "routed_to"))

      assert Enum.filter(rows, &Map.has_key?(A.routes(), &1["disposition"])) == routed

      assert Enum.reject(rows, &(&1 in routed)) |> Enum.map(& &1["disposition"]) |> Enum.uniq() ==
               ["genuine_extra_coverage"]

      by_owner = Enum.frequencies_by(routed, &{&1["routed_to"]["owner"], &1["routed_to"]["to"]})
      assert by_owner == Map.new(record["routing"], &{{&1["owner"], &1["to"]}, &1["rows"]})
      assert by_owner == %{{"MES-152", "A3"} => 14, {"MES-153", "A2"} => 8}
      assert record["unused_routes"] == []

      # The PM's routing comments (30012): MES-152 comment 30010 lists the 14
      # redundant rows as items 1-14 and MES-153 comment 30011 the 7
      # not-a-claim rows as items 1-7, each in record order. Correction round 1
      # (PM 30028) adds MES-153 comment 30027, items 1-2: the decoder rows.
      assert Enum.map(record["routing"], &{&1["owner"], &1["condition"]}) == [
               {"MES-152",
                "The PM posted the MES-152 routing comment for MES-143 after hop B: " <>
                  "MES-152 comment 30010, items 1 to 14, the redundant rows in record order. " <>
                  "Each routed row's owner_record names that comment and its item."},
               {"MES-153",
                "The PM posted the MES-153 routing comments for MES-143: comment 30011, " <>
                  "items 1 to 7, the not_a_conformance_claim rows adjudicated at hop B, in " <>
                  "record order; and comment 30027, items 1 to 2, the rows re-verdicted by " <>
                  "correction round 1 [CR 30023 B2 | PM 30028]. MES-250 posted comment 37441, " <>
                  "superseding 30027 in full [PO 2026-12-20 Q4 | PM 37422]: item MES-143/1, the " <>
                  "decoder row that stays. Each routed row's owner_record names its comment and item."}
             ]

      a3 = &"MES-152 comment 30010, item #{&1}"
      a2 = &"MES-153 comment 30011, item #{&1}"
      # MES-250: comment 37441 supersedes 30027 in full (PO 2026-12-20 Q4, PM 37422).
      b2 = &"MES-153 comment 37441, item MES-143/#{&1}"

      assert Enum.map(routed, &{&1["tag"], &1["routed_to"]["owner_record"]}) == [
               {"oc:none/no-oc-scenario/extensions-vs-experimental-encoding", a2.(1)},
               {"oc:none/no-oc-server-check/sentinel-decode-server-side", a2.(2)},
               {"oc:none/no-axis-contact/SEP-2575-validate-classifies-earlier-version-unsupported",
                a2.(3)},
               {"oc:none/no-oc-scenario/tool-optional-field-omission", a2.(4)},
               {"oc:none/no-oc-server-check/tool-input-schema-keyword-preservation", a2.(5)},
               {"oc:none/no-oc-scenario/decode-request-string-id", b2.(1)},
               {"oc:none/no-axis-contact/SEP-2575-listchanged-absent-without-a-channel", a2.(6)},
               {"oc:none/no-axis-contact/SEP-2575-old-version-rejected-32022", a3.(1)},
               {"oc:none/no-oc-scenario/collector-drain-wire-maps", a2.(7)},
               {"oc:none/no-oc-scenario/tools-list-order-pagination-bound", a3.(2)},
               {"oc:none/no-oc-scenario/tools-list-curated-order-escape-hatch", a3.(3)},
               {"oc:none/no-oc-scenario/tools-list-order-control-vacuous", a3.(4)},
               {"oc:none/no-oc-scenario/tools-list-order-across-requests", a3.(5)},
               {"oc:none/no-oc-scenario/tools-list-default-order-and-set", a3.(6)},
               {"oc:none/no-oc-scenario/tools-list-order-across-instances", a3.(7)},
               {"oc:none/no-oc-server-check/mcp-name-plain-mismatch-32020", a3.(8)},
               {"oc:none/no-oc-server-check/mcp-name-encoded-mismatch-32020", a3.(9)},
               {"oc:none/no-oc-server-check/mcp-name-plain-match-passes", a3.(10)},
               {"oc:none/no-oc-server-check/mcp-name-malformed-sentinel-compared-as-is", a3.(11)},
               {"oc:none/no-oc-scenario/identity-factory-raises", a3.(12)},
               {"oc:none/no-oc-scenario/identity-factory-wrong-shape", a3.(13)},
               {"oc:none/no-oc-scenario/cache-scope-warning-once-per-configuration", a3.(14)}
             ]
    end

    test "every assert a row says it read is an assert at that line, and each window lists them all",
         %{inputs: inputs} do
      for r <- d1siii_rows(inputs) do
        %{"file" => f, "lines" => [from, to]} = r["et_test"]
        {:ok, src} = inputs.source_fun.(f)
        lines = String.split(src, "\n")

        read =
          for entry <- r["asserts_read"],
              [_, file, line, text] <- [Regex.run(~r/\A(test\/[^:]+):(\d+) — (.*)\z/s, entry)] do
            at = lines |> Enum.at(String.to_integer(line) - 1) |> String.trim()
            assert file == f and at == text and at =~ @d1sii_assert_word, entry
            {file, String.to_integer(line)}
          end

        in_window =
          for {line, i} <- Enum.with_index(lines, 1),
              i in from..to,
              line =~ @d1sii_assert_word,
              not String.starts_with?(String.trim_leading(line), "#"),
              do: {f, i}

        assert length(read) == length(r["asserts_read"]) and read != [], r["tag"]
        assert read == in_window, r["tag"]
      end
    end

    # Every firing line was MEASURED: the one line a firing reading names is
    # an assert in the row's window and among the lines a mutation reddened.
    # #27's assert runs in a `for` inside a capture_log, and ExUnit reports the
    # capture_log call (measured under M9h): the row says so in exunit_frame.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that each firing line is one a mutation reddened, and that the enclosed-frame row says so, not SDK wire behaviour, so no OC check corresponds"
    test "each firing line is an assert its mutation reddened; the one enclosed-frame row says so",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      rows = d1siii_rows(inputs)
      firing = Enum.filter(rows, & &1["counterfactual"]["conforming_sdk_can_fail"])
      assert length(firing) == 22

      reddened =
        for m <- record["mutations"],
            l <- (m["reddens"] || []) ++ (m["also_reddens_in_slice"] || []),
            into: MapSet.new(),
            do: reddened_line(l)

      enclosed =
        for r <- firing, into: %{} do
          %{"lines" => [from, to]} = r["et_test"]
          {:ok, src} = A.cited_source(r["et_test"], inputs.source_fun)
          lines = String.split(src, "\n")
          [_, n] = String.split(fired_at(r), ":")
          n = String.to_integer(n)

          # An assert, or (the ToolOrder rows) a call of the helper that
          # raises, which the rationale names as the (test) frame.
          at = Enum.at(lines, n - 1)
          assert n in from..to, r["tag"]

          if r["rationale"] =~ "the (test) frame, inside `list_tool_names/2`" do
            assert at =~ "list_tool_names(", r["tag"]
          else
            assert at =~ @d1sii_assert_word, r["tag"]
          end

          assert fired_at(r) in reddened,
                 "#{r["tag"]}: #{fired_at(r)} was reddened by no mutation"

          {r["tag"], {enclosing_block(lines, from, n), at =~ @d1sii_assert_word}}
        end

      said =
        for r <- firing, f = r["counterfactual"]["exunit_frame"], into: %{} do
          {r["tag"], {f["enclosing"], f["reported_at"], f["failing_assert"]}}
        end

      tag = "oc:none/no-oc-scenario/cache-scope-warning-once-per-configuration"
      assert said == %{tag => {"capture_log", 120, 138}}
      refute Enum.any?(rows, &Map.has_key?(&1, "exunit_frame"))

      # The detector finds the rows with an enclosing block: only #27, whose
      # innermost opener is the `for` (:128), itself inside the capture_log (:120).
      assert Map.reject(enclosed, fn {_, {at, _}} -> is_nil(at) end) == %{tag => {128, true}}

      # The firing lines that are not asserts: three ToolOrder members, whose
      # assert-free line calls the helper that raises over a nil `tools`.
      assert for({t, {_, false}} <- enclosed, do: t) |> Enum.sort() == [
               "oc:none/no-oc-scenario/tools-list-curated-order-escape-hatch",
               "oc:none/no-oc-scenario/tools-list-default-order-and-set",
               "oc:none/no-oc-scenario/tools-list-order-pagination-bound"
             ]

      {:ok, src} =
        inputs.source_fun.("test/mcp/transport/streamable_http_cache_scope_warning_test.exs")

      lines = String.split(src, "\n")
      assert enclosing_block(lines, 118, 128) == 120
      assert Enum.at(lines, 119) =~ "capture_log(fn ->"
      # :142 is after the capture_log closes at :140.
      assert enclosing_block(lines, 118, 142) == nil
    end

    # PM 29945 Q2, applied here: each of the M9 family cited under its own
    # name, and its figures equal the rows whose firing line it reddened.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that the M9 family's figures equal the rows each mutation reddened, and that M10 is marked retired, not SDK wire behaviour, so no OC check corresponds"
    test "the M9 family's measured figures equal the rows whose firing line each reddened",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      rows = d1siii_rows(inputs)
      [m9, m9h, m9f, m10] = Enum.map(~w(M9 M9h M9f M10), &d1sii_mutation(record, &1))

      red_under = fn m ->
        lines = Enum.map(m["reddens"], &reddened_line/1)

        for r <- rows,
            r["counterfactual"]["conforming_sdk_can_fail"],
            r["counterfactual"]["reading"] =~ "basic/index.mdx:380-382",
            fired_at(r) in lines,
            do: r["tag"]
      end

      for {m, n} <- [{m9, 7}, {m9h, 11}, {m9f, 14}] do
        assert length(red_under.(m)) == n and m["measured"]["slice_members_red"] == n, m["id"]
        assert length(m["reddens"]) == n, m["id"]
      end

      assert Enum.sort(m9["measured"]["slice_members_not_red"]) ==
               Enum.sort(Enum.map(rows, & &1["tag"]) -- red_under.(m9))

      # M9 < M9h < M9f; the widening adds the HTTP members, then the three
      # two-defect -32020 members.
      assert red_under.(m9) -- red_under.(m9h) == []
      assert red_under.(m9h) -- red_under.(m9f) == []

      assert red_under.(m9h) -- red_under.(m9) == [
               "oc:none/no-oc-server-check/mcp-name-plain-match-passes",
               "oc:none/no-oc-scenario/identity-factory-raises",
               "oc:none/no-oc-scenario/identity-factory-wrong-shape",
               "oc:none/no-oc-scenario/cache-scope-warning-once-per-configuration"
             ]

      assert red_under.(m9f) -- red_under.(m9h) == [
               "oc:none/no-oc-server-check/mcp-name-plain-mismatch-32020",
               "oc:none/no-oc-server-check/mcp-name-encoded-mismatch-32020",
               "oc:none/no-oc-server-check/mcp-name-malformed-sentinel-compared-as-is"
             ]

      # The M9f family IS the redundant set.
      assert Enum.sort(red_under.(m9f)) ==
               Enum.sort(for r <- rows, r["disposition"] == "redundant", do: r["tag"])

      # M10 (Q3): a second reading on exactly the rows it reddens, owned by
      # MES-155, and every one of them already redundant.
      m10_rows =
        for r <- rows, s <- r["second_readings"] || [], s["mutation"] == "M10", do: {r, s}

      assert length(m10_rows) == 3 and m10["measured"]["slice_members_red"] == 3

      assert Enum.sort(
               for {r, s} <- m10_rows,
                   do: "#{Path.basename(r["et_test"]["file"])}:#{s["fails_at"]}"
             ) ==
               Enum.sort(Enum.map(m10["reddens"], &reddened_line/1))

      assert Enum.all?(m10_rows, fn {r, s} ->
               r["disposition"] == "redundant" and s["remediation_owner"] == "MES-155"
             end)

      # MES-188: M10 went a no-op at 58cb0c0 (MES-155 made the Plug require
      # the headers itself), so it is retired by marking, not deleted [PM
      # 33328]. Its `retired` carries the re-measurement at the parent, the
      # merge and the tip; the parent's red count is the record's own (the
      # measurement reproduced before it went stale); every M10 second
      # reading is marked.
      retired = m10["retired"]
      assert is_map(retired), "M10 carries no `retired` (MES-188)"

      assert retired["by"] == "MES-188" and
               retired["made_stale_by"] == %{"commit" => "58cb0c0", "ticket" => "MES-155"},
             "M10's `retired` names the wrong ticket or merge"

      assert retired["scope_of_record"] =~ "the record's tree, not main",
             "M10's `retired` does not qualify the kept reddens and second readings [PM 33328 Q4]"

      assert for(m <- retired["measured"], do: {m["commit"], m["module_tests"]}) ==
               [{"bb68d9f", 24}, {"58cb0c0", 24}, {"148f76d", 24}],
             "M10's `retired` is not measured at bb68d9f, 58cb0c0 and 148f76d"

      [parent, merge, tip] = Enum.map(retired["measured"], & &1["module_tests_red"])

      assert parent == m10["measured"]["module_tests_red"] and merge == 0 and tip == 0,
             "M10's `retired` measurement is not red at the parent and green from the merge on"

      for {r, s} <- m10_rows do
        assert s["retired_by"] == "MES-188",
               "#{r["tag"]}: its M10 second reading carries no retired_by (MES-188)"
      end
    end

    # The firing mutations M19-M25 and M30' cover the not-a-claim rows, each
    # reddening its rows' firing lines in the slice (M30' the two decoder
    # rows, correction round 1; every other one row); anything else they
    # redden is a redundant row's firing line.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "M19-M25 and M30' are the not-a-claim rows' firing mutations, one per row, both ways",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      rows = d1siii_rows(inputs)
      m9 = d1sii_mutation(record, "M9")
      ids = ~w(M19 M20 M21 M22 M23 M24 M25 M30')

      redundant_line = fn l ->
        [r] =
          Enum.filter(
            rows,
            &(&1["counterfactual"]["conforming_sdk_can_fail"] and fired_at(&1) == reddened_line(l))
          )

        r["disposition"] == "redundant"
      end

      # MES-250: M30' still reddens decode-request at :89, now a genuine row's
      # line (its M30' reply is this SDK's, PO 2026-12-20 Q4); it is held below.
      genuine_line = "protocol_test.exs:89"

      pairs =
        for id <- ids, line <- d1sii_mutation(record, id)["reddens"], line != genuine_line do
          m = d1sii_mutation(record, id)
          assert m["used_by"] =~ "the firing reading of", id
          refute Map.has_key?(m, "not_conforming"), id

          [r] =
            Enum.filter(
              rows,
              &(&1["counterfactual"]["conforming_sdk_can_fail"] and fired_at(&1) == line)
            )

          assert r["disposition"] == "not_a_conformance_claim", id
          assert m["used_by"] =~ r["tag"], id

          for l <- m["also_reddens_in_slice"] || [], do: assert(redundant_line.(l), "#{id} #{l}")

          {r["tag"], id}
        end

      firing_of = Map.new(pairs)
      assert map_size(firing_of) == length(pairs)

      assert Enum.frequencies(Map.values(firing_of)) == Map.new(ids, &{&1, 1})

      assert genuine_line in d1sii_mutation(record, "M30'")["reddens"]

      assert [%{"disposition" => "genuine_extra_coverage"}] =
               Enum.filter(rows, &(&1["tag"] == "oc:none/no-oc-scenario/decode-request"))

      assert Enum.sort(Map.keys(firing_of)) ==
               Enum.sort(
                 for r <- rows, r["disposition"] == "not_a_conformance_claim", do: r["tag"]
               )

      assert firing_of[
               "oc:none/no-axis-contact/SEP-2575-validate-classifies-earlier-version-unsupported"
             ] ==
               "M19"

      assert d1sii_mutation(record, "M19")["also_reddens_in_slice"] == m9["reddens"]

      # CR 30022 B1 (PM 30028): M25 keeps progress order, which
      # basic/patterns/progress.mdx:53 fixes, and #14's reading scopes its
      # order-freedom to log notifications.
      m25 = d1sii_mutation(record, "M25")
      [r14] = Enum.filter(rows, &(firing_of[&1["tag"]] == "M25"))
      assert m25["change"] =~ "basic/patterns/progress.mdx:53"
      assert m25["note"] =~ "progress [0, 50, 100]"
      assert r14["counterfactual"]["reading"] =~ "basic/patterns/progress.mdx:53"
      refute r14["counterfactual"]["reading"] =~ "states no delivery order for notifications"

      refute record["counterfactual"]["equivalent_forms"]["rule"] =~
               "notifications drained in another order (M25)"

      # CR 30044 B3 (PM 30045): the order-freedom is notifications/message
      # AMONG THEMSELVES. Other statements do order notifications (the
      # acknowledgement first, request-scoped notifications before the final
      # response, progress stopping at completion), and M25 keeps each.
      ef = record["counterfactual"]["equivalent_forms"]
      scoped = "orders notifications/message among themselves"

      texts = [
        r14["counterfactual"]["reading"],
        r14["rationale"],
        ef["rule"],
        record["delta_from_plan"]
      ]

      for t <- Enum.take(texts, 3), do: assert(t =~ scoped)
      assert record["delta_from_plan"] =~ "orders log notifications among themselves"

      for t <- texts,
          dropped <- [
            "the one delivery order",
            "no other ordering statement",
            "progress notifications only",
            "nothing fixes",
            "fixes only progress order",
            "states no delivery order"
          ],
          do: refute(t =~ dropped, dropped)

      # The search's hits are partitioned: each is an ordering statement's or
      # a named non-ordering hit, exactly once.
      nos = ef["notification_ordering_statements"]
      searched = nos["search"]["primary_hits"] ++ nos["search"]["supplementary_hits"]

      classified =
        Enum.flat_map(nos["statements"], & &1["hits"]) ++
          Enum.map(nos["hits_not_ordering_a_notification"], & &1["at"])

      assert Enum.sort(classified) == Enum.sort(Enum.uniq(searched))
      assert Enum.map(nos["statements"], & &1["id"]) == ~w(P1 P2 R A C)
      assert Enum.all?(nos["statements"], &(&1["m25_keeps"] != ""))
    end

    # 30000: the discrimination controls are shown NOT conforming. Each
    # reddens an assert inside its genuine row's window, names that row, and
    # states, with a spec citation, why the alternative is not conforming.
    # M30 went with correction round 1 (PM 30028): the decoder rows fire.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "M26-M29 and M31 are the genuine rows' discrimination controls, each NOT conforming, one per row",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      rows = d1siii_rows(inputs)
      genuine = Enum.filter(rows, &(&1["disposition"] == "genuine_extra_coverage"))
      # MES-250 adds M31, decode-request's control (PO 2026-12-20 Q4).
      ids = ~w(M26 M27 M28 M29 M31)

      control_of =
        for id <- ids, l <- d1sii_mutation(record, id)["reddens"], into: %{} do
          m = d1sii_mutation(record, id)
          assert m["used_by"] =~ "the discrimination control of", id
          assert m["not_conforming"] =~ ~r/(\.mdx|\.ts):\d+/, id
          [base, n] = String.split(l, ":")
          n = String.to_integer(n)

          [r] =
            Enum.filter(genuine, fn r ->
              %{"file" => f, "lines" => [from, to]} = r["et_test"]
              Path.basename(f) == base and n in from..to
            end)

          {:ok, src} = inputs.source_fun.(r["et_test"]["file"])
          assert src |> String.split("\n") |> Enum.at(n - 1) =~ @d1sii_assert_word, l
          assert m["used_by"] =~ r["tag"], id
          {r["tag"], id}
        end

      assert Enum.sort(Map.keys(control_of)) == Enum.sort(Enum.map(genuine, & &1["tag"]))

      assert control_of == %{
               "oc:none/no-oc-scenario/tool-absent-output-schema" => "M26",
               "oc:none/no-oc-scenario/extensions-and-experimental-carried-together" => "M27",
               "oc:none/no-oc-scenario/resource-link-round-trip" => "M28",
               "oc:none/no-oc-scenario/meta-field-extraction" => "M29",
               "oc:none/no-oc-scenario/decode-request" => "M31"
             }

      # No other mutation claims non-conformance.
      assert for(m <- record["mutations"], Map.has_key?(m, "not_conforming"), do: m["id"]) == ids
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "every recorded mutation carries its exact edits, and the M9 family's are MES-142's byte for byte",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1siii]
      {:ok, sii} = inputs.records[@d1sii]
      ms = record["mutations"]

      assert Enum.map(ms, & &1["id"]) ==
               ~w(M9 M9h M9f M10 M19 M20 M21 M22 M23 M24 M25 M26 M27 M28 M29 M30' M31)

      for m <- ms do
        assert m["edits"] != [], m["id"]

        for %{"file" => f, "old" => old, "new" => new} = e <- m["edits"] do
          assert map_size(e) == 3 and String.starts_with?(f, "lib/"), m["id"]
          assert old != new, m["id"]
          assert String.contains?(m["lib"], f), m["id"]
          {:ok, src} = inputs.source_fun.(f)
          assert length(String.split(src, old)) == 2, "#{m["id"]}: #{f}"
        end
      end

      for id <- ~w(M9 M9h M9f M10) do
        assert d1sii_mutation(record, id)["edits"] == d1sii_mutation(sii, id)["edits"], id
      end

      assert d1sii_mutation(record, "M9")["edits"] == @mes141_m9_edits
    end

    # MES-214 (PM 36080): every D1-server mutation was re-run at 84c8431 over
    # the full suite, and each carries one dated disposition. A stale one is
    # retired by marking, as MES-188 retired M10; reddens is never rewritten.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the MES-214 re-measurement markings (PM 36080), not SDK wire behaviour, so no OC check corresponds"
    test "MES-214: each of the 37 D1-server mutations carries exactly one dated MES-214 disposition",
         %{inputs: inputs} do
      full = fn ids -> Map.new(ids, &{&1, "full"}) end

      expected = %{
        @d1si =>
          full.(~w(M1 M6 M7))
          |> Map.merge(Map.new(~w(M2 M3 M4 M5 M8), &{&1, "unverifiable"}))
          |> Map.put("M9", "retired"),
        @d1sii =>
          full.(~w(M11 M12 M13 M14 M15 M16 M17 M18))
          |> Map.merge(Map.new(~w(M9 M9h M9f), &{&1, "retired"}))
          |> Map.put("M10", "zero"),
        @d1siii =>
          full.(~w(M19 M20 M21 M22 M23 M24 M25 M26 M27 M28 M29 M30'))
          |> Map.merge(Map.new(~w(M9 M9h M9f), &{&1, "retired"}))
          |> Map.put("M10", "zero")
      }

      for {path, by_id} <- expected do
        {:ok, record} = inputs.records[path]

        # ME1 and M31 were added by MES-250, after MES-214's re-run.
        got =
          for m <- record["mutations"], m["added_by"] != "MES-250", into: %{} do
            kinds =
              for k <- ~w(retired remeasured unverifiable),
                  is_map(m[k]) and m[k]["by"] == "MES-214",
                  do: k

            assert length(kinds) == 1,
                   "#{path} #{m["id"]}: MES-214 dispositions #{inspect(kinds)}"

            [k] = kinds
            assert m[k]["date"] == "2026-11-18", "#{path} #{m["id"]}"
            {m["id"], if(k == "remeasured", do: m[k]["class"], else: k)}
          end

        assert got == by_id, path
      end

      assert Enum.sum(for {_, b} <- expected, do: map_size(b)) == 37
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the MES-214 retirement markings (PM 36080 Q1), not SDK wire behaviour, so no OC check corresponds"
    test "MES-214: a retired mutation reddens its recorded units at bb68d9f's parent and none from that merge on, and keeps reddens",
         %{inputs: inputs} do
      retired =
        for path <- [@d1si, @d1sii, @d1siii],
            {:ok, record} <- [inputs.records[path]],
            m <- record["mutations"],
            is_map(m["retired"]) and m["retired"]["by"] == "MES-214",
            do: {path, m}

      assert length(retired) == 7

      # MES-253: each retired mutation's reddens is pinned to its main-era value,
      # unchanged on main from bb68d9f through 1deee7c, as {n, sha256 of the
      # prose or of the list joined by newlines}. An edit that moved reddens and
      # the recorded_units counts together would otherwise stay green. The hash
      # covers each entry's line number, so a legitimate relining of the cited
      # test files (a G33 --repin or --resolve) needs a re-pin here.
      pinned = %{
        {@d1si, "M9"} => {33, "d65f57df75acc4de4b2399ecb6d8cf4d5c2a6ea948c5ca1f555b2b83370597be"},
        {@d1sii, "M9"} =>
          {14, "38f38e5140c1687e114bcfdfc773432e9c8b7bb6d98e141ce2c18516b90fccff"},
        {@d1sii, "M9h"} =>
          {19, "c63559bcd928b2bbf8acb13e66c4b000de82ef687acdaf107aff583b0885228b"},
        {@d1sii, "M9f"} =>
          {20, "8d6490b25f78b3fbdb10b6879f2d4192d04aaea1a7ada6222b2482b2efe09c0b"},
        {@d1siii, "M9"} =>
          {7, "8a43d0006ec462012cf87b65029f1173b9c45c9209967e416a396f0c497f480b"},
        {@d1siii, "M9h"} =>
          {11, "77cf0853a67cc8ad03667ec444042d7bb734c9ac81f4b78def3b1af3ef7d3860"},
        {@d1siii, "M9f"} =>
          {14, "b89dfd3d2d4e99a83593169b4c836bfe4c44eb79cc18abd61c12024c6b6be15b"}
      }

      got =
        Map.new(retired, fn {path, m} ->
          r = m["reddens"]

          {n, s} =
            if is_list(r),
              do: {length(r), Enum.join(r, "\n")},
              else: {m["measured"]["slice_members_red"], r}

          {{path, m["id"]}, {n, :sha256 |> :crypto.hash(s) |> Base.encode16(case: :lower)}}
        end)

      assert got == pinned

      for {path, m} <- retired do
        r = m["retired"]
        at = "#{path} #{m["id"]}"
        assert r["made_stale_by"] == %{"commit" => "bb68d9f", "ticket" => "MES-161"}, at
        assert r["scope_of_record"] =~ "the record's tree, not main", at
        [parent, merge, tip] = r["measured"]

        assert {parent["commit"], merge["commit"], tip["commit"]} ==
                 {"bd99a39", "bb68d9f", "84c8431"},
               at

        n =
          if is_list(m["reddens"]),
            do: length(m["reddens"]),
            else: m["measured"]["slice_members_red"]

        assert parent["recorded_units_red"] == n and parent["recorded_units"] == n, at
        assert merge["recorded_units_red"] == 0 and merge["recorded_units"] == n, at
        assert tip["recorded_units_red"] == 0 and tip["recorded_units"] == n, at
      end
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the MES-214 re-measurement blocks (PM 36080 Q3), not SDK wire behaviour, so no OC check corresponds"
    test "MES-214: a re-measured mutation counts its own recorded units at 84c8431, every one red when full",
         %{inputs: inputs} do
      remeasured =
        for path <- [@d1si, @d1sii, @d1siii],
            {:ok, record} <- [inputs.records[path]],
            m <- record["mutations"],
            is_map(m["remeasured"]),
            do: {path, m}

      assert length(remeasured) == 25

      for {path, m} <- remeasured do
        r = m["remeasured"]
        at = "#{path} #{m["id"]}"
        assert r["by"] == "MES-214" and r["tree"] == "84c8431", at
        assert r["recorded_units"] == length(m["reddens"]), at

        case r["class"] do
          "full" -> assert r["recorded_units_red"] == r["recorded_units"], at
          "zero" -> assert r["recorded_units_red"] == 0 and m["retired"]["by"] == "MES-188", at
        end

        if Map.has_key?(m, "also_reddens_in_slice") do
          assert r["also_reddens_in_slice_units"] == length(m["also_reddens_in_slice"]), at
          assert r["note"] =~ "outside MES-214's population", at
        end
      end
    end

    # MES-250 (PM 37422; PO 2026-12-20 Q1, Q2, Q4; PM Q3, Q5): the six D1-server
    # rows whose readings rested on the M9 ground or on M18, M19 or M30' are re-read
    # at main (7c9ecd8). Each carries one dated outcome; a confirmed row keeps its
    # stale prose unedited and names it; a moved row names its ruling and its old
    # verdict.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the MES-250 re-read markings (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "MES-250: each of the six re-read rows carries one dated outcome at 7c9ecd8, and the moved rows their ruling and old verdict",
         %{inputs: inputs} do
      expected = %{
        {@d1si, "oc:none/no-oc-scenario/extensions-offer-result-identical"} =>
          {"re-adjudicated", "not_a_conformance_claim", "[PO 2026-12-20 Q1 | PM 37422]"},
        {@d1sii, "oc:none/no-oc-scenario/empty-filter-is-legal"} =>
          {"confirmed", "not_a_conformance_claim", "[PM 37422 Q5]"},
        {@d1sii, "oc:none/no-oc-scenario/listen-request-parses"} =>
          {"re-adjudicated", "genuine_extra_coverage", "[PO 2026-12-20 Q2 | PM 37422]"},
        {@d1siii,
         "oc:none/no-axis-contact/SEP-2575-validate-classifies-earlier-version-unsupported"} =>
          {"confirmed, re-grounded", "not_a_conformance_claim", "[PM 37422 Q3]"},
        {@d1siii, "oc:none/no-oc-scenario/decode-request"} =>
          {"re-adjudicated", "genuine_extra_coverage", "[PO 2026-12-20 Q4 | PM 37422]"},
        {@d1siii, "oc:none/no-oc-scenario/decode-request-string-id"} =>
          {"confirmed", "not_a_conformance_claim", "[PM 37422 Q5]"}
      }

      got =
        for path <- inputs.walk,
            {:ok, rec} <- [inputs.records[path]],
            s <- rec["sections"] || [],
            r <- s["rows"] || [],
            is_map(r["reread_at_main"]),
            into: %{} do
          m = r["reread_at_main"]
          assert {m["date"], m["by"], m["tree"]} == {"2026-12-20", "MES-250", "7c9ecd8"}, r["tag"]
          {{path, r["tag"]}, {m["outcome"], r["disposition"], m["ruling"]}}
        end

      assert got == expected

      rows = fn path ->
        inputs.records[path] |> elem(1) |> Map.fetch!("sections") |> hd() |> Map.fetch!("rows")
      end

      row = fn path, tag -> Enum.find(rows.(path), &(&1["tag"] == tag)) end

      for {{path, tag}, {"re-adjudicated", _, _}} <- expected do
        assert is_binary(row.(path, tag)["reread_at_main"]["was"]), tag
        assert row.(path, tag)["rationale"] =~ elem(expected[{path, tag}], 2), tag
      end

      # Confirmed rows: the stale prose is kept, and named by the marking.
      r4 =
        row.(
          @d1siii,
          "oc:none/no-axis-contact/SEP-2575-validate-classifies-earlier-version-unsupported"
        )

      assert r4["rationale"] =~ "against this SDK's -32022"
      assert r4["counterfactual"]["reading"] =~ "where this SDK answers -32022"
      assert r4["reread_at_main"]["stale_clause"] =~ "against this SDK's -32022"
      assert r4["reread_at_main"]["regrounding"] =~ "[PM 29945 Q1]"

      r6 = row.(@d1siii, "oc:none/no-oc-scenario/decode-request-string-id")
      assert r6["rationale"] =~ "(HTTP 200)"
      assert r6["reread_at_main"]["stale_prose"] =~ "(HTTP 200)"

      r2 = row.(@d1sii, "oc:none/no-oc-scenario/empty-filter-is-legal")
      assert r2["rationale"] =~ ":166"
      assert r2["reread_at_main"]["stale_prose"] =~ ":166"
      assert [%{"mutation" => "M18", "retired_by" => "MES-250"}] = r2["second_readings"]

      # D3+D6's derived copy names the move.
      {:ok, d3d6} =
        inputs.records["docs/conformance/adjudications/adjudication-D3-D6-2026-07-28.json"]

      note = d3d6["asymmetry_bucket_6"]["d1_contradicting_units"]["reread_at_main"]
      assert note["by"] == "MES-250" and note["note"] =~ "one is wrong_against_spec"
    end

    # MES-250 (PM 37422 Q6): the also_reddens_in_slice lists that went stale are
    # retired by marking and pinned unedited; the McpName-vs-params-uri map names
    # each retired mutation's retiring ticket. A pair run at bb68d9f's parent and
    # at bb68d9f sets made_stale_by, or says the cause is not established.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the MES-250 retirement markings (PM 37422 Q6), not SDK wire behaviour, so no OC check corresponds"
    test "MES-250: the stale also_reddens lists are marked and pinned unedited, each with its pair-run cause",
         %{inputs: inputs} do
      mut = fn path, id ->
        {:ok, rec} = inputs.records[path]
        Enum.find(rec["mutations"], &(&1["id"] == id))
      end

      expected = %{
        {@d1sii, "M11"} =>
          {{6, "d44de971630968ab068340cb6081b9638b24eb812695b7720192fd6fce328091"}, [6, 6, 0],
           nil},
        {@d1sii, "M18"} =>
          {{12, "c09210816202b689bb7c4acb9bab8a0a0800eb32d3a483c3ca0e6ac53fc04097"}, [12, 1, 1],
           "bb68d9f"},
        {@d1siii, "M19"} =>
          {{7, "8a43d0006ec462012cf87b65029f1173b9c45c9209967e416a396f0c497f480b"}, [7, 0, 0],
           "bb68d9f"},
        {@d1siii, "M30'"} =>
          {{2, "462ec989ebc699b7f888e3b84f23a943e81c5920a392957018768ab872adb0ec"}, [2, 0, 0],
           "bb68d9f"}
      }

      marked =
        for path <- [@d1si, @d1sii, @d1siii],
            {:ok, rec} <- [inputs.records[path]],
            m <- rec["mutations"],
            is_map(m["also_reddens_retired"]),
            do: {path, m["id"]}

      assert Enum.sort(marked) == Enum.sort(Map.keys(expected))

      for {{path, id}, {pin, reds, stale_by}} <- expected do
        m = mut.(path, id)
        l = m["also_reddens_in_slice"]

        assert {length(l),
                :sha256 |> :crypto.hash(Enum.join(l, "\n")) |> Base.encode16(case: :lower)} == pin,
               id

        a = m["also_reddens_retired"]
        assert {a["date"], a["by"], a["tree"]} == {"2026-12-20", "MES-250", "7c9ecd8"}, id
        assert Enum.map(a["measured"], & &1["commit"]) == ~w(bd99a39 bb68d9f 7c9ecd8), id
        assert Enum.map(a["measured"], & &1["units_red"]) == reds, id
        assert Enum.all?(a["measured"], &(&1["units"] == length(l))), id
        assert length(a["units_red_at_tree"]) == List.last(reds), id
        assert Enum.all?(a["units_red_at_tree"], &(&1 in l)), id

        case stale_by do
          nil ->
            assert a["cause"] == "cause not established" and not Map.has_key?(a, "made_stale_by"),
                   id

          c ->
            assert a["made_stale_by"] == %{"commit" => c, "ticket" => "MES-161"}, id
        end
      end

      # MES-258: one entry of M11's list keeps the line MES-161 left un-relined.
      # The marking names it by index; that entry and the note's line are pinned.
      assert for(
               {path, id} <- marked,
               u = mut.(path, id)["also_reddens_retired"]["unrelined_entry"],
               do: {path, id, u["entry_index"], u["by"]}
             ) == [{@d1sii, "M11", 4, "MES-250"}]

      m11 = mut.(@d1sii, "M11")
      assert Enum.at(m11["also_reddens_in_slice"], 4) == "subscriptions_stream_test.exs:835"
      assert m11["also_reddens_retired"]["unrelined_entry"]["note"] =~ "left this one, line 835,"

      assert mut.(@d1sii, "M18")["reading_collapsed"]["ruling"] == "[PO 2026-12-20 Q2 | PM 37422]"
      assert mut.(@d1siii, "M30'")["used_by_at_main"]["note"] =~ "decode-request-string-id) only"

      {:ok, rec} = inputs.records[@d1sii]

      [r] =
        Enum.filter(
          hd(rec["sections"])["rows"],
          &(&1["tag"] == "oc:none/no-oc-server-check/McpName-vs-params-uri")
        )

      cf = r["counterfactual"]

      assert Map.keys(cf["firing_lines_retired"]["retired"]) ==
               Map.keys(cf["firing_lines_by_mutation"])

      assert cf["firing_lines_retired"]["retired"] ==
               %{"M9" => "MES-214", "M9h" => "MES-214", "M9f" => "MES-214", "M10" => "MES-188"}

      for {id, by} <- cf["firing_lines_retired"]["retired"] do
        mm = mut.(@d1sii, id)
        assert mm["retired"]["by"] == by, id
      end
    end

    # MES-250: ME1 (server-i) and M31 (server-iii) are measured at 7c9ecd8; each
    # edit applies exactly once, reddens an assert in its row's window, and
    # states why the alternative is (ME1) or is not (M31) conforming.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the MES-250 mutation records (PM 37422 Q1, Q4), not SDK wire behaviour, so no OC check corresponds"
    test "MES-250: ME1 and M31 apply once at the tree and redden an assert of the row each serves",
         %{inputs: inputs} do
      for {path, id, tag, key} <- [
            {@d1si, "ME1", "oc:none/no-oc-scenario/extensions-offer-result-identical",
             "conforming"},
            {@d1siii, "M31", "oc:none/no-oc-scenario/decode-request", "not_conforming"}
          ] do
        {:ok, rec} = inputs.records[path]
        [m] = Enum.filter(rec["mutations"], &(&1["id"] == id))
        assert m["added_by"] == "MES-250" and m["tree"] == "7c9ecd8", id
        assert m[key] =~ ~r/\.mdx:\d+/, id
        assert m["used_by"] =~ tag, id

        for %{"file" => f, "old" => old, "new" => new} <- m["edits"] do
          {:ok, src} = inputs.source_fun.(f)
          assert old != new and length(String.split(src, old)) == 2, "#{id}: #{f}"
        end

        [r] = Enum.filter(hd(rec["sections"])["rows"], &(&1["tag"] == tag))
        %{"file" => f, "lines" => [from, to]} = r["et_test"]
        {:ok, src} = inputs.source_fun.(f)

        for l <- m["reddens"] do
          [base, n] = String.split(l, ":")
          n = String.to_integer(n)
          assert base == Path.basename(f) and n in from..to, "#{id} #{l}"
          assert src |> String.split("\n") |> Enum.at(n - 1) =~ ~r/\bassert\b/, "#{id} #{l}"
        end
      end
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the MES-214 reconstruction labels (PM 36080 Q4), not SDK wire behaviour, so no OC check corresponds"
    test "MES-214: each reconstructed D1-server-i edit applies exactly once and is labelled as testing the recorded change",
         %{inputs: inputs} do
      {:ok, record} = inputs.records[@d1si]
      ms = record["mutations"]

      # MES-141 recorded no edits for M1-M8; none is invented under that key.
      # ME1 is MES-250's own measured mutation, with its exact edit.
      assert for(m <- ms, Map.has_key?(m, "edits"), do: m["id"]) == ["ME1"]

      assert for(m <- ms, Map.has_key?(m, "edits_reconstructed"), do: m["id"]) ==
               ~w(M1 M6 M7)

      assert for(m <- ms, Map.has_key?(m, "unverifiable"), do: m["id"]) ==
               ~w(M2 M3 M4 M5 M8)

      for m <- ms, Map.has_key?(m, "edits_reconstructed") do
        assert m["reconstructed_by"] == "MES-214", m["id"]
        assert m["reconstruction_note"] =~ "not the original edit", m["id"]

        for %{"file" => f, "old" => old, "new" => new} <- m["edits_reconstructed"] do
          assert old != new and String.contains?(m["lib"], f), m["id"]
          {:ok, src} = inputs.source_fun.(f)
          assert length(String.split(src, old)) == 2, "#{m["id"]}: #{f}"
        end
      end

      for m <- ms, Map.has_key?(m, "unverifiable") do
        assert m["unverifiable"]["why"] =~ "more than one reasonable edit", m["id"]
        refute Map.has_key?(m, "edits_reconstructed"), m["id"]
      end
    end
  end

  # --- the bucket-1 view, whole (MES-143, the closing slice; PM 30012 item 3) --
  #
  # Re-derived from the records the walk finds (MES-135: no hand-held record
  # list), never summed from close-outs. The six D1 records' bucket-1 sections
  # together adjudicate the view's 195 rows; D1-nd+CU's claim-unmatched section
  # the 9 claims.

  # The route's owner by route (the A3 and A2 tickets every D1 record names).
  @whole_route_owner %{"A3" => "MES-152", "A2" => "MES-153"}

  # The PM's routing comments, by the adjudicating record's ticket and the
  # route owner: the catalogue every routed row's owner_record must name.
  @bucket1_routing_comments %{
    {"MES-138", "MES-153"} => ["29700", "29716"],
    {"MES-139", "MES-152"} => ["29747"],
    {"MES-139", "MES-153"} => ["29748"],
    {"MES-140", "MES-152"} => ["29774"],
    {"MES-140", "MES-153"} => ["29775", "29798"],
    {"MES-141", "MES-152"} => ["29887"],
    {"MES-141", "MES-153"} => ["29888"],
    {"MES-142", "MES-152"} => ["29954"],
    {"MES-142", "MES-153"} => ["29973"],
    {"MES-143", "MES-152"} => ["30010"],
    {"MES-143", "MES-153"} => ["30011", "30027"]
  }

  # The wrong_against_spec rows, for the PM's register.
  @bucket1_wrong [
    {"MES-139", "oc:none/no-oc-scenario/client-sends-cancelled-notification"},
    {"MES-140", "oc:none/no-oc-scenario/CG1-methodless-carries-no-routing-headers"},
    {"MES-141", "oc:none/no-oc-scenario/extensions-offer-result-identical"}
  ]

  # MES-154 re-verdicts these 4 (PM 29984, Q4 of 29990): counted under their
  # CURRENT verdicts, and held here by view and tag so a move is seen.
  @mes154_pending_reverdict [
    {"bucket-1", "oc:none/no-oc-fixture-case/routing-header-decoded-before-comparison",
     "genuine_extra_coverage"},
    {"claim-unmatched", "oc:none/no-oc-scenario/MES-115-retry-identity-re-resolved",
     "not_a_conformance_claim"},
    {"claim-unmatched",
     "oc:none/no-oc-server-check/SEP-2106-server-never-dereferences-a-network-ref",
     "genuine_extra_coverage"},
    {"claim-unmatched", "oc:none/no-oc-scenario/MES-117-default-caching-policy-values",
     "not_a_conformance_claim"}
  ]

  # {ticket, closure, row} for every row of every section on `view`, walking
  # the directory in its order and each section in record order.
  defp whole_view_rows(inputs, view) do
    for path <- inputs.walk,
        {:ok, rec} <- [inputs.records[path]],
        s <- rec["sections"],
        s["view"] == view,
        r <- s["rows"],
        do: {rec["ticket"], s["closure"], r}
  end

  defp whole_view_counts(rows),
    do: Enum.frequencies_by(rows, fn {_, _, r} -> r["disposition"] end)

  describe "the bucket-1 view, whole (MES-143)" do
    test "the bucket-1 sections found by the walk EQUAL the view's 195 keys, both ways, and the claim-unmatched sections its 9",
         %{inputs: inputs} do
      for {view, n, tickets} <- [
            {@v1, 195, ~w(MES-138 MES-139 MES-140 MES-141 MES-142 MES-143)},
            {@vcu, 9, ~w(MES-138)}
          ] do
        rows = whole_view_rows(inputs, view)
        keys = Enum.map(rows, fn {_, _, r} -> A.key(r) end)
        {:ok, v} = inputs.views[view]
        view_keys = Enum.map(v["rows"], &A.key/1)

        assert length(view_keys) == n and length(Enum.uniq(view_keys)) == n
        # No key adjudicated twice, none missing, none extra.
        assert length(keys) == n and length(Enum.uniq(keys)) == n
        assert MapSet.new(keys) == MapSet.new(view_keys)
        assert rows |> Enum.map(&elem(&1, 0)) |> Enum.uniq() |> Enum.sort() == tickets
      end

      # Exactly one closed section on bucket-1, and it is this ticket's.
      closed = for {t, "closed", _} <- whole_view_rows(inputs, @v1), uniq: true, do: t
      assert closed == ["MES-143"]
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "per-verdict counts: 55 / 86 / 52 / 2 over the 195, and 3 / 6 over the 9 claims, per record",
         %{inputs: inputs} do
      rows = whole_view_rows(inputs, @v1)

      assert whole_view_counts(rows) == %{
               "genuine_extra_coverage" => 55,
               "redundant" => 86,
               "not_a_conformance_claim" => 52,
               "wrong_against_spec" => 2
             }

      per_record =
        rows
        |> Enum.group_by(&elem(&1, 0))
        |> Map.new(fn {t, rs} -> {t, whole_view_counts(rs)} end)

      g = "genuine_extra_coverage"
      rd = "redundant"
      nc = "not_a_conformance_claim"
      w = "wrong_against_spec"

      assert per_record == %{
               "MES-138" => %{g => 17, nc => 4},
               "MES-139" => %{g => 9, rd => 12, nc => 13, w => 1},
               "MES-140" => %{g => 21, rd => 3, nc => 11, w => 1},
               "MES-141" => %{g => 2, rd => 35, nc => 2},
               "MES-142" => %{g => 1, rd => 22, nc => 14},
               "MES-143" => %{g => 5, rd => 14, nc => 8}
             }

      assert whole_view_counts(whole_view_rows(inputs, @vcu)) == %{g => 3, nc => 6}
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "every routed row's route and owner follow its disposition, and no other row is routed",
         %{inputs: inputs} do
      rows = whole_view_rows(inputs, @v1) ++ whole_view_rows(inputs, @vcu)

      for {t, _, r} <- rows do
        case A.routes()[r["disposition"]] do
          nil ->
            refute Map.has_key?(r, "routed_to"), "#{t} #{r["tag"]}"

          route ->
            assert Map.take(r["routed_to"], ~w(to owner)) ==
                     %{"to" => route, "owner" => @whole_route_owner[route]},
                   "#{t} #{r["tag"]}"
        end
      end

      routed = for {_, _, %{"routed_to" => rt}} <- rows, do: rt["to"]
      assert Enum.frequencies(routed) == %{"A3" => 86, "A2" => 58}
    end

    # How an owner_record cites an item (MES-258, PM 39291): a comment that
    # routes rows of more than one record numbers its items per record, so cite
    # it as RECORD/n ("comment 37441, item MES-142/3"); cite any other as n
    # ("comment 30011, item 3"). `shared` below derives which is which from the
    # catalogue, so a new shared comment needs the qualified form at once.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "every owner_record names a comment from the pinned catalogue, which is used both ways, items 1..n in record order",
         %{inputs: inputs} do
      rows = whole_view_rows(inputs, @v1) ++ whole_view_rows(inputs, @vcu)

      # MES-250 (PM 37422): MES-153 comment 37441 routes MES-141's re-adjudicated
      # row and supersedes 29973 (MES-142) and 30027 (MES-143) in full.
      catalogue =
        Map.merge(@bucket1_routing_comments, %{
          {"MES-141", "MES-153"} => ["29888", "37441"],
          {"MES-142", "MES-153"} => ["37441"],
          {"MES-143", "MES-153"} => ["30011", "37441"]
        })

      shared =
        for {c, n} <- catalogue |> Map.values() |> List.flatten() |> Enum.frequencies(),
            n > 1,
            do: c

      assert shared == ["37441"]

      cited =
        for {t, _, %{"routed_to" => rt} = r} <- rows do
          [_, owner, comment, record, item] =
            Regex.run(
              ~r/\A(MES-\d+) comment (\d+), item (?:(MES-\d+)\/)?(\d+)\z/,
              rt["owner_record"]
            ) || flunk("#{t} #{r["tag"]}: #{inspect(rt["owner_record"])}")

          assert record == if(comment in shared, do: t, else: ""), "#{t} #{r["tag"]}"

          assert owner == rt["owner"], "#{t} #{r["tag"]}"
          assert comment in Map.get(catalogue, {t, owner}, []), "#{t} #{r["tag"]}"
          {{t, owner, comment}, String.to_integer(item)}
        end

      by_comment = Enum.group_by(cited, &elem(&1, 0), &elem(&1, 1))

      for {c, items} <- by_comment,
          do: assert(items == Enum.to_list(1..length(items)), inspect(c))

      used = by_comment |> Map.keys() |> Enum.group_by(&{elem(&1, 0), elem(&1, 1)}, &elem(&1, 2))
      assert Map.new(used, fn {k, cs} -> {k, Enum.sort(cs)} end) == catalogue
      assert length(cited) == 144

      # So no two rows share an owner_record.
      strings = for {_, _, %{"routed_to" => rt}} <- rows, do: rt["owner_record"]
      assert Enum.uniq(strings) == strings
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "the wrong_against_spec rows are the two for the register; MES-141's left it at MES-250",
         %{inputs: inputs} do
      rows = whole_view_rows(inputs, @v1) ++ whole_view_rows(inputs, @vcu)
      moved = {"MES-141", "oc:none/no-oc-scenario/extensions-offer-result-identical"}
      assert moved in @bucket1_wrong

      assert for({t, _, %{"disposition" => "wrong_against_spec"} = r} <- rows, do: {t, r["tag"]}) ==
               @bucket1_wrong -- [moved]
    end

    test "MES-154's 4 rows are held by key, under their current verdicts, as pending re-verdict",
         %{inputs: inputs} do
      held =
        for {short, view} <- [{"bucket-1", @v1}, {"claim-unmatched", @vcu}],
            {"MES-138", _, r} <- whole_view_rows(inputs, view),
            {^short, tag, _} <- @mes154_pending_reverdict,
            r["tag"] == tag,
            do: {short, tag, r["disposition"]}

      assert Enum.sort(held) == Enum.sort(@mes154_pending_reverdict)
    end
  end

  # --- every D1 record in the directory (MES-139; authored 29729, ratified 29731) --
  #
  # MES-138's both-ways unit, generalised: it runs over every record the walk
  # derives from the directory (MES-135: never a hand-held list) and every row
  # in a section bound to a D1 view, so a future D1 record is held without an
  # edit here. G32 holds the reading's SHAPE (counterfactual_missing); this
  # holds it too, as a belt, and holds what G32 does not: the reading agrees
  # with the disposition (29731, Q2), and a firing reading's line lies inside
  # the row's own et_test window (29731, Q3).

  # Pinned here, independently of the guard's module attributes.
  @fires_cite ~r/\b([\w-]+_test\.exs):(\d+)\b/
  @none_can ~r/\ANone can: .*(\.mdx|\.ts|§)/u

  # The lines of every `setup do ... end` block (two-space describe, four-space
  # setup) inside the describe that encloses `line` of `file`; [] at top level.
  defp describe_setup_lines(inputs, file, line) do
    {:ok, src} = inputs.source_fun.(file)
    lines = src |> String.split("\n") |> Enum.with_index(1)
    above = lines |> Enum.take(line) |> Enum.reverse()

    case Enum.find(above, &(elem(&1, 0) =~ ~r/^  describe "/)) do
      nil -> []
      {_, d} -> setup_lines(lines, d, closing_line(lines, d, "  end"))
    end
  end

  defp setup_lines(lines, d, d_end) do
    for {l, j} <- lines,
        j > d and j < d_end and l =~ ~r/^    setup( .*)? do$/,
        k <- j..closing_line(lines, j, "    end"),
        do: k
  end

  # The first line after `from` that is exactly `closing`.
  defp closing_line(lines, from, closing) do
    Enum.find_value(lines, fn {l, j} -> (j > from and String.trim_trailing(l) == closing) && j end)
  end

  defp d1_records(inputs) do
    for path <- inputs.walk,
        {:ok, rec} = inputs.records[path],
        sections = Enum.filter(rec["sections"], &(&1["view"] in A.d1_views())),
        sections != [],
        do: {path, rec, sections}
  end

  # MES-144 (D3+D6): buckets 3 and 6, CLOSED over empty views. Every list the
  # record carries is recomputed here from its inputs, over the whole
  # population, and held EQUAL to the record's, both ways, with a planted
  # limb each way (MES-129 rule 1). The live criterion (a run of the ET-CC
  # members) cannot run inside gate 5, which would run itself; it is
  # `conformance/controls/bucket_3_6_controls.exs` [authored 30054 | ratified
  # 30055, Q3]. What is held here is that the record's per-member statuses,
  # red members and red cells are consistent with each other and with the
  # crosswalk.
  @d3d6 "docs/conformance/adjudications/adjudication-D3-D6-2026-07-28.json"
  @v3 "docs/conformance/buckets/bucket-3-2026-07-28.json"
  @v6 "docs/conformance/buckets/bucket-6-2026-07-28.json"
  @crosswalk "docs/conformance/crosswalk-2026-07-28.json"
  @edges_files ~w(conformance/data/crosswalk-edges.json conformance/data/crosswalk-edges-client.json
                  conformance/data/crosswalk-edges-server.json)
  # Spelled in two halves so this file is not a hit of the search it pins.
  @live_tag "requires_live" <> "_harness"

  defp d3d6(inputs) do
    {:ok, record} = inputs.records[@d3d6]
    record
  end

  # :ok, or {:error, {measured-only, recorded-only}}. Lengths are compared too,
  # so a duplicate on one side is not absorbed by the set.
  defp both_ways(measured, recorded) do
    {m, r} = {MapSet.new(measured), MapSet.new(recorded)}

    if m == r and length(measured) == length(recorded),
      do: :ok,
      else: {:error, {MapSet.difference(m, r), MapSet.difference(r, m)}}
  end

  defp oc_token([leg, scenario, id, name, _description, disc]),
    do: "oc:#{leg}/#{scenario}/#{id}/#{name}" <> if(disc in [nil, ""], do: "", else: "#" <> disc)

  defp cell_key(c), do: [c["member"]["register_key"], c["claim"], c["tag"]]

  # The cells whose member did not pass, given a member => status map. A member
  # the map does not carry is not passed: absence is not a pass.
  defp red_cells(cells, statuses),
    do: for(c <- cells, statuses[c["member"]["register_key"]] != "passed", do: cell_key(c))

  defp in_scope_checks, do: for(s <- json(@in_scope)["scenarios"], c <- s["checks"], do: c)

  describe "the D3+D6 record (MES-144)" do
    test "two closed sections with no rows, each echoing its view, each view empty",
         %{inputs: inputs} do
      record = d3d6(inputs)
      assert record["ticket"] == "MES-144"

      assert for(s <- record["sections"], do: {s["view"], s["closure"], s["rows"]}) ==
               [{@v3, "closed", []}, {@v6, "closed", []}]

      for {s, q} <- Enum.zip(record["sections"], ~w(bucket_3 bucket_6)) do
        {:ok, v} = inputs.views[s["view"]]
        assert {v["rows"], v["count"]} == {[], 0}
        assert s["emptiness"] == A.emptiness(v)
        assert record["question"][q]["result"] == v["count"]
        assert record["question"][q]["answer"]["file"] == s["view"]
        assert record["question"][q]["asked"]["file"] == s["view"]
      end
    end

    test "the 19: the criterion over all 175 in-scope checks EQUALS the record's list" do
      a = d3d6(A.load())["asymmetry_bucket_6"]
      checks = in_scope_checks()
      assert length(checks) == 175
      failing = for c <- checks, c["status"] == "FAILURE", do: c
      measured = Enum.map(failing, &oc_token(&1["key"]))

      assert both_ways(measured, a["failure_checks"]) == :ok
      assert length(measured) == 19
      assert a["by_leg"] == %{"server" => 19, "client" => 0}
      assert a["by_scenario"] == Enum.frequencies_by(failing, &Enum.at(&1["key"], 1))

      # Planted limbs: one recorded check dropped, one ghost added.
      [x | rest] = a["failure_checks"]
      assert both_ways(measured, rest) == {:error, {MapSet.new([x]), MapSet.new()}}
      ghost = "oc:server/no-such/no-such/NoSuch"

      assert both_ways(measured, [ghost | a["failure_checks"]]) ==
               {:error, {MapSet.new(), MapSet.new([ghost])}}
    end

    test "the 19 partition by edge: 5 checks with 11 edges (4a 5, 4b 6), 14 without, all in bucket 2a" do
      a = d3d6(A.load())["asymmetry_bucket_6"]
      cells = json(@crosswalk)["cells"]
      by_tag = Enum.group_by(cells, & &1["tag"])

      measured =
        for t <- a["failure_checks"], Map.has_key?(by_tag, t) do
          %{
            "tag" => t,
            "edges" =>
              for(
                c <- by_tag[t],
                do: %{
                  "member" => c["member"]["register_key"],
                  "claim" => c["claim"],
                  "bucket" => c["bucket"],
                  "et" => c["verdicts"]["et"]
                }
              )
          }
        end

      without = for t <- a["failure_checks"], not Map.has_key?(by_tag, t), do: t

      assert measured == a["with_an_et_edge"]
      assert without == a["without_an_edge_in_bucket_2a"]
      assert {length(measured), length(without)} == {5, 14}
      edges = for w <- measured, e <- w["edges"], do: e
      assert Enum.frequencies_by(edges, & &1["bucket"]) == %{"4a" => 5, "4b" => 6}
      assert Enum.reject(edges, &(&1["et"] == "green")) == a["et_red_counterparts"]
      assert a["et_red_counterparts"] == []

      # Every edge onto a red OC check is one of the 11: the partition's other
      # side, measured over all 163 cells.
      red_oc = for c <- cells, c["verdicts"]["oc"] == "red", do: c["tag"]
      assert both_ways(Enum.uniq(red_oc), Enum.map(measured, & &1["tag"])) == :ok
      assert length(red_oc) == 11

      b2a = MapSet.new(json(@v2a)["rows"], & &1["tag"])
      assert Enum.all?(without, &(&1 in b2a))
      # Planted: a with-edge check is not in bucket 2a, so the test can fail.
      refute hd(measured)["tag"] in b2a
    end

    test "the stored et verdict: red over all 163 cells EQUALS the record's (none); the edges files sum to the cells" do
      m = d3d6(A.load())["mechanism"]
      cells = json(@crosswalk)["cells"]
      assert length(cells) == 163
      stored_red = for c <- cells, c["verdicts"]["et"] != "green", do: cell_key(c)
      assert both_ways(stored_red, m["stored_et_verdict"]["stored_red_cells"]) == :ok
      assert stored_red == []

      by_file =
        Map.new(@edges_files, fn f ->
          es = json(f)["edges"]

          {f,
           %{
             "edges" => length(es),
             "by_et_verdict" => Enum.frequencies_by(es, & &1["et_verdict"])
           }}
        end)

      assert m["stored_et_verdict"]["edges_by_file"] == by_file
      assert by_file |> Map.values() |> Enum.map(& &1["edges"]) |> Enum.sum() == length(cells)

      # Planted: one cell's stored verdict red is seen.
      [c | rest] = cells
      flipped = [put_in(c, ["verdicts", "et"], "red") | rest]
      red = for x <- flipped, x["verdicts"]["et"] != "green", do: cell_key(x)
      assert both_ways(red, []) == {:error, {MapSet.new([cell_key(c)]), MapSet.new()}}
    end

    @tag oc: :none
    @tag oc_reason:
           "instrument unit (conformance artefact check, pinned ET-CC register, MES-231); no OC counterpart"
    test "the run as recorded: 281 statuses over EXACTLY the register's ET-CC members; red members and red cells follow from them" do
      m = d3d6(A.load())["mechanism"]
      run = m["criterion_run"]

      # Pinned (MES-231): the D3+D6 run selected the 281-member register.
      # Removed, or made permanent, by MES-244.
      etcc =
        for r <- MCP.Conformance.PinnedRegister.decode!()["rows"],
            r["label"] == "ET-CC",
            do: r["key"]

      statuses = Map.new(run["statuses"], &{&1["member"], &1["status"]})

      assert both_ways(Enum.map(run["statuses"], & &1["member"]), etcc) == :ok
      assert {run["selected"], run["expected_from_register"]} == {281, 281}
      assert run["by_status"] == Enum.frequencies(Map.values(statuses))

      assert run["red_members"] ==
               for(s <- run["statuses"], s["status"] != "passed", do: s["member"])

      assert run["red_members"] == []

      cells = json(@crosswalk)["cells"]
      j = m["joined_to_the_crosswalk"]
      members = cells |> Enum.map(& &1["member"]["register_key"]) |> Enum.uniq()
      assert {j["cells"], j["distinct_members"]} == {length(cells), length(members)}
      assert j["members_outside_etcc"] == Enum.reject(members, &Map.has_key?(statuses, &1))
      assert j["red_cells"] == red_cells(cells, statuses)
      assert j["red_cells"] == []

      # Planted: an edged member failed puts its cells in; an edgeless one does
      # not, though it is a red member. The two sets are different claims.
      edged = hd(members)
      edgeless = Enum.find(etcc, &(&1 not in members))
      assert red_cells(cells, %{statuses | edged => "failed"}) != []
      assert red_cells(cells, %{statuses | edgeless => "failed"}) == []
      # And a member the run did not carry is not a pass.
      assert red_cells(cells, Map.delete(statuses, edged)) != []
    end

    @tag oc: :none
    @tag oc_reason:
           "instrument unit (conformance artefact check, pinned ET-CC register, MES-231); no OC counterpart"
    test "the excluded tests: the search over test/ EQUALS the record's hits; no tagged test is a register row" do
      e = d3d6(A.load())["excluded_tests"]

      hits =
        for f <- Path.wildcard("test/**/*", match_dot: true),
            File.regular?(f),
            {line, n} <- f |> File.read!() |> String.split("\n") |> Enum.with_index(1),
            String.contains?(line, @live_tag),
            do: {"#{f}:#{n}", String.trim(line)}

      assert both_ways(Enum.map(hits, &elem(&1, 0)), Enum.map(e["search"]["hits"], & &1["at"])) ==
               :ok

      tagged = for {at, "@tag :" <> tag} <- hits, tag == @live_tag, do: at
      assert length(tagged) == 3

      assert both_ways(tagged, Enum.map(e["tagged"], &"#{&1["file"]}:#{hd(&1["lines"])}")) ==
               :ok

      # Pinned (MES-231): the D3+D6 record counted the 579-row register.
      # Removed, or made permanent, by MES-244.
      rows = MCP.Conformance.PinnedRegister.decode!()["rows"]
      assert e["register_rows"] == length(rows)

      assert e["register_rows_under_test_conformance"] ==
               Enum.count(rows, &String.starts_with?(&1["file"], "test/conformance/"))

      assert e["register_rows_under_test_conformance"] == 0
      assert e["counts_as_red_here"] == false
      # Planted: a register row at a tagged test's file would be counted.
      assert Enum.count(
               [%{"file" => "test/conformance/classification_test.exs"} | rows],
               &String.starts_with?(&1["file"], "test/conformance/")
             ) == 1
    end

    test "the D1 M9 union: derived from every record in the directory that measured M9 on bucket 1" do
      d = d3d6(A.load())["asymmetry_bucket_6"]["d1_contradicting_units"]

      derived =
        for path <- Path.wildcard("docs/conformance/adjudications/*.json") |> Enum.sort(),
            rec = json(path),
            m9 = Enum.find(rec["mutations"] || [], &(&1["id"] == "M9")),
            is_map(m9["measured"]),
            s <- Enum.filter(rec["sections"], &(&1["view"] == @v1)) do
          not_red = m9["measured"]["slice_members_not_red"]
          ms = Map.new(rec["mutations"], &{&1["id"], &1})

          %{
            "record" => path,
            "ticket" => rec["ticket"],
            "slice_members" => length(s["rows"]),
            "M9_reddened" => for(r <- s["rows"], r["tag"] not in not_red, do: r["tag"])
          }
          |> Map.merge(
            for id <- ~w(M9h M9f),
                Map.has_key?(ms, id),
                into: %{},
                do: {id <> "_slice_members_red", ms[id]["measured"]["slice_members_red"]}
          )
        end

      assert derived == d["per_record"]
      assert Enum.map(derived, & &1["ticket"]) == ~w(MES-141 MES-142 MES-143)

      for r <- derived do
        m9 = Enum.find(json(r["record"])["mutations"], &(&1["id"] == "M9"))["measured"]
        assert length(r["M9_reddened"]) == m9["slice_members_red"]
      end

      union = derived |> Enum.flat_map(& &1["M9_reddened"]) |> Enum.uniq() |> Enum.sort()
      assert union == d["M9_union"]
      assert length(union) == 54
    end

    # CR 30063 B1 / PM 30067: the MES-152 landing is stated BY SHAPE, and the
    # table is held to A3 §3's own function, not to a copy of it.
    test "the MES-152 landing by shape EQUALS MatchKey.bucket/1 over every (oc, shape)" do
      entry = d3d6(A.load())["fill_conditions"]["what_moves_rows_when_remediation_lands"] |> hd()
      assert entry["ticket"] == "MES-152"

      render = fn
        {:ok, b, _} -> b
        {:escalate, reason} -> "escalated (#{reason})"
      end

      measured =
        for oc <- [:red, :green], shape <- [:contradicting, :partial, :full] do
          %{
            "oc" => Atom.to_string(oc),
            "shape" => Atom.to_string(shape),
            "lands" =>
              render.(
                MCP.Conformance.MatchKey.bucket(%{verdicts: %{oc: oc, et: :green}, shape: shape})
              )
          }
        end

      assert both_ways(measured, entry["landing_by_shape"]) == :ok
      # The sentence that B1 falsified is not restated as present tense.
      refute entry["moves"] =~ ~r/^An edge onto a red check/

      # Planted limb: the falsified reading (full agreement onto red lands 4a).
      wrong =
        Enum.map(entry["landing_by_shape"], fn
          %{"oc" => "red", "shape" => "full"} = r -> %{r | "lands" => "4a"}
          r -> r
        end)

      assert {:error, {_, only_recorded}} = both_ways(measured, wrong)

      assert MapSet.to_list(only_recorded) == [
               %{"oc" => "red", "shape" => "full", "lands" => "4a"}
             ]
    end

    test "the MES-152 classification: derived over every record in the directory EQUALS the record's, both ways" do
      c =
        d3d6(A.load())["fill_conditions"]["what_moves_rows_when_remediation_lands"]
        |> hd()
        |> Map.fetch!("classification")

      status =
        for c <- in_scope_checks(), into: %{}, do: {oc_token(c["key"]), c["status"]}

      lands = fn
        "FAILURE", "contradicts" -> "4a"
        "FAILURE", "agrees" -> "4b if partial; escalated (divergent_despite_agreement) if full"
        "SUCCESS", "contradicts" -> "escalated (inconsistent_verdict_pair)"
        "SUCCESS", v when v in ["agrees", nil] -> "5"
      end

      item = fn path, row, oc ->
        s = Map.fetch!(status, oc["token"])

        %{
          "record" => path,
          "member" => row["member"],
          "token" => oc["token"],
          "verdict" => oc["verdict"],
          "check_status" => s,
          "lands" => lands.(s, oc["verdict"])
        }
      end

      routed =
        for path <- Path.wildcard("docs/conformance/adjudications/*.json") |> Enum.sort(),
            s <- json(path)["sections"],
            row <- s["rows"],
            match?(%{"owner" => "MES-152"}, row["routed_to"]),
            do: {path, row}

      primary = for {p, r} <- routed, do: item.(p, r, r["oc_counterpart"])
      also = for {p, r} <- routed, a <- r["oc_counterpart"]["also"] || [], do: item.(p, r, a)

      assert both_ways(primary, c["primary"]) == :ok
      assert both_ways(also, c["also"]) == :ok
      assert primary == c["primary"] and also == c["also"]

      tally = fn xs ->
        xs
        |> Enum.frequencies_by(&{&1["verdict"] || "none", &1["check_status"]})
        |> Enum.sort()
        |> Enum.map(fn {{v, s}, n} -> %{"verdict" => v, "check_status" => s, "count" => n} end)
      end

      assert c["primary_by_record"] == Enum.frequencies_by(primary, & &1["record"])
      assert c["primary_by_verdict_and_status"] == tally.(primary)
      assert c["also_by_verdict_and_status"] == tally.(also)

      red? = &(&1["check_status"] == "FAILURE")

      agree_red = fn xs ->
        for x <- xs, red?.(x), x["verdict"] == "agrees", do: Map.take(x, ~w(record member token))
      end

      assert c["primary_agreeing_with_a_red_check"] == agree_red.(primary)
      assert c["also_agreeing_with_a_red_check"] == agree_red.(also)

      assert c["primary_contradicting_a_red_check_by_check"] ==
               for(x <- primary, red?.(x), x["verdict"] == "contradicts", do: x["token"])
               |> Enum.frequencies_by(
                 &(&1
                   |> String.split("/")
                   |> List.last()
                   |> String.split("#")
                   |> hd())
               )

      # The figures the correction round names, measured (PM 30067, B1).
      assert length(primary) == 86

      assert c["primary_contradicting_a_red_check_by_check"] ==
               %{"HttpServerMetaInvalid400" => 5, "RequestMetaInvalid" => 61}

      assert Enum.count(primary, &(&1["check_status"] == "SUCCESS")) == 19

      assert [%{"member" => "MCP.Server.SubscriptionsDispatchTest/test T-1 wire shapes" <> _}] =
               c["primary_agreeing_with_a_red_check"]

      # No routed counterpart, primary or secondary, is onto a check that is
      # neither FAILURE nor SUCCESS, and none lands in 3 or 6.
      assert Enum.all?(primary ++ also, &(&1["check_status"] in ["FAILURE", "SUCCESS"]))
      refute Enum.any?(primary ++ also, &(&1["lands"] in ["3", "6"]))

      # ...because every routed member passed in the recorded run (the premise
      # of "nothing lands in 3 or 6"), and no client row without a verdict
      # says "contradict" (the premise of classing it as not contradicting).
      passed =
        for s <- d3d6(A.load())["mechanism"]["criterion_run"]["statuses"],
            into: %{},
            do: {s["member"], s["status"]}

      assert (primary ++ also) |> Enum.map(&passed[&1["member"]]) |> Enum.uniq() == ["passed"]

      for {_, r} <- routed, r["oc_counterpart"]["verdict"] == nil do
        refute String.downcase(Jason.encode!([r["oc_counterpart"], r["rationale"]])) =~
                 "contradict",
               r["member"]
      end

      # Planted limbs: an item dropped, and one verdict flipped (so its landing moves).
      [x | rest] = c["primary"]
      assert both_ways(primary, rest) == {:error, {MapSet.new([x]), MapSet.new()}}
      [a | _] = agree_red_items = for y <- c["primary"], red?.(y), y["verdict"] == "agrees", do: y
      assert length(agree_red_items) == 1
      flipped = %{a | "verdict" => "contradicts", "lands" => "4a"}

      assert both_ways(primary, [flipped | c["primary"] -- [a]]) ==
               {:error, {MapSet.new([a]), MapSet.new([flipped])}}
    end

    # PM 30067, N3: the negative under the stub's literal predicate, measured.
    test "the census negative: scored FAILURE per leg, and every client one is out_of_scope_adr_003" do
      n = d3d6(A.load())["asymmetry_bucket_6"]["census_negative"]

      for {leg, at} <- n["census_scored_failure"] do
        census = json(at["file"])
        assert at["at"] == "totals.checks.scored.FAILURE"
        assert at["value"] == census["totals"]["checks"]["scored"]["FAILURE"], leg

        # The total equals the per-scenario sum over the scored scenarios.
        assert at["value"] ==
                 census["scenarios"]
                 |> Enum.filter(& &1["scored"])
                 |> Enum.map(& &1["checks"]["FAILURE"])
                 |> Enum.sum()
      end

      client = json(n["census_scored_failure"]["client"]["file"])
      failing = for s <- client["scenarios"], s["scored"], s["checks"]["FAILURE"] > 0, do: s

      assert n["client_failures_by_classification"] ==
               failing
               |> Enum.group_by(& &1["classification"]["class"], & &1["checks"]["FAILURE"])
               |> Map.new(fn {k, v} -> {k, Enum.sum(v)} end)

      assert both_ways(
               Enum.map(failing, & &1["id"]),
               n["client_failing_scenarios_out_of_scope_adr_003"]
             ) == :ok

      assert Enum.all?(failing, &(&1["classification"]["class"] == "out_of_scope_adr_003"))

      # None of them is in the in-scope set, which is why by_leg's client figure differs.
      in_scope_scenarios = MapSet.new(in_scope_checks(), &Enum.at(&1["key"], 1))

      assert Enum.filter(
               n["client_failing_scenarios_out_of_scope_adr_003"],
               &(&1 in in_scope_scenarios)
             ) == []

      assert {n["census_scored_failure"]["server"]["value"],
              n["census_scored_failure"]["client"]["value"]} == {19, 46}

      assert length(failing) == 24
    end

    # PM 30067, N4: the dispositions and the construction wording of the M9 union, measured.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts the D1 verdicts and routes MES-250 re-read at main (PM 37422), not SDK wire behaviour, so no OC check corresponds"
    test "the M9 union's dispositions and construction wording EQUAL the D1 records', both ways" do
      d = d3d6(A.load())["asymmetry_bucket_6"]["d1_contradicting_units"]
      union = MapSet.new(d["M9_union"])

      rows =
        for r0 <- d["per_record"],
            s <- json(r0["record"])["sections"],
            row <- s["rows"],
            row["tag"] in union,
            do: {r0["record"], row}

      assert length(rows) == MapSet.size(union)

      assert d["disposition_split"]["by_disposition"] ==
               Enum.frequencies_by(rows, fn {_, r} -> r["disposition"] end)

      assert d["disposition_split"]["not_redundant"] ==
               for(
                 {p, r} <- rows,
                 r["disposition"] != "redundant",
                 do: %{"record" => p, "tag" => r["tag"], "disposition" => r["disposition"]}
               )

      phrase = "only through the construction"
      said = for {_, r} <- rows, Jason.encode!(r) =~ phrase, do: r["tag"]
      assert both_ways(said, d["construction_wording"]["tags"]) == :ok

      # MES-250 (PO 2026-12-20 Q1): the not-redundant member is no longer wrong_against_spec.
      assert d["disposition_split"]["by_disposition"] == %{
               "redundant" => 53,
               "not_a_conformance_claim" => 1
             }

      assert length(said) == 37

      # Planted limb: a tag that does not say it, added.
      [ghost | _] = Enum.map(rows, fn {_, r} -> r["tag"] end) -- said
      assert both_ways(said, [ghost | said]) == {:error, {MapSet.new(), MapSet.new([ghost])}}
    end
  end

  describe "every D1 record in the directory (MES-139)" do
    test "the unit runs over every D1 record and row the walk finds, and no fewer",
         %{inputs: inputs} do
      recs = d1_records(inputs)
      rows = for {_, _, ss} <- recs, s <- ss, r <- s["rows"], do: r

      # Reach, so the unit cannot pass over an empty set.
      assert Enum.map(recs, &elem(&1, 0)) == [@d1ci, @d1cii, @d1, @d1si, @d1sii, @d1siii]
      assert length(rows) == 204

      # Independently of d1_records/1: every row of every record bound to a D1
      # view carries a D1 disposition, and every D1 disposition sits in one.
      all =
        for path <- inputs.walk,
            {:ok, rec} = inputs.records[path],
            s <- rec["sections"],
            r <- s["rows"],
            do: {s["view"] in A.d1_views(), r["disposition"] in A.d1_dispositions()}

      assert Enum.count(all, &(&1 == {true, true})) == length(rows)
      assert Enum.filter(all, &(elem(&1, 0) != elem(&1, 1))) == []
    end

    test "every D1 row records one reading of the right shape; a firing one cites a line inside its own et_test",
         %{inputs: inputs} do
      for {path, _, ss} <- d1_records(inputs), s <- ss, r <- s["rows"] do
        at = "#{Path.basename(path)} #{inspect(A.key(r))}"
        cf = r["counterfactual"]
        assert is_map(cf), at
        assert is_boolean(cf["conforming_sdk_can_fail"]), at
        assert is_binary(cf["reading"]) and String.trim(cf["reading"]) != "", at
        refute cf["reading"] =~ ~r/[\r\n]/, at

        if cf["conforming_sdk_can_fail"] do
          cites = Regex.scan(@fires_cite, cf["reading"], capture: :all_but_first)
          assert cites != [], at
          %{"file" => f, "lines" => [from, to]} = r["et_test"]

          for [base, n] <- cites do
            assert base == Path.basename(f), "#{at}: #{base} is not #{f}"
            n = String.to_integer(n)

            # MES-141 Q-D ([authored 29813 | ratified 29816]): where the member
            # fails in its describe's setup, before any test-body frame exists,
            # the setup line is admitted, and only when the reading says so and
            # the line lies in a `setup` block of the describe enclosing the window.
            assert n in from..to or
                     (cf["reading"] =~ "in the describe setup" and
                        n in describe_setup_lines(inputs, f, from)),
                   "#{at}: :#{n} outside #{from}..#{to}"
          end
        else
          assert cf["reading"] =~ @none_can, at
        end
      end
    end

    # Amended by the Q5 ruling [authored 29733/29734 | ratified 29735]: the
    # restriction was "non-wrong_against_spec rows" (29731, Q2); it is now
    # "non-wrong_against_spec AND non-redundant rows". A member with a missed
    # edge is not truly a bucket-1 member, so redundant takes precedence and
    # its reading, firing or not, is recorded honestly without deciding the row.
    test "per record, the not-a-claim set EQUALS the rows whose reading fires, both ways, outside wrong_against_spec and redundant",
         %{inputs: inputs} do
      for {path, _, ss} <- d1_records(inputs) do
        rows =
          for s <- ss,
              r <- s["rows"],
              r["disposition"] not in ~w(wrong_against_spec redundant),
              do: r

        fires =
          for r <- rows,
              r["counterfactual"]["conforming_sdk_can_fail"],
              into: MapSet.new(),
              do: A.key(r)

        not_a_claim =
          for r <- rows,
              r["disposition"] == "not_a_conformance_claim",
              into: MapSet.new(),
              do: A.key(r)

        assert MapSet.difference(fires, not_a_claim) == MapSet.new(), path
        assert MapSet.difference(not_a_claim, fires) == MapSet.new(), path
      end
    end

    test "every D1 record states the question, its provenances, and one unit per D1 view it binds",
         %{inputs: inputs} do
      for {path, rec, ss} <- d1_records(inputs) do
        cf = rec["counterfactual"]
        assert cf["question"] == "could a conforming SDK fail this unit?", path
        assert cf["provenance"] == "[authored 29707 N5 | ratified 29708]", path
        assert cf["grain_provenance"] == "[authored 29713 | ratified 29717]", path
        assert cf["unit_provenance"] == "[authored 29721 B-A | ratified 29723]", path

        assert Map.keys(cf["unit"]) == ss |> Enum.map(& &1["view"]) |> Enum.uniq() |> Enum.sort(),
               path

        if cf["unit"][@v1], do: assert(cf["unit"][@v1] =~ ~r/\Athe member: /, path)
        if cf["unit"][@vcu], do: assert(cf["unit"][@vcu] =~ ~r/\Athe claim: /, path)
      end
    end
  end

  # --- the D1 family, unit by unit (MES-138; authored 29691, ratified 29693) -----

  @d1v "docs/conformance/buckets/bucket-1-2026-07-28.json"

  # The synthetic inputs, bound to a D1 view path instead of the neutral one.
  defp d1_inputs(view_rows, rows, view \\ @d1v) do
    base = inputs(view_rows, [section(rows)])
    {:ok, rec} = base.records[@rec]

    %{
      base
      | anchor: [view],
        views: %{view => base.views[@view]},
        records: %{
          @rec => {:ok, %{rec | "sections" => [section(rows, "closed", %{"view" => view})]}}
        }
    }
  end

  defp d1_kinds(inputs),
    do:
      inputs
      |> A.audit(%{not_owed: %{}, pending: %{}})
      |> Map.fetch!(:defects)
      |> Enum.map(& &1.kind)

  # An oc:none/ view row, and a D1 row over it with no harness span under check.
  # Like a real bucket-1 view row, it carries no shape, verdicts or bucket.
  defp nd,
    do:
      "M/test a"
      |> view_row(nil, "oc:none/no-oc-scenario/x", %{"cg" => nil})
      |> Map.drop(~w(shape verdicts bucket))

  # Every D1 row records one counterfactual reading (MES-139; authored 29729,
  # ratified 29731), so the well-formed synthetic row carries one.
  @reading %{"conforming_sdk_can_fail" => false, "reading" => "None can: schema.ts:1 says so."}

  defp d1_row(disp, extra) do
    row(
      nd(),
      Map.merge(
        %{
          "check" => %{"requires" => "none"},
          "disposition" => disp,
          "counterfactual" => @reading
        },
        extra
      )
    )
  end

  @routed %{"owner" => "MES-152", "owner_record" => "the MES-152 routing comment"}
  @counterpart %{
    "token" => "oc:e",
    "site" => %{"harness_sha256" => "abc", "byte_span" => [2, 4], "bytes" => "x"},
    "why_a3_missed" => "one line"
  }
  @spec_cite %{
    "url" => "https://modelcontextprotocol.io/specification/2026-07-28/basic",
    "quote" => "one verbatim line"
  }

  defp good_d1 do
    [
      d1_row("genuine_extra_coverage", %{"protects" => "stdio framing, which OC never drives"}),
      d1_row("redundant", %{
        "oc_counterpart" => @counterpart,
        "routed_to" => Map.put(@routed, "to", "A3")
      }),
      d1_row("not_a_conformance_claim", %{
        "routed_to" => %{@routed | "owner" => "MES-153"} |> Map.put("to", "A2")
      }),
      d1_row("wrong_against_spec", %{"spec" => @spec_cite})
    ]
  end

  describe "the D1 family, unit by unit (MES-138)" do
    test "each of the four, well formed, in a section bound to a D1 view: CLEAN" do
      for r <- good_d1() do
        assert d1_kinds(d1_inputs([nd()], [r])) == [], r["disposition"]
      end
    end

    test "a claim-unmatched-view/1 view is admitted, and each of the four is CLEAN over it" do
      cu = "docs/conformance/buckets/claim-unmatched-2026-07-28.json"
      vr = view_row("M/test a", "claim a", "oc:none/no-oc-scenario/x")

      for r <- good_d1() do
        r = Map.merge(r, %{"claim" => "claim a", "echo" => A.echo(vr)})
        i = d1_inputs([vr], [r], cu)
        i = put_in(i.views[cu], {:ok, %{"schema" => "claim-unmatched-view/1", "rows" => [vr]}})
        assert d1_kinds(i) == [], r["disposition"]
      end
    end

    test "the refusals name G32 and the kind" do
      [g | _] = good_d1()

      [line] =
        d1_inputs([nd()], [Map.delete(g, "protects")])
        |> A.audit(%{not_owed: %{}, pending: %{}})
        |> Map.fetch!(:defects)
        |> Enum.map(&A.format_defect/1)

      assert line =~ ~r/^G32 protects_missing — /
    end

    test "protects_missing: a genuine_extra_coverage row without a one-line protects" do
      [g | _] = good_d1()

      for bad <- [:absent, nil, "", "  ", "two\nlines", 7] do
        r = if bad == :absent, do: Map.delete(g, "protects"), else: Map.put(g, "protects", bad)
        assert d1_kinds(d1_inputs([nd()], [r])) == [:protects_missing], inspect(bad)
      end
    end

    test "counterpart_missing: a redundant row without a tied, explained oc_counterpart" do
      [_, red | _] = good_d1()

      for {label, oc} <- [
            {"absent", :absent},
            {"not a map", "oc:e"},
            {"token not in the locator", %{@counterpart | "token" => "oc:nope"}},
            {"token absent", Map.delete(@counterpart, "token")},
            {"site absent", Map.delete(@counterpart, "site")},
            {"site a repository citation",
             %{
               @counterpart
               | "site" => %{"file" => @src, "lines" => [2, 2], "bytes" => "assert x == 1"}
             }},
            {"site off every locator site",
             put_in(@counterpart, ["site", "byte_span"], [20, 30])},
            {"site on ANOTHER token's site only",
             %{@counterpart | "token" => "oc:t1"} |> put_in(["site", "byte_span"], [20, 30])},
            {"why_a3_missed absent", Map.delete(@counterpart, "why_a3_missed")},
            {"why_a3_missed two lines", %{@counterpart | "why_a3_missed" => "a\nb"}}
          ] do
        r =
          if oc == :absent,
            do: Map.delete(red, "oc_counterpart"),
            else: Map.put(red, "oc_counterpart", oc)

        assert d1_kinds(d1_inputs([nd()], [r])) == [:counterpart_missing], label
      end
    end

    test "routed_to_missing: a redundant or not_a_conformance_claim row without its own route" do
      [_, red, nac | _] = good_d1()

      for {r, to, wrong_to} <- [{red, "A3", "A2"}, {nac, "A2", "A3"}],
          {label, routed} <- [
            {"absent", :absent},
            {"the other route", r["routed_to"] |> Map.put("to", wrong_to)},
            {"no to", Map.delete(r["routed_to"], "to")},
            {"owner not a ticket key", %{r["routed_to"] | "owner" => "someone"}},
            {"owner_record two lines", %{r["routed_to"] | "owner_record" => "a\nb"}},
            {"owner_record absent", Map.delete(r["routed_to"], "owner_record")}
          ] do
        planted =
          if routed == :absent,
            do: Map.delete(r, "routed_to"),
            else: Map.put(r, "routed_to", routed)

        assert d1_kinds(d1_inputs([nd()], [planted])) == [:routed_to_missing],
               "#{r["disposition"]} (#{to}): #{label}"
      end
    end

    test "spec_citation_missing: a wrong_against_spec row without a 2026-07-28 URL and a one-line quote" do
      [_, _, _, w] = good_d1()

      for {label, spec} <- [
            {"absent", :absent},
            {"not a map", "https://modelcontextprotocol.io/specification/2026-07-28"},
            {"another revision",
             %{
               @spec_cite
               | "url" => "https://modelcontextprotocol.io/specification/2025-11-25/basic"
             }},
            {"a lookalike revision",
             %{@spec_cite | "url" => "https://modelcontextprotocol.io/specification/2026-07-280"}},
            {"http",
             %{@spec_cite | "url" => "http://modelcontextprotocol.io/specification/2026-07-28"}},
            {"quote absent", Map.delete(@spec_cite, "quote")},
            {"quote two lines", %{@spec_cite | "quote" => "a\nb"}}
          ] do
        r = if spec == :absent, do: Map.delete(w, "spec"), else: Map.put(w, "spec", spec)
        assert d1_kinds(d1_inputs([nd()], [r])) == [:spec_citation_missing], label
      end
    end

    test "disposition_outside_view: a D1 code outside a D1 view, and a non-D1 code in one" do
      # Both ways (29693, Q3).
      for r <- good_d1() do
        assert kinds(
                 inputs([a()], [
                   section([row(a(), Map.drop(r, ~w(member claim tag echo et_test check)))])
                 ])
               ) ==
                 [:disposition_outside_view],
               r["disposition"]
      end

      # The D5 family's own units hold its codes in a D1 view (MES-145).
      for disp <- A.dispositions() -- (A.d1_dispositions() ++ A.d5_dispositions()) do
        extra = %{
          "bound" => "b",
          "build_level" => "pure_unit",
          "remedy" => "r",
          "extend_target" => %{"reading" => "u"},
          "sdk_gap" => %{
            "owner" => "MES-1",
            "owner_record" => "o",
            "record" => %{"file" => @src, "lines" => [2, 2], "bytes" => "assert x == 1"}
          }
        }

        assert d1_kinds(d1_inputs([nd()], [d1_row(disp, extra)])) == [:disposition_outside_view],
               disp
      end

      # A code outside the closed set is disposition_outside_set's alone.
      assert d1_kinds(d1_inputs([nd()], [d1_row("wontfix", %{})])) == [:disposition_outside_set]
    end

    test "counterfactual_missing: a D1 row without a reading of the ratified shape (MES-139)" do
      for g <- good_d1(),
          {label, cf} <- [
            {"absent", :absent},
            {"not a map", "None can: schema.ts:1"},
            {"boolean a string", %{@reading | "conforming_sdk_can_fail" => "false"}},
            {"boolean absent", Map.delete(@reading, "conforming_sdk_can_fail")},
            {"reading absent", Map.delete(@reading, "reading")},
            {"reading blank", %{@reading | "reading" => "  "}},
            {"reading two lines", %{@reading | "reading" => "None can: schema.ts:1\nsays so"}},
            {"None can: with no spec cite", %{@reading | "reading" => "None can: plainly."}},
            {"spec cite, not opening None can:",
             %{@reading | "reading" => "schema.ts:1 requires it"}},
            {"firing, test:12 (N7)",
             %{"conforming_sdk_can_fail" => true, "reading" => "An SDK fails test:12."}},
            {"firing, my_test:12",
             %{"conforming_sdk_can_fail" => true, "reading" => "An SDK fails my_test:12."}},
            {"firing, a None can: reading",
             %{"conforming_sdk_can_fail" => true, "reading" => "None can: schema.ts:1"}}
          ] do
        r =
          if cf == :absent,
            do: Map.delete(g, "counterfactual"),
            else: Map.put(g, "counterfactual", cf)

        assert d1_kinds(d1_inputs([nd()], [r])) == [:counterfactual_missing],
               "#{g["disposition"]}: #{label}"
      end

      # A firing reading naming `<name>_test.exs:N` is admitted; MES-138's
      # gate-5 regex admitted "test:12" too, which the tightened one does not.
      [g | _] = good_d1()
      firing = %{"conforming_sdk_can_fail" => true, "reading" => "An SDK fails x_test.exs:12."}
      assert d1_kinds(d1_inputs([nd()], [Map.put(g, "counterfactual", firing)])) == []
      assert "fails test:12." =~ ~r/(test|test\.exs):\d+/
      refute "fails test:12." =~ @fires_cite

      # The message names the rule.
      [line] =
        d1_inputs([nd()], [Map.delete(g, "counterfactual")])
        |> A.audit(%{not_owed: %{}, pending: %{}})
        |> Map.fetch!(:defects)
        |> Enum.map(&A.format_defect/1)

      assert line =~
               ~r/^G32 counterfactual_missing — .*needs `counterfactual` with a boolean `conforming_sdk_can_fail` and a one-line `reading`/

      # A non-D1 row carries no reading and is not asked for one.
      assert kinds(inputs([a()], [section([row(a())])])) == []
    end

    test "the new echo fields: a re-run search under an unchanged key is echo_drift" do
      vr = Map.merge(nd(), %{"search_id" => "ND01", "the_search_that_found_none" => "s"})
      [g | _] = good_d1()
      r = Map.put(g, "echo", A.echo(vr))

      assert r["echo"] == %{
               "cg" => nil,
               "search_id" => "ND01",
               "the_search_that_found_none" => "s"
             }

      assert d1_kinds(d1_inputs([vr], [r])) == []

      for {f, v} <- [{"search_id", "ND02"}, {"the_search_that_found_none", "t"}] do
        assert d1_kinds(d1_inputs([Map.put(vr, f, v)], [r])) == [:echo_drift], f
      end
    end
  end

  describe "citations" do
    test "equality of the squashed line window, not containment" do
      assert A.verify(%{"file" => @src, "lines" => [2, 2], "bytes" => "assert x == 1"}, src()) ==
               :ok

      assert {:error, _} =
               A.verify(%{"file" => @src, "lines" => [2, 2], "bytes" => "x == 1"}, src())

      assert {:error, _} =
               A.verify(%{"file" => @src, "lines" => [1, 2], "bytes" => "assert x == 1"}, src())
    end

    test "a window past the end, or a path outside the repository, is refused" do
      assert {:error, msg} = A.verify(%{"file" => @src, "lines" => [9, 9], "bytes" => "x"}, src())
      assert msg =~ "past the end"

      real = A.load()
      assert {:error, :outside_repository} = real.source_fun.("../etc/passwd")
      assert {:error, :outside_repository} = real.source_fun.("/etc/passwd")
    end

    test "citation_drift names the row; a malformed citation is refused, not uncounted" do
      stale =
        row(a(), %{
          "if_conformance_fixed" => [
            %{"file" => @src, "lines" => [3, 3], "bytes" => "assert x == 1"}
          ]
        })

      assert kinds(inputs([a()], [section([stale])])) == [:citation_drift]

      odd = row(a(), %{"if_conformance_fixed" => [%{"bytes" => "assert x == 1"}]})
      assert kinds(inputs([a()], [section([odd])])) == [:citation_drift]
    end

    # MES-135 (29451; PM 29663 Q3): bytes that recur in the file.
    test "citation_ambiguous: recurring bytes need a verified occurrence" do
      twice = "defmodule M do\n  x = 1\n  y = 2\n  x = 1\nend\n"

      at = fn cite ->
        base = inputs([a()], [section([row(a(), %{"if_conformance_fixed" => [cite]})])])

        kinds(%{
          base
          | source_fun: fn
              "test/twice.exs" -> {:ok, twice}
              f -> base.source_fun.(f)
            end
        })
      end

      c = fn line, extra ->
        Map.merge(
          %{"file" => "test/twice.exs", "lines" => [line, line], "bytes" => "x = 1"},
          extra
        )
      end

      assert A.occurrences(c.(4, %{}), fn _ -> {:ok, twice} end) == [2, 4]
      assert at.(c.(4, %{})) == [:citation_ambiguous]
      assert at.(c.(4, %{"occurrence" => 2})) == []
      assert at.(c.(4, %{"occurrence" => 1})) == [:citation_ambiguous]
      assert at.(c.(2, %{"occurrence" => 1})) == []

      # Unique bytes need no occurrence, but one that is carried is held.
      unique = %{"file" => "test/twice.exs", "lines" => [3, 3], "bytes" => "y = 2"}
      assert at.(unique) == []
      assert at.(Map.put(unique, "occurrence", 2)) == [:citation_ambiguous]
    end

    test "citation_ambiguous: a window that recurs only by a blank-line shift is still ambiguous" do
      src = "a\n\nb\n\n"
      cite = %{"file" => "f", "lines" => [2, 3], "bytes" => "b"}
      assert A.occurrences(cite, fn _ -> {:ok, src} end) == [2, 3]
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the D-record files: it asserts that the committed occurrence citations are the pinned ones, not SDK wire behaviour, so no OC check corresponds"
    test "the three committed occurrence citations are the pinned ones", %{inputs: inputs} do
      got =
        for {f, {:ok, doc}} <- inputs.records,
            c <- A.collect(doc),
            Map.has_key?(c, "occurrence"),
            do: {Path.basename(f), c["file"], c["lines"], c["occurrence"]}

      assert Enum.sort(got) == [
               {"adjudication-D2a-i-2026-07-28.json", "conformance/server_handler.ex", [433, 445],
                2},
               {"adjudication-D2b-2026-07-28.json", "test/mcp/protocol/capabilities_test.exs",
                [64, 64], 2},
               {"adjudication-D4b-2026-07-28.json",
                "test/mcp/server/subscriptions_dispatch_test.exs", [442, 442], 1}
             ]
    end

    test "a harness citation is counted, not verified, in gate 5" do
      h = %{"harness_sha256" => "abc", "byte_span" => [1, 2], "bytes" => "x"}
      %{report: r, defects: []} = audit(inputs([a()], [section([row(a(), %{"check" => h})])]))
      assert r["harness_citations_not_verified_in_gate_5"] == 1
      assert r["repo_citations_found"] == 1 and r["repo_citations_holding"] == 1
    end

    # MES-135 K5: `citations_verified` counted citations FOUND, so a refused run
    # still printed "N repository citations verified". The report now counts
    # found and holding apart, and the task prints a verified count only when the
    # audit is clean.
    test "a refused run prints no verified-count claim; a clean one does" do
      clean = audit(inputs([a()], [section([row(a())])]))
      assert clean.defects == []
      assert Render.render(clean.report, clean.defects) =~ "1 repository citations verified"

      drifted =
        row(a(), %{
          "if_conformance_fixed" => [%{"file" => @src, "lines" => [1, 1], "bytes" => "x"}]
        })

      refused = audit(inputs([a()], [section([drifted])]))
      assert Enum.map(refused.defects, & &1.kind) == [:citation_drift]
      # The row's own et_test holds; the planted one drifts.
      assert refused.report["repo_citations_found"] == 2
      assert refused.report["repo_citations_holding"] == 1

      out = Render.render(refused.report, refused.defects)
      refute out =~ "verified"
      assert out =~ "2 repository citations found, 1 drifted"
      assert out =~ "a refused run verifies nothing"
      assert out =~ "G32 citation_drift"
    end

    test "a malformed citation is refused but is not counted as a repository citation" do
      odd = row(a(), %{"if_conformance_fixed" => [%{"bytes" => "assert x == 1"}]})
      %{report: r} = audit(inputs([a()], [section([odd])]))
      # One: the row's own et_test. The malformed one is in neither count.
      assert r["repo_citations_found"] == 1 and r["repo_citations_holding"] == 1
    end
  end

  describe "records and reach" do
    test "bad_record and unreadable, and a record that yields no rows also fails reach" do
      assert kinds(inputs([a()], [], record: {:ok, %{"schema" => "x"}})) == [:bad_record, :reach]
      assert kinds(inputs([a()], [], record: {:error, "nope"})) == [:unreadable, :reach]
    end

    test "a visited record with zero rows is refused" do
      assert kinds(inputs([], [section([], "open", %{"owner" => "MES-1"})])) == [:reach]
    end

    test "an empty directory reports zero and refuses nothing" do
      %{report: r, defects: []} =
        A.audit(
          %{
            walk: [],
            records: %{},
            views: %{},
            anchor: [],
            strays: [],
            outside: {:ok, []},
            locator: {:ok, %{}},
            source_fun: fn _ -> {:error, :x} end
          },
          %{not_owed: %{}, pending: %{}}
        )

      assert r["records_visited"] == 0 and r["rows_visited"] == 0
    end

    # MES-135 K2: with an owed view in the anchor, an empty directory is refused.
    test "an empty directory with an owed, unpending view is refused, naming the view" do
      empty = %{
        walk: [],
        records: %{},
        views: %{},
        anchor: [@view],
        strays: [],
        outside: {:ok, []},
        locator: {:ok, %{}},
        source_fun: fn _ -> {:error, :x} end
      }

      assert [%{kind: :owed_unadjudicated, file: @view}] =
               A.audit(empty, %{not_owed: %{}, pending: %{}}).defects

      assert A.audit(empty, %{not_owed: %{}, pending: %{@view => "MES-1"}}).defects == []
    end
  end

  # --- the D5 family, unit by unit (MES-145; authored 30074-30076, ratified 30077) ---

  @d5v "docs/conformance/buckets/bucket-5b-2026-07-28.json"
  @d5_owner "test/owner_test.exs"
  @c_connect "docs/conformance/client-2026-07-28-null-connect.json"
  @c_exit0 "docs/conformance/client-2026-07-28-null-exit0.json"
  @c_request "docs/conformance/client-2026-07-28-null-request.json"
  @c_probe "docs/conformance/client-2026-07-28-probe-strict-connect.json"
  @c_meas "docs/conformance/client-2026-07-28.json"
  @s_null "docs/conformance/server-2026-07-28-null-control.json"
  @s_meas "docs/conformance/server-2026-07-28.json"

  # The synthetic tags. Client scenario `sv`: A is passed by null-connect,
  # skipped by null-exit0 and never emitted under null-request (OC vacuous).
  # Client scenario `sd`: D fails under every null (OC can go red). Server
  # scenario `ss`: S fails under the one server null.
  @ta "oc:client/sv/a/A"
  @td "oc:client/sd/d/D"
  @ts "oc:server/ss/s/S"

  defp b0(leg, scenario, id, name),
    do: %{
      "token" => "oc:#{leg}/#{scenario}/#{id}/#{name}",
      "leg" => leg,
      "scenario" => scenario,
      "name" => name,
      "key" => [leg, scenario, id, name, "", ""]
    }

  defp counts(m),
    do:
      Map.merge(%{"FAILURE" => 0, "SUCCESS" => 0, "SKIPPED" => 0, "INFO" => 0, "WARNING" => 0}, m)
      |> then(&Map.put(&1, "total", &1 |> Map.values() |> Enum.sum()))

  defp fc(name, id, status \\ "FAILURE"), do: %{"name" => name, "id" => id, "status" => status}

  @reducers %{
    "client_summary" => %{
      "disposition" => %{
        "FAILURE" => "fail",
        "WARNING" => "fail",
        "SUCCESS" => "pass",
        "SKIPPED" => "ignored",
        "INFO" => "ignored"
      }
    },
    "server_summary" => %{
      "disposition" => %{
        "FAILURE" => "fail",
        "WARNING" => "ignored",
        "SUCCESS" => "pass",
        "SKIPPED" => "ignored",
        "INFO" => "ignored"
      }
    }
  }

  defp census(scenarios) do
    %{
      "reducers" => @reducers,
      "scenarios" =>
        for {id, {checks, failed, passes}} <- scenarios do
          %{
            "id" => to_string(id),
            "scored" => true,
            "checks" => counts(checks),
            "failed_checks" => failed,
            "passes" => %{"server_summary_or_client_summary" => passes}
          }
        end
    }
  end

  defp d5_fixture do
    %{
      bucket_zero:
        {:ok,
         %{
           "checks" => [
             b0("client", "sv", "a", "A"),
             b0("client", "sv", "b", "B"),
             b0("client", "sv", "w", "W"),
             b0("client", "sd", "d", "D"),
             b0("server", "ss", "s", "S")
           ]
         }},
      censuses: %{
        @c_meas =>
          {:ok, census(sv: {%{"SUCCESS" => 3}, [], true}, sd: {%{"SUCCESS" => 1}, [], true})},
        @c_connect =>
          {:ok,
           census(
             sv: {%{"SUCCESS" => 2, "FAILURE" => 1}, [fc("B", "b")], false},
             sd: {%{"FAILURE" => 1}, [fc("D", "d")], false}
           )},
        @c_exit0 =>
          {:ok,
           census(
             sv: {%{"SKIPPED" => 3}, [], true},
             sd: {%{"FAILURE" => 1}, [fc("D", "d")], false}
           )},
        @c_request =>
          {:ok,
           census(
             sv: {%{"FAILURE" => 1}, [fc("B", "b")], false},
             sd: {%{"WARNING" => 1}, [fc("D", "d", "WARNING")], false}
           )},
        @c_probe =>
          {:ok, census(sv: {%{"SUCCESS" => 3}, [], true}, sd: {%{"SUCCESS" => 1}, [], true})},
        @s_meas => {:ok, census(ss: {%{"SUCCESS" => 1}, [], true})},
        @s_null => {:ok, census(ss: {%{"FAILURE" => 1}, [fc("S", "s")], false})}
      },
      probe_scope: %{"client" => ["sv", "sd"]}
    }
  end

  defp d5_ctx do
    {ctx, []} = A.d5_context(d5_fixture())
    ctx
  end

  # The synthetic inputs over a D5 view path, with the fixture's D5 inputs and
  # an owner source whose name the firing citation form admits.
  defp d5_inputs(view_rows, rows, view \\ @d5v, d5 \\ nil) do
    base = inputs(view_rows, [section(rows)])
    {:ok, rec} = base.records[@rec]

    %{
      base
      | anchor: [view],
        views: %{view => base.views[@view]},
        locator: {:ok, Map.merge(@locator, Map.new([@ta, @td, @ts], &{&1, [[0, 10]]}))},
        records: %{
          @rec => {:ok, %{rec | "sections" => [section(rows, "closed", %{"view" => view})]}}
        },
        source_fun: fn
          @d5_owner -> {:ok, @owner_body}
          other -> base.source_fun.(other)
        end
    }
    |> Map.put(:d5, d5 || d5_fixture())
  end

  defp d5_defects(inputs), do: A.audit(inputs, %{not_owed: %{}, pending: %{}}).defects
  defp d5_kinds(inputs), do: inputs |> d5_defects() |> Enum.map(& &1.kind)

  defp d5_vr(tag), do: view_row("M/test a", "claim a", tag)

  @red %{
    "id" => "E1",
    "kind" => "violation",
    "edits" => [%{"file" => "lib/x.ex", "old" => "a", "new" => "b"}],
    "result" => "red",
    "firing" => "owner_test.exs:3"
  }
  @green %{@red | "id" => "E2", "kind" => "null", "result" => "green"} |> Map.delete("firing")
  @measured_red %{"measured" => true, "mutations" => [@red]}
  @measured_green %{"measured" => true, "mutations" => [@red, @green]}
  @reading_only %{
    "measured" => false,
    "reading" => "the member asserts on the header it sends",
    "why_not_measured" => "no scratch mutation isolates the send",
    "vacuous" => false
  }

  # A well-formed D5 row on `tag`: its oc_null and discounts are what the
  # fixture entails, so only the planted field can refuse it.
  defp d5_row(tag, disp, et, extra \\ %{}) do
    ctx = d5_ctx()

    row(
      d5_vr(tag),
      Map.merge(
        %{
          "et_test" => %{"file" => @d5_owner, "lines" => [3, 3], "bytes" => "assert x == 1"},
          "disposition" => disp,
          "oc_null" => A.oc_null_expected(ctx, tag),
          "discounts" => A.owed_discounts(ctx, tag),
          "et_null" => et
        },
        extra
      )
    )
  end

  defp good_d5 do
    [
      d5_row(@td, "discriminating", @measured_red),
      d5_row(@ta, "vacuous_oc", @measured_red),
      d5_row(@td, "vacuous_et", @measured_green),
      d5_row(@ta, "vacuous_both", @measured_green),
      d5_row(@td, "not_established", @reading_only, %{
        "not_established_because" => "the ET side is a reading, and OC can go red"
      })
    ]
  end

  defp one(r), do: d5_inputs([d5_vr(r["tag"])], [r])

  describe "the D5 family, unit by unit (MES-145)" do
    test "the D5 catalogues are pinned: the family, its views, its vocabularies, its censuses" do
      assert A.d5_dispositions() ==
               ~w(discriminating vacuous_oc vacuous_et vacuous_both not_established)

      assert A.d5_dispositions() -- A.dispositions() == []
      assert A.d5_dispositions() -- A.d1_dispositions() == A.d5_dispositions()

      assert A.d5_views() == [
               "docs/conformance/buckets/bucket-5a-2026-07-28.json",
               "docs/conformance/buckets/bucket-5b-2026-07-28.json"
             ]

      for v <- A.d5_views(), do: assert(json(v)["schema"] in A.view_schemas())
      assert A.null_outcomes() == ~w(pass fail skipped not_emitted undetermined)
      assert A.discount_types() == ~w(null drive_policy)
      assert A.discount_grains() == ~w(check scenario)
      assert A.et_kinds() == ~w(violation null)
      assert A.bucket_zero_path() == "docs/conformance/bucket-0-2026-07-28.json"

      assert A.d5_legs() == %{
               "client" => %{
                 "reducer" => "client_summary",
                 "measurement" => @c_meas,
                 "nulls" => [@c_connect, @c_exit0, @c_request],
                 "probe" => @c_probe
               },
               "server" => %{
                 "reducer" => "server_summary",
                 "measurement" => @s_meas,
                 "nulls" => [@s_null],
                 "probe" => nil
               }
             }
    end

    test "each leg's nulls are EVERY committed null census of the leg, by the directory listing" do
      # An anchor outside the catalogue: a null census committed and not added
      # to @d5_legs would leave every D5 row's oc_null short of it.
      for {leg, cat} <- A.d5_legs() do
        listed =
          "docs/conformance/#{leg}-2026-07-28-null-*.json" |> Path.wildcard() |> Enum.sort()

        assert cat["nulls"] == listed, leg
        assert listed != []

        for p <- [cat["measurement"], cat["probe"] | cat["nulls"]],
            p != nil,
            do: assert(File.regular?(p), p)
      end
    end

    test "the probe's scope is the adapter catalogue's, and the committed inputs load" do
      assert MCP.Conformance.Adapters.scope(:client, "strict_connect") == ["request-metadata"]
      d5 = A.load_d5(".")
      assert d5.probe_scope == %{"client" => ["request-metadata"]}
      assert {%{}, []} = A.d5_context(d5)
    end

    test "each of the five, well formed, in a section bound to a D5 view: CLEAN" do
      for r <- good_d5() do
        assert d5_kinds(one(r)) == [], r["disposition"]
      end
    end

    test "the fixture's rows have the evidence the positive control claims" do
      ctx = d5_ctx()
      o = fn tag -> Enum.map(A.d5_legs()["client"]["nulls"], &A.null_outcome(ctx, &1, tag)) end

      assert o.(@ta) == [
               %{"raw_status" => "SUCCESS", "outcome" => "pass"},
               %{"raw_status" => "SKIPPED", "outcome" => "skipped"},
               %{"raw_status" => nil, "outcome" => "not_emitted"}
             ]

      assert o.(@td) == [
               %{"raw_status" => "FAILURE", "outcome" => "fail"},
               %{"raw_status" => "FAILURE", "outcome" => "fail"},
               %{"raw_status" => "WARNING", "outcome" => "fail"}
             ]

      assert A.owed_discounts(ctx, @ta) == [
               %{"type" => "null", "grain" => "check", "sources" => [@c_connect, @c_exit0]},
               %{"type" => "null", "grain" => "scenario", "sources" => [@c_exit0]}
             ]

      assert A.owed_discounts(ctx, @td) == []
    end

    test "Q6: a server-leg row, one null census, fits with no further change" do
      r = d5_row(@ts, "discriminating", @measured_red)
      assert [%{"census" => @s_null, "outcome" => "fail"}] = r["oc_null"]
      assert d5_kinds(one(r)) == []

      # The client's three entries on a server row are not the server's one.
      client = A.oc_null_expected(d5_ctx(), @td)
      assert d5_kinds(one(%{r | "oc_null" => client})) == [:oc_null_missing]
    end

    test "the refusals name G32 and the kind" do
      [g | _] = good_d5()

      [line] = one(Map.delete(g, "oc_null")) |> d5_defects() |> Enum.map(&A.format_defect/1)
      assert line =~ ~r/^G32 oc_null_missing — /
    end

    test "oc_null_missing: absent, not a list, an entry malformed, a census short or extra" do
      [g | _] = good_d5()
      [e1, e2, e3] = g["oc_null"]

      for {label, v} <- [
            {"absent", :absent},
            {"not a list", %{}},
            {"an outcome outside the set", [%{e1 | "outcome" => "green"}, e2, e3]},
            {"an entry without raw_status", [Map.delete(e1, "raw_status"), e2, e3]},
            {"an entry without failed_checks", [Map.delete(e1, "failed_checks"), e2, e3]},
            {"one census short", [e1, e2]},
            {"one census twice", [e1, e2, e2]},
            {"a census of another leg added", [e1, e2, e3, %{e3 | "census" => @s_null}]}
          ] do
        r = if v == :absent, do: Map.delete(g, "oc_null"), else: Map.put(g, "oc_null", v)
        assert d5_kinds(one(r)) == [:oc_null_missing], label
      end
    end

    test "oc_null_drift: the echoed checks, failed_checks or scenario is not the census's" do
      [g | _] = good_d5()
      [e1, e2, e3] = g["oc_null"]

      for {label, e} <- [
            {"checks", put_in(e1, ["checks", "INFO"], 9)},
            {"failed_checks", %{e1 | "failed_checks" => []}},
            {"scenario", %{e1 | "scenario" => "sv"}}
          ] do
        [d] = one(%{g | "oc_null" => [e, e2, e3]}) |> d5_defects()
        assert d.kind == :oc_null_drift, label
        assert d.detail =~ label
      end
    end

    test "null_outcome_not_entailed: an outcome or raw status the counts do not entail" do
      # On the vacuous row: calling null-exit0's SKIPPED a pass, and its pass a
      # fail. The disposition is derived from the RECOMPUTED outcomes, so it is
      # not also refused.
      [_, g | _] = good_d5()
      [e1, e2, e3] = g["oc_null"]

      for {label, es} <- [
            {"skipped called pass",
             [e1, %{e2 | "raw_status" => "SUCCESS", "outcome" => "pass"}, e3]},
            {"pass called fail",
             [%{e1 | "raw_status" => "FAILURE", "outcome" => "fail"}, e2, e3]},
            {"not_emitted called pass (the MES-129 F5 lesson)",
             [e1, e2, %{e3 | "raw_status" => "SUCCESS", "outcome" => "pass"}]},
            {"only the raw status moved", [e1, %{e2 | "raw_status" => "INFO"}, e3]}
          ] do
        assert d5_kinds(one(%{g | "oc_null" => es})) == [:null_outcome_not_entailed], label
      end
    end

    test "discount_outside_set: not a list, a type or grain outside the set, no sources, a pair twice" do
      [_, g | _] = good_d5()
      [n1 | _] = g["discounts"]

      for {label, v} <- [
            {"absent", :absent},
            {"not a list", %{}},
            {"a type outside the set", [%{n1 | "type" => "both"}]},
            {"a grain outside the set", [%{n1 | "grain" => "run"}]},
            {"no sources", [%{n1 | "sources" => []}]},
            {"a source not a string", [%{n1 | "sources" => [1]}]},
            {"one type and grain twice", [n1, n1]}
          ] do
        r = if v == :absent, do: Map.delete(g, "discounts"), else: Map.put(g, "discounts", v)
        assert d5_kinds(one(r)) == [:discount_outside_set], label
      end
    end

    test "discount_drift, both ways: an owed discount missing, a stated one not owed" do
      [d, g | _] = good_d5()
      [n1, n2] = g["discounts"]
      dp = %{"type" => "drive_policy", "grain" => "check", "sources" => [@c_probe]}

      for {label, r} <- [
            {"owed null/scenario dropped", %{g | "discounts" => [n1]}},
            {"null/check's sources narrowed",
             %{g | "discounts" => [%{n1 | "sources" => [@c_exit0]}, n2]}},
            {"drive_policy/check stated, not owed", %{g | "discounts" => [n1, n2, dp]}},
            {"null/check stated on the row that owes none", %{d | "discounts" => [n1]}}
          ] do
        assert d5_kinds(one(r)) == [:discount_drift], label
      end

      # Order within the list is not a claim.
      assert d5_kinds(one(%{g | "discounts" => [n2, n1]})) == []
    end

    test "et_null_missing: neither a measurement nor a stated reading of the ratified shape" do
      [g | _] = good_d5()
      m = fn mut -> %{"measured" => true, "mutations" => [mut]} end

      for {label, et} <- [
            {"absent", :absent},
            {"measured with no mutations", %{"measured" => true, "mutations" => []}},
            {"a kind outside the set", m.(%{@red | "kind" => "removal"})},
            {"an edit that changes nothing",
             m.(%{@red | "edits" => [%{"file" => "f", "old" => "a", "new" => "a"}]})},
            {"no edits", m.(%{@red | "edits" => []})},
            {"a result outside the set", m.(%{@red | "result" => "flaky"})},
            {"red without a firing line", m.(Map.delete(@red, "firing"))},
            {"red firing at test:3", m.(%{@red | "firing" => "test:3"})},
            {"green with a firing line", m.(Map.put(@green, "firing", "owner_test.exs:3"))},
            {"red firing in another test file", m.(%{@red | "firing" => "other_test.exs:3"})},
            {"red firing outside the member's test",
             m.(%{@red | "firing" => "owner_test.exs:7"})},
            {"unmeasured with no why", Map.delete(@reading_only, "why_not_measured")},
            {"unmeasured, vacuous a string", %{@reading_only | "vacuous" => "no"}},
            {"measured a string", %{@measured_red | "measured" => "true"}}
          ] do
        r = if et == :absent, do: Map.delete(g, "et_null"), else: Map.put(g, "et_null", et)
        assert d5_kinds(one(r)) == [:et_null_missing], label
      end
    end

    test "disposition_underivable: every other D5 code on each well-formed row" do
      for g <- good_d5(), disp <- A.d5_dispositions(), disp != g["disposition"] do
        r = Map.put(g, "disposition", disp)

        r =
          if disp == "not_established",
            do: Map.put(r, "not_established_because", "planted"),
            else: r

        [d] = one(r) |> d5_defects()
        assert d.kind == :disposition_underivable, "#{g["disposition"]} -> #{disp}"
        assert d.detail =~ "entails #{g["disposition"]}"
      end
    end

    test "an undetermined outcome, with no vacuous one, leaves OC unknown: not_established" do
      # null-connect's counts made inconsistent for sd: D is no longer entailed.
      d5 =
        update_in(d5_fixture(), [:censuses, @c_connect], fn {:ok, c} ->
          {:ok,
           update_in(
             c,
             ["scenarios"],
             &Enum.map(&1, fn s ->
               if s["id"] == "sd",
                 do: %{s | "failed_checks" => [], "checks" => counts(%{"SUCCESS" => 2})},
                 else: s
             end)
           )}
        end)

      {ctx, []} = A.d5_context(d5)
      assert A.null_outcome(ctx, @c_connect, @td)["outcome"] == "undetermined"
      assert A.derive_disposition(ctx, @td, @measured_red) == "not_established"
      assert A.derive_disposition(ctx, @td, %{"measured" => true}) == :unshaped
    end

    test "not_established_because_missing: the honest disposition is never free" do
      g = List.last(good_d5())

      for bad <- [:absent, "", "two\nlines", 3] do
        r =
          if bad == :absent,
            do: Map.delete(g, "not_established_because"),
            else: Map.put(g, "not_established_because", bad)

        assert d5_kinds(one(r)) == [:not_established_because_missing], inspect(bad)
      end
    end

    test "disposition_outside_view, both ways: D5 codes only in D5 views, D5 views only D5 codes" do
      [g | _] = good_d5()

      # A D5 code in the neutral view, and in a D1 view.
      for view <- [@view, @d1v] do
        [d] = d5_inputs([d5_vr(@td)], [g], view) |> d5_defects()
        assert d.kind == :disposition_outside_view and d.detail =~ "is a D5 disposition", view
      end

      # A non-D5 code, and a D1 code, in a D5 view.
      for {disp, extra, says} <- [
            {"extend_test", %{}, "admits only the D5 dispositions"},
            {"genuine_extra_coverage", %{"protects" => "p", "counterfactual" => @reading},
             "is a D1 disposition, admitted only in"}
          ] do
        r = g |> Map.put("disposition", disp) |> Map.merge(extra)
        [d] = one(r) |> d5_defects()
        assert d.kind == :disposition_outside_view and d.detail =~ says, disp
      end
    end

    test "unreadable: a D5 row whose inputs cannot be read is refused, not skipped" do
      [g | _] = good_d5()
      d5 = update_in(d5_fixture(), [:censuses], &Map.put(&1, @c_exit0, {:error, "enoent"}))
      assert d5_kinds(d5_inputs([d5_vr(@td)], [g], @d5v, d5)) == [:unreadable]

      d5 = update_in(d5_fixture(), [:censuses], &Map.delete(&1, @c_exit0))
      assert d5_kinds(d5_inputs([d5_vr(@td)], [g], @d5v, d5)) == [:unreadable]
      assert d5_kinds(one(g) |> Map.delete(:d5)) == [:unreadable]
    end
  end

  # The counts-entail rule on the COMMITTED censuses: the plan's worked examples.
  describe "the null outcome, on the committed censuses (MES-145)" do
    setup do
      {ctx, []} = A.d5_context(A.load_d5("."))
      %{ctx: ctx}
    end

    test "worked example A: counts that entail a pass (ClientRejectsInvalidTool_invalid_object_header)",
         %{ctx: ctx} do
      tag =
        "oc:client/http-invalid-tool-headers/sep-2243-x-mcp-header-primitive-only/ClientRejectsInvalidTool_invalid_object_header"

      for p <- [@c_connect, @c_exit0, @c_request],
          do:
            assert(
              A.null_outcome(ctx, p, tag) == %{"raw_status" => "SUCCESS", "outcome" => "pass"},
              p
            )
    end

    test "worked example B: absent from failed_checks and NOT a pass (WireSchemaValid)", %{
      ctx: ctx
    } do
      tag = "oc:client/tools_call/wire-schema-valid/WireSchemaValid"
      assert Map.has_key?(ctx.checks, tag)

      assert A.null_outcome(ctx, @c_exit0, tag) == %{
               "raw_status" => nil,
               "outcome" => "not_emitted"
             }

      assert A.null_outcome(ctx, @c_request, tag) == %{
               "raw_status" => "SUCCESS",
               "outcome" => "pass"
             }
    end

    test "a failed entry matches by id where its name is the id (sep-2322) or NotObserved", %{
      ctx: ctx
    } do
      echoed =
        "oc:client/sep-2322-client-request-state/sep-2322-client-request-state-echoed/MRTRClientRequestStateEchoed"

      assert A.null_outcome(ctx, @c_exit0, echoed) == %{
               "raw_status" => "FAILURE",
               "outcome" => "fail"
             }

      header =
        "oc:client/request-metadata/sep-2575-http-client-sends-version-header/ClientSendsVersionHeader"

      assert A.null_outcome(ctx, @c_exit0, header) == %{
               "raw_status" => "FAILURE",
               "outcome" => "fail"
             }
    end

    test "an id shared across N_S matches nothing: the null-control header failure is not a standard header's",
         %{ctx: ctx} do
      tag =
        "oc:client/http-standard-headers/sep-2243-client-includes-standard-headers/ClientMcpMethodHeader_tools_list"

      assert A.null_outcome(ctx, @c_request, tag) == %{
               "raw_status" => "SKIPPED",
               "outcome" => "skipped"
             }
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the committed client censuses and the D5b-i record: it asserts the drive-policy discount's recomputation, an instrument property, not SDK wire behaviour, so no OC check corresponds"
    test "a WARNING is red on the client leg (Q3), its raw status kept", %{ctx: ctx} do
      tag =
        "oc:client/request-metadata/sep-2575-client-retry-supported-version/ClientRetrySupportedVersion"

      assert A.null_outcome(ctx, @c_request, tag) == %{
               "raw_status" => "WARNING",
               "outcome" => "fail"
             }

      # The probe's WARNING lapsed with MES-189's retry (re-recorded at a356b41
      # by MES-205): the strict-connect probe now scores the check SUCCESS. The
      # planted-probe unit below holds that a WARNING there is still red.
      assert A.null_outcome(ctx, @c_probe, tag) == %{
               "raw_status" => "SUCCESS",
               "outcome" => "pass"
             }
    end

    # CR1 B2: the premise null_outcome/3 rests on, checked over the committed
    # censuses rather than stated, so a census that breaks it goes red here
    # instead of silently promoting an absence to a pass.
    test "the pass-entailment premise holds over every committed null census", %{ctx: ctx} do
      client = A.d5_legs()["client"]["nulls"]

      {on_client, off_client} =
        Enum.split_with(A.null_premise_defects(ctx), &(elem(&1, 0) in client))

      assert on_client == []

      # MEASURED, not fixed here: the server null breaks "at most once" where
      # several N_S checks share a name (RequestMetaInvalid on 3 ids,
      # HttpServerMetaInvalid400 3 times on one id). No row of this slice is
      # on the server leg; a server D5 slice inherits this pin.
      assert off_client == [
               {"docs/conformance/server-2026-07-28-null-control.json", "server-stateless",
                :emitted_twice}
             ]

      reached =
        for {leg, %{"nulls" => ns}} <- A.d5_legs(),
            p <- ns,
            {{^leg, sc}, _} <- ctx.vocab,
            Enum.any?(ctx.censuses[p]["scenarios"], &(&1["id"] == sc)),
            do: {p, sc}

      # Reach: the three client nulls x the seven client scenarios bucket-0 carries.
      assert Enum.count(reached, fn {p, _} -> p in A.d5_legs()["client"]["nulls"] end) == 21
    end

    test "the premise unit goes red on a census that breaks it, naming the breach",
         %{ctx: ctx} do
      sc = "request-metadata"

      plant = fn f ->
        update_in(ctx.censuses[@c_request]["scenarios"], fn ss ->
          Enum.map(ss, &if(&1["id"] == sc, do: f.(&1), else: &1))
        end)
      end

      dup = fn s ->
        e = hd(s["failed_checks"])
        c = s["checks"]

        %{
          s
          | "failed_checks" => [e | s["failed_checks"]],
            "checks" => %{c | "total" => c["total"] + 1, e["status"] => c[e["status"]] + 1}
        }
      end

      outside = fn s ->
        c = s["checks"]
        %{s | "checks" => %{c | "total" => c["total"] + 1, "SUCCESS" => c["SUCCESS"] + 1}}
      end

      short = fn s -> %{s | "failed_checks" => tl(s["failed_checks"])} end

      for {f, kinds} <- [
            {dup, [:emitted_twice]},
            {outside, [:unfailed_outside_n_s]},
            {short, [:failed_checks_incomplete]}
          ] do
        got = Enum.filter(A.null_premise_defects(plant.(f)), &(elem(&1, 0) == @c_request))
        assert got == Enum.map(kinds, &{@c_request, sc, &1})
      end
    end

    test "a tag bucket-0 does not carry is undetermined, never a pass", %{ctx: ctx} do
      assert A.null_outcome(ctx, @c_exit0, "oc:client/tools_call/x/Nope")["outcome"] ==
               "undetermined"
    end

    # G32's scenario-grain discounts are Discounts' own subtractions, over every
    # in-scope client scenario: the predicate is not a second copy that can drift.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the committed client censuses and the D5b-i record: it asserts the drive-policy discount's recomputation, an instrument property, not SDK wire behaviour, so no OC check corresponds"
    test "the scenario-grain discounts equal MCP.Conformance.Discounts' sets", %{ctx: ctx} do
      nulls = Map.new(A.d5_legs()["client"]["nulls"], &{&1, json(&1)})

      d =
        MCP.Conformance.Discounts.derive(
          measurement: json(@c_meas),
          nulls: nulls,
          probe: json(@c_probe),
          probe_scope: MCP.Conformance.Adapters.scope(:client, "strict_connect")
        )

      tags = for {t, %{"leg" => "client"}} <- ctx.checks, do: t
      assert tags != []

      owed = fn type ->
        for t <- tags,
            Enum.any?(
              A.owed_discounts(ctx, t),
              &(&1["type"] == type and &1["grain"] == "scenario")
            ),
            uniq: true,
            do: t |> String.split("/") |> Enum.at(1)
      end

      assert Enum.sort(owed.("null")) == d.null_passable_removed
      assert Enum.sort(owed.("drive_policy")) == d.drive_policy_removed

      # The drive-policy discount lapsed with MES-189's retry (re-recorded at
      # a356b41 by MES-205), so on the committed censuses its equality holds
      # over two empty sets. The planted-probe unit below is what keeps that
      # equality from being vacuous.
      assert d.null_passable_removed != []
      assert d.drive_policy_removed == []
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the committed client censuses and the D5b-i record: it asserts the drive-policy discount's recomputation, an instrument property, not SDK wire behaviour, so no OC check corresponds"
    test "a probe census that reddens request-metadata re-owes the drive-policy discount, at both grains, equal to Discounts' set",
         %{ctx: ctx} do
      sc = "request-metadata"

      retry =
        "oc:client/request-metadata/sep-2575-client-retry-supported-version/ClientRetrySupportedVersion"

      # The f4be9eb shape of the probe's request-metadata: the retry check
      # WARNING, so the scenario fails under client_summary.
      red = fn s ->
        c = s["checks"]

        %{
          s
          | "checks" => %{c | "SUCCESS" => c["SUCCESS"] - 1, "WARNING" => c["WARNING"] + 1},
            "failed_checks" => [
              %{
                "id" => "sep-2575-client-retry-supported-version",
                "message" => nil,
                "name" => "ClientRetrySupportedVersion",
                "status" => "WARNING"
              }
            ],
            "passes" =>
              Map.merge(s["passes"], %{
                "client_summary" => false,
                "server_summary_or_client_summary" => false
              })
        }
      end

      planted =
        update_in(ctx.censuses[@c_probe]["scenarios"], fn ss ->
          Enum.map(ss, &if(&1["id"] == sc, do: red.(&1), else: &1))
        end)

      dp = &%{"type" => "drive_policy", "grain" => &1, "sources" => [@c_probe]}

      tags =
        for {t, %{"leg" => "client"}} <- ctx.checks,
            String.starts_with?(t, "oc:client/#{sc}/"),
            do: t

      assert retry in tags

      for t <- tags do
        refute Enum.any?(A.owed_discounts(ctx, t), &(&1["type"] == "drive_policy")), t
        owed = A.owed_discounts(planted, t)
        assert dp.("scenario") in owed, t
        assert dp.("check") in owed == (t == retry), t
      end

      d =
        MCP.Conformance.Discounts.derive(
          measurement: json(@c_meas),
          nulls: Map.new(A.d5_legs()["client"]["nulls"], &{&1, json(&1)}),
          probe: planted.censuses[@c_probe],
          probe_scope: MCP.Conformance.Adapters.scope(:client, "strict_connect")
        )

      assert d.drive_policy_removed == [sc]

      # Under the plant, D5b-i's stated discounts are refused on exactly its
      # request-metadata rows: a regression of the retry, re-recorded, goes red.
      [section] =
        json("docs/conformance/adjudications/adjudication-D5b-i-2026-07-28.json")["sections"]

      drifted =
        for r <- section["rows"], r["discounts"] != A.owed_discounts(planted, r["tag"]), do: r

      assert drifted != []

      assert drifted ==
               Enum.filter(section["rows"], &String.starts_with?(&1["tag"], "oc:client/#{sc}/"))

      assert Enum.all?(section["rows"], &(&1["discounts"] == A.owed_discounts(ctx, &1["tag"])))
    end
  end

  @d5bi "docs/conformance/adjudications/adjudication-D5b-i-2026-07-28.json"
  # D5b-i's slice of bucket 5b, pinned literally (the MES-129 rule: gate 5
  # pins the selector and requires the section to EQUAL its result, both
  # ways). G32 does not read `slice.selector`, so this unit is its only check.
  @d5bi_selector %{"field" => "oc_key[1]", "not_in" => ["http-custom-headers"]}

  describe "the D5b-i record (MES-145)" do
    setup %{inputs: inputs} do
      {:ok, record} = inputs.records[@d5bi]
      [section] = record["sections"]
      {:ok, view} = inputs.views[@v5b]
      {ctx, []} = A.d5_context(A.load_d5("."))
      %{record: record, section: section, rows: section["rows"], view: view, ctx: ctx}
    end

    test "the section EQUALS the selector's rows, both ways, over all 67; the 36 others are http-custom-headers, MES-146's",
         %{record: record, section: section, rows: rows, view: view} do
      assert length(view["rows"]) == 67
      assert {section["view"], section["closure"], section["owner"]} == {@v5b, "open", "MES-146"}
      assert record["ticket"] == "MES-145"
      assert section["slice"]["selector"] == @d5bi_selector
      assert d5bi_equality(rows, view["rows"]) == :ok
      assert length(rows) == 31 and section["slice"]["rows"] == 31
      assert length(Enum.uniq_by(rows, &A.key/1)) == 31

      {inside, others} = Enum.split_with(view["rows"], &d5bi_selected?/1)

      assert Enum.frequencies_by(inside, &Enum.at(&1["oc_key"], 1)) == %{
               "request-metadata" => 10,
               "http-standard-headers" => 10,
               "sep-2322-client-request-state" => 4,
               "tools_call" => 4,
               "http-invalid-tool-headers" => 2,
               "json-schema-ref-no-deref" => 1
             }

      # The named negative: every row off the slice is http-custom-headers,
      # and none of them is in the section.
      assert Enum.frequencies_by(others, &Enum.at(&1["oc_key"], 1)) == %{
               "http-custom-headers" => 36
             }

      keys = MapSet.new(rows, &A.key/1)
      refute Enum.any?(others, &(A.key(&1) in keys))

      assert record["counts"]["population"] == %{
               "view_rows" => 67,
               "this_section" => 31,
               "http_custom_headers_rows_owned_by_MES_146" => 36
             }
    end

    test "the selector equality refuses one added http-custom-headers row and one dropped slice row",
         %{rows: rows, view: view} do
      [other | _] = Enum.reject(view["rows"], &d5bi_selected?/1)
      assert Enum.at(other["oc_key"], 1) == "http-custom-headers"

      assert {:error, {added, none}} =
               d5bi_equality(
                 rows ++ [%{other | "member" => other["member"]["register_key"]}],
                 view["rows"]
               )

      assert {MapSet.to_list(added), none} == {[A.key(other)], MapSet.new()}

      [first | rest] = rows
      assert {:error, {none, dropped}} = d5bi_equality(rest, view["rows"])
      assert {none, MapSet.to_list(dropped)} == {MapSet.new(), [A.key(first)]}
    end

    # Each null claim, recomputed here from the committed censuses: G32 does
    # the same inside the guard, and this holds the record to it directly.
    test "every row's oc_null, discounts and disposition are recomputed from the committed censuses",
         %{rows: rows, ctx: ctx} do
      for r <- rows do
        assert r["oc_null"] == A.oc_null_expected(ctx, r["tag"]), r["tag"]
        assert r["discounts"] == A.owed_discounts(ctx, r["tag"]), r["tag"]
        assert A.derive_disposition(ctx, r["tag"], r["et_null"]) == r["disposition"], r["tag"]
        assert r["et_null"]["measured"] == true, r["tag"]
      end
    end

    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the committed client censuses and the D5b-i record: it asserts the drive-policy discount's recomputation, an instrument property, not SDK wire behaviour, so no OC check corresponds"
    test "the counts are the rows' enumeration, negatives included: by disposition, by discount, by null outcome",
         %{record: record, rows: rows} do
      item = &%{"member" => &1["member"], "tag" => &1["tag"]}

      enum = fn keys, pred ->
        Map.new(keys, fn k ->
          items = for r <- rows, pred.(r, k), do: item.(r)
          {k, %{"count" => length(items), "rows" => items}}
        end)
      end

      counts = &Map.new(&1, fn {k, v} -> {k, v["count"]} end)

      by_disposition = enum.(A.d5_dispositions(), &(&1["disposition"] == &2))
      assert record["counts"]["by_disposition"] == by_disposition

      assert counts.(by_disposition) == %{
               "discriminating" => 7,
               "vacuous_oc" => 11,
               "vacuous_et" => 7,
               "vacuous_both" => 6,
               "not_established" => 0
             }

      grains = for t <- A.discount_types(), g <- A.discount_grains(), do: "#{t}/#{g}"

      by_discount =
        enum.(grains, fn r, k ->
          Enum.any?(r["discounts"], &("#{&1["type"]}/#{&1["grain"]}" == k))
        end)

      assert record["counts"]["by_discount"] == by_discount

      assert counts.(by_discount) == %{
               "null/check" => 17,
               "null/scenario" => 10,
               "drive_policy/check" => 0,
               "drive_policy/scenario" => 0
             }

      by_outcome =
        enum.(A.null_outcomes(), fn r, k -> Enum.any?(r["oc_null"], &(&1["outcome"] == k)) end)

      assert record["counts"]["by_null_outcome_any_census"] == by_outcome

      assert counts.(by_outcome) == %{
               "pass" => 3,
               "skipped" => 14,
               "fail" => 18,
               "not_emitted" => 2,
               "undetermined" => 0
             }

      assert Map.keys(record["counts"]) ==
               ~w(by_discount by_disposition by_null_outcome_any_census population)

      # The criteria, held both ways: OC-vacuous (some null passes or skips)
      # is exactly the null/check discount and exactly vacuous_oc + vacuous_both;
      # the 14 that can go red on the OC side are the discriminating 7 and the
      # vacuous_et 7. ET-discriminating (no green mutation) is exactly
      # discriminating + vacuous_oc: 18 of 31 (CR1).
      oc_vacuous =
        for r <- rows, Enum.any?(r["oc_null"], &(&1["outcome"] in ~w(pass skipped))), do: item.(r)

      assert oc_vacuous == by_discount["null/check"]["rows"]

      assert oc_vacuous ==
               for(r <- rows, r["disposition"] in ~w(vacuous_oc vacuous_both), do: item.(r))

      et_disc =
        for r <- rows,
            not Enum.any?(r["et_null"]["mutations"], &(&1["result"] == "green")),
            do: item.(r)

      assert et_disc ==
               for(r <- rows, r["disposition"] in ~w(discriminating vacuous_oc), do: item.(r))

      assert length(et_disc) == 18

      assert length(rows) - length(oc_vacuous) == 14

      assert for(r <- rows, item.(r) not in oc_vacuous, uniq: true, do: r["disposition"]) ==
               ~w(discriminating vacuous_et)

      # The drive-policy discount is never merged with null. At f4be9eb it was
      # the request-metadata rows at scenario grain and ClientRetrySupportedVersion's
      # at check grain; it lapsed with MES-189's retry (re-recorded at a356b41 by
      # MES-205), so no row carries it. The planted-probe unit holds that a
      # reddened probe re-owes it on exactly those rows.
      assert by_discount["drive_policy/scenario"]["rows"] == []
      assert by_discount["drive_policy/check"]["rows"] == []

      assert Enum.map(by_discount["null/scenario"]["rows"], & &1["tag"])
             |> Enum.all?(&String.starts_with?(&1, "oc:client/http-standard-headers/"))
    end

    test "the vacuous_et rows, pinned by key, and every green mutation, pinned (CR1: tools/call-only limbs)",
         %{rows: rows} do
      tag = "oc:client/tools_call/tool-add-numbers/ToolAddNumbers"
      member = "MCP.ClientTest/test requests call_tool sends name and arguments"

      assert for(
               x <- rows,
               x["disposition"] == "vacuous_et",
               do: {x["member"], x["tag"] |> String.split("/") |> List.last()}
             ) == [
               {"MCP.ClientDefectsTest/test D-3 — one-shot retry on -32022 (POSITIVE CONTROL) a -32022 naming a version we support is retried exactly once",
                "ClientRetrySupportedVersion"},
               {"MCP.ClientDefectsTest/test D-4 — the version header and _meta move in lockstep (POSITIVE CONTROL) it falls back to its configured default when the message carries no _meta version",
                "ClientSendsVersionHeader"},
               {"MCP.ClientDefectsTest/test D-4 — the version header and _meta move in lockstep (POSITIVE CONTROL) the transport derives mcp-protocol-version from the message's own _meta",
                "ClientSendsVersionHeader"},
               {"MCP.ClientTest/test per-request _meta every request carries protocolVersion + client identity/capabilities",
                "ClientPopulatesMeta"},
               {"MCP.ClientTest/test per-request _meta every request carries protocolVersion + client identity/capabilities",
                "ClientSendsClientInfo"},
               {"MCP.Transport.RoutingHeadersTest/test the version header rides the message (D-4), on the wire it matches the body _meta, not the transport's configured default",
                "ClientSendsVersionHeader"},
               {"MCP.ClientTest/test requests call_tool sends name and arguments",
                "ToolAddNumbers"}
             ]

      [r] = Enum.filter(rows, &(&1["disposition"] == "vacuous_et" and &1["tag"] == tag))

      assert A.key(r) == [
               member,
               "`call_tool/3` issues a `tools/call` request carrying the tool name and the argument map it was given",
               tag
             ]

      results = Map.new(r["et_null"]["mutations"], &{&1["id"], {&1["kind"], &1["result"]}})

      assert results == %{
               "E13" => {"violation", "red"},
               "E13s" => {"violation", "green"},
               "E13n" => {"null", "red"}
             }

      # The ground: the member sends one STRING argument and no number, so a
      # client that stringifies numbers passes it, which is what
      # ToolAddNumbers' predicate refuses.
      assert r["et_test"]["bytes"] =~
               ~s|Client.call_tool(client, "echo", %{"message" => "hi"})|

      assert r["check"]["emitted_at"]["bytes"] =~
               "typeof t?.a==`number`&&typeof t?.b==`number`"

      [e13s] = for m <- r["et_null"]["mutations"], m["id"] == "E13s", do: m
      assert [%{"file" => "lib/mcp/client.ex"}] = e13s["edits"]
      assert hd(e13s["edits"])["new"] =~ "when is_number(v) -> {k, to_string(v)}"
      refute Map.has_key?(e13s, "firing")

      # The same E13s on the other ToolAddNumbers member reddens it, so the
      # mutation is live and the green is the member's.
      [integ] =
        for x <- rows, x["tag"] == tag, x["member"] != member, do: x

      [e13s_i] = for m <- integ["et_null"]["mutations"], m["id"] == "E13s", do: m
      assert e13s_i["edits"] == e13s["edits"]
      assert {integ["disposition"], e13s_i["result"]} == {"discriminating", "red"}

      greens =
        for x <- rows,
            m <- x["et_null"]["mutations"],
            m["result"] == "green",
            do: {x["member"], x["tag"] |> String.split("/") |> List.last(), m["id"]}

      # 17: #28's E13s, and the 16 tools/call-only limbs the CR1 sweep measured
      # green (CR-Eh/Ep/Ei/Em/Ec, and CC-Ws + CR-Ep on WireSchemaValid).
      assert greens == [
               {"MCP.ClientDefectsTest/test D-3 — one-shot retry on -32022 (POSITIVE CONTROL) a -32022 naming a version we support is retried exactly once",
                "ClientRetrySupportedVersion", "CR-Eh"},
               {"MCP.ClientDefectsTest/test D-3 — one-shot retry on -32022 (POSITIVE CONTROL) a -32022 naming a version we support is retried exactly once",
                "ClientRetrySupportedVersion", "CR-Em"},
               {"MCP.ClientDefectsTest/test D-3 — one-shot retry on -32022 (POSITIVE CONTROL) a -32022 naming a version we support is retried exactly once",
                "ClientRetrySupportedVersion", "CR-Ep"},
               {"MCP.ClientDefectsTest/test D-4 — the version header and _meta move in lockstep (POSITIVE CONTROL) it falls back to its configured default when the message carries no _meta version",
                "ClientSendsVersionHeader", "CR-Eh"},
               {"MCP.ClientDefectsTest/test D-4 — the version header and _meta move in lockstep (POSITIVE CONTROL) the transport derives mcp-protocol-version from the message's own _meta",
                "ClientSendsVersionHeader", "CR-Eh"},
               {"MCP.ClientDefectsTest/test D-4 — the version header and _meta move in lockstep (POSITIVE CONTROL) the transport derives mcp-protocol-version from the message's own _meta",
                "ClientVersionHeaderMatchesMeta", "CR-Em"},
               {"MCP.ClientTest/test per-request _meta every request carries protocolVersion + client identity/capabilities",
                "ClientPopulatesMeta", "CR-Ep"},
               {"MCP.ClientTest/test per-request _meta every request carries protocolVersion + client identity/capabilities",
                "ClientSendsClientInfo", "CR-Ei"},
               {"MCP.Protocol.CapabilitiesTest/test ClientCapabilities round-trips through JSON",
                "ClientDeclaresRootsCapability", "CR-Ec"},
               {"MCP.Protocol.CapabilitiesTest/test ClientCapabilities round-trips through JSON",
                "ClientDeclaresSamplingCapability", "CR-Ec"},
               {"MCP.Transport.RoutingHeadersTest/test the version header rides the message (D-4), on the wire it matches the body _meta, not the transport's configured default",
                "ClientSendsVersionHeader", "CR-Eh"},
               {"MCP.Transport.RoutingHeadersTest/test the version header rides the message (D-4), on the wire it matches the body _meta, not the transport's configured default",
                "ClientVersionHeaderMatchesMeta", "CR-Em"},
               {"MCP.ClientTest/test requests call_tool sends name and arguments",
                "ToolAddNumbers", "E13s"},
               {"MCP.ProtocolTest/test encode/1 encodes a request", "WireSchemaValid", "CC-Ws"},
               {"MCP.ProtocolTest/test encode/1 encodes a request", "WireSchemaValid", "CR-Ep"},
               {"MCP.ProtocolTest/test encode/1 encodes a request without params",
                "WireSchemaValid", "CC-Ws"},
               {"MCP.ProtocolTest/test encode/1 encodes a request without params",
                "WireSchemaValid", "CR-Ep"}
             ]
    end

    # Tie (c) is load-bearing: with it off, the K1-R predicate admits exactly
    # W6's pair, one member test and one check site, whose recomputed null
    # outcomes differ; and G32 refuses that exchange. It runs the K1-R
    # predicate over every pair twice: 42-46 s alone at 83f69b0, and it
    # exceeded ExUnit's default 60 s in a full suite on a loaded host
    # (MES-145 CR1).
    @tag timeout: 300_000
    test "K1-R tie (c) is load-bearing: neutralised, the CLEAN set gains exactly W6's pair, which G32 refuses",
         %{inputs: inputs, rows: rows} do
      all = k1r_rows(inputs)

      clean = fn d5_tie? ->
        for {pair, true} <- k1r_mutual(inputs, all, d5_tie?), into: MapSet.new(), do: pair
      end

      w6 =
        for t <- ~w(ClientRejectsInvalidTool_invalid_object_header ClientKeepsValidTool) do
          [r] = Enum.filter(rows, &String.ends_with?(&1["tag"], "/" <> t))
          r
        end

      pair = MapSet.new(w6, &{Path.basename(@d5bi), &1["member"], &1["claim"], &1["tag"]})

      assert clean.(true) == k1r_audited()
      without = clean.(false)

      assert {MapSet.difference(without, k1r_audited()),
              MapSet.difference(k1r_audited(), without)} ==
               {MapSet.new([pair]), MapSet.new()}

      # Not a no-op, and the difference is the D5 evidence alone.
      [a, b] = w6
      assert a["member"] == b["member"] and a["et_test"] == b["et_test"]
      assert {a["disposition"], b["disposition"]} == {"vacuous_oc", "discriminating"}
      assert Enum.map(a["oc_null"], & &1["outcome"]) == ~w(pass pass pass)
      assert Enum.map(b["oc_null"], & &1["outcome"]) == ~w(fail fail fail)

      keep = ~w(member claim tag echo)
      swap = fn x, y -> Map.merge(y, Map.take(x, keep)) end

      planted =
        update_in(inputs.records[@d5bi], fn {:ok, doc} ->
          {:ok,
           update_in(doc, ["sections", Access.at(0), "rows"], fn rs ->
             Enum.map(rs, fn
               ^a -> swap.(a, b)
               ^b -> swap.(b, a)
               r -> r
             end)
           end)}
        end)

      assert planted.records[@d5bi] != inputs.records[@d5bi]
      defects = A.audit(planted).defects
      assert defects != []
      assert Enum.all?(defects, &(&1.file == @d5bi))

      assert defects |> Enum.map(& &1.kind) |> Enum.uniq() |> Enum.sort() ==
               ~w(discount_drift disposition_underivable null_outcome_not_entailed)a
    end
  end

  @d5bii "docs/conformance/adjudications/adjudication-D5b-ii-2026-07-28.json"
  # D5b-ii's slice of bucket 5b, the complement of D5b-i's, pinned literally
  # (the MES-129 rule). G32 does not read `slice.selector`, so these units are
  # its only check, and the partition is held over BOTH records (MES-146).
  @d5bii_selector %{"field" => "oc_key[1]", "in" => ["http-custom-headers"]}

  describe "the D5b-ii record (MES-146)" do
    setup %{inputs: inputs} do
      {:ok, record} = inputs.records[@d5bii]
      [section] = record["sections"]
      {:ok, i} = inputs.records[@d5bi]
      [section_i] = i["sections"]
      {:ok, view} = inputs.views[@v5b]
      {ctx, []} = A.d5_context(A.load_d5("."))

      %{
        record: record,
        section: section,
        rows: section["rows"],
        rows_i: section_i["rows"],
        view: view,
        ctx: ctx
      }
    end

    # (a) The partition: every view row is in exactly one of the two sections,
    # and every section row is a view row. 31 + 36 = 67, both ways.
    test "D5b-i and D5b-ii partition bucket 5b's 67 rows, both ways: 31 + 36, no row in both, none outside",
         %{rows: rows, rows_i: rows_i, view: view} do
      view_keys = Enum.map(view["rows"], &A.key/1)
      assert length(view_keys) == 67 and length(Enum.uniq(view_keys)) == 67

      ki = MapSet.new(rows_i, &A.key/1)
      kii = MapSet.new(rows, &A.key/1)
      assert {MapSet.size(ki), MapSet.size(kii)} == {31, 36}
      assert {length(rows_i), length(rows)} == {31, 36}

      assert MapSet.intersection(ki, kii) == MapSet.new()
      assert MapSet.union(ki, kii) == MapSet.new(view_keys)

      for k <- view_keys do
        assert Enum.count([ki, kii], &(k in &1)) == 1, inspect(k)
      end

      # The two selectors are complements over oc_key[1]: each view row is
      # selected by exactly one of them.
      for r <- view["rows"] do
        assert d5bi_selected?(r) != d5bii_selected?(r), inspect(A.key(r))
      end
    end

    # (c) The slice criterion held to its set, both ways (MES-129 rule 1).
    test "the section EQUALS the selector's 36 rows, both ways; the refusals of one added and one dropped row",
         %{record: record, section: section, rows: rows, view: view} do
      assert {section["view"], section["closure"], section["owner"]} ==
               {@v5b, "closed", "MES-146"}

      assert record["ticket"] == "MES-146"
      assert section["slice"]["selector"] == @d5bii_selector
      assert section["slice"]["rows"] == 36
      assert d5bii_equality(rows, view["rows"]) == :ok

      {inside, others} = Enum.split_with(view["rows"], &d5bii_selected?/1)
      assert length(inside) == 36 and length(others) == 31

      assert Enum.frequencies_by(inside, & &1["member"]["module"]) == %{
               "MCP.Protocol.HeaderMirrorTest" => 27,
               "MCP.Transport.RoutingHeadersTest" => 8,
               "MCP.ClientToolSchemasTest" => 1
             }

      [other | _] = others

      assert {:error, {added, none}} =
               d5bii_equality(
                 rows ++ [%{other | "member" => other["member"]["register_key"]}],
                 view["rows"]
               )

      assert {MapSet.to_list(added), none} == {[A.key(other)], MapSet.new()}

      [first | rest] = rows
      assert {:error, {none, dropped}} = d5bii_equality(rest, view["rows"])
      assert {none, MapSet.to_list(dropped)} == {MapSet.new(), [A.key(first)]}

      assert record["counts"]["population"] == %{
               "view_rows" => 67,
               "this_section" => 36,
               "d5b_i_rows_MES_145" => 31
             }
    end

    # (d) The null premise on this scenario, and every row's OC side recomputed.
    test "http-custom-headers: the null premise holds, 16 names not_emitted and 2 fail in every null, no discount; every row recomputed",
         %{rows: rows, ctx: ctx} do
      assert Enum.filter(A.null_premise_defects(ctx), &(elem(&1, 1) == "http-custom-headers")) ==
               []

      tags = rows |> Enum.map(& &1["tag"]) |> Enum.uniq()
      assert length(tags) == 18

      by_outcome =
        Enum.group_by(tags, fn t ->
          ctx |> A.oc_null_expected(t) |> Enum.map(& &1["outcome"]) |> Enum.uniq()
        end)

      assert Map.keys(by_outcome) |> Enum.sort() == [["fail"], ["not_emitted"]]

      assert by_outcome[["fail"]]
             |> Enum.map(&(String.split(&1, "/") |> List.last()))
             |> Enum.sort() ==
               ~w(ClientCustomHeaderOmitNull ClientSupportsCustomHeaders)

      assert length(by_outcome[["not_emitted"]]) == 16
      assert Enum.all?(tags, &(A.owed_discounts(ctx, &1) == []))

      # The declared-id FAILURE behaviour: every null carries exactly the five
      # id-keyed NotObserved backfills, and nothing else.
      for t <- tags, e <- A.oc_null_expected(ctx, t) do
        assert e["checks"]["total"] == 5 and e["checks"]["FAILURE"] == 5
        assert length(e["failed_checks"]) == 5
      end

      for r <- rows do
        assert r["oc_null"] == A.oc_null_expected(ctx, r["tag"]), r["tag"]
        assert r["discounts"] == A.owed_discounts(ctx, r["tag"]), r["tag"]
        assert A.derive_disposition(ctx, r["tag"], r["et_null"]) == r["disposition"], r["tag"]
        assert r["et_null"]["measured"] == true, r["tag"]
      end
    end

    test "the section's counts are its rows' enumeration: 36 vacuous_et, no discount; fail 4 and not_emitted 32",
         %{record: record, rows: rows} do
      item = &%{"member" => &1["member"], "tag" => &1["tag"]}

      enum = fn keys, pred ->
        Map.new(keys, fn k ->
          items = for r <- rows, pred.(r, k), do: item.(r)
          {k, %{"count" => length(items), "rows" => items}}
        end)
      end

      counts = &Map.new(&1, fn {k, v} -> {k, v["count"]} end)
      by_disposition = enum.(A.d5_dispositions(), &(&1["disposition"] == &2))
      assert record["counts"]["by_disposition"] == by_disposition

      assert counts.(by_disposition) == %{
               "discriminating" => 0,
               "vacuous_oc" => 0,
               "vacuous_et" => 36,
               "vacuous_both" => 0,
               "not_established" => 0
             }

      grains = for t <- A.discount_types(), g <- A.discount_grains(), do: "#{t}/#{g}"

      by_discount =
        enum.(grains, fn r, k ->
          Enum.any?(r["discounts"], &("#{&1["type"]}/#{&1["grain"]}" == k))
        end)

      assert record["counts"]["by_discount"] == by_discount
      assert Enum.all?(counts.(by_discount), fn {_, n} -> n == 0 end)

      by_outcome =
        enum.(A.null_outcomes(), fn r, k -> Enum.any?(r["oc_null"], &(&1["outcome"] == k)) end)

      assert record["counts"]["by_null_outcome_any_census"] == by_outcome

      assert counts.(by_outcome) == %{
               "pass" => 0,
               "skipped" => 0,
               "fail" => 4,
               "not_emitted" => 32,
               "undetermined" => 0
             }
    end

    # (e) The catalogues, pinned: the 18 checks of the sweep in harness order,
    # the limb catalogue, and every row's limbs with their results.
    test "the aggregation sweep's catalogues: 18 checks, 14 limbs (11 row limbs, 3 negatives), every row's limbs and results",
         %{record: record, rows: rows} do
      sweep = record["aggregation_sweep"]

      assert Enum.map(sweep["by_check"], &{&1["check"], length(&1["rows"])}) == [
               {"ClientSupportsCustomHeaders", 1},
               {"ClientCustomHeader_Region", 4},
               {"ClientCustomHeader_Priority", 2},
               {"ClientCustomHeader_Verbose", 2},
               {"ClientCustomHeader_Debug", 1},
               {"ClientCustomHeader_EmptyVal", 2},
               {"ClientCustomHeader_Method", 2},
               {"ClientCustomHeaderNoMirrorNumber", 1},
               {"ClientCustomHeader_NonAscii", 4},
               {"ClientCustomHeader_Whitespace", 3},
               {"ClientCustomHeader_LeadingSpace", 1},
               {"ClientCustomHeader_TrailingSpace", 1},
               {"ClientCustomHeader_InternalSpace", 1},
               {"ClientCustomHeader_ControlChar", 2},
               {"ClientCustomHeader_CrLf", 2},
               {"ClientCustomHeader_Tab", 2},
               {"ClientCustomHeaderNoMirrorUnannotated", 2},
               {"ClientCustomHeaderOmitNull", 3}
             ]

      assert sweep["by_check"]
             |> Enum.flat_map(& &1["rows"])
             |> Enum.map(& &1["row"])
             |> Enum.sort() ==
               Enum.to_list(1..36)

      assert {sweep["limbs_built_rows"], sweep["negative_rows"]} == {Enum.to_list(1..36), []}

      assert Enum.map(sweep["limbs"], &{&1["id"], &1["shape"], &1["use"]}) == [
               {"V4", "direct", "row limb"},
               {"V5", "direct", "row limb"},
               {"V8", "direct", "row limb"},
               {"V6", "direct", "row limb"},
               {"V7", "direct", "row limb"},
               {"P1", "layer", "row limb"},
               {"P2s", "sampling", "row limb"},
               {"Lall", "layer", "row limb"},
               {"Lnull", "layer", "row limb"},
               {"Sunann", "sampling", "row limb"},
               {"Snull", "sampling", "row limb"},
               {"V1", "negative", "recorded negative"},
               {"P2", "negative", "recorded negative"},
               {"V3", "negative", "recorded negative"}
             ]

      assert Enum.map(sweep["findings"], & &1["id"]) == ~w(F1 F2 F3 F4 F5)

      # A row limb carries the catalogue's edits verbatim.
      cat = Map.new(sweep["limbs"], &{&1["id"], &1["edits"]})

      for r <- rows, m <- r["et_null"]["mutations"] do
        assert m["edits"] == cat[m["id"]], m["id"]
      end

      assert Enum.map(rows, fn r ->
               {r["tag"] |> String.split("/") |> List.last(),
                Enum.map(r["et_null"]["mutations"], &{&1["id"], &1["result"]})}
             end) == [
               {"ClientCustomHeader_Region",
                [{"V4", "green"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "green"}]},
               {"ClientCustomHeader_NonAscii",
                [{"V4", "green"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "green"}]},
               {"ClientCustomHeader_Whitespace",
                [{"V4", "green"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "green"}]},
               {"ClientCustomHeaderOmitNull",
                [{"V6", "red"}, {"Lnull", "green"}, {"Snull", "green"}]},
               {"ClientCustomHeaderOmitNull",
                [{"V6", "red"}, {"Lnull", "green"}, {"Snull", "green"}]},
               {"ClientCustomHeader_InternalSpace",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_EmptyVal", [{"V4", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Priority",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Verbose",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Debug",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_NonAscii",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Whitespace",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_LeadingSpace",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_TrailingSpace",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_ControlChar",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_CrLf",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Tab",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Region",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Method",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Method",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeaderNoMirrorUnannotated",
                [{"V7", "red"}, {"Lall", "green"}, {"Sunann", "red"}]},
               {"ClientCustomHeaderNoMirrorNumber",
                [{"V7", "red"}, {"Lall", "green"}, {"Sunann", "red"}]},
               {"ClientSupportsCustomHeaders",
                [{"V4", "red"}, {"P1", "green"}, {"P2s", "green"}]},
               {"ClientCustomHeader_Region",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "red"}, {"P2s", "green"}]},
               {"ClientCustomHeader_Priority",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "red"}, {"P2s", "green"}]},
               {"ClientCustomHeader_Verbose",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "red"}, {"P2s", "green"}]},
               {"ClientCustomHeader_NonAscii",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "red"}, {"P2s", "green"}]},
               {"ClientCustomHeader_EmptyVal", [{"V4", "red"}, {"P1", "red"}, {"P2s", "green"}]},
               {"ClientCustomHeaderNoMirrorUnannotated",
                [{"V7", "red"}, {"Lall", "red"}, {"Sunann", "green"}]},
               {"ClientCustomHeader_Region",
                [{"V4", "red"}, {"V5", "red"}, {"P1", "red"}, {"P2s", "green"}]},
               {"ClientCustomHeaderOmitNull",
                [{"V6", "red"}, {"Lnull", "red"}, {"Snull", "green"}]},
               {"ClientCustomHeader_NonAscii",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Whitespace",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_ControlChar",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_CrLf",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]},
               {"ClientCustomHeader_Tab",
                [{"V4", "red"}, {"V8", "red"}, {"P1", "green"}, {"P2s", "red"}]}
             ]
    end

    # Q3's condition (PM 30138), made checkable: a sampling limb's row names the
    # harness bytes carrying the shape, and the member's own test does not carry it.
    test "every sampling limb cites the harness's argument shape, which the member's test does not send",
         %{rows: rows} do
      sampling =
        for r <- rows,
            m <- r["et_null"]["mutations"],
            m["limb_shape"] == "sampling",
            do: {r, m}

      assert length(sampling) == 36

      for {r, m} <- sampling do
        c = m["condition_at"]
        assert c["harness_sha256"] =~ "a10085d0"

        case m["id"] do
          id when id in ~w(P2s Sunann) ->
            assert c["bytes"] == "control_char_val:`line1\nline2`"
            if m["result"] == "green", do: refute(r["et_test"]["bytes"] =~ "\\n")

          "Snull" ->
            assert c["bytes"] =~ "verbose:null,query:`SELECT 1`"

            if m["result"] == "green",
              do: refute(r["et_test"]["bytes"] =~ ~s("query"))
        end
      end

      # 14 sampling greens; for 8 rows, all RoutingHeadersTest, a sampling limb
      # is the ONLY green, so Q3's condition carries their disposition.
      greens =
        for {{r, m}, n} <- Enum.with_index(sampling), m["result"] == "green", do: {n, r, m["id"]}

      assert length(greens) == 14

      sampling_only =
        for r <- rows,
            g = for(m <- r["et_null"]["mutations"], m["result"] == "green", do: m["limb_shape"]),
            g != [] and Enum.all?(g, &(&1 == "sampling")),
            do: r["member"]

      assert length(sampling_only) == 8

      assert Enum.all?(
               sampling_only,
               &String.starts_with?(&1, "MCP.Transport.RoutingHeadersTest/")
             )
    end

    # F5: four tokens the locator sites at a sibling's push; each such row cites
    # the true site as emitted_at and the locator's as locator_site.
    test "the locator's four mis-sited ClientCustomHeader_* tokens carry locator_site; every emitted_at names its own check",
         %{rows: rows} do
      mis =
        for r <- rows,
            Map.has_key?(r["check"], "locator_site"),
            uniq: true,
            do: r["tag"] |> String.split("/") |> List.last()

      assert Enum.sort(mis) ==
               ~w(ClientCustomHeader_EmptyVal ClientCustomHeader_InternalSpace ClientCustomHeader_Method ClientCustomHeader_Region)

      for r <- rows do
        name = r["tag"] |> String.split("/") |> List.last()
        at = r["check"]["emitted_at"]["bytes"]

        if String.starts_with?(name, "ClientCustomHeader_"),
          do: assert(at =~ "name:`ClientCustomHeader_${t}`"),
          else: assert(at =~ "name:`#{name}`")

        if ls = r["check"]["locator_site"],
          do: assert(ls["bytes"] =~ ~r/name:`ClientCustomHeaderNoMirror(Number|Unannotated)`/)
      end
    end

    # (b) The whole bucket-5b view (MES-146 closing duty), re-derived from the
    # sections the directory walk finds on the view, not from either record's
    # own counts: counts per disposition, per discount and per null outcome,
    # each enumerated by key and pinned. Each record's counts must then be
    # exactly its share of the enumeration, so a record's counts cannot drift
    # from the whole. The mirror page (conformance/controls/bucket5b_mirror.exs)
    # prints the same figures.
    @tag oc: :none
    @tag oc_reason:
           "a G32 unit over the committed client censuses and the D5b-i record: it asserts the drive-policy discount's recomputation, an instrument property, not SDK wire behaviour, so no OC check corresponds"
    test "the bucket-5b view, whole (MES-146): 67 rows = 7 discriminating / 11 vacuous_oc / 43 vacuous_et / 6 vacuous_both / 0 not_established, from the walk over both records",
         %{inputs: inputs, view: view} do
      secs =
        for {f, {:ok, doc}} <- Enum.sort(inputs.records),
            s <- doc["sections"],
            s["view"] == @v5b,
            do: {Path.basename(f), doc, s}

      assert Enum.map(secs, fn {f, doc, s} -> {f, doc["ticket"], s["closure"], s["owner"]} end) ==
               [
                 {"adjudication-D5b-i-2026-07-28.json", "MES-145", "open", "MES-146"},
                 {"adjudication-D5b-ii-2026-07-28.json", "MES-146", "closed", "MES-146"}
               ]

      rows = for {_, _, s} <- secs, r <- s["rows"], do: r
      assert Enum.sort(Enum.map(rows, &A.key/1)) == Enum.sort(Enum.map(view["rows"], &A.key/1))
      assert length(rows) == 67

      item = &%{"member" => &1["member"], "tag" => &1["tag"]}

      enum = fn rs, keys, pred ->
        Map.new(keys, fn k ->
          items = for r <- rs, pred.(r, k), do: item.(r)
          {k, %{"count" => length(items), "rows" => items}}
        end)
      end

      grains = for t <- A.discount_types(), g <- A.discount_grains(), do: "#{t}/#{g}"

      axes = %{
        "by_disposition" => {A.d5_dispositions(), &(&1["disposition"] == &2)},
        "by_discount" =>
          {grains,
           fn r, k -> Enum.any?(r["discounts"], &("#{&1["type"]}/#{&1["grain"]}" == k)) end},
        "by_null_outcome_any_census" =>
          {A.null_outcomes(), fn r, k -> Enum.any?(r["oc_null"], &(&1["outcome"] == k)) end}
      }

      whole = Map.new(axes, fn {axis, {keys, pred}} -> {axis, enum.(rows, keys, pred)} end)
      counts = &Map.new(&1, fn {k, v} -> {k, v["count"]} end)

      assert counts.(whole["by_disposition"]) == %{
               "discriminating" => 7,
               "vacuous_oc" => 11,
               "vacuous_et" => 43,
               "vacuous_both" => 6,
               "not_established" => 0
             }

      assert counts.(whole["by_discount"]) == %{
               "null/check" => 17,
               "null/scenario" => 10,
               "drive_policy/check" => 0,
               "drive_policy/scenario" => 0
             }

      assert counts.(whole["by_null_outcome_any_census"]) == %{
               "pass" => 3,
               "skipped" => 14,
               "fail" => 22,
               "not_emitted" => 34,
               "undetermined" => 0
             }

      # Each record's counts are its share of the enumeration, item for item,
      # in section-row order; the shares add up to the whole.
      for {axis, {keys, pred}} <- axes, {_, doc, s} <- secs do
        assert doc["counts"][axis] == enum.(s["rows"], keys, pred), "#{doc["ticket"]} #{axis}"
      end

      for {axis, by_key} <- whole, {k, %{"rows" => items}} <- by_key do
        assert items ==
                 Enum.flat_map(secs, fn {_, doc, _} -> doc["counts"][axis][k]["rows"] end),
               "#{axis} #{k}"
      end
    end
  end

  defp d5bii_selected?(view_row), do: Enum.at(view_row["oc_key"], 1) in ["http-custom-headers"]

  defp d5bii_equality(section_rows, view_rows) do
    want = for r <- view_rows, d5bii_selected?(r), into: MapSet.new(), do: A.key(r)
    have = MapSet.new(section_rows, &A.key/1)
    added = MapSet.difference(have, want)
    dropped = MapSet.difference(want, have)

    if added == MapSet.new() and dropped == MapSet.new(),
      do: :ok,
      else: {:error, {added, dropped}}
  end

  defp d5bi_selected?(view_row), do: Enum.at(view_row["oc_key"], 1) not in ["http-custom-headers"]

  defp d5bi_equality(section_rows, view_rows) do
    want = for r <- view_rows, d5bi_selected?(r), into: MapSet.new(), do: A.key(r)
    have = MapSet.new(section_rows, &A.key/1)
    added = MapSet.difference(have, want)
    dropped = MapSet.difference(want, have)

    if added == MapSet.new() and dropped == MapSet.new(),
      do: :ok,
      else: {:error, {added, dropped}}
  end

  # Every committed row as {view, id, row}; the ids name rows uniquely.
  defp k1r_rows(inputs) do
    for {f, {:ok, doc}} <- inputs.records,
        s <- doc["sections"],
        r <- s["rows"],
        do: {s["view"], {Path.basename(f), r["member"], r["claim"], r["tag"]}, r}
  end

  # The K1-R pair predicate over the committed rows ({view, id, row}), each
  # pair with whether no tie separates it. `d5_tie?` false drops tie (c), the
  # D5 recomputation, so a unit can show that tie is load-bearing (MES-145).
  defp k1r_mutual(inputs, rows, d5_tie?) do
    {:ok, loc} = inputs.locator
    {d5, []} = A.d5_context(A.load_d5("."))

    for {{vx, i, x}, n} <- Enum.with_index(rows),
        {{vy, j, y}, m} <- Enum.with_index(rows),
        n < m,
        k1r_check_tied?(loc, x, y),
        do:
          {MapSet.new([i, j]),
           k1r_et_same?(inputs, x, y) and (not d5_tie? or k1r_d5_same?(d5, {vx, x}, {vy, y}))}
  end

  # (a) the check tie does not separate them: mutual through the locator, or
  # both rows on no OC check (`oc:none/`, no span either way; MES-138).
  defp k1r_check_tied?(loc, x, y) do
    none? = fn r -> String.starts_with?(r["tag"], "oc:none/") end
    (k1r_ties?(loc, x, y["tag"]) and k1r_ties?(loc, y, x["tag"])) or (none?.(x) and none?.(y))
  end

  defp k1r_ties?(loc, r, tag) do
    ov = fn [p, q], [s, t] -> max(p, s) < min(q, t) end

    spans =
      for c <- A.collect(r["check"]), Map.has_key?(c, "harness_sha256"), do: c["byte_span"]

    Enum.any?(spans, fn s -> Enum.any?(Map.get(loc, tag, []), &ov.(s, &1)) end)
  end

  # (b) the et_test tie does not separate them: both member-less, or each
  # row's et_test is owned by the OTHER row's member (the same member test,
  # or two doctests of one directive; MES-138 S2a).
  defp k1r_et_same?(inputs, x, y) do
    owned? = fn et, member ->
      A.et_test_owner(%{"member" => member, "et_test" => et}, inputs.source_fun) == :ok
    end

    case {x["member"], y["member"]} do
      {nil, nil} ->
        true

      {a, b} when is_binary(a) and is_binary(b) ->
        owned?.(x["et_test"], b) and owned?.(y["et_test"], a)

      _ ->
        false
    end
  end

  # (c) the D5 recomputation does not separate them (MES-145): neither row
  # is on a D5 view, or both are and each row's tag entails the other's
  # oc_null and discounts, and the other's et_null derives the other's
  # disposition under it. A D5 row exchanged with a row off the D5 views
  # carries its disposition out of the family's views, which
  # disposition_outside_view refuses.
  defp k1r_d5_same?(d5, {vx, x}, {vy, y}) do
    takes? = fn a, b ->
      A.oc_null_expected(d5, a["tag"]) == b["oc_null"] and
        A.owed_discounts(d5, a["tag"]) == b["discounts"] and
        A.derive_disposition(d5, a["tag"], b["et_null"]) == b["disposition"]
    end

    case {vx in A.d5_views(), vy in A.d5_views()} do
      {false, false} -> true
      {true, true} -> takes?.(x, y) and takes?.(y, x)
      _ -> false
    end
  end

  defp k1r_audited do
    for clique <- @k1r_clean_cliques,
        i <- clique,
        j <- clique,
        i < j,
        into: MapSet.new(),
        do: MapSet.new([i, j])
  end

  defp src do
    fn
      @src -> {:ok, "line one\n  assert   x == 1\nline three\n"}
      _ -> {:error, :enoent}
    end
  end
end
