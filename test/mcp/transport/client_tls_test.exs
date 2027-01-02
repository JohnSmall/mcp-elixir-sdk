defmodule MCP.Transport.StreamableHTTPClientTLSTest do
  @moduledoc """
  MES-255: the Streamable HTTP client over TLS, against a local Bandit listener.

  Every certificate is made when the test runs, by OTP's
  `:public_key.pkix_test_data/1`; none is committed. The client is given the
  test CA the way an application gives it a private CA: Req's global
  `:connect_options`. Those are process-global, so the file is `async: false`.

  Each refusal names its own TLS alert, and the listener reports any request
  that reaches it, so a refusal for another reason is a red test.
  """
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias MCP.Test.Listener
  alias MCP.Transport.StreamableHTTP.Client, as: HTTPClient

  @reply %{"jsonrpc" => "2.0", "id" => 1, "result" => %{}}
  @ec {:namedCurve, :secp256r1}
  @subject_alt_name {2, 5, 29, 17}

  setup do
    before = Req.default_options()
    on_exit(fn -> Req.default_options(before) end)
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check uses TLS: the pinned harness (0.2.0-alpha.11) imports no https, tls or http2 module, and every server URL it gives a client is http://localhost"
  test "a server whose certificate the given CA signed is accepted, over HTTP/1.1" do
    chain = chain("localhost")
    assert {:ok, @reply} = post(start_server(chain), chain[:cacerts])
    assert_received {:request, :"HTTP/1.1"}
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check uses TLS: the pinned harness (0.2.0-alpha.11) imports no https, tls or http2 module, and every server URL it gives a client is http://localhost"
  test "a global protocols: [:http2] carries the request over HTTP/2" do
    chain = chain("localhost")
    assert {:ok, @reply} = post(start_server(chain), chain[:cacerts], protocols: [:http2])
    assert_received {:request, :"HTTP/2"}
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check uses TLS: the pinned harness (0.2.0-alpha.11) imports no https, tls or http2 module, and every server URL it gives a client is http://localhost"
  test "a certificate for another hostname is refused" do
    chain = chain("other.example")
    # OTP versions name this alert differently, so the reason is read from its text.
    assert {_alert, text} = refusal(start_server(chain), chain[:cacerts])
    assert to_string(text) =~ "hostname_check_failed"
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check uses TLS: the pinned harness (0.2.0-alpha.11) imports no https, tls or http2 module, and every server URL it gives a client is http://localhost"
  test "a certificate from a CA the client was not given is refused" do
    other_ca = chain("localhost")[:cacerts]
    assert {:unknown_ca, _text} = refusal(start_server(chain("localhost")), other_ca)
  end

  @tag oc: :none
  @tag oc_reason:
         "no OC client check uses TLS: the pinned harness (0.2.0-alpha.11) imports no https, tls or http2 module, and every server URL it gives a client is http://localhost"
  test "an expired certificate is refused" do
    chain = chain("localhost", validity: {{2001, 1, 1}, {2002, 1, 1}})
    assert {:certificate_expired, _text} = refusal(start_server(chain), chain[:cacerts])
  end

  defp refusal(port, cacerts) do
    {result, _log} = with_log(fn -> post(port, cacerts) end)
    assert {:error, %Req.TransportError{reason: {:tls_alert, alert}}} = result
    refute_received {:request, _protocol}
    alert
  end

  defp post(port, cacerts, connect_options \\ []) do
    Req.default_options(connect_options: [transport_opts: [cacerts: cacerts]] ++ connect_options)

    {:ok, transport} =
      HTTPClient.start_link(owner: self(), url: "https://localhost:#{port}/mcp")

    sent =
      HTTPClient.send_message(transport, %{"jsonrpc" => "2.0", "id" => 1, "method" => "ping"})

    :ok = HTTPClient.close(transport)

    receive do
      {:mcp_message, reply} -> {sent, reply}
    after
      0 -> sent
    end
  end

  # A root CA and a server certificate for `hostname`, both made now.
  defp chain(hostname, peer_options \\ []) do
    names = {:Extension, @subject_alt_name, false, [dNSName: String.to_charlist(hostname)]}

    :public_key.pkix_test_data(%{
      root: [key: @ec, digest: :sha256],
      peer: [key: @ec, digest: :sha256, extensions: [names]] ++ peer_options
    })
  end

  defp start_server(chain) do
    test = self()

    plug = fn conn, _opts ->
      send(test, {:request, Plug.Conn.get_http_protocol(conn)})

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.send_resp(200, Jason.encode!(@reply))
    end

    {pid, port} =
      Listener.bandit!(
        plug: plug,
        scheme: :https,
        port: 0,
        ip: {127, 0, 0, 1},
        startup_log: false,
        thousand_island_options: [
          transport_options: [cert: chain[:cert], key: chain[:key], log_level: :none]
        ]
      )

    on_exit(fn -> stop(pid) end)
    port
  end

  # The listener is linked to the test process, so it may already be stopping.
  defp stop(pid) do
    Supervisor.stop(pid)
  catch
    :exit, _ -> :ok
  end
end
