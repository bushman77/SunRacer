defmodule Sunracer.Quest.Loader do
  @moduledoc "Loads literal NPC .exs maps without executing Elixir code."

  alias Sunracer.Quest.{Definition, Registry}

  def load, do: load(Application.app_dir(:sunracer, "priv/quests"))

  def load(root) when is_binary(root) do
    case root |> Path.join("**/*.exs") |> Path.wildcard() |> Enum.sort() do
      [] ->
        {:error, :no_definitions}

      paths ->
        with {:ok, definitions} <- read_all(paths) do
          Registry.new(definitions)
        end
    end
  end

  def read(path) do
    # Load the schema first so its key atoms exist in a fresh release VM.
    Code.ensure_loaded!(Definition)

    with {:ok, source} <- File.read(path),
         {:ok, ast} <- Code.string_to_quoted(source, existing_atoms_only: true),
         {:ok, definition} <- literal(ast),
         :ok <- Definition.validate(definition) do
      {:ok, definition}
    else
      {:error, reason} -> {:error, {path, reason}}
    end
  end

  defp read_all(paths) do
    Enum.reduce_while(paths, {:ok, []}, fn path, {:ok, definitions} ->
      case read(path) do
        {:ok, definition} -> {:cont, {:ok, [definition | definitions]}}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, definitions} -> {:ok, Enum.reverse(definitions)}
      error -> error
    end
  end

  # Decode only an explicit literal subset. Never call Code.eval_*.
  defp literal({:%{}, _, pairs}) do
    Enum.reduce_while(pairs, {:ok, %{}}, fn
      {key, value}, {:ok, map} when is_atom(key) or is_binary(key) ->
        with false <- Map.has_key?(map, key),
             {:ok, decoded} <- literal(value) do
          {:cont, {:ok, Map.put(map, key, decoded)}}
        else
          true -> {:halt, {:error, :duplicate_key}}
          {:error, _} = error -> {:halt, error}
        end

      _, _ ->
        {:halt, {:error, :non_literal}}
    end)
  end

  defp literal(values) when is_list(values) do
    Enum.reduce_while(values, {:ok, []}, fn value, {:ok, acc} ->
      case literal(value) do
        {:ok, decoded} -> {:cont, {:ok, [decoded | acc]}}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, values} -> {:ok, Enum.reverse(values)}
      error -> error
    end
  end

  defp literal(value) when is_binary(value) or is_integer(value), do: {:ok, value}
  defp literal(_), do: {:error, :non_literal}
end
