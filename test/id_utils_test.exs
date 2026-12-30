defmodule IDUtilsTest do
  use IDUtils.FixtureCase, async: true

  alias IDUtils.Scheme.Catalog

  @fixtures %{
    scheme_cases: ["schemes.jsonc"]
  }

  doctest IDUtils

  describe "detect_schemes/2" do
    test "agrees with fixtures on all valid vectors" do
      for vector <- cases() do
        input = input(vector)
        expected = expected_schemes(vector)

        result = IDUtils.detect_schemes(input)

        assert result == expected
      end
    end
  end

  describe "matches_scheme?/3" do
    test "agrees with fixtures on all valid vectors" do
      for vector <- cases() do
        scheme = expected_best_match(vector)
        input = input(vector)

        assert IDUtils.matches_scheme?(input, scheme)
      end
    end
  end

  describe "normalize/3" do
    test "agrees with fixtures on all valid vectors" do
      for vector <- cases() do
        scheme = expected_best_match(vector)
        input = input(vector)
        expected = canonical(vector)

        {:ok, normalized} = IDUtils.normalize(input, scheme)

        assert normalized == expected
      end
    end

    test "is idempotent" do
      for vector <- cases() do
        scheme = expected_best_match(vector)
        input = input(vector)

        {:ok, normalized} = IDUtils.normalize(input, scheme)
        {:ok, result} = IDUtils.normalize(normalized, scheme)

        assert result == normalized
      end
    end

    test "recovers the canonical form from the URL representation" do
      for vector <- cases() do
        scheme = expected_best_match(vector)
        canonical = canonical(vector)

        if IDUtils.supports?(scheme, :url) do
          url = IDUtils.to_url(canonical, scheme)

          assert IDUtils.normalize(url, scheme) == {:ok, canonical}
        end
      end
    end
  end

  describe "to_curie/3" do
    test "raises for a scheme without CURIE representation" do
      assert_raise ArgumentError, ~r/scheme :urn has no :curie representation/, fn ->
        IDUtils.to_curie("urn:nbn:fi-fe19981001", :urn)
      end
    end
  end

  describe "to_uri/3" do
    test "agrees with fixtures on all valid vectors" do
      for vector <- cases() do
        scheme = expected_best_match(vector)
        canonical = canonical(vector)
        expected = Map.fetch!(vector, "url")

        if IDUtils.supports?(scheme, :uri) do
          uri = IDUtils.to_uri(canonical, scheme)

          assert URI.to_string(uri) == expected
        end
      end
    end

    test "raises for a scheme without URI representation" do
      assert_raise ArgumentError, ~r/scheme :issn has no :uri representation/, fn ->
        IDUtils.to_uri("2049-3630", :issn)
      end
    end
  end

  describe "to_url/3" do
    test "renders URLs that parse back into the URI they were built from" do
      for vector <- cases() do
        scheme = expected_best_match(vector)
        canonical = canonical(vector)
        expected = Map.fetch!(vector, "url")

        if IDUtils.supports?(scheme, :url) do
          url = IDUtils.to_url(canonical, scheme)
          uri = IDUtils.to_uri(canonical, scheme)

          assert url == expected
          assert {:ok, ^uri} = URI.new(url)
        end
      end
    end

    test "raises for a scheme without URL representation" do
      assert_raise ArgumentError, ~r/scheme :issn has no :url representation/, fn ->
        IDUtils.to_url("2049-3630", :issn)
      end
    end

    test "raises for a scheme outside the catalog" do
      catalog = Keyword.delete(Catalog.all(), :doi)

      assert_raise ArgumentError, ~r/undefined scheme :doi/, fn ->
        IDUtils.to_url("10.5802/crmath.827", :doi, catalog: catalog)
      end
    end
  end

  describe "supports?/3" do
    test "reports representations backed by an optional callback" do
      assert IDUtils.supports?(:doi, :curie)
      assert IDUtils.supports?(:doi, :uri)
      assert IDUtils.supports?(:doi, :url)
    end

    test "returns false for a representation the scheme does not implement" do
      refute IDUtils.supports?(:urn, :curie)
      refute IDUtils.supports?(:issn, :uri)
      refute IDUtils.supports?(:issn, :url)
    end

    test "returns false for a scheme not in the catalog" do
      catalog = Keyword.delete(Catalog.all(), :doi)

      refute IDUtils.supports?(:doi, :url, catalog: catalog)
      refute IDUtils.supports?(:nonexistent, :url)
    end
  end

  # Private helpers

  # drops test cases that reference a scheme not (yet) available in the catalog
  defp cases do
    available = MapSet.new(Catalog.names(), &to_string/1)

    Enum.filter(scheme_cases(), fn %{"matches" => matches} ->
      Enum.all?(matches, &MapSet.member?(available, &1))
    end)
  end

  defp input(vector) do
    Map.fetch!(vector, "input")
  end

  defp canonical(vector) do
    Map.fetch!(vector, "canonical")
  end


  defp expected_schemes(vector) do
    vector
    |> Map.fetch!("matches")
    |> Enum.map(&String.to_existing_atom/1)
  end

  defp expected_best_match(vector) do
    vector
    |> Map.fetch!("matches")
    |> Enum.at(0)
    |> String.to_existing_atom()
  end
end
