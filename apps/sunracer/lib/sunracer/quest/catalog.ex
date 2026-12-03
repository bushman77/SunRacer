defmodule Sunracer.Quest.Catalog do
  @moduledoc "Supervised immutable content snapshot discovered from authored campaign files."
  use GenServer
  require Logger

  alias Core.World.StationAttendants
  alias Sunracer.Quest.{Loader, Router}

  def start_link(_opts) do
    root = Application.app_dir(:sunracer, "priv/quests")
    enabled = Application.get_env(:sunracer, :scripted_quests_enabled, false) == true
    GenServer.start_link(__MODULE__, {root, enabled}, name: __MODULE__)
  end

  def snapshot, do: GenServer.call(__MODULE__, :snapshot)

  @doc "Load and validate a candidate without publishing it."
  def build(root) do
    with {:ok, registry} <- Loader.load(root),
         :ok <- validate_roster(registry),
         {:ok, missions} <- read_missions(root, registry),
         {:ok, index} <- Router.new(missions, registry),
         {:ok, topics} <- index_topics(missions) do
      {:ok, %{registry: registry, missions: missions, index: index, topics: topics}}
    end
  end

  defp read_missions(root, registry) do
    paths = root |> Path.join("campaign/**/*.exs") |> Path.wildcard() |> Enum.sort()

    if paths == [] do
      {:error, :no_missions}
    else
      Enum.reduce_while(paths, {:ok, []}, fn path, {:ok, missions} ->
        case Loader.read_campaign(path, registry) do
          {:ok, mission} -> {:cont, {:ok, [mission | missions]}}
          {:error, _} = error -> {:halt, error}
        end
      end)
      |> case do
        {:ok, missions} -> {:ok, Enum.sort_by(missions, & &1.id)}
        error -> error
      end
    end
  end

  # A catalog has one current revision per mission. Distinct missions cannot
  # reuse a topic ID: channel dispatch selects a candidate, then Core and
  # Dialogue independently authorize the exact station, NPC and topic.
  defp index_topics(missions) do
    ids = Enum.map(missions, & &1.id)

    if length(ids) != MapSet.size(MapSet.new(ids)) do
      {:error, :duplicate_mission_id}
    else
      Enum.reduce_while(missions, {:ok, %{}}, fn mission, {:ok, topics} ->
        contacts = [mission.offer, mission.accept, mission.turn_in] ++
          Enum.flat_map(mission.objectives, fn
            %{contact: contact, fee: %{preview: preview}} -> [contact, preview]
            %{contact: contact} -> [contact]
          end)

        keys = Enum.map(contacts, & &1.topic) |> Enum.uniq()

        case Enum.find(keys, &Map.has_key?(topics, &1)) do
          nil -> {:cont, {:ok, Enum.reduce(keys, topics, &Map.put(&2, &1, mission))}}
          topic -> {:halt, {:error, {:duplicate_mission_topic, topic}}}
        end
      end)
    end
  end

  @impl true
  def init({root, enabled}) do
    case build(root) do
      {:ok, snapshot} -> {:ok, snapshot}
      {:error, reason} ->
        Logger.error("Quest catalog validation failed: #{inspect(reason, limit: 10, printable_limit: 160)}",
          quest_reason: :invalid_quest_catalog)
        if enabled, do: {:stop, {:invalid_quest_catalog, reason}}, else: {:ok, nil}
    end
  end

  @impl true
  def handle_call(:snapshot, _from, snapshot), do: {:reply, snapshot, snapshot}

  defp validate_roster(registry) do
    Enum.reduce_while(registry, :ok, fn {{station, npc}, definition}, :ok ->
      if Enum.any?(StationAttendants.public(station),
           &(&1.id == npc and &1.name == definition.name)) do
        {:cont, :ok}
      else
        {:halt, {:error, {:unknown_roster_contact, station, npc}}}
      end
    end)
  end
end
