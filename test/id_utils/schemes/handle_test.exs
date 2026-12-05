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
  end
end
