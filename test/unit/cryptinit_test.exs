defmodule NervesSign.CryptinitTest do
  # Reads and sets application env.
  use ExUnit.Case, async: false

  alias NervesSign.Cryptinit

  @moduletag :tmp_dir

  # A stand-in for GitHub's archive: one top-level directory holding src/.
  defp archive(dir) do
    root = Path.join(dir, "nerves_cryptinit-abc123")
    File.mkdir_p!(Path.join(root, "src"))
    File.write!(Path.join(root, "src/Makefile"), "init:\n")
    tarball = Path.join(dir, "archive.tar.gz")
    {_, 0} = System.cmd("tar", ["-czf", tarball, "-C", dir, "nerves_cryptinit-abc123"])
    sha256 = :sha256 |> :crypto.hash(File.read!(tarball)) |> Base.encode16(case: :lower)
    {"file://" <> tarball, sha256}
  end

  test "fetch!/3 verifies and extracts the archive into place", %{tmp_dir: dir} do
    {url, sha256} = archive(dir)
    dest = Path.join(dir, "cache/abc123")

    assert Cryptinit.fetch!(url, sha256, dest) == dest
    assert File.read!(Path.join(dest, "src/Makefile")) == "init:\n"
    assert File.ls!(Path.join(dir, "cache")) == ["abc123"]
  end

  test "fetch!/3 refuses an archive with the wrong SHA-256 and caches nothing",
       %{tmp_dir: dir} do
    {url, _sha256} = archive(dir)
    dest = Path.join(dir, "cache/abc123")

    assert_raise Mix.Error, ~r/wrong SHA-256/, fn ->
      Cryptinit.fetch!(url, String.duplicate("0", 64), dest)
    end

    assert File.ls!(Path.join(dir, "cache")) == []
  end

  test "a cryptinit_source override counts as available", %{tmp_dir: dir} do
    File.mkdir_p!(Path.join(dir, "src"))
    Application.put_env(:nerves_sign, :cryptinit_source, dir)
    on_exit(fn -> Application.delete_env(:nerves_sign, :cryptinit_source) end)

    assert Cryptinit.available?()
  end
end
