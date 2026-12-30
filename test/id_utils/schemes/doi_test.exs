defmodule IDUtils.Schemes.DOITest do
  use IDUtils.FixtureCase, async: true
  use ExUnitProperties

  alias IDUtils.Schemes.DOI

  @fixtures %{
    sampled_dois: ["schemes", "doi_samples.jsonc"]
  }

  @label_representations ["", "doi:", "info:doi/", "urn:doi:"]
  @url_representations ["https://doi.org/", "http://dx.doi.org/", "doi.org/"]

  # ascii repertoire of a suffix: alphanumerics, the chars rfc 3986 permits unencoded in a path,
  # and the ones it doesn't
  @suffix_chars [?a..?z, ?A..?Z, ?0..?9] ++ ~c"-._~!$&'()*+,;=:@/" ++ ~c"\"#%<>?[]^`{|}\\"

  doctest DOI

  describe "match?/1" do
    test "matches a string that conforms to the scheme" do
      identifier = "10.1000/1234"

      assert DOI.match?(identifier) == true
    end

    test "rejects a missing slash" do
      identifier = "10.10001234"

      refute DOI.match?(identifier)
    end

    test "rejects an empty suffix" do
      identifier = "10.1000/"

      refute DOI.match?(identifier)
    end

    test "rejects a prefix without the DOI namespace" do
      # prefix without "10." is currently not matched, see doi module docs.
      identifier = "15434/1234"

      refute DOI.match?(identifier)
    end

    test "matches registrant code with subdivisions" do
      for identifier <- [
            "10.1000.01/1234",
            "10.1000.01.01/1234",
            "10.12.00.01.01/1234"
          ] do
        assert DOI.match?(identifier)
      end
    end

    test "rejects a missing registrant code" do
      for identifier <- ["10/1234", "10./1234"] do
        refute DOI.match?(identifier)
      end
    end

    test "rejects registrant code ending in a dot" do
      identifier = "10.1000./1234"

      refute DOI.match?(identifier)
    end

    test "rejects consecutive dots in the registrant code" do
      for identifier <- [
            "10.1000..10/1234",
            "10.1000..0010/1234",
            "10.1000.00..10/1234"
          ] do
        refute DOI.match?(identifier)
      end
    end

    test "rejects chars that are not number or dot in the registrant code" do
      for identifier <- [
            "10.absd/1234",
            "10.ab.sd/1234",
            "10.1000a/1234"
          ] do
        refute DOI.match?(identifier)
      end
    end

    test "rejects whitespace" do
      for identifier <- [
            " 10.1000/1234",
            "10.1000/1234 ",
            "10 .1000/1234",
            "10. 1000/1234",
            "10.10 00/1234",
            "10.1000/12 34",
            "10.1000 /1234",
            "10.1000/ 1234",
            "10.1000. 01/1234"
          ] do
        refute DOI.match?(identifier)
      end
    end

    test "rejects a trailing newline" do
      identifier = "10.1000/1234\n"

      refute DOI.match?(identifier)
    end

    test "matches sampled real-world DOIs" do
      failures =
        sampled_dois()
        |> Enum.map(&input/1)
        |> Enum.reject(&DOI.match?/1)

      assert failures == []
    end

    property "matches generated DOIs" do
      check all(input <- valid_doi([:representation, :permissive])) do
        assert DOI.match?(input)
      end
    end
  end

  describe "normalize/1" do
    test "strips prefixes and returns the canonical DOI" do
      result = DOI.normalize("https://doi.org/10.1000/ABC")

      assert result == {:ok, "10.1000/abc"}
    end

    property "produces a result that match?/1 matches as a DOI" do
      check all(input <- valid_doi([:representation, :permissive])) do
        # sanity check
        assert DOI.match?(input)

        assert {:ok, normalized} = DOI.normalize(input)
        assert DOI.match?(normalized)
      end
    end

    property "is idempotent" do
      check all(input <- valid_doi([:representation, :permissive])) do
        {:ok, normalized} = DOI.normalize(input)
        {:ok, result} = DOI.normalize(normalized)

        assert result == normalized
      end
    end

    property "is invariant under changes in label representation" do
      check all(input <- one_of([string(:printable), valid_doi()])) do
        expected = DOI.normalize(input)

        assert DOI.normalize("doi: " <> input) == expected
        assert DOI.normalize("info:doi/" <> input) == expected
        assert DOI.normalize("urn:doi:" <> input) == expected
      end
    end

    property "is invariant under changes in URL representation" do
      check all(input <- one_of([string(:printable), valid_doi()])) do
        expected = DOI.normalize("https://doi.org/" <> input)

        assert DOI.normalize("http://dx.doi.org/" <> input) == expected
        assert DOI.normalize("doi.org/" <> input) == expected
      end
    end

    property "recovers a canonical DOI from its URL representation" do
      check all(input <- valid_doi([:permissive])) do
        {:ok, canonical} = DOI.normalize(input)
        url = URI.to_string(DOI.build_uri(canonical))

        assert DOI.normalize(url) == {:ok, canonical}
      end
    end

    test "decodes percent-escapes in URL-shaped input" do
      assert DOI.normalize("https://doi.org/10.1000/456%23789") == {:ok, "10.1000/456#789"}
      assert DOI.normalize("https://doi.org/10.1016/f%C3%BC") == {:ok, "10.1016/fü"}
    end

    test "takes percent in input that is not URL-shaped literally" do
      assert DOI.normalize("10.1000/456%23789") == {:ok, "10.1000/456%23789"}
      assert DOI.normalize("doi:10.1000/456%23789") == {:ok, "10.1000/456%23789"}
      assert DOI.normalize("urn:doi:10.1000/456%23789") == {:ok, "10.1000/456%23789"}
    end

    test "folds only ASCII capitals and preserves other suffix bytes" do
      prefix = "10.1.20/"
      suffix = <<"AZ/ÉΩ~", 0x80, 0xFF, "Z">>
      input = "DoI: " <> prefix <> suffix
      expected = prefix <> <<"az/ÉΩ~", 0x80, 0xFF, "z">>

      # sanity check
      assert DOI.match?(input)

      assert DOI.normalize(input) == {:ok, expected}
    end

    test "agrees with sampled real-world DOIs on canonical form" do
      failures =
        sampled_dois()
        |> Enum.map(&input/1)
        |> Enum.reject(fn doi -> match?({:ok, ^doi}, DOI.normalize(doi)) end)

      assert failures == []
    end
  end

  describe "build_uri/1" do
    # `#` and `?` are the critical cases, they would otherwise be reparsed as fragment and query,
    # i.e. silently resolve a different identifier
    test "percent-encodes characters that are not allowed in a URI path" do
      for {doi, expected} <- [
            {"10.1000/456#789", "/10.1000/456%23789"},
            {"10.1000/456?789", "/10.1000/456%3F789"},
            {"10.1234/fü", "/10.1234/f%C3%BC"},
            {"10.1002/(sici)1096-8644(199601)99:1<1::aid-ajpa1>3.0.co;2-x",
             "/10.1002/(sici)1096-8644(199601)99:1%3C1::aid-ajpa1%3E3.0.co;2-x"}
          ] do
        %URI{path: path} = DOI.build_uri(doi)

        assert path == expected
      end
    end

    # a suffix may contain slashes, crossref documents that they are not encoded when resolving.
    # the remaining characters are sub-delims, which rfc 3986 allows in a path.
    test "leaves identifier characters that are allowed in a URI path unencoded" do
      for doi <- ["10.1575/1912/bco-dmo.665253", "10.1000/a!$&'()*+,;=:@~_-.b"] do
        %URI{path: path} = DOI.build_uri(doi)

        assert path == "/" <> doi
      end
    end

    property "builds a URI that a string round-trip leaves unchanged" do
      check all(doi <- valid_doi([:permissive])) do
        uri = DOI.build_uri(doi)
        url = URI.to_string(uri)

        assert {:ok, ^uri} = URI.new(url)
      end
    end

    property "carries the DOI through the URI path" do
      check all(doi <- valid_doi([:permissive])) do
        %URI{path: path} = DOI.build_uri(doi)

        assert URI.decode(path) == "/" <> doi
      end
    end
  end

  # Private helpers

  defp valid_doi(flags \\ []) do
    representation =
      if :representation in flags do
        member_of(@url_representations ++ @label_representations)
      else
        constant("")
      end

    suffix =
      if :permissive in flags do
        permissive_suffix()
      else
        practical_suffix()
      end

    gen all(r <- representation, p <- prefix(), s <- suffix) do
      r <> p <> "/" <> represent(s, r)
    end
  end

  # in an url representation the doi name is encoded. this encodes more than the impl of
  # `build_uri/1`: the generator should not depend on where we draw the line.
  defp represent(suffix, representation) when representation in @url_representations do
    URI.encode(suffix, &URI.char_unreserved?/1)
  end

  defp represent(suffix, _label), do: suffix

  defp prefix do
    gen all(reg <- registrant()) do
      "10." <> reg
    end
  end

  defp registrant do
    code = string([?0..?9], min_length: 4, max_length: 15)
    subdivision = string([?0..?9], min_length: 1, max_length: 4)

    gen all(
          main <- code,
          subs <- one_of([constant([]), list_of(subdivision, min_length: 1, max_length: 5)])
        ) do
      Enum.join([main | subs], ".")
    end
  end

  # conservative suffix: what registrars issue currently
  defp practical_suffix do
    string(
      [?a..?z, ?A..?Z, ?0..?9, ?-, ?., ?_, ?;, ?(, ?), ?/, ?:],
      min_length: 1,
      max_length: 80
    )
  end

  # doi handbook-permissive suffix: any printable unicode, no whitespace
  # biased towards bytes that need special handling in a uri path
  defp permissive_suffix do
    [string(@suffix_chars, length: 1), string(:printable, length: 1)]
    |> one_of()
    |> list_of(min_length: 1, max_length: 80)
    |> map(&Enum.join/1)
    |> map(&String.replace(&1, ~r/\s/u, ""))
    |> filter(&(&1 != ""))
  end

  defp input(vector), do: Map.fetch!(vector, "doi")
end
