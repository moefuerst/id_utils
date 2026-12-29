defmodule IDUtils.Schemes.ORCID do
  @moduledoc """
  ORCID (Open Researcher and Contributor ID) scheme.

  See https://support.orcid.org/hc/en-us/articles/360006897674-Structure-of-the-ORCID-Identifier

  > #### ORCID and ISNI {: .info}
  > ORCID’s format is compatible with ISO 27729 that standardises ISNI. ORCID, Inc., the governing
  > nonprofit, is an accredited ISNI Registration Agency, and two reserved numeric blocks within
  > the ISNI range are dedicated to ORCID-issued identifiers. ORCIDs are frequently matched into
  > corresponding ISNI records, however, there is no guarantee
  > [(see)](https://casrai.org/guides/isni-identifier-explained-vs-orcid).
  """

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [strip_trailing_slash: 1]

  alias IDUtils.Checksum
  alias IDUtils.Schemes.ISNI

  @curie_prefix "orcid:"

  @resolver_host "orcid.org"
  @resolver_path "/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "http://orcid.org/",
    "orcid.org/"
  ]

  # Valid ORCID ISNI block ranges
  @original_block 15_000_000..35_000_000
  @additional_block 900_000_000_000..900_100_000_000

  # Callbacks

  @doc """
  Checks whether a string is an ORCID.

  ## Examples

      iex> IDUtils.Schemes.ORCID.match?("0000-0002-1825-0097")
      true

      iex> IDUtils.Schemes.ORCID.match?("https://orcid.org/0000-0002-1694-233X")
      true

      iex> IDUtils.Schemes.ORCID.match?("0000 0002 1825 0097")
      true

      iex> IDUtils.Schemes.ORCID.match?("0008-9999-9999-9996")
      false
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    case parse(string) do
      {:ok, <<base::binary-size(15), check::binary-size(1)>>} ->
        in_valid_block?(base) and check == Checksum.mod_11_2(base)

      :error ->
        false
    end
  end

  @doc """
  Normalizes an ORCID.

  ## Examples

      iex> IDUtils.Schemes.ORCID.normalize("0000-0002-1825-0097")
      {:ok, "0000-0002-1825-0097"}

      iex> IDUtils.Schemes.ORCID.normalize("0000000218250097")
      {:ok, "0000-0002-1825-0097"}

      iex> IDUtils.Schemes.ORCID.normalize("0000 0002 1825 0097")
      {:ok, "0000-0002-1825-0097"}

      iex> IDUtils.Schemes.ORCID.normalize("https://orcid.org/0000-0002-1825-0097")
      {:ok, "0000-0002-1825-0097"}

      iex> IDUtils.Schemes.ORCID.normalize("not-an-orcid")
      {:error, :invalid_identifier}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    case parse(string) do
      {:ok, digits} -> {:ok, format(digits)}
      :error -> {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given ORCID.

  ## Examples

      iex> IDUtils.Schemes.ORCID.build_curie("0000-0002-1825-0097")
      "orcid:0000-0002-1825-0097"
  """
  @doc since: "0.2.0"
  @impl IDUtils.Scheme
  def build_curie(orcid) when is_binary(orcid) do
    @curie_prefix <> orcid
  end

  @doc """
  Builds a URI for the given ORCID.

  ## Examples

      iex> IDUtils.Schemes.ORCID.build_uri("0000-0002-1825-0097")
      %URI{scheme: "https", host: "orcid.org", path: "/0000-0002-1825-0097", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(orcid) when is_binary(orcid) do
    %URI{host: @resolver_host, path: @resolver_path <> orcid, port: 443, scheme: "https"}
  end

  # Private helpers

  defguardp is_orcid_label(o, r, c, i, d)
            when o in [?o, ?O] and r in [?r, ?R] and c in [?c, ?C] and i in [?i, ?I] and d in [?d, ?D]

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp parse(unquote(url) <> rest), do: orcid(strip_trailing_slash(rest))
    defp parse(unquote(String.upcase(url, :ascii)) <> rest), do: orcid(strip_trailing_slash(rest))
  end

  defp parse(<<o, r, c, i, d, ":", ?\s, rest::binary>>) when is_orcid_label(o, r, c, i, d), do: orcid(rest)
  defp parse(<<o, r, c, i, d, ":", rest::binary>>) when is_orcid_label(o, r, c, i, d), do: orcid(rest)
  defp parse(string), do: orcid(string)

  # ORCID’s format is ISO 27729 compatible
  @spec orcid(binary()) :: {:ok, binary()} | :error
  defp orcid(string), do: ISNI.parse_digits(string)

  defp in_valid_block?(base) do
    number = String.to_integer(base)

    number in @original_block or number in @additional_block
  end

  defp format(<<a::binary-size(4), b::binary-size(4), c::binary-size(4), d::binary-size(4)>>) do
    a <> "-" <> b <> "-" <> c <> "-" <> d
  end
end
