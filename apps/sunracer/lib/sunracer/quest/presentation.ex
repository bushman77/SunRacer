defmodule Sunracer.Quest.Presentation do
  @moduledoc """
  Content-driven presentation of a personal mission. The existing story HUD
  protocol is reused; completion refers to the mission, not the whole chapter.
  """

  alias Sunracer.Quest.{Registry, State}

  def story(mission, %State{} = state, registry, receipt) do
    checks =
      Enum.map(mission.objectives, fn objective ->
        contact = objective.contact
        {:ok, npc} = Registry.fetch(registry, contact.station, contact.npc)

        topic =
          if objective.event == "fee_confirmed",
            do: objective.fee.preview.topic,
            else: contact.topic

        {:ok, definition} = Registry.topic(registry, contact.station, contact.npc, topic)

        %{
          label: "#{npc.name}: #{definition.label}",
          done: MapSet.member?(state.completed, objective.id)
        }
      end)

    count = Enum.count(checks, & &1.done)
    total = length(checks) + 2
    completed? = state.status == :completed

    step =
      case state.status do
        :available -> 1
        :active -> count + 2
        :completed -> total
      end

    content = mission.presentation
    prompt = prompt(mission, state)

    %{
      chapter: mission.chapter,
      chapter_title: "#{content.chapter_title} · #{mission.title}",
      mission_id: mission.id,
      step: step,
      total_steps: total,
      complete: completed?,
      skipped: false,
      can_skip: false,
      license: true,
      reward: if(completed? and is_map(receipt), do: %{credits: receipt.credits}, else: nil),
      prompt: %{
        speaker: content.speaker,
        station: content.station,
        text: prompt.text,
        objective: prompt.objective,
        checks: checks,
        action: nil
      }
    }
  end

  def greeting(mission, %State{} = state), do: prompt(mission, state).text

  defp prompt(mission, %State{status: :active} = state) do
    if Enum.all?(mission.objectives, &MapSet.member?(state.completed, &1.id)),
      do: mission.presentation.ready,
      else: mission.presentation.active
  end

  defp prompt(mission, %State{status: status}), do: Map.fetch!(mission.presentation, status)
end
