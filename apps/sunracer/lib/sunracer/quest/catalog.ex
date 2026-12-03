defmodule Sunracer.Quest.Catalog do
  @moduledoc "Supervised immutable content snapshot for the first reviewed scripted mission."
  use GenServer

  alias Core.World.StationAttendants
  alias Sunracer.Quest.{Loader, Router}

  @mission_path "campaign/sol/following_money/account_holder.exs"

  def start_link(_opts), do: GenServer.start_link(__MODULE__, :ok, name: __MODULE__)
  def snapshot, do: GenServer.call(__MODULE__, :snapshot)

  @doc "Load and validate a candidate without publishing it."
  def build(root) do
    with {:ok, registry} <- Loader.load(root),
         :ok <- validate_roster(registry),
         {:ok, mission} <- Loader.read_campaign(Path.join(root, @mission_path), registry),
         {:ok, index} <- Router.new([mission], registry) do
      {:ok, %{registry: registry, mission: mission, index: index}}
    end
  end

  @impl true
  def init(:ok) do
    case build(Application.app_dir(:sunracer, "priv/quests")) do
      {:ok, snapshot} -> {:ok, snapshot}
      {:error, reason} -> {:stop, {:invalid_quest_catalog, reason}}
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
