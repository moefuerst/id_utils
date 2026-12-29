defmodule IDUtils.Schemes.ARK do
  @moduledoc """
  ARK (Archival Resource Key) scheme.

  See https://datatracker.ietf.org/doc/html/draft-kunze-ark-44
  """

  @behaviour IDUtils.Scheme

  @label "ark:"

  @curie_prefix @label

  @resolver_host "n2t.net"
  @resolver_path "/"

  # Public API

  @doc """
  Builds a URI for the given ARK and NMA.

  ## Parameters

  * `ark` - The ARK to build a `t:URI.t/0` for.
  * `resolver` - The NMA resolver URL to use for building the URI.

  ## Examples

      iex> IDUtils.Schemes.ARK.build_uri("ark:/12148/btv1b8449691v/f29", "https://gallica.bnf.fr")
      %URI{scheme: "https", host: "gallica.bnf.fr", path: "/ark:/12148/btv1b8449691v/f29", port: 443}
  """
  def build_uri(ark, resolver) when is_binary(ark) and is_binary(resolver) do
    build_uri(String.trim_trailing(resolver, "/") <> "/" <> ark)
  end

  # Callbacks

  @doc """
  Check whether a string can be matched as an ARK.

  ## Examples

      iex> IDUtils.Schemes.ARK.match?("ark:12345/x6np1wh8k")
      true

      iex> IDUtils.Schemes.ARK.match?("https://gallica.bnf.fr/ark:/12148/btv1b8449691v/f29")
      true
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    parse(string, :validate) == :ok
  end

  @doc """
  Normalizes an ARK.

  ## Examples

      iex> IDUtils.Schemes.ARK.normalize("ark:/12345/x6np1wh8k")
      {:ok, "12345/x6np1wh8k"}

      iex> IDUtils.Schemes.ARK.normalize("ark:12345/x6np1wh8k/ms/971863.pdf")
      {:ok, "12345/x6np1wh8k/ms/971863.pdf"}

      iex> IDUtils.Schemes.ARK.normalize("https://gallica.bnf.fr/ark:/12148/bpt6k1")
      {:ok, "12148/bpt6k1"}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    case parse(string, :normalize) do
      {:ok, {naan, name}} -> {:ok, naan <> "/" <> name}
      {:ok, {naan, name, qualifier}} -> {:ok, naan <> "/" <> name <> "/" <> qualifier}
      :error -> {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given ARK.

  ## Examples

      iex> IDUtils.Schemes.ARK.build_curie("12345/x6np1wh8k")
      "ark:12345/x6np1wh8k"
  """
  @doc since: "0.2.0"
  @impl IDUtils.Scheme
  def build_curie(ark) when is_binary(ark) do
    @curie_prefix <> ark
  end

  @doc """
  Builds a URI for the given ARK.

  For canonical input and compact ARKs, the N2T resolver is used. If the ARK is passed as a URL
  string, it is parsed as-is.

  ## Examples

      iex> IDUtils.Schemes.ARK.build_uri("12148/btv1b8449691v/f29")
      %URI{scheme: "https", host: "n2t.net", path: "/ark:12148/btv1b8449691v/f29", port: 443}

      iex> IDUtils.Schemes.ARK.build_uri("ark:12148/btv1b8449691v/f29")
      %URI{scheme: "https", host: "n2t.net", path: "/ark:12148/btv1b8449691v/f29", port: 443}

      iex> IDUtils.Schemes.ARK.build_uri("https://gallica.bnf.fr/ark:/12148/btv1b8449691v/f29")
      %URI{scheme: "https", host: "gallica.bnf.fr", path: "/ark:/12148/btv1b8449691v/f29", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri("https://" <> _rest = ark) do
    build_uri_from_url_shape(ark)
  end

  def build_uri("http://" <> _rest = ark) do
    build_uri_from_url_shape(ark)
  end

  def build_uri(@label <> _rest = ark) do
    build_resolver_uri(ark)
  end

  def build_uri(ark) when is_binary(ark) do
    build_resolver_uri(@label <> ark)
  end

  # Private helpers

  defguardp is_ark_label(a, r, k) when a in [?a, ?A] and r in [?r, ?R] and k in [?k, ?K]

  defguardp is_ngroup(a, b, c, d, e)
            when a in ?0..?9 and b in ?0..?9 and c in ?0..?9 and d in ?0..?9 and e in ?0..?9

  defguardp is_hex_digit(c) when c in ?0..?9 or c in ?a..?f or c in ?A..?F
  defguardp is_hex_group(a, b) when is_hex_digit(a) and is_hex_digit(b)

  # discarded in normalization
  defguardp is_ignored_byte(c) when c in [?-]

  defguardp is_separator(c) when c in [?., ?/]

  defguardp is_valid_byte(c)
            when c in ?a..?z or c in ?A..?Z or c in ?0..?9 or
                   c in [?=, ?~, ?*, ?+, ?@, ?_, ?$]

  defp parse("https://" <> _rest = url, mode) do
    parse_ark_url(url, mode)
  end

  defp parse("http://" <> _rest = url, mode) do
    parse_ark_url(url, mode)
  end

  defp parse(<<a, r, k, ":", rest::binary>>, mode) when is_ark_label(a, r, k) do
    ark(rest, mode)
  end

  # match unlabeled ARKs in normalization: five-digit naan + / prefix
  defp parse(<<a, b, c, d, e, ?/, _::binary>> = string, :normalize) when is_ngroup(a, b, c, d, e) do
    naan(string, :normalize)
  end

  defp parse(string, mode) do
    parse_uri_path(string, mode)
  end

  defp parse_ark_url(url_string, mode) do
    with {:ok, %URI{path: path} = uri} <- URI.new(url_string),
         :ok <- check_uri(uri, mode) do
      parse_uri_path(path, mode)
    else
      _ -> :error
    end
  end

  # normalization proceeds on a noisy url, validation doesn't
  defp check_uri(%URI{path: nil}, _), do: :error
  defp check_uri(%URI{} = _uri, :normalize), do: :ok
  defp check_uri(%URI{fragment: nil, host: <<_, _::binary>>, query: nil, userinfo: nil}, _), do: :ok
  defp check_uri(_uri, _validate), do: :error

  # find first occurence of `/ark:`, slice after
  defp parse_uri_path("/ark:" <> rest, mode), do: ark(rest, mode)
  defp parse_uri_path("/ARK:" <> rest, mode), do: ark(rest, mode)
  defp parse_uri_path("/Ark:" <> rest, mode), do: ark(rest, mode)
  defp parse_uri_path(<<_, rest::binary>>, mode), do: parse_uri_path(rest, mode)
  defp parse_uri_path(<<>>, _mode), do: :error

  # discard slash from legacy label form `ark:/`
  defp ark(<<?/, rest::binary>>, mode), do: naan(rest, mode)
  defp ark(rest, mode), do: naan(rest, mode)

  # while per spec the naan's char repertoire is betanumeric and "implementations must support a
  # minimum naan length of 16 octets", in practice any assigned naan is currently five digits,
  # other patterns are "reserved, subject to future definition", see the ietf draft, section 2.3

  # scanner state boolean: indicates if we have seen at least one byte or escape that
  # counts as name content
  defp naan(<<a, b, c, d, e, ?/, rest::binary>>, :validate) when is_ngroup(a, b, c, d, e) do
    validate_tail(rest, false)
  end

  defp naan(<<a, b, c, d, e, ?/, rest::binary>>, :normalize) when is_ngroup(a, b, c, d, e) do
    tail(rest, <<a, b, c, d, e>>, <<>>, nil)
  end

  defp naan(_, _), do: :error

  defp validate_tail(<<c, rest::binary>>, _has_name) when is_valid_byte(c) do
    validate_tail(rest, true)
  end

  defp validate_tail(<<?%, a, b, rest::binary>>, _has_name) when is_hex_group(a, b) do
    validate_tail(rest, true)
  end

  defp validate_tail(<<c, rest::binary>>, has_name) when is_ignored_byte(c) or is_separator(c) do
    validate_tail(rest, has_name)
  end

  defp validate_tail(<<>>, true), do: :ok
  defp validate_tail(_, _), do: :error

  # combined matching rules for name and qualifier
  # `sep` is nil or the first pending structural byte
  defp tail(<<>>, naan, acc, _sep) do
    finish(naan, acc)
  end

  defp tail(<<??, _::binary>>, naan, acc, _sep) do
    finish(naan, acc)
  end

  defp tail(<<?%, a, b, rest::binary>>, naan, acc, sep) when is_hex_group(a, b) do
    tail(rest, naan, <<flush(acc, sep)::binary, ?%, upper(a), upper(b)>>, nil)
  end

  defp tail(<<c, rest::binary>>, naan, acc, sep) when is_ignored_byte(c) do
    tail(rest, naan, acc, sep)
  end

  defp tail(<<c, rest::binary>>, naan, acc, sep) when is_separator(c) do
    sep = if sep == nil and acc != <<>>, do: c, else: sep

    tail(rest, naan, acc, sep)
  end

  defp tail(<<c, rest::binary>>, naan, acc, sep) when is_valid_byte(c) do
    tail(rest, naan, <<flush(acc, sep)::binary, c>>, nil)
  end

  defp tail(_, _, _, _), do: :error

  defp finish(_naan, <<>>), do: :error

  defp finish(naan, acc) do
    case :binary.split(acc, "/") do
      [name] -> {:ok, {naan, name}}
      [name, qualifier] -> {:ok, {naan, name, qualifier}}
    end
  end

  defp flush(acc, nil), do: acc
  defp flush(acc, sep), do: <<acc::binary, sep>>

  @compile {:inline, upper: 1}
  defp upper(c) when c in ?a..?f, do: c - 32
  defp upper(c), do: c

  defp build_uri_from_url_shape(ark) do
    case URI.new(ark) do
      {:ok,
       %URI{
         fragment: nil,
         host: <<_, _::binary>>,
         query: nil,
         scheme: scheme
       } = uri}
      when scheme in ["http", "https"] ->
        uri

      _ ->
        raise ArgumentError, "expected a canonical ARK or an ARK URL, got: #{inspect(ark)}"
    end
  end

  defp build_resolver_uri(labeled_ark) do
    %URI{host: @resolver_host, path: @resolver_path <> labeled_ark, port: 443, scheme: "https"}
  end
end
