defmodule IDUtils.Schemes.ROR do
  @moduledoc """
  ROR (Research Organization Registry) scheme.

  See https://ror.readme.io/docs/identifier
  """

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [strip_trailing_slash: 1]

  alias IDUtils.Checksum

  @curie_prefix "ror:"

  @resolver_host "ror.org"
  @resolver_path "/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "http://ror.org/",
    "ror.org/"
  ]

  @crockford_base_32 ~c"0123456789ABCDEFGHJKMNPQRSTVWXYZ"

  # also accept the alphabet(A-Z) in lowercase during parsing and decoding
  @valid_chars @crockford_base_32 ++ for(c <- @crockford_base_32, c in ?A..?Z, do: c + 32)

  # Callbacks

  @doc """
  Checks whether a string is a ROR.

  ## Examples

      iex> IDUtils.Schemes.ROR.match?("00a8p0m24")
      true

      iex> IDUtils.Schemes.ROR.match?("https://ror.org/03prydq77")
      true

      iex> IDUtils.Schemes.ROR.match?("03prydq78")
      false
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    case parse(string) do
      {:ok, id} -> valid_checksum?(id)
      :error -> false
    end
  end

  @doc """
  Normalizes a ROR.

  ## Examples

      iex> IDUtils.Schemes.ROR.normalize("019WHTA54")
      {:ok, "019whta54"}

      iex> IDUtils.Schemes.ROR.normalize("https://ror.org/02s376052")
      {:ok, "02s376052"}

      iex> IDUtils.Schemes.ROR.normalize("not-a-ror")
      {:error, :invalid_identifier}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    case parse(string) do
      {:ok, id} -> {:ok, String.downcase(id)}
      :error -> {:error, :invalid_identifier}
    end
  end

  @doc """
  Builds a CURIE for the given ROR.

  ## Examples

      iex> IDUtils.Schemes.ROR.build_curie("02s376052")
      "ror:02s376052"
  """
  @doc since: "0.2.0"
  @impl IDUtils.Scheme
  def build_curie(ror) when is_binary(ror) do
    @curie_prefix <> ror
  end

  @doc """
  Builds a URI for the given ROR.

  ## Examples

      iex> IDUtils.Schemes.ROR.build_uri("02feahw73")
      %URI{scheme: "https", host: "ror.org", path: "/02feahw73", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(ror) when is_binary(ror) do
    %URI{host: @resolver_host, path: @resolver_path <> ror, port: 443, scheme: "https"}
  end

  # Private helpers

  defguardp is_base(a, b, c, d, e, f)
            when a in @valid_chars and b in @valid_chars and
                   c in @valid_chars and d in @valid_chars and
                   e in @valid_chars and f in @valid_chars

  defguardp is_check(x, y) when x in ?0..?9 and y in ?0..?9

  # generate a decoding function for each valid char. this approach follows
  # github.com/xinz/crockford_base32/blob/c4b8d625ee58b5806521f65c403e4e5f5124291d/lib/symbol.ex
  for {char, value} <- Enum.with_index(Module.get_attribute(__MODULE__, :crockford_base_32)) do
    defp d(unquote(char)), do: unquote(value)

    if char in ?A..?Z do
      defp d(unquote(char + 32)), do: unquote(value)
    end
  end

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp parse(unquote(url) <> rest), do: ror(strip_trailing_slash(rest))
    defp parse(unquote(String.upcase(url, :ascii)) <> rest), do: ror(strip_trailing_slash(rest))
  end

  defp parse(string), do: ror(string)

  # id pattern: leading zero, 6 chars in the crockford base32 alphabet, 2 check digits
  defp ror(<<?0, a, b, c, d, e, f, x, y>> = id) when is_base(a, b, c, d, e, f) and is_check(x, y) do
    {:ok, id}
  end

  defp ror(_), do: :error

  defp valid_checksum?(<<?0, a, b, c, d, e, f, check::binary-size(2)>>) do
    # six base32 digits are 5 bits each, pack them into a single 30-bit integer
    <<n::30>> = <<d(a)::5, d(b)::5, d(c)::5, d(d)::5, d(e)::5, d(f)::5>>

    check == Checksum.mod_97_10(Integer.to_string(n))
  end

  defp valid_checksum?(_), do: false
end
