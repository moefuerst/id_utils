defmodule IDUtils.Schemes.Handle do
  @moduledoc """
  Handle System scheme.

  See https://www.rfc-editor.org/info/rfc3651/
  """

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [maybe_decode_path: 1, maybe_encode_path: 1]

  @curie_prefix "hdl:"

  @resolver_host "hdl.handle.net"
  @resolver_path "/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "http://hdl.handle.net/",
    "hdl.handle.net/"
  ]

  # Public API

  @doc """
  Checks whether a string can be matched as a Handle with a HNR NA.

  The Handle.Net Registry (HNR) allots naming authorities of the form "20.500" followed by four or
  more digits, e.g., `20.500.1234`.

  ## Examples

      iex> IDUtils.Schemes.Handle.hnr?("20.500.1234/100")
      true

      iex> IDUtils.Schemes.Handle.hnr?("https://hdl.handle.net/20.500.1234/100")
      true

      iex> IDUtils.Schemes.Handle.hnr?("10.1000/182")
      false
  """
  @spec hnr?(binary()) :: boolean()
  def hnr?(string) when is_binary(string) do
    string
    |> without_prefix()
    |> valid_hnr_prefix?()
  end

  @doc """
  Checks whether a string starts with a Handle prefix.

  ## Examples

      iex> IDUtils.Schemes.Handle.prefix?("https://hdl.handle.net/20.1000/100")
      true

      iex> IDUtils.Schemes.Handle.prefix?("info:hdl/20.1000/100")
      true

      iex> IDUtils.Schemes.Handle.prefix?("20.1000/100")
      false
  """
  @spec prefix?(binary()) :: boolean()
  def prefix?(string) when is_binary(string) do
    case strip_prefix(string) do
      :error -> false
      _rest -> true
    end
  end

  # Callbacks

  @doc """
  Checks whether a string can be matched as a Handle.

  > #### Limited significance {: .warning}
  > The Handle System's very generic namespace (RFC 3651 basically specifies "UTF8 except `/`")
  > means that many shapes will "match" as a Handle, such as any `scheme://host/...` URL,
  > arbitrary strings with whitespace that happen to contain a slash, etc.
  >
  > For matching more narrowly according to the Handle.Net Registry (HNR) conventions
  > use `hnr?/1`.

  ## Examples

      iex> IDUtils.Schemes.Handle.match?("20.1000/100")
      true

      iex> IDUtils.Schemes.Handle.match?("https://hdl.handle.net/20.1000/5555")
      true

      iex> IDUtils.Schemes.Handle.match?("hello world/foo")
      true

      iex> IDUtils.Schemes.Handle.match?("https://example.com")
      true
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    string
    |> without_prefix()
    |> valid_handle?()
  end

  @doc """
  Normalizes a Handle.

  ## Examples

      iex> IDUtils.Schemes.Handle.normalize("hdl: 2381/12345")
      {:ok, "2381/12345"}

      iex> IDUtils.Schemes.Handle.normalize("https://hdl.handle.net/20.1000/5555")
      {:ok, "20.1000/5555"}

      iex> IDUtils.Schemes.Handle.normalize("https://hdl.handle.net/20.1000/a%23b")
      {:ok, "20.1000/a#b"}

      iex> IDUtils.Schemes.Handle.normalize("20.1000/a%23b")
      {:ok, "20.1000/a%23b"}

      iex> IDUtils.Schemes.Handle.normalize("not-a-handle")
      {:error, :invalid_identifier}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    handle = without_prefix(string)

    if valid_handle?(handle) do
      {:ok, handle}
    else
      {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given Handle.

  ## Examples

      iex> IDUtils.Schemes.Handle.build_curie("10013/epic.10033")
      "hdl:10013/epic.10033"
  """
  @doc since: "0.2.0"
  @impl IDUtils.Scheme
  def build_curie(handle) when is_binary(handle) do
    @curie_prefix <> handle
  end

  @doc """
  Builds a URI for the given Handle.

  This function uses the Handle.Net Registry resolver.

  ## Examples

      iex> IDUtils.Schemes.Handle.build_uri("20.1000/5555")
      %URI{scheme: "https", host: "hdl.handle.net", path: "/20.1000/5555", port: 443}

      iex> IDUtils.Schemes.Handle.build_uri("20.1000/a#b")
      %URI{scheme: "https", host: "hdl.handle.net", path: "/20.1000/a%23b", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(handle) when is_binary(handle) do
    %URI{
      host: @resolver_host,
      path: @resolver_path <> maybe_encode_path(handle),
      port: 443,
      scheme: "https"
    }
  end

  # Private helpers

  defguardp is_handle_label(h, d, l) when h in [?h, ?H] and d in [?d, ?D] and l in [?l, ?L]

  defguardp is_reserved_byte(c) when c in [?., ?/, ?@]

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp strip_prefix(unquote(url) <> rest), do: maybe_decode_path(rest)
    defp strip_prefix(unquote(String.upcase(url, :ascii)) <> rest), do: maybe_decode_path(rest)
  end

  defp strip_prefix("info:hdl/" <> rest), do: rest
  defp strip_prefix(<<h, d, l, ":", ?\s, rest::binary>>) when is_handle_label(h, d, l), do: rest
  defp strip_prefix(<<h, d, l, ":", rest::binary>>) when is_handle_label(h, d, l), do: rest
  defp strip_prefix(_other), do: :error

  defp without_prefix(string) do
    case strip_prefix(string) do
      :error -> string
      rest -> rest
    end
  end

  defp valid_handle?(<<c, rest::binary>>) when not is_reserved_byte(c) do
    naming_authority_tail?(rest)
  end

  defp valid_handle?(_), do: false

  # strictly speaking, this deviates from the ABNF grammar in the RFC,
  # where local name can be zero-length: `<LocalName> = *(%x00-FF)`. the conceptual definition
  # specifies that every handle "consists of two parts: its naming authority, followed by a unique
  # local name under the naming authority."
  defp naming_authority_tail?(<<?/, _, _::binary>>) do
    true
  end

  defp naming_authority_tail?(<<?., c, rest::binary>>) when not is_reserved_byte(c) do
    naming_authority_tail?(rest)
  end

  defp naming_authority_tail?(<<c, rest::binary>>) when not is_reserved_byte(c) do
    naming_authority_tail?(rest)
  end

  defp naming_authority_tail?(_), do: false

  defp valid_hnr_prefix?("20.500." <> rest), do: hnr_na(rest, <<>>)
  defp valid_hnr_prefix?(_), do: false

  # hnr prefixes have four or more digits after the "20.500"
  # hit the slash: validate na segment size + local name is non-empty
  defp hnr_na(<<?/, _rest::binary>>, acc) when byte_size(acc) >= 4, do: true
  defp hnr_na(<<d, rest::binary>>, acc) when d in ?0..?9, do: hnr_na(rest, <<acc::binary, d>>)
  defp hnr_na(<<>>, acc) when byte_size(acc) >= 4, do: true
  defp hnr_na(_, _), do: false
end
