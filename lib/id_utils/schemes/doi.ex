defmodule IDUtils.Schemes.DOI do
  @moduledoc """
  DOI (Digital Object Identifier) scheme.

  See https://doi.org/10.1000/182

  > #### DOI Prefix {: .info}
  >
  > The 2022 edition of ISO 26324 "Information and documentation — Digital object identifier
  > system" removed the previous requirement for the directory indicator to be "10" from the
  > prefix syntax, and also allows DOI names without a registrant code. In theory, that would
  > allow for DOIs like `15434/foo-bar`. Furthermore, there is no formal restriction in the
  > ISO-standard that the registrant code must be numeric
  > [(see)](https://iana.org/assignments/urn-namespaces/urn-formal/doi).
  >
  > However, there is currently no indication that the DOI Foundation has actually allocated such
  > a prefix, and the current DOI Handbook describes the namespace as beginning with "10". This
  > module follows common practical conventions and only matches DOIs starting with the directory
  > indicator "10" and a registrant code that consists only of one or more digits (allowing for
  > registrant code subdivisions with a `.`).
  """

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [maybe_decode_path: 1, maybe_encode_path: 1]

  @curie_prefix "doi:"

  @resolver_host "doi.org"
  @resolver_path "/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "http://doi.org/",
    "https://dx.doi.org/",
    "http://dx.doi.org/",
    "dx.doi.org/",
    "doi.org/"
  ]

  # Callbacks

  @doc """
  Checks whether a string can be matched as a DOI.

  ## Examples

      iex> IDUtils.Schemes.DOI.match?("10.1234/abc123")
      true

      iex> IDUtils.Schemes.DOI.match?("https://doi.org/10.1111/foo-bar")
      true

      iex> IDUtils.Schemes.DOI.match?("not-a-doi")
      false
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    parse(string, :match) == :ok
  end

  @doc """
  Normalizes a DOI.

  ## Examples

      iex> IDUtils.Schemes.DOI.normalize("https://doi.org/10.1000.10/foo-bar")
      {:ok, "10.1000.10/foo-bar"}

      iex> IDUtils.Schemes.DOI.normalize("https://doi.org/10.1000/456%23789")
      {:ok, "10.1000/456#789"}

      iex> IDUtils.Schemes.DOI.normalize("doi: 10.1234/foo")
      {:ok, "10.1234/foo"}

      iex> IDUtils.Schemes.DOI.normalize("10.1234/abc123")
      {:ok, "10.1234/abc123"}

      iex> IDUtils.Schemes.DOI.normalize("urn:doi:10.1000/456%23789")
      {:ok, "10.1000/456%23789"}

      iex> IDUtils.Schemes.DOI.normalize("not-a-doi")
      {:error, :invalid_identifier}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    case parse(string, :normalize) do
      {:ok, doi} -> {:ok, doi}
      :error -> {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given DOI.

  ## Examples

      iex> IDUtils.Schemes.DOI.build_curie("10.1234/abc123")
      "doi:10.1234/abc123"
  """
  @doc since: "0.2.0"
  @impl IDUtils.Scheme
  def build_curie(doi) when is_binary(doi) do
    @curie_prefix <> doi
  end

  @doc """
  Builds a URI for the given DOI.

  ## Examples

      iex> IDUtils.Schemes.DOI.build_uri("10.1234/abc123")
      %URI{scheme: "https", host: "doi.org", path: "/10.1234/abc123", port: 443}

      iex> IDUtils.Schemes.DOI.build_uri("10.1002/(sici)1096-8644(199601)99:1<1::aid-ajpa1>3.0.co;2-x")
      %URI{scheme: "https", host: "doi.org", path: "/10.1002/(sici)1096-8644(199601)99:1%3C1::aid-ajpa1%3E3.0.co;2-x", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(doi) when is_binary(doi) do
    %URI{
      host: @resolver_host,
      path: @resolver_path <> maybe_encode_path(doi),
      port: 443,
      scheme: "https"
    }
  end

  # Private helpers

  defguardp is_doi_label(d, o, i) when d in [?d, ?D] and o in [?o, ?O] and i in [?i, ?I]

  defguardp is_ngroup(a, b, c, d)
            when a in ?0..?9 and b in ?0..?9 and c in ?0..?9 and d in ?0..?9

  # excludes ASCII control chars and whitespace. while the big registration agencies now
  # restrict/recommend allowed chars for a suffix, legacy DOIs can contain basically everything,
  # see, e.g.
  # crossref.org/blog/dois-and-matching-regular-expressions
  # crossref.org/documentation/member-setup/constructing-your-dois/suffixes-containing-special-characters
  defguardp is_valid_suffix_byte(c) when c not in 0x00..?\s and c != 0x7F

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp parse(unquote(url) <> rest, mode), do: doi(maybe_decode_path(rest), mode)
    defp parse(unquote(String.upcase(url, :ascii)) <> rest, mode), do: doi(maybe_decode_path(rest), mode)
  end

  defp parse("info:doi/" <> rest, mode), do: doi(rest, mode)
  defp parse("urn:doi:" <> rest, mode), do: doi(rest, mode)
  defp parse("URN:DOI:" <> rest, mode), do: doi(rest, mode)
  defp parse(<<d, o, i, ":", ?\s, rest::binary>>, mode) when is_doi_label(d, o, i), do: doi(rest, mode)
  defp parse(<<d, o, i, ":", rest::binary>>, mode) when is_doi_label(d, o, i), do: doi(rest, mode)
  defp parse(string, mode), do: doi(string, mode)

  defp doi("10." <> rest, :match), do: registrant_code(rest, 0, :match)
  defp doi("10." <> rest = id, :normalize), do: registrant_code(rest, 0, id)
  defp doi(_, _), do: :error

  # fast-path 4 digits while the acc is still short, in practice there are basically no cases
  # where the code is not 4+ digits
  defp registrant_code(<<a, b, c, d, rest::binary>>, size, mode) when is_ngroup(a, b, c, d) and size < 4 do
    registrant_code(rest, size + 4, mode)
  end

  # hit the slash: validate registrant code is non-empty
  defp registrant_code(<<?/, rest::binary>>, size, mode) when size > 0 do
    suffix(rest, size, mode)
  end

  # avoid `..` and registrant code ending with a `.`
  defp registrant_code(<<?., c, rest::binary>>, size, mode) when c in ?0..?9 and size > 0 do
    registrant_code(rest, size + 2, mode)
  end

  defp registrant_code(<<c, rest::binary>>, size, mode) when c in ?0..?9 do
    registrant_code(rest, size + 1, mode)
  end

  defp registrant_code(_, _, _), do: :error

  defp suffix(<<c, rest::binary>>, _size, :match) when is_valid_suffix_byte(c) do
    validate_suffix(rest)
  end

  defp suffix(<<c, rest::binary>>, code_size, id) when is_binary(id) and is_valid_suffix_byte(c) do
    # the extra 4 bytes are "10." and the slash
    prefix = binary_part(id, 0, code_size + 4)

    # start with an empty acc so the compiler can use private appends
    normalize_suffix(rest, <<>>, {prefix, lower_ascii(c)})
  end

  defp suffix(_, _, _), do: :error

  defp validate_suffix(<<c, rest::binary>>) when is_valid_suffix_byte(c) do
    validate_suffix(rest)
  end

  defp validate_suffix(<<>>), do: :ok
  defp validate_suffix(_), do: :error

  # `:suffix` means prefix and suffix byte(s) are already in the acc
  defp normalize_suffix(<<c, rest::binary>>, acc, :suffix) when is_valid_suffix_byte(c) do
    normalize_suffix(rest, <<acc::binary, lower_ascii(c)>>, :suffix)
  end

  defp normalize_suffix(<<>>, acc, :suffix) do
    {:ok, acc}
  end

  defp normalize_suffix(rest, acc, {prefix, first}) do
    normalize_suffix(rest, <<acc::binary, prefix::binary, first>>, :suffix)
  end

  defp normalize_suffix(_, _, _), do: :error

  # lowercase A..Z only
  @compile {:inline, lower_ascii: 1}
  defp lower_ascii(c) when c in ?A..?Z, do: c + 32
  defp lower_ascii(c), do: c
end
