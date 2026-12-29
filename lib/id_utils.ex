defmodule IDUtils do
  @moduledoc """
  Utilities for working with persistent identifiers used in scholarly communication.

  IDUtils is composed of

    * `IDUtils` - the high-level API (this module).
    * Scheme modules - modules that implement the `IDUtils.Scheme` behaviour, and (depending on
      the scheme) expose additional functionality specific to a persistent identifier scheme.
    * `IDUtils.Scheme.Catalog` - a module for managing the catalog of schemes, which you can
      extend with your own custom schemes.
    * `IDUtils.Checksum` - a collection of algorithms for computing checksum digits commonly used
      in various persistent identifier schemes.


  ## Examples

  Detect if a string matches any persistent identifier schemes:

      iex> IDUtils.detect_schemes("0000000218250097")
      [:orcid, :isni]

  Or a specific scheme:

      iex> IDUtils.matches_scheme?("0000000218250097", :orcid)
      true

  Normalize it for comparison and storage:

      iex> IDUtils.normalize("0000000218250097", :orcid)
      {:ok, "0000-0002-1825-0097"}

  Transform it to a landing page `t:URI.t/0` or URL string:

      iex> IDUtils.to_uri("0000-0002-1825-0097", :orcid)
      %URI{scheme: "https", host: "orcid.org", path: "/0000-0002-1825-0097", port: 443}

      iex> IDUtils.to_url("0000-0002-1825-0097", :orcid)
      "https://orcid.org/0000-0002-1825-0097"

  Or to a compact identifier using CURIE syntax:

      iex> IDUtils.to_curie("0000-0002-1825-0097", :orcid)
      "orcid:0000-0002-1825-0097"

  Functions in this module expect a non-empty `t:String.t/0`. If you work with boundary input,
  validate and normalize it first, for example with `String.valid?/1` and `String.normalize/2`.

  In general, IDUtils' functions are intended to be composed and therefore don't extensively
  validate input. For example, format normalization will gladly convert this string to the
  canonical form of a ISSN, even though it is not valid (because the checksum is incorrect):

      iex> id = "1234567X"
      iex> IDUtils.normalize(id, :issn)
      {:ok, "1234-567X"}
      iex> IDUtils.matches_scheme?(id, :issn)
      false

  `normalize/3`, `to_uri/3`, `to_url/3`, and `to_curie/3` expect an identifier you already *know*
  matches the given scheme. `to_uri/3`, `to_url/3`, and `to_curie/3` also expect its
  normalized/canonical form.

  ### Scheme detection

  As you can see from the example above, if a string matches several scheme specifications,
  `detect_schemes/2` returns them as a list where the order is meaningful:

  ORCID’s format is compatible with ISNI, and ORCIDs are frequently matched into corresponding
  ISNI records. However, IDUtils could establish that the given value is within the two reserved
  numeric blocks within the ISNI range dedicated to ORCID-issued identifiers, so `:orcid` is
  returned before `:isni` in the result.

  Detection will return matches in descending order of relevance, with the best/most specific
  match first. Naturally, "best" is somewhat opinionated for some combinations of input and
  schemes. For example, IDUtils assumes that the information that this string contains a DOI is,
  in a practical sense, more important than the fact that it is given in a URN format:

      iex> IDUtils.detect_schemes("urn:doi:10.1093/annonc/mdz260.023")
      [:doi, :handle, :urn]

  In particular the `:urn` and `:url` schemes are considered more "generic" and will often be at
  the end of a result. They are most useful when a specific shape of the identifier matters in
  your use case. Consider that the following inputs:

      iex> IDUtils.detect_schemes("ark:/12148/bpt6k103110n")
      [:ark]

      iex> IDUtils.detect_schemes("https://gallica.bnf.fr/ark:/12148/bpt6k103110n")
      [:ark, :url]

  normalize to the same shape:

      iex> IDUtils.normalize("ark:/12148/bpt6k103110n", :ark)
      {:ok, "12148/bpt6k103110n"}

      iex> IDUtils.normalize("https://gallica.bnf.fr/ark:/12148/bpt6k103110n", :ark)
      {:ok, "12148/bpt6k103110n"}

  Building an URL string from the bare ARK will use the `n2t.net` resolver, which might not be
  what you want (see the `IDUtils.Schemes.ARK` module):

      iex> IDUtils.to_url("12148/bpt6k103110n", :ark)
      "https://n2t.net/ark:12148/bpt6k103110n"

  Note that some schemes are by definition very generic and will be matched on many inputs:

      iex> IDUtils.detect_schemes("hello /world")
      [:handle]

  > #### Valid scheme, not valid identifier {: .info}
  > Matching will only detect if an input matches an identifier *scheme,* not if it is a *valid*
  > identifier that actually has been issued. These functions are designed to sit early in a
  > multi-step validation strategy.

  ### Customize schemes

  Functions in this module take a `:catalog` option. This allows you to remove schemes, replace
  implementations, change matching order, or extend the catalog with custom schemes.

  For example, restrict the set of schemes to check against:

      iex> IDUtils.detect_schemes("10.1093/annonc/mdz260.023")
      [:doi, :handle]

      iex> my_catalog = IDUtils.Scheme.Catalog.all() |> Keyword.delete(:handle)
      iex> IDUtils.detect_schemes("10.1093/annonc/mdz260.023", catalog: my_catalog)
      [:doi]

  Extend the built-in catalog with modules that implement the `IDUtils.Scheme` behaviour:

      iex> defmodule MyCustomScheme do
      ...>   @impl IDUtils.Scheme
      ...>   def match?(_), do: true
      ...> end
      iex> my_catalog = [custom: MyCustomScheme] |> IDUtils.Scheme.Catalog.extend()
      iex> IDUtils.detect_schemes("10.1093/annonc/mdz260.023", catalog: my_catalog)
      [:doi, :handle, :custom]

  See the `IDUtils.Scheme.Catalog` module for more details.
  """

  alias IDUtils.Scheme
  alias IDUtils.Scheme.Catalog
  alias IDUtils.Scheme.Disambiguation

  # Public API

  @doc """
  Detects identifier schemes for a given value.

  The resulting list of scheme names is ordered, i.e. the "best" match is first (see module
  documentation).

  ## Options

    * `:catalog` - A `t:IDUtils.Scheme.Catalog.t/0` of schemes to check against. Defaults to all
      built-in schemes.

  ## Examples

      iex> IDUtils.detect_schemes("00a8p0m24")
      [:ror]

      iex> IDUtils.detect_schemes("https://gallica.bnf.fr/ark:/12148/bpt6k103110n")
      [:ark, :url]

      iex> IDUtils.detect_schemes("not-a-pid")
      []
  """
  @spec detect_schemes(String.t(), keyword()) :: [atom()]
  def detect_schemes(<<_::utf8, _::binary>> = value, opts \\ []) do
    catalog = fetch_catalog!(opts)

    matches =
      for {scheme, module} <- catalog,
          module.match?(value),
          do: scheme

    Disambiguation.apply(matches, value)
  end

  @doc """
  Returns whether the given value matches the given identifier scheme.

  ## Options

    * `:catalog` - A `t:IDUtils.Scheme.Catalog.t/0` of schemes. Defaults to all built-in schemes.

  ## Examples

      iex> IDUtils.matches_scheme?("000000029079593X", :orcid)
      true
  """
  @spec matches_scheme?(String.t(), atom(), keyword()) :: boolean()
  def matches_scheme?(<<_::utf8, _::binary>> = value, scheme, opts \\ []) do
    catalog = fetch_catalog!(opts)

    case Catalog.module_for(scheme, catalog) do
      {:ok, module} -> module.match?(value)
      {:error, _reason} -> false
    end
  end

  @doc """
  Normalizes a value according to the given identifier scheme.

  ## Options

    * `:catalog` - A `t:IDUtils.Scheme.Catalog.t/0` of schemes. Defaults to all built-in schemes.

  ## Examples

      iex> IDUtils.normalize("000000029079593X", :orcid)
      {:ok, "0000-0002-9079-593X"}

      iex> IDUtils.normalize("http://www.lagrandecollecte.fr/ark:/12148/btv1b10100333n.image", :ark)
      {:ok, "12148/btv1b10100333n.image"}
  """
  @spec normalize(String.t(), atom(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def normalize(<<_::utf8, _::binary>> = value, scheme, opts \\ []) do
    catalog = fetch_catalog!(opts)

    case Catalog.module_for(scheme, catalog) do
      {:ok, module} -> module.normalize(value)
      {:error, _reason} = error -> error
    end
  end

  @doc """
  Converts a canonical form of an identifier to a Compact URI (CURIE) string.

  CURIE prefixes of built-in schemes follow the conventions of the
  [Bioregistry](https://bioregistry.io) and
  [Identifiers.org](https://docs.identifiers.org/pages/identification_scheme.html).

  ## Options

    * `:safe_syntax` - Whether to return safe syntax form, i.e. `[scheme:reference]` instead of
      `scheme:reference`.
    * `:catalog` - A `t:IDUtils.Scheme.Catalog.t/0` of schemes. Defaults to all built-in schemes.

  ## Examples

      iex> IDUtils.to_curie("10.5802/crmath.827", :doi)
      "doi:10.5802/crmath.827"

      iex> IDUtils.to_curie("10.5802/crmath.827", :doi, safe_syntax: true)
      "[doi:10.5802/crmath.827]"
  """
  @doc since: "0.2.0"
  @spec to_curie(String.t(), atom(), keyword()) :: String.t()
  def to_curie(<<_::utf8, _::binary>> = value, scheme, opts \\ []) do
    {safe_syntax, other_opts} = Keyword.pop(opts, :safe_syntax, false)

    module =
      other_opts
      |> fetch_catalog!()
      |> fetch_module!(scheme, :curie)

    value
    |> module.build_curie()
    |> maybe_wrap(safe_syntax)
  end

  @doc """
  Converts a canonical form of an identifier to a URI.

  ## Options

    * `:catalog` - A `t:IDUtils.Scheme.Catalog.t/0` of schemes. Defaults to all built-in schemes.

  ## Examples

      iex> IDUtils.to_uri("10.5281/zenodo.15293455", :doi)
      %URI{scheme: "https", host: "doi.org", path: "/10.5281/zenodo.15293455", port: 443}
  """
  @spec to_uri(String.t(), atom(), keyword()) :: URI.t()
  def to_uri(<<_::utf8, _::binary>> = value, scheme, opts \\ []) do
    module =
      opts
      |> fetch_catalog!()
      |> fetch_module!(scheme, :uri)

    module.build_uri(value)
  end

  @doc """
  Converts a canonical form of an identifier to a URL string.

  ## Options

    * `:catalog` - A `t:IDUtils.Scheme.Catalog.t/0` of schemes. Defaults to all built-in schemes.

  ## Examples

      iex> IDUtils.to_url("0000000121480099", :isni)
      "https://isni.org/isni/0000000121480099"
  """
  @spec to_url(String.t(), atom(), keyword()) :: String.t()
  def to_url(<<_::utf8, _::binary>> = value, scheme, opts \\ []) do
    module =
      opts
      |> fetch_catalog!()
      |> fetch_module!(scheme, :url)

    value
    |> module.build_uri()
    |> URI.to_string()
  end

  @doc """
  Returns whether a scheme has the given representation.

  ## Options

    * `:catalog` - A `t:IDUtils.Scheme.Catalog.t/0` of schemes. Defaults to all built-in schemes.

  ## Examples

      iex> IDUtils.supports?(:doi, :url)
      true

      iex> IDUtils.supports?(:issn, :uri)
      false

      iex> IDUtils.supports?(:nonexistent, :curie)
      false
  """
  @doc since: "0.2.0"
  @spec supports?(atom(), Scheme.representation(), keyword()) :: boolean()
  def supports?(scheme, representation, opts \\ []) do
    catalog = fetch_catalog!(opts)

    case fetch_module(catalog, scheme, representation) do
      {:ok, _module} -> true
      {:error, _reason} -> false
    end
  end

  # Private helpers

  defp fetch_catalog!(opts) do
    opts
    |> Keyword.validate!(catalog: Catalog.all())
    |> Keyword.fetch!(:catalog)
  end

  defp fetch_module!(catalog, scheme, representation) do
    case fetch_module(catalog, scheme, representation) do
      {:ok, module} ->
        module

      {:error, :not_supported} ->
        raise ArgumentError,
              "scheme #{inspect(scheme)} has no #{inspect(representation)} representation"

      {:error, _reason} ->
        raise ArgumentError,
              "undefined scheme #{inspect(scheme)}"
    end
  end

  defp fetch_module(catalog, scheme, representation) do
    with {:ok, module_name} <- Catalog.module_for(scheme, catalog),
         {:module, module} <- Code.ensure_loaded(module_name),
         :ok <-
           module
           |> function_exported?(callback(representation), 1)
           |> to_result() do
      {:ok, module}
    end
  end

  defp callback(:curie), do: :build_curie
  defp callback(:uri), do: :build_uri
  defp callback(:url), do: :build_uri

  defp to_result(true), do: :ok
  defp to_result(false), do: {:error, :not_supported}

  defp maybe_wrap(curie, true), do: "[" <> curie <> "]"
  defp maybe_wrap(curie, false), do: curie
end
