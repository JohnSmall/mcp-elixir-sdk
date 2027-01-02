defmodule MCP.Transport.StreamableHTTPClientReqDefaultsTest do
  @moduledoc """
  MES-255: what the application's global Req options (`config :req,
  default_options: [...]`, `Req.default_options/1`) can change in the
  Streamable HTTP client. Only the connection settings: nothing about what is
  sent, how often, or how the reply is read.

  The options are process-global, so this file is `async: false`: ExUnit runs
  it after every async module has finished, and alone.
  """
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias MCP.Test.Listener
  alias MCP.Transport.StreamableHTTP.Client, as: HTTPClient

  @message %{
    "jsonrpc" => "2.0",
    "id" => 1,
    "method" => "tools/call",
    "params" => %{"name" => "t", "arguments" => %{"a" => 1}}
  }
  @reply %{"jsonrpc" => "2.0", "id" => 1, "result" => %{}}

  setup do
    before = Req.default_options()
    on_exit(fn -> Req.default_options(before) end)
    %{port: start_server(:server)}
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "a global :auth does not replace the caller's authorization header", %{port: port} do
    Req.default_options(auth: {:bearer, "decoy-global"})
    assert {:ok, @reply} = post(port, "/ok")
    assert [request] = requests()
    assert {"authorization", "Bearer decoy-caller"} in request.headers
    refute {"authorization", "Bearer decoy-global"} in request.headers
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "a global :retry does not send a request twice", %{port: port} do
    Req.default_options(retry: :transient, retry_delay: 1)
    assert {{:error, {:http_error, 503, _}}, _log} = with_log(fn -> post(port, "/503") end)
    assert [_one] = requests()
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "a global http_errors: :raise does not kill the transport", %{port: port} do
    Req.default_options(http_errors: :raise)
    assert {{:error, {:http_error, 503, _}}, _log} = with_log(fn -> post(port, "/503") end)
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "a global :redirect_trusted does not send the caller's token to another origin",
       %{port: port} do
    other = start_server(:other)
    Req.default_options(redirect_trusted: true)
    assert {{:ok, @reply}, _log} = with_log(fn -> post(port, "/307/#{other}") end)
    assert [%{who: :server}, %{who: :other} = second] = requests()
    refute List.keymember?(second.headers, "authorization", 0)
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "no other global option changes the request or the reply", %{port: port} do
    assert {:ok, @reply} = post(port, "/ok")
    assert [plain] = requests()

    for options <- [
          [params: [a: 1]],
          [json: %{g: 1}],
          [form: [g: 1]],
          [compress_body: true],
          [range: 0..3],
          [checksum: "md5:00"],
          [aws_sigv4: [access_key_id: "k", secret_access_key: "s", service: :s3]],
          [decode_json: [keys: :atoms]],
          [into: []],
          [plug: fn conn -> Plug.Conn.send_resp(conn, 202, "") end],
          [adapter: fn request -> {request, Req.Response.new(status: 202)} end],
          [plugins: [&Req.Request.put_header(&1, "x-plugin", "1")]],
          [an_option_a_plugin_registers: 1]
        ] do
      Req.default_options(options)
      assert {options, post(port, "/ok")} == {options, {:ok, @reply}}
      assert {options, requests()} == {options, [plain]}
    end
  end

  # One test for each entry of the client's `@connection_options`. Each goes red
  # when its own entry is taken off that list.

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "the global :connect_options is used: a proxy", %{port: port} do
    proxy = start_server(:proxy)
    Req.default_options(connect_options: [proxy: {:http, "127.0.0.1", proxy, []}])
    assert {:ok, @reply} = post(port, "/ok")
    assert [%{who: :proxy}] = requests()
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "the global :finch is used: a shared pool", %{port: port} do
    start_supervised!({Finch, name: __MODULE__.Pool})
    report([:finch, :request, :start])
    Req.default_options(finch: __MODULE__.Pool)
    assert {:ok, @reply} = post(port, "/ok")
    assert_received {:telemetry, %{name: __MODULE__.Pool}}
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "the global :inet6 is used: a server that listens on ::1 only" do
    port = start_server(:ipv6, {0, 0, 0, 0, 0, 0, 0, 1})
    Req.default_options(inet6: true)
    assert {:ok, @reply} = post_to("http://localhost:#{port}/ok")
    assert [%{who: :ipv6}] = requests()
  end

  # Req passes it on only beside `:connect_options` or `:inet6`, which make it
  # start a pool of its own.
  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "the global :pool_max_idle_time is used: an idle pool is stopped", %{port: port} do
    report([:finch, :pool_max_idle_time_exceeded])
    Req.default_options(connect_options: [timeout: 5_000], pool_max_idle_time: 20)
    assert {:ok, @reply} = post(port, "/ok")
    assert_receive {:telemetry, %{port: ^port}}, 2_000
  end

  # The pool's one connection is taken and not given back. Without the option the
  # client would wait for Finch's default, 5 seconds, which is past the 2 here.
  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "the global :pool_timeout is used: a full pool is given up on", %{port: port} do
    start_supervised!({Finch, name: __MODULE__.Pool, pools: %{default: [size: 1]}})
    url = "http://127.0.0.1:#{port}/hold"
    holder = Task.async(fn -> Finch.request(Finch.build(:get, url), __MODULE__.Pool) end)
    assert_receive {:held, server}, 2_000

    Req.default_options(finch: __MODULE__.Pool, pool_timeout: 20)

    {outcome, _log} =
      with_log(fn ->
        client = Task.async(fn -> exit_reason(fn -> post(port, "/ok") end) end)
        Task.yield(client, 2_000) || Task.shutdown(client, :brutal_kill)
      end)

    send(server, :release)
    Task.await(holder)
    assert {:ok, reason} = outcome
    assert inspect(reason) =~ "unable to provide a connection within the timeout"
    assert [%{path: "/hold"}] = requests()
  end

  # The path is relative because a socket path has room for about 100 bytes, and
  # TMPDIR can be longer than that.
  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "the global :unix_socket is used: a server with no TCP port" do
    File.mkdir_p!("tmp")
    path = "tmp/mes255-#{System.pid()}.sock"
    on_exit(fn -> File.rm(path) end)
    start_server(:unix, {:local, path})
    Req.default_options(unix_socket: path)
    assert {:ok, @reply} = post_to("http://localhost/ok")
    assert [%{who: :unix}] = requests()
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check sets an application-wide HTTP client option: the pinned harness (0.2.0-alpha.11) starts the client as a program and observes only the HTTP requests it receives"
  test "a repeated :headers name keeps both field lines", %{port: port} do
    assert {:ok, @reply} = post(port, "/ok", [{"x-dup", "1"}, {"x-dup", "2"}])
    assert [request] = requests()

    assert [{"x-dup", "1"}, {"x-dup", "2"}] =
             Enum.filter(request.headers, &match?({"x-dup", _}, &1))
  end

  @doc false
  def report(_event, _measurements, meta, test), do: send(test, {:telemetry, meta})

  defp report(event) do
    handler = {__MODULE__, make_ref()}
    :ok = :telemetry.attach(handler, event, &__MODULE__.report/4, self())
    on_exit(fn -> :telemetry.detach(handler) end)
  end

  # Finch raises on a full pool, inside the transport, so the transport exits.
  defp exit_reason(fun) do
    Process.flag(:trap_exit, true)
    catch_exit(fun.())
  end

  defp post(port, path, extra \\ []), do: post_to("http://127.0.0.1:#{port}#{path}", extra)

  defp post_to(url, extra \\ []) do
    {:ok, transport} =
      HTTPClient.start_link(
        owner: self(),
        url: url,
        headers: [{"authorization", "Bearer decoy-caller"} | extra]
      )

    sent = HTTPClient.send_message(transport, @message)
    :ok = HTTPClient.close(transport)

    receive do
      {:mcp_message, reply} -> {sent, reply}
    after
      0 -> sent
    end
  end

  defp requests do
    receive do
      {:request, request} -> [request | requests()]
    after
      0 -> []
    end
  end

  defp start_server(who, ip \\ {127, 0, 0, 1}) do
    test = self()

    plug = fn conn, _opts ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)

      send(
        test,
        {:request,
         %{
           who: who,
           method: conn.method,
           path: conn.request_path,
           query: conn.query_string,
           headers: conn.req_headers,
           body: body
         }}
      )

      if conn.path_info == ["hold"], do: hold(test)
      respond(conn, conn.path_info)
    end

    {pid, port} =
      Listener.bandit!(plug: plug, port: 0, ip: ip, startup_log: false)

    on_exit(fn -> stop(pid) end)
    port
  end

  defp hold(test) do
    send(test, {:held, self()})

    receive do
      :release -> :ok
    end
  end

  defp respond(conn, ["503"]), do: Plug.Conn.send_resp(conn, 503, "busy")

  defp respond(conn, ["307", port]) do
    conn
    |> Plug.Conn.put_resp_header("location", "http://127.0.0.1:#{port}/ok")
    |> Plug.Conn.send_resp(307, "")
  end

  defp respond(conn, _path) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(200, Jason.encode!(@reply))
  end

  # The listener is linked to the test process, so it may already be stopping.
  defp stop(pid) do
    Supervisor.stop(pid)
  catch
    :exit, _ -> :ok
  end
end
