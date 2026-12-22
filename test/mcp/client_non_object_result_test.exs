defmodule MCP.ClientNonObjectResultTest do
  @moduledoc """
  MES-221: a reply whose `result` is not a JSON object fails its caller at once
  with `{:error, {:malformed_result, term}}`, and the client lives.

  `basic/index.mdx` and the 2026-07-28 schema make a result an object, but the
  decoder checks only that the key is there, and it reads `error: null` with no
  result as a success. The term then raised inside `MCP.Client` on a
  `tools/call` and on a `server/discover`, which killed the client and every
  other pending request. Every other kind handed it to the caller as
  `{:ok, term}`.

  Every reply here crosses real Streamable HTTP (Bandit on 127.0.0.1). A call
  gives up after 5 s and the client's own request timeout is 60 s, so an answer
  is never the client's timeout.
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias MCP.Client
  alias MCP.Test.HTTPErrorStubPlug
  alias MCP.Test.Listener
  alias MCP.Transport.StreamableHTTP.Client, as: HTTPClient

  @prompts %{"resultType" => "complete", "prompts" => [%{"name" => "p"}]}
  @resources %{"resultType" => "complete", "resources" => [%{"uri" => "u:r", "name" => "r"}]}

  describe "a tools/call reply with no object result, while another request is pending" do
    @tag oc: :none
    @tag oc_reason: "no OC client scenario sends a reply whose result is null"
    @tag :etcc
    test "200 with result null: the caller fails, the client lives, the other request completes" do
      assert_only_the_call_fails(200, %{"result" => nil})
    end

    @tag oc: :none
    @tag oc_reason: "no OC client scenario sends a reply whose error is null"
    @tag :etcc
    test "200 with error null and no result: the same" do
      assert_only_the_call_fails(200, %{"error" => nil})
    end

    @tag oc: :none
    @tag oc_reason: "no OC client scenario sends a 4xx whose error is null"
    @tag :etcc
    test "400 with error null and the request's own id: the same" do
      assert_only_the_call_fails(400, %{"error" => nil})
    end
  end

  @tag oc: :none
  @tag oc_reason: "no OC client scenario sends a reply whose result is not an object"
  test "every other non-object result fails a tools/call with the term that arrived" do
    terms = ["oops", 5, 1.5, true, false, [], [%{"content" => []}]]

    outcomes =
      for term <- terms do
        client = stub_client(fn message -> json(200, message, %{"result" => term}) end)
        {quietly(fn -> Client.call_tool(client, "t", %{}, timeout: 5_000) end), alive?(client)}
      end

    assert outcomes == for(term <- terms, do: {{:error, {:malformed_result, term}}, true})
  end

  @tag oc: :none
  @tag oc_reason: "no OC client scenario sends a reply whose result is null"
  test "a null result fails every other kind of request the same way" do
    calls = [
      connect: &Client.connect(&1, 5_000),
      list_tools: &Client.list_tools(&1, timeout: 5_000),
      list_resources: &Client.list_resources(&1, timeout: 5_000),
      read_resource: &Client.read_resource(&1, "u:r", timeout: 5_000),
      list_resource_templates: &Client.list_resource_templates(&1, timeout: 5_000),
      list_prompts: &Client.list_prompts(&1, timeout: 5_000),
      get_prompt: &Client.get_prompt(&1, "p", %{}, timeout: 5_000),
      complete: &Client.complete(&1, %{}, %{}, timeout: 5_000),
      list_all_tools: &Client.list_all_tools(&1, timeout: 5_000),
      list_all_resources: &Client.list_all_resources(&1, timeout: 5_000),
      list_all_resource_templates: &Client.list_all_resource_templates(&1, timeout: 5_000),
      list_all_prompts: &Client.list_all_prompts(&1, timeout: 5_000)
    ]

    outcomes =
      for {name, call} <- calls do
        client = stub_client(fn message -> json(200, message, %{"result" => nil}) end)
        {name, quietly(fn -> call.(client) end), alive?(client)}
      end

    assert outcomes ==
             for({name, _} <- calls, do: {name, {:error, {:malformed_result, nil}}, true})
  end

  # The prompts/list is answered 202, which leaves it pending. The tools/call is
  # then answered with the reply under test. A resources/list comes last, and its
  # SSE body answers the prompts/list too, so both completing shows that the
  # client, and the request it already had pending, outlived the reply.
  defp assert_only_the_call_fails(status, reply) do
    pending = :atomics.new(1, [])

    client =
      stub_client(fn
        %{"method" => "prompts/list", "id" => id} ->
          :atomics.put(pending, 1, id)
          {202, [], ""}

        %{"method" => "tools/call"} = message ->
          json(status, message, reply)

        %{"method" => "resources/list", "id" => id} ->
          sse([{:atomics.get(pending, 1), @prompts}, {id, @resources}])
      end)

    other = Task.async(fn -> Client.list_prompts(client, timeout: 5_000) end)
    assert_receive {:stub_posted, %{"method" => "prompts/list"}}, 5_000

    assert {:error, {:malformed_result, nil}} =
             quietly(fn -> Client.call_tool(client, "t", %{}, timeout: 5_000) end)

    assert alive?(client)
    assert {:ok, @resources} == Client.list_resources(client, timeout: 5_000)
    assert {:ok, @prompts} == Task.await(other)
  end

  # Unlinked, so a client that dies fails the assertion rather than the test
  # process, and a call into a dead client is an outcome like any other.
  defp stub_client(respond) do
    {server, port} =
      Listener.bandit!(
        plug: {HTTPErrorStubPlug, test: self(), respond: respond},
        port: 0,
        ip: {127, 0, 0, 1},
        startup_log: false
      )

    {:ok, client} =
      Client.start_link(
        transport: {HTTPClient, url: "http://127.0.0.1:#{port}/"},
        client_info: %{name: "c", version: "0"},
        request_timeout: 60_000
      )

    Process.unlink(client)

    on_exit(fn ->
      if Process.alive?(client), do: GenServer.stop(client)
      if Process.alive?(server), do: Process.exit(server, :normal)
    end)

    client
  end

  defp quietly(call) do
    {result, _log} =
      with_log(fn ->
        try do
          call.()
        catch
          kind, reason -> {kind, reason}
        end
      end)

    result
  end

  # Answered by the client itself, so everything sent before it was handled.
  defp alive?(client) do
    Client.status(client) == :ready
  catch
    :exit, _ -> false
  end

  defp json(status, %{"id" => id}, reply),
    do: {status, [{"content-type", "application/json"}], Jason.encode!(envelope(id, reply))}

  defp sse(replies) do
    body =
      for {id, result} <- replies,
          do: "event: message\ndata: #{Jason.encode!(envelope(id, %{"result" => result}))}\n\n"

    {200, [{"content-type", "text/event-stream"}], IO.iodata_to_binary(body)}
  end

  defp envelope(id, reply), do: Map.merge(%{"jsonrpc" => "2.0", "id" => id}, reply)
end
