defmodule MCP.Conformance.Scratch do
  @moduledoc """
  A control script's own directory under the system temporary directory (MES-260).

  `System.unique_integer/1` repeats across VMs, so a name built from it alone was taken by a
  second run, or was already there from an earlier one, and `File.mkdir_p!/1` accepts a
  directory that exists. Here the name holds the VM's pid and 64 random bits, and
  `File.mkdir!/1` refuses a path that exists. The caller removes the directory.
  """

  @doc "Creates and returns a new directory under `System.tmp_dir!/0`."
  @spec dir!(String.t()) :: Path.t()
  def dir!(prefix), do: System.tmp_dir!() |> Path.join(name(prefix)) |> create!()

  @doc "The name `dir!/1` uses: the prefix, this VM's pid and 64 random bits."
  @spec name(String.t()) :: String.t()
  def name(prefix) do
    random = Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
    "#{prefix}_#{System.pid()}_#{random}"
  end

  @doc "Creates `path`, and raises when it exists already."
  @spec create!(Path.t()) :: Path.t()
  def create!(path) do
    File.mkdir!(path)
    path
  end
end
