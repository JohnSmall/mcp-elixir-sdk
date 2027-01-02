# MCP Elixir SDK — Usage Rules

> Condensed rules for AI agents and developers using `mcp_elixir_sdk`.
> For full documentation see [hexdocs](https://hexdocs.pm/mcp_elixir_sdk).

## What This Package Does

`mcp_elixir_sdk` is an Elixir SDK for the [Model Context Protocol](https://modelcontextprotocol.io/) (MCP) — an open protocol for integrating LLM applications with external data sources and tools. It provides both **client** and **server** implementations with pluggable transports. Protocol version: **2026-07-28** — the stateless core, with no `initialize` handshake and no session. 2025-11-25 is **not** supported on this line; it is what the published `1.x` releases on Hex implement.

Public modules live under the `MCP.*` namespace (e.g. `MCP.Client`, `MCP.Server`).

## Installation

```elixir
# mix.exs deps
{:mcp_elixir_sdk, "~> 1.0"}

# Also add these for Streamable HTTP transport:
{:req, "~> 0.5"}      # HTTP client
{:plug, "~> 1.16"}    # HTTP framework
{:bandit, "~> 1.5"}   # HTTP server
```

The stdio transport requires no additional dependencies.

## Client Rules

### Starting a Client

Always provide `:transport` and `:client_info`:

```elixir
{:ok, client} = MCP.Client.start_link(
  transport: {MCP.Transport.Stdio, command: "mcp-server", args: []},
  client_info: %{name: "my_app", version: "1.0.0"}
)
```

### Connection Lifecycle

`connect/1` probes the server with `server/discover` — the stateless replacement for the removed `initialize` handshake. It is **discovery, not a precondition**: measured on this line, `MCP.Client.list_tools/1` succeeds with no prior `connect/1`. Call it when you want the server's info and capabilities before you use them:

```elixir
{:ok, info} = MCP.Client.connect(client)
# info contains server_info, capabilities, protocol_version, instructions
```

Call `MCP.Client.close/1` when done.

### Available Client Operations

| Function | Purpose |
|----------|---------|
| `connect/1` | `server/discover` probe — returns server info and capabilities (not a precondition) |
| `list_tools/1,2` | List server tools (with optional cursor) |
| `call_tool/3,4` | Call a tool by name with arguments |
| `list_resources/1,2` | List server resources |
| `read_resource/2` | Read a resource by URI |
| `list_prompts/1,2` | List server prompts |
| `get_prompt/3` | Get a prompt by name with arguments |
| `list_all_tools/1` | Auto-paginate all tools |
| `list_all_resources/1` | Auto-paginate all resources |
| `list_all_prompts/1` | Auto-paginate all prompts |
| `excluded_tools/1` | Tools dropped from the last `tools/list`, with the reason |
| `close/1` | Disconnect and clean up |

### Custom headers from tool parameters (SEP-2243)

Over Streamable HTTP the client mirrors `x-mcp-header`-annotated arguments into
`Mcp-Param-*` headers. Two rules follow from it:

**`list_tools/2` may return fewer tools than the server sent.** A tool whose
annotations break the SEP-2243 constraints **must** be excluded — one malformed
definition must not take the valid tools with it. Nothing errors, so ask:

```elixir
{:ok, %{"tools" => tools}} = MCP.Client.list_tools(client)
MCP.Client.excluded_tools(client)
#=> [{"broken_tool", "x-mcp-header \"Bad Name\" is not an HTTP field-name token ..."}]
```

**List before you call, if the tool has annotations.** Mirroring needs the
tool's `inputSchema`, which the client caches from `tools/list`. Calling a tool
it has never listed sends no `Mcp-Param-*` headers and logs a warning. That is
recoverable — a `-32020` HeaderMismatch makes the client refresh and retry once
— but the round trip is avoidable by listing first.

### Rotating credentials

`:headers` is static, captured once at `start_link/1`. For a credential that
expires, use `:header_provider`, called per request:

```elixir
{MCP.Transport.StreamableHTTP.Client,
 url: "http://host:port/mcp",
 header_provider: fn -> [{"authorization", "Bearer " <> MyApp.Token.current()}] end,
 header_provider_timeout: 5_000}
```

The provider runs in a separate, **unlinked** process with a bounded wait — not
a `Task`, because `Task.async/1` links and a killed provider would come back
down the link into a transport that does not trap exits. If it raises, exits, is
killed outright, returns something that is not a list of `{binary, binary}`, or
hangs, **that request** fails with
`{:error, {:header_provider_failed, reason}}` and the transport stays up. Do not put `mcp-method`, `mcp-name` or `mcp-protocol-version` in
either option — the SDK derives those from each message, and `:headers` entries
are appended rather than merged.

### Proxy, private CA and connection pool

The HTTP client is built on [Req](https://hexdocs.pm/req). It reads only the
connection settings from your application's global Req options (`config :req,
default_options: [...]` or `Req.default_options/1`): `:connect_options`,
`:finch`, `:inet6`, `:pool_max_idle_time`, `:pool_timeout` and `:unix_socket`.
They apply to every MCP client in the application:

```elixir
# config/runtime.exs
config :req,
  default_options: [
    connect_options: [
      proxy: {:http, "proxy.internal", 3128, []},
      transport_opts: [cacertfile: "/etc/ssl/private-ca.pem"]
    ]
  ]
```

Every other global Req option is ignored, for example `:auth`, `:retry`,
`:plug` and `:json`. To send a credential, use `:headers` or
`:header_provider`.

Do not set `:finch` together with `:connect_options`: Req refuses the pair, and
the transport stops. Before Req 0.7, `:pool_max_idle_time` has no effect unless
`:connect_options` or `:inet6` is set too.

### Client Feature Callbacks

To support server-initiated requests, pass callback options to `start_link/1`:

```elixir
MCP.Client.start_link(
  transport: {transport_mod, transport_opts},
  client_info: %{name: "my_app", version: "1.0.0"},
  on_sampling: fn params -> {:ok, %{"role" => "assistant", "content" => %{"type" => "text", "text" => "response"}, "model" => "my-model", "stopReason" => "endTurn"}} end,
  on_roots_list: fn _params -> {:ok, %{"roots" => [%{"uri" => "file:///path", "name" => "Root"}]}} end,
  on_elicitation: fn params -> {:ok, %{"action" => "accept", "content" => %{}}} end,
  notification_handler: fn method, params -> IO.puts("#{method}") end
)
```

Capabilities are auto-advertised when callbacks are provided.

## Server Rules

### Implementing a Handler

Create a module with `@behaviour MCP.Server.Handler`. Only `init/1` is required — implement additional callbacks to enable features. The server auto-detects capabilities based on which callbacks you implement.

```elixir
defmodule MyHandler do
  @behaviour MCP.Server.Handler

  @impl true
  def init(_opts), do: {:ok, %{}}

  @impl true
  def handle_list_tools(_cursor, state) do
    tools = [
      %{
        "name" => "my_tool",
        "description" => "Does something",
        "inputSchema" => %{
          "type" => "object",
          "properties" => %{"arg" => %{"type" => "string"}},
          "required" => ["arg"]
        }
      }
    ]
    {:ok, tools, nil, state}
  end

  @impl true
  def handle_call_tool("my_tool", %{"arg" => arg}, state) do
    {:ok, [%{"type" => "text", "text" => "Result: #{arg}"}], state}
  end
end
```

### Handler Callback Signatures

| Callback | Arity | Return |
|----------|-------|--------|
| `init/1` | 1 | `{:ok, state}` |
| `handle_list_tools/2` | 2 | `{:ok, tools, next_cursor, state}` |
| `handle_call_tool/3` | 3 | `{:ok, content, state}` or `{:error, code, message, state}` |
| `handle_call_tool/4` | 4 | Same as /3, but receives `ToolContext` for async ops |
| `handle_list_resources/2` | 2 | `{:ok, resources, next_cursor, state}` |
| `handle_read_resource/2` | 2 | `{:ok, contents, state}` or `{:error, code, message, state}` |
| `handle_list_prompts/2` | 2 | `{:ok, prompts, next_cursor, state}` |
| `handle_get_prompt/3` | 3 | `{:ok, result, state}` or `{:error, code, message, state}` |
| `handle_complete/3` | 3 | `{:ok, completion, state}` |
| `handle_set_log_level/2` | 2 | `{:ok, state}` |
| `handle_listen/3` | 3 | `{:ok, honoured_filter, state}` or `{:error, code, message, state}` |
| `handle_listen_closed/3` | 3 | ignored (the stream is already gone) |
| `supported_subscriptions/0` | 0 | `["toolsListChanged", ...]` — which filter keys you can honour |
| `handle_list_resource_templates/2` | 2 | `{:ok, templates, next_cursor, state}` |

### Starting a Server

**Stdio:**

```elixir
{:ok, server} = MCP.Server.start_link(
  transport: {MCP.Transport.Stdio, mode: :server},
  handler: {MyHandler, []},
  server_info: %{name: "my_server", version: "1.0.0"}
)
```

**Streamable HTTP (Plug + Bandit):**

```elixir
plug_config = MCP.Transport.StreamableHTTP.Plug.init(
  server_mod: MyHandler,
  server_opts: [server_info: %{name: "my_server", version: "1.0.0"}]
)

{:ok, _bandit} = Bandit.start_link(
  plug: {MCP.Transport.StreamableHTTP.Plug, plug_config},
  port: 8080,
  ip: {127, 0, 0, 1}
)
```

### Async Tool Execution with ToolContext

Implement `handle_call_tool/4` (4-arity) instead of `/3` to get a `ToolContext` for sending log messages, progress updates, and making server-to-client requests:

```elixir
def handle_call_tool("analyze", args, ctx, state) do
  ToolContext.log(ctx, "info", "Starting analysis")
  ToolContext.send_progress(ctx, 0, 100)

  {:ok, result} = ToolContext.request_sampling(ctx, %{
    "messages" => [%{"role" => "user", "content" => %{"type" => "text", "text" => "Analyze: #{args["code"]}"}}],
    "maxTokens" => 1000
  })

  ToolContext.send_progress(ctx, 100, 100)
  {:ok, [%{"type" => "text", "text" => result["content"]["text"]}], state}
end
```

**ToolContext functions:** `log/3`, `send_progress/3`, `send_notification/3`, `request/4`, `request_sampling/2`, `request_elicitation/2`.

## Transport Rules

### Stdio Transport

- Client mode: `{MCP.Transport.Stdio, command: "cmd", args: ["arg1"]}`
- Server mode: `{MCP.Transport.Stdio, mode: :server}`
- Messages are newline-delimited JSON-RPC. Must NOT contain embedded newlines.
- Works with zero additional dependencies.

### Streamable HTTP Transport

- Client: `{MCP.Transport.StreamableHTTP.Client, url: "http://host:port/mcp"}`
- Server: Use `MCP.Transport.StreamableHTTP.Plug` with Bandit (see above)
- Requires `:req`, `:plug`, and `:bandit` dependencies.
- Uses POST for sending. **There is no GET endpoint** — `GET` is `405`. A POST response is either
  JSON or an SSE stream, and a `subscriptions/listen` POST is answered with an SSE stream held
  open. There is **no `MCP-Session-Id`**: the 2026-07-28 core is stateless (SEP-2567), and every
  request carries its own `_meta`. (This line claimed the session header until MES-18.)
- Every POST carries the SEP-2243 routing headers `Mcp-Method` and — for `tools/call`,
  `prompts/get` and `resources/read` — `Mcp-Name`, so a gateway can route without reading the
  body. A name that is not header-safe is carried Base64-encoded as `=?base64?...?=`.
- The client transport **cannot consume a held-open stream**: it parses a complete SSE body from
  a blocking request. Client-side `subscriptions/listen` is MES-38.

## Critical Gotchas

1. **`connect/1` is discovery, not a gate — and this changed at 2026-07-28.** There is no `initialize` handshake to complete, and the client is `:ready` from `start_link/1`. Measured: `list_tools/1` returns `{:ok, …}` with no prior `connect/1`. Call it anyway when your code branches on `server_capabilities/1` or `server_info/1`, which are populated by it.

2. **Sampling over HTTP times out.** When using `ToolContext.request_sampling/2` over Streamable HTTP, the client's POST blocks until the SSE stream completes, so the client cannot respond to the sampling request. The server's `request_timeout` (default 30s) returns `{:error, :timeout}`. **Always handle the error case.** Sampling works correctly over stdio.

3. **Content is always a list of maps.** Tool results, resource contents, and prompt messages use `[%{"type" => "text", "text" => "..."}]` format. Never return a bare string.

4. **Tool input schemas use JSON Schema.** The `"inputSchema"` field must be a valid JSON Schema object with `"type" => "object"`.

5. **Cursors for pagination.** List callbacks receive a cursor and must return `{:ok, items, next_cursor, state}`. Return `nil` for next_cursor when there are no more pages.

6. **Error tuples include state.** All error returns are `{:error, code, message, state}` — don't forget to return the handler state.

7. **Capability auto-detection — a callback is necessary, not sufficient.** The server advertises a capability only when the deployment can actually honour it: the three `listChanged` claims need a callback **and** a transport that can hold a stream open (SSE-mode HTTP, plus `handle_listen/3` on your handler), because there is no other channel a change notification can travel on. `resources.subscribe` is never inferred at all — declare it with `supported_subscriptions/0`. An undeliverable capability is **absent** from `server/discover`, not present-and-false. No need to configure capabilities manually.

8. **JSON-RPC 2.0 compliance.** All messages are valid JSON-RPC 2.0. IDs are unique per client, never null — there is no session to scope them to.

9. **Extensions (SEP-2133) — this SDK supports none, and that is a behaviour.** The
   negotiation surface is two optional map fields, one on each capabilities object
   (`extensions`, schema.ts:785 client / :882 server) — no negotiation message, no handshake,
   no registry. Do not confuse it with `experimental`: `experimental` is free-form, while
   `extensions` keys are identifiers that MUST carry a mandatory prefix.
   - **Supported extensions: none.** The list is empty (SEP-2133:99 asks SDK documentation to
     state it). The field is **absent** from `server/discover` unless you declare something —
     absent, not `{}`, because `{}` would claim "I do extensions, none of them".
   - **A peer offering extensions you do not support is not an error.** `versioning.mdx:121-124`
     puts the graceful-degradation obligation on the *supporting* party; supporting zero makes
     you the non-supporting party, so such requests are serviced normally. Do not add a
     rejection path.
   - **To declare one you have implemented:** server side, `MCP.Server.Config.build/2`'s
     `:extensions` option (launch-static); client side, `:extensions` on the
     `%ClientCapabilities{}` you pass to `MCP.Client` (stamped into every request's `_meta`).
     `:client_capabilities` takes **that struct and nothing else** — unlike its neighbour
     `:client_info`, a plain map is not accepted, it is discarded whole with a warning.
     Both are checked **where you declare them**, at launch: an identifier that violates the
     naming rules, or settings that would not encode as a JSON object, are dropped, never
     advertised, and named in a `Logger.warning` — so a typo costs you an unadvertised
     extension and a log line, never a server that will not start and never a failure at
     request time. **If you declared an extension and do not see it on the wire, read the
     warning your server logged at startup.**
   - **To read a client's declaration in a handler:**
     `MCP.Protocol.Extensions.from_meta(ctx.meta)` — per request, cached never. These are
     **self-asserted declarations, never identity**: they say what the peer *supports*, and
     MUST NOT gate access to anything. Caller identity is `ctx.identity` and nothing else.

## Common Error Codes

| Code | Meaning |
|------|---------|
| `-32700` | Parse error |
| `-32600` | Invalid request |
| `-32601` | Method not found |
| `-32602` | Invalid params |
| `-32603` | Internal error |
| `-32002` | Resource not found (MCP-specific) |

## Module Reference

| Module | Purpose |
|--------|---------|
| `MCP.Client` | High-level client API |
| `MCP.Server` | High-level server API |
| `MCP.Server.Handler` | Server handler behaviour |
| `MCP.Server.ToolContext` | Async tool execution context |
| `MCP.Transport` | Transport behaviour |
| `MCP.Transport.Stdio` | Stdio transport |
| `MCP.Transport.StreamableHTTP.Client` | HTTP client transport |
| `MCP.Transport.StreamableHTTP.Plug` | HTTP server transport (Plug) |
| `MCP.Protocol` | JSON-RPC 2.0 framing and ID generation |
| `MCP.Protocol.Types.*` | MCP type structs (Tool, Resource, Prompt, Content, etc.) |
| `MCP.Protocol.Messages.*` | Request/response/notification structs |
| `MCP.Protocol.Capabilities.*` | Client and server capability structs |
