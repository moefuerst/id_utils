defmodule IDUtils.Scheme.Utils do
  @moduledoc false
  # Shared helpers for scheme implementations.

  # `%` is not included, a `%` in a canonical form is considered a literal and has to be encoded
  defguardp is_path_safe(c)
            when c in ?a..?z or c in ?A..?Z or c in ?0..?9 or
                   c in ~c"-._~!$&'()*+,;=:@/"

  # Internal API

  @doc false
  @spec maybe_encode_path(binary()) :: binary()
  def maybe_encode_path(value) when is_binary(value) do
    if path_safe?(value) do
      value
    else
      URI.encode(value, &is_path_safe/1)
    end
  end

  @doc false
  @spec maybe_decode_path(binary()) :: binary()
  def maybe_decode_path(value) when is_binary(value) do
    if escaped?(value) do
      URI.decode(value)
    else
      value
    end
  end

  @doc false
  @spec strip_trailing_slash(binary()) :: binary()
  def strip_trailing_slash(<<>>), do: <<>>

  def strip_trailing_slash(value) when is_binary(value) do
    prefix_size = byte_size(value) - 1

    case value do
      <<prefix::binary-size(^prefix_size), ?/>> -> prefix
      _ -> value
    end
  end

  # Private helpers

  defp path_safe?(<<c, rest::binary>>) when is_path_safe(c), do: path_safe?(rest)
  defp path_safe?(<<>>), do: true
  defp path_safe?(_), do: false

  defp escaped?(<<?%, _::binary>>), do: true
  defp escaped?(<<_, rest::binary>>), do: escaped?(rest)
  defp escaped?(<<>>), do: false
end
