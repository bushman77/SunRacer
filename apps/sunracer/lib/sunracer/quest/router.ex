defmodule Sunracer.Quest.Router do
  @moduledoc """
  Immutable index of validated personal mission event bindings. Only targeted
  station events are supported here; future global subscriptions require their
  own reviewed matching and ownership contracts.
  """

  alias Sunracer.Quest.{Campaign, Event, State}

  def new(missions, npc_registry) when is_list(missions) do
    Enum.reduce_while(missions, {:ok, %{}, MapSet.new()}, fn mission, {:ok, index, ids} ->
      with :ok <- Campaign.validate(mission, npc_registry),
           false <- MapSet.member?(ids, {mission.id, mission.revision}) do
        next =
          Enum.reduce(bindings(mission), index, fn {kind, contact}, acc ->
            Map.put(acc, {mission.id, mission.revision, kind, contact}, mission)
          end)

        {:cont, {:ok, next, MapSet.put(ids, {mission.id, mission.revision})}}
      else
        true -> {:halt, {:error, :duplicate_mission_revision}}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, index, _ids} -> {:ok, index}
      error -> error
    end
  end

  def route(index, %Event{} = event, states) when is_map(index) and is_map(states) do
    key = {event.mission_id, event.revision, event.kind, event.contact}

    with true <- Event.valid?(event),
         {:ok, mission} <- Map.fetch(index, key),
         {:ok, %State{status: status} = state} when status in [:available, :active] <-
           Map.fetch(states, {event.pilot_id, event.mission_id}),
         true <- State.matches?(state, event) do
      {:ok, mission, state}
    else
      _ -> :ignored
    end
  end

  def route(_, _, _), do: :ignored

  defp bindings(mission) do
    [{:accept, mission.accept}, {:turn_in, mission.turn_in}] ++
      Enum.map(mission.objectives, fn
        %{event: "dialogue", contact: contact} -> {:dialogue, contact}
        %{event: "fee_confirmed", contact: contact} -> {:fee_confirmed, contact}
      end)
  end
end
