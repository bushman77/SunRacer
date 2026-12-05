defmodule Sunracer.Quest.CombatObjective do
  @moduledoc """
  Contract for personal, server-staged interception objectives.

  This validates an event's identity and success outcome, not the existence
  of an authorized attempt. A trusted world adapter must independently
  verify the durable attempt and authoritative tactical settlement before
  constructing an event. No client endpoint may construct these events.
  """

  alias Core.Universe.StoryTraffic

  def script("following_money_intercept"), do: {:ok, :following_money_intercept}
  def script("leaked_routes_intercept"), do: {:ok, :leaked_routes_intercept}
  def script(_), do: :error

  def valid_binding?(%{script: name} = binding) when map_size(binding) == 1,
    do: match?({:ok, _}, script(name))

  def valid_binding?(_), do: false

  def valid_result?(
        %{script: name} = binding,
        pilot_id,
        "sol",
        encounter_id,
        %{voyage_number: voyage, outcome: outcome} = result
      )
      when is_integer(pilot_id) and pilot_id > 0 and is_integer(voyage) and voyage > 0 and
             map_size(result) == 2 and outcome in [:victory, :surrender] do
    with true <- valid_binding?(binding),
         {:ok, script} <- script(name) do
      encounter_id == StoryTraffic.intercept_id(pilot_id, script, voyage)
    else
      _ -> false
    end
  end

  def valid_result?(_, _, _, _, _), do: false
end
