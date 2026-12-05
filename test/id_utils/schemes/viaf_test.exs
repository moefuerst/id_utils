defmodule IDUtils.Schemes.VIAFTest do
  use ExUnit.Case, async: true

  alias IDUtils.Schemes.VIAF

  @prefixes [
    "",
    "https://viaf.org/viaf/",
    "http://www.viaf.org/viaf/",
    "http://viaf.org/viaf/",
    "viaf: ",
    "viaf:",
    "VIAF: ",
    "VIAF:"
  ]

  doctest VIAF

  describe "match?/1" do
    test "accepts 2 to 9 or 19 to 22 digits after stripping the representation prefix" do
      for length <- Enum.concat(2..9, 19..22), prefix <- @prefixes do
        body = "1" <> String.duplicate("0", length - 1)
        input = prefix <> body

        assert VIAF.match?(input)
      end
    end

    test "checks digit content and leading zeros within supported lengths" do
      for body <- ["01", "1x", "12\n", "123456789012345678x9"], prefix <- @prefixes do
        input = prefix <> body

        refute VIAF.match?(input)
      end
    end

    test "rejects unsupported digit counts" do
      for length <- [0, 1, 23, 10_000] ++ Enum.to_list(10..18), prefix <- @prefixes do
        input = prefix <> String.duplicate("1", length)

        refute VIAF.match?(input)
      end
    end
  end
end
