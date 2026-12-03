defmodule Sunracer.Quest.Presentation do
  @moduledoc """
  Presentation for the reviewed Account Holder assignment, independent of
  the legacy chapter state machine. The existing story HUD protocol is reused;
  completion refers to the mission, not the whole Following the Money chapter.
  """

  alias Sunracer.Quest.{Registry, State}

  def story(mission, %State{} = state, registry, receipt) do
    checks =
      Enum.map(mission.objectives, fn objective ->
        contact = objective.contact
        {:ok, npc} = Registry.fetch(registry, contact.station, contact.npc)
        topic = if objective.event == "fee_confirmed", do: objective.fee.preview.topic, else: contact.topic
        {:ok, definition} = Registry.topic(registry, contact.station, contact.npc, topic)

        %{label: "#{npc.name}: #{definition.label}",
          done: MapSet.member?(state.completed, objective.id)}
      end)

    count = Enum.count(checks, & &1.done)
    total = length(checks) + 2
    completed? = state.status == :completed

    {step, objective} =
      case state.status do
        :available -> {1, "Speak to Juno Rook and accept the audit"}
        :active when count == length(checks) -> {total, "Return to Juno Rook and report the billing records"}
        :active -> {count + 2, "Collect the outstanding commercial and depot records"}
        :completed -> {total, "The Account Holder complete. Await the next assignment from Juno Rook"}
      end

    %{chapter: mission.chapter, chapter_title: "Following the Money · #{mission.title}",
      mission_id: mission.id, step: step, total_steps: total, complete: completed?,
      skipped: false, can_skip: false, license: true,
      reward: if(completed? and is_map(receipt), do: %{credits: receipt.credits}, else: nil),
      prompt: %{speaker: "Juno Rook", station: "Green Starbase Mission Office",
        text: greeting(state), objective: objective, checks: checks, action: nil}}
  end

  def greeting(%State{status: :available}),
    do: "We have a lead on the clearing account. Ask me about the audit."

  def greeting(%State{status: :active} = state) do
    if MapSet.size(state.completed) == 2,
      do: "Both records are ready. Report your findings so we can settle the assignment.",
      else: "Tarek and Sera have the records we need. Bring both back to me."
  end

  def greeting(%State{status: :completed}),
    do: "Your billing records are secured and your payment is settled. I'll be in touch when the next assignment is ready."
end
