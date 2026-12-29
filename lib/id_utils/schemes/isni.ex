defmodule IDUtils.Schemes.ISNI do
  @moduledoc """
  ISNI (International Standard Name Identifier) scheme.

  See https://en.wikipedia.org/wiki/International_Standard_Name_Identifier
  """

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [strip_trailing_slash: 1]

  alias IDUtils.Checksum

  @curie_prefix "isni:"

  @resolver_host "isni.org"
  @resolver_path "/isni/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "https://isni.org/",
    "http://www.isni.org/isni/",
    "http://isni.org/isni/",
    "isni.org/isni/",
    "isni.org/"
  ]

  # Public API

  @doc """
  Checks whether a string starts with an ISNI prefix.

  ## Examples

      iex> IDUtils.Schemes.ISNI.prefix?("https://isni.org/isni/000000012146438X")
      true

      iex> IDUtils.Schemes.ISNI.prefix?("ISNI 0000 0001 2146 438X")
      true

      iex> IDUtils.Schemes.ISNI.prefix?("000000012146438X")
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
  Checks whether a string is an ISNI.

  ## Examples

      iex> IDUtils.Schemes.ISNI.match?("000000012146438X")
      true

      iex> IDUtils.Schemes.ISNI.match?("0000000121464380")
      false
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    case parse(string) do
      {:ok, <<base::binary-size(15), check::binary-size(1)>>} ->
        check == Checksum.mod_11_2(base)

      :error ->
        false
    end
  end

  @doc """
  Normalizes an ISNI.

  ## Examples

      iex> IDUtils.Schemes.ISNI.normalize("ISNI 0000 0001 2146 438X")
      {:ok, "000000012146438X"}

      iex> IDUtils.Schemes.ISNI.normalize("https://isni.org/isni/000000012146438X")
      {:ok, "000000012146438X"}

      iex> IDUtils.Schemes.ISNI.normalize("0000 0001 2146 438X")
      {:ok, "000000012146438X"}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    case parse(string) do
      {:ok, digits} -> {:ok, digits}
      :error -> {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given ISNI.

  ## Examples

      iex> IDUtils.Schemes.ISNI.build_curie("000000012146438X")
      "isni:000000012146438X"
  """
  @doc since: "0.2.0"
  @impl IDUtils.Scheme
  def build_curie(isni) when is_binary(isni) do
    @curie_prefix <> isni
  end

  @doc """
  Builds a URI for the given ISNI.

  ## Examples

      iex> IDUtils.Schemes.ISNI.build_uri("000000012146438X")
      %URI{scheme: "https", host: "isni.org", path: "/isni/000000012146438X", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(isni) when is_binary(isni) do
    %URI{host: @resolver_host, path: @resolver_path <> isni, port: 443, scheme: "https"}
  end

  # Internal API

  @doc false
  @spec parse_digits(binary()) :: {:ok, binary()} | :error
  def parse_digits(string), do: isni(string, <<>>)

  # Private helpers

  defguardp is_ngroup(a, b, c, d)
            when a in ?0..?9 and b in ?0..?9 and c in ?0..?9 and d in ?0..?9

  # discarded in normalization
  defguardp is_separator(c)
            when c in [?-, ?\s]

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp strip_prefix(unquote(url) <> rest), do: strip_trailing_slash(rest)
    defp strip_prefix(unquote(String.upcase(url, :ascii)) <> rest), do: strip_trailing_slash(rest)
  end

  defp strip_prefix("isni: " <> rest), do: rest
  defp strip_prefix("isni:" <> rest), do: rest
  defp strip_prefix("ISN:" <> rest), do: rest
  defp strip_prefix("ISNI|" <> rest), do: rest
  defp strip_prefix("ISNI: " <> rest), do: rest
  defp strip_prefix("ISNI:" <> rest), do: rest
  defp strip_prefix("ISNI " <> rest), do: rest
  defp strip_prefix("(isni)" <> rest), do: rest
  defp strip_prefix(_other), do: :error

  defp parse(string) do
    case strip_prefix(string) do
      :error -> isni(string, <<>>)
      rest -> isni(rest, <<>>)
    end
  end

  # 16 characters: 15 digits plus check digit
  defp isni(<<>>, acc) when byte_size(acc) == 16 do
    {:ok, acc}
  end

  # separators are only allowed between groups of four digits
  defp isni(<<sep, rest::binary>>, acc) when byte_size(acc) in [4, 8, 12] and is_separator(sep) do
    chars(rest, acc)
  end

  defp isni(rest, acc) do
    chars(rest, acc)
  end

  # at most 12 accumulated bytes leave room for a four-byte group of digits
  defp chars(<<a, b, c, d, rest::binary>>, acc) when byte_size(acc) <= 12 and is_ngroup(a, b, c, d) do
    isni(rest, <<acc::binary, a, b, c, d>>)
  end

  defp chars(<<digit, rest::binary>>, acc) when byte_size(acc) < 16 and digit in ?0..?9 do
    isni(rest, <<acc::binary, digit>>)
  end

  defp chars(<<check, rest::binary>>, acc) when byte_size(acc) == 15 and check in [?X, ?x] do
    isni(rest, <<acc::binary, ?X>>)
  end

  defp chars(_, _), do: :error
end
