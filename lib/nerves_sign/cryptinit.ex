defmodule NervesSign.Cryptinit do
  @moduledoc """
  Build the nerves_cryptinit `init` binary from source (static, musl).

  We build from source rather than trusting a prebuilt — and because the init
  has to live inside the signed boot.img anyway.

  The source is a pinned nerves_cryptinit archive from GitHub, checked against
  its SHA-256 and cached under `_build`. Point at a local checkout instead,
  e.g. while working on nerves_cryptinit itself:

      config :nerves_sign, cryptinit_source: "/path/to/nerves_cryptinit"
  """
  require Logger

  # A tag or commit of nerves_cryptinit, and the SHA-256 of GitHub's .tar.gz
  # archive of it. Change both together.
  @ref "16e626494e04aecc7932fd78e287d7c58b696e72"
  @sha256 "b58f949c27efc2e5af86455aee3c820814c708c1db33e174ad41d011b303eedd"
  @archives "https://github.com/underjord/nerves_cryptinit/archive"

  @doc """
  Build cryptinit's `init` with the given toolchain `%{cc, strip}` and return
  the path to the stripped static binary.
  """
  @spec build(%{cc: Path.t(), strip: Path.t()}) :: Path.t()
  def build(%{cc: cc, strip: strip}) do
    src = Path.join(source_dir(), "src")
    Logger.info("nerves_sign: building cryptinit init (#{src})")

    env = NervesSign.Build.clean_env()
    {_, 0} = System.cmd("make", ["-C", src, "clean"], stderr_to_stdout: true, env: env)

    args = ["-C", src, "CC=#{cc}", "CFLAGS=-Wall -Wextra -Os", "LDFLAGS=-static"]

    case System.cmd("make", args, stderr_to_stdout: true, env: env) do
      {_, 0} ->
        init = Path.join(src, "init")
        {_, 0} = System.cmd(strip, [init])
        init

      {out, code} ->
        Mix.raise("nerves_sign: cryptinit build failed (#{code}):\n#{out}")
    end
  end

  @doc """
  Whether the source can be used without going to the network: the
  `:cryptinit_source` override, or the pinned archive already in the cache.
  """
  @spec available?() :: boolean()
  def available?(), do: File.dir?(Path.join(override() || cache_dir(), "src"))

  defp source_dir() do
    case override() do
      nil ->
        if File.dir?(Path.join(cache_dir(), "src")),
          do: cache_dir(),
          else: fetch!("#{@archives}/#{@ref}.tar.gz", @sha256, cache_dir())

      dir ->
        File.dir?(Path.join(dir, "src")) ||
          Mix.raise("nerves_sign: cryptinit_source #{dir} has no src/ directory")

        dir
    end
  end

  defp override() do
    case Application.get_env(:nerves_sign, :cryptinit_source) do
      nil -> nil
      dir -> Path.expand(dir)
    end
  end

  # Public (undocumented) for testing against a local file:// URL.
  @doc false
  @spec fetch!(String.t(), String.t(), Path.t()) :: Path.t()
  def fetch!(url, sha256, dest) do
    Logger.info("nerves_sign: fetching nerves_cryptinit #{url}")

    # Extracted next to the cache entry and renamed into place when complete,
    # so an interrupted fetch never looks cached.
    tmp = dest <> ".tmp"
    tarball = dest <> ".tar.gz"
    File.rm_rf!(tmp)
    File.mkdir_p!(tmp)

    case System.cmd("curl", ["-fSL", url, "-o", tarball], stderr_to_stdout: true) do
      {_, 0} -> :ok
      {out, code} -> Mix.raise("nerves_sign: nerves_cryptinit download failed (#{code}):\n#{out}")
    end

    actual = :sha256 |> :crypto.hash(File.read!(tarball)) |> Base.encode16(case: :lower)

    if actual != sha256 do
      File.rm_rf!(tmp)
      File.rm!(tarball)

      Mix.raise("""
      nerves_sign: the nerves_cryptinit archive has the wrong SHA-256.
        url:      #{url}
        expected: #{sha256}
        actual:   #{actual}
      """)
    end

    {_, 0} = System.cmd("tar", ["-xzf", tarball, "-C", tmp, "--strip-components=1"])
    File.rm!(tarball)
    File.rm_rf!(dest)
    File.rename!(tmp, dest)
    dest
  end

  defp cache_dir(), do: Path.join([build_root(), "nerves_sign", "cryptinit", @ref])

  defp build_root() do
    if function_exported?(Mix.Project, :build_path, 0) and Mix.Project.get(),
      do: Mix.Project.build_path(),
      else: Path.join(File.cwd!(), "_build")
  end
end
