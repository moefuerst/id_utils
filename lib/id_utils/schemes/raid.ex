defmodule IDUtils.Schemes.RAID do
  @moduledoc """
  RAID (Research Activity Identifier) scheme.

  See https://documentation.raid.org/raid

  > #### RAID and DOI {: .info}
  > RAID registration agencies issue RAIDs [as DOIs via
  > DataCite](https://support.datacite.org/docs/raids), reusing the DOI `10.xxxx/yyyy`
  > namespace. RAID and a DOI are therefore format-identical; the only reliable disambiguator is a
  > possible `https://raid.org/` resolver prefix.
  >
  > Since every RAID is a DOI, but not every DOI is a RAID and DOIs are much more common, IDUtils
  > prefers DOI over RAID when both are detected.
  """

  @behaviour IDUtils.Scheme

  import IDUtils.Scheme.Utils, only: [maybe_decode_path: 1, maybe_encode_path: 1]

  alias IDUtils.Schemes.DOI

  @curie_prefix "raid:"

  @resolver_host "raid.org"
  @resolver_path "/"
  @resolver "https://" <> @resolver_host <> @resolver_path

  @provider_urls [
    @resolver,
    "http://raid.org/",
    "raid.org/"
  ]

  # Public API

  @doc """
  Checks whether a string starts with a RAID prefix.

  ## Examples

      iex> IDUtils.Schemes.RAID.prefix?("https://raid.org/10.5281/zenodo.15293455")
      true

      iex> IDUtils.Schemes.RAID.prefix?("10.5281/zenodo.15293455")
      false
  """
  @spec prefix?(binary()) :: boolean()
  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    def prefix?(unquote(url) <> _rest), do: true
    def prefix?(unquote(String.upcase(url, :ascii)) <> _rest), do: true
  end

  def prefix?(_string), do: false

  # Callbacks

  # RAID and a DOI are format-identical

  @doc """
  Checks whether a string can be matched as a RAID.

  ## Examples

      iex> IDUtils.Schemes.RAID.match?("10.5281/zenodo.15293455")
      true

      iex> IDUtils.Schemes.RAID.match?("https://raid.org/10.5281/zenodo.15293455")
      true

      iex> IDUtils.Schemes.RAID.match?("not-a-raid")
      false
  """
  @impl IDUtils.Scheme
  def match?(string) when is_binary(string) do
    string
    |> strip_prefix()
    |> DOI.match?()
  end

  @doc """
  Normalizes a RAID.

  ## Examples

      iex> IDUtils.Schemes.RAID.normalize("10.5281/zenodo.15293455")
      {:ok, "10.5281/zenodo.15293455"}

      iex> IDUtils.Schemes.RAID.normalize("https://raid.org/10.1000.10/foo-bar")
      {:ok, "10.1000.10/foo-bar"}

      iex> IDUtils.Schemes.RAID.normalize("not-a-raid")
      {:error, :invalid_identifier}
  """
  @impl IDUtils.Scheme
  def normalize(string) when is_binary(string) do
    string
    |> strip_prefix()
    |> DOI.normalize()
  end

  @doc """
  Builds a CURIE for the given RAID.

  ## Examples

      iex> IDUtils.Schemes.RAID.build_curie("10.1234/abc123")
      "raid:10.1234/abc123"
  """
  @doc since: "0.2.0"
  @impl IDUtils.Scheme
  def build_curie(raid) when is_binary(raid) do
    @curie_prefix <> raid
  end

  @doc """
  Builds a URI for the given RAID.

  ## Examples

      iex> IDUtils.Schemes.RAID.build_uri("10.1234/abc123")
      %URI{scheme: "https", host: "raid.org", path: "/10.1234/abc123", port: 443}
  """
  @impl IDUtils.Scheme
  def build_uri(raid) when is_binary(raid) do
    %URI{
      host: @resolver_host,
      path: @resolver_path <> maybe_encode_path(raid),
      port: 443,
      scheme: "https"
    }
  end

  # Private helpers

  for url <- Module.get_attribute(__MODULE__, :provider_urls) do
    defp strip_prefix(unquote(url) <> rest), do: maybe_decode_path(rest)
    defp strip_prefix(unquote(String.upcase(url, :ascii)) <> rest), do: maybe_decode_path(rest)
  end

  defp strip_prefix(string), do: string
end
