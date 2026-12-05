defmodule IDUtils.Schemes.OpenAlexTest do
  use ExUnit.Case, async: true

  alias IDUtils.Schemes.OpenAlex

  @prefixes [
    "",
    "https://openalex.org/",
    "https://openalex.org/works/",
    "http://openalex.org/",
    "openalex:",
    "openalex: "
  ]

  doctest OpenAlex

  describe "match?/1" do
    test "accepts 4 to 10 digits after stripping the representation prefix" do
      for length <- 4..10, prefix <- @prefixes do
        digits = "1" <> String.duplicate("0", length - 1)
        input = prefix <> "w" <> digits

        assert OpenAlex.match?(input)
      end
    end

    test "checks digit content and leading zeros within supported lengths" do
      for body <- ["W0123", "W12a4", "W123\n", "W123456789x"], prefix <- @prefixes do
        input = prefix <> body

        refute OpenAlex.match?(input)
      end
    end

    test "rejects unsupported digit counts" do
      for length <- [0, 1, 3, 11, 10_000], prefix <- @prefixes do
        input = prefix <> "W" <> String.duplicate("1", length)

        refute OpenAlex.match?(input)
      end
    end
  end
end
