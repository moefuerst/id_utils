defmodule IDUtils.Schemes.PMCID do
  @moduledoc """
  PMCID (PubMed Central reference number) scheme.

  See https://www.wikidata.org/wiki/Q11801904 and https://www.wikidata.org/wiki/Property:P932
  """
  @moduledoc since: "0.2.0"

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [strip_trailing_slash: 1]

  @curie_prefix "pmc:"

  @resolver_host "pmc.ncbi.nlm.nih.gov"
  @resolver_path "/articles/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "http://pmc.ncbi.nlm.nih.gov/articles/",
    "https://www.ncbi.nlm.nih.gov/pmc/articles/",
    "http://www.ncbi.nlm.nih.gov/pmc/articles/"
  ]

  # Callbacks

  @doc """
  Checks whether a string is a PMCID.

  ## Examples

      iex> IDUtils.Schemes.PMCID.match?("PMC2631623")
      true

      iex> IDUtils.Schemes.PMCID.match?("2631623")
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
  Normalizes a PMCID.

  ## Examples

      iex> IDUtils.Schemes.PMCID.normalize("pmc:PMC2631623")
      {:ok, "PMC2631623"}

      iex> IDUtils.Schemes.PMCID.normalize("http://pmc.ncbi.nlm.nih.gov/articles/PMC2631623/")
      {:ok, "PMC2631623"}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    case parse(string) do
      {:ok, id} -> {:ok, id}
      :error -> {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given PMCID.

  ## Examples

      iex> IDUtils.Schemes.PMCID.build_curie("PMC2631623")
      "pmc:PMC2631623"
  """
  @impl IDUtils.Scheme
  def build_curie(pmcid) when is_binary(pmcid) do
    @curie_prefix <> pmcid
  end

  @doc """
  Builds a URI for the given PMCID.

  ## Examples

      iex> IDUtils.Schemes.PMCID.build_uri("PMC2631623")
      %URI{scheme: "https", host: "pmc.ncbi.nlm.nih.gov", path: "/articles/PMC2631623", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(pmcid) when is_binary(pmcid) do
    %URI{host: @resolver_host, path: @resolver_path <> pmcid, port: 443, scheme: "https"}
  end

  # Private helpers

  defguardp is_ngroup(a, b, c, d)
            when a in ?0..?9 and b in ?0..?9 and c in ?0..?9 and d in ?0..?9

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp parse(unquote(url) <> rest), do: pmcid(strip_trailing_slash(rest), <<>>)
    defp parse(unquote(String.upcase(url, :ascii)) <> rest), do: pmcid(strip_trailing_slash(rest), <<>>)
  end

  defp parse("pmc: " <> rest), do: pmcid(rest, <<>>)
  defp parse("pmc:" <> rest), do: pmcid(rest, <<>>)
  defp parse("PMC: " <> rest), do: pmcid(rest, <<>>)
  defp parse("PMC:" <> rest), do: pmcid(rest, <<>>)
  defp parse("PMC " <> rest), do: pmcid(rest, <<>>)
  defp parse("PMCID: " <> rest), do: pmcid(rest, <<>>)
  defp parse("PMCID:" <> rest), do: pmcid(rest, <<>>)
  defp parse("PMCID " <> rest), do: pmcid(rest, <<>>)
  defp parse(string), do: pmcid(string, <<>>)

  defp pmcid("PMC" <> rest, <<>> = acc) do
    digits(rest, <<acc::binary, "PMC">>)
  end

  defp pmcid(_, _), do: :error

  # no leading zero
  defp digits(<<c, rest::binary>>, <<>> = acc) when c in ?1..?9 do
    digits(rest, <<acc::binary, c>>)
  end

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
