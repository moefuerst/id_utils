defmodule IDUtils.Schemes.HandleTest do
  use ExUnit.Case, async: true

  alias IDUtils.Schemes.Handle

  doctest Handle

  describe "match?/1" do
    test "rejects nonempty naming authority segments and a nonempty local name" do
      for value <- ["/name", ".20/name", "20..500/name", "20./name", "20.@/name", "20.500/"] do
        refute Handle.match?(value)
      end
    end
  end

  describe "normalize/1" do
    test "preserves the local name byte for byte" do
      local_name = :binary.copy(<<0, 255, ?/, ?., ?@>>, 1024)
      handle = "20.500.12345/" <> local_name
      wrapped = "https://hdl.handle.net/" <> handle

      assert Handle.normalize(wrapped) == {:ok, handle}
    end

    test "recovers the canonical form from the URL representation" do
      for handle <- ["20.1000/a#b", "20.1000/a%23b", "20.1000/a b", "20.1000/ü"] do
        url = URI.to_string(Handle.build_uri(handle))

        assert Handle.normalize(url) == {:ok, handle}
      end
    end

    test "decodes percent-escapes in URL-shaped input" do
      assert Handle.normalize("https://hdl.handle.net/20.1000/a%23b") == {:ok, "20.1000/a#b"}
    end

    test "takes percent in input that is not URL-shaped literally" do
      assert Handle.normalize("20.1000/a%23b") == {:ok, "20.1000/a%23b"}
      assert Handle.normalize("hdl:20.1000/a%23b") == {:ok, "20.1000/a%23b"}
    end
  end
end
