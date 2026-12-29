defmodule IDUtils.Schemes.PMID do
  @moduledoc """
  PMID (PubMed identifier) scheme.

  See https://www.wikidata.org/wiki/Property:P698
  """
  @moduledoc since: "0.2.0"

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [strip_trailing_slash: 1]

  @curie_prefix "pubmed:"

  @resolver_host "pubmed.ncbi.nlm.nih.gov"
  @resolver_path "/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "http://pubmed.ncbi.nlm.nih.gov/"
  ]

  # Callbacks

  @doc """
  Checks whether a string is a PMID.

  > #### Limited significance {: .warning}
  > A PMID is an integer value starting from `1`, there are no additional constraints (this
  > implementation caps it at 8 digits based on current information from Wikidata). Many digit
  > sequences will "match" as a PMID.

  ## Examples

      iex> IDUtils.Schemes.PMID.match?("37805873")
      true

      iex> IDUtils.Schemes.PMID.match?("821120821273")
      false
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    case parse(string) do
      {:ok, _id} -> true
      :error -> false
    end
  end

  @doc """
  Normalizes a PMID.

  ## Examples

      iex> IDUtils.Schemes.PMID.normalize("pmid:43186684")
      {:ok, "43186684"}

      iex> IDUtils.Schemes.PMID.normalize("https://pubmed.ncbi.nlm.nih.gov/43186684/")
      {:ok, "43186684"}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    case parse(string) do
      {:ok, id} -> {:ok, id}
      :error -> {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given PMID.

  ## Examples

      iex> IDUtils.Schemes.PMID.build_curie("12082125")
      "pubmed:12082125"
  """
  @impl IDUtils.Scheme
  def build_curie(pmid) when is_binary(pmid) do
    @curie_prefix <> pmid
  end

  @doc """
  Builds a URI for the given PMID.

  ## Examples

      iex> IDUtils.Schemes.PMID.build_uri("12082125")
      %URI{scheme: "https", host: "pubmed.ncbi.nlm.nih.gov", path: "/12082125", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(pmid) when is_binary(pmid) do
    %URI{host: @resolver_host, path: @resolver_path <> pmid, port: 443, scheme: "https"}
  end

  # Private helpers

  defguardp is_ngroup(a, b, c, d)
            when a in ?0..?9 and b in ?0..?9 and c in ?0..?9 and d in ?0..?9

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp parse(unquote(url) <> rest), do: pmid(strip_trailing_slash(rest), <<>>)
    defp parse(unquote(String.upcase(url, :ascii)) <> rest), do: pmid(strip_trailing_slash(rest), <<>>)
  end

  defp parse("pubmed: " <> rest), do: pmid(rest, <<>>)
  defp parse("pubmed:" <> rest), do: pmid(rest, <<>>)
  defp parse("pmid: " <> rest), do: pmid(rest, <<>>)
  defp parse("pmid:" <> rest), do: pmid(rest, <<>>)
  defp parse("PMID: " <> rest), do: pmid(rest, <<>>)
  defp parse("PMID:" <> rest), do: pmid(rest, <<>>)
  defp parse("PMID " <> rest), do: pmid(rest, <<>>)
  defp parse("PUBMED " <> rest), do: pmid(rest, <<>>)
  defp parse(string), do: pmid(string, <<>>)

  # assume a length of 1-8 digits as per https://www.wikidata.org/wiki/Property:P698
  # wikidata maintains their format constraint regex to account for the range of allocated ids.
  # this is current as of late 2026, and should be checked regularly.
  #
  # no leading zero.
  defp pmid(<<c, rest::binary>> = value, <<>> = acc) when byte_size(value) in 1..8 and c in ?1..?9 do
    digits(rest, <<acc::binary, c>>)
  end

  defp pmid(_, _), do: :error

  defp digits(<<a, b, c, d, rest::binary>>, acc) when is_ngroup(a, b, c, d) do
    digits(rest, <<acc::binary, a, b, c, d>>)
  end

  defp digits(<<c, rest::binary>>, acc) when c in ?0..?9 do
    digits(rest, <<acc::binary, c>>)
  end

  defp digits(<<>>, acc) do
    {:ok, acc}
  end

  defp digits(_, _), do: :error
end
