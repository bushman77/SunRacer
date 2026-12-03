defmodule Sunracer.Quest.Loader do
  @moduledoc "Loads literal NPC .exs maps without executing Elixir code."

  alias Sunracer.Quest.{Campaign, Definition, Registry}

  def load, do: load(Application.app_dir(:sunracer, "priv/quests"))

  def load(root) when is_binary(root) do
    case npc_paths(root) do
      [] ->
        {:error, :no_definitions}

      paths ->
        with {:ok, definitions} <- read_all(paths) do
          Registry.new(definitions)
        end
    end
  end

  defp npc_paths(root) do
    root = Path.expand(root)
    root
    |> Path.join("**/*.exs")
    |> Path.wildcard()
    |> Enum.reject(fn path ->
      List.first(Path.split(Path.relative_to(path, root))) == "campaign"
    end)
    |> Enum.sort()
  end

  def read_campaign(path, registry) do
    Code.ensure_loaded!(Campaign)

    with {:ok, mission} <- read_literal(path),
         :ok <- Campaign.validate(mission, registry) do
      {:ok, mission}
    else
      {:error, reason} -> {:error, {path, reason}}
    end
  end

  def read(path) do
    # Load the schema first so its key atoms exist in a fresh release VM.
    Code.ensure_loaded!(Definition)

    with {:ok, definition} <- read_literal(path),
         :ok <- Definition.validate(definition) do
      {:ok, definition}
    else
      {:error, reason} -> {:error, {path, reason}}
    end
  end

  defp read_literal(path) do
    with {:ok, source} <- File.read(path),
         {:ok, ast} <- Code.string_to_quoted(source, existing_atoms_only: true) do
      literal(ast)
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
