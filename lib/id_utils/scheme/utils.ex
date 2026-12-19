defmodule IDUtils.Scheme.Utils do
  @moduledoc false
  # Shared helpers for scheme implementations.

  # Internal API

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
end
