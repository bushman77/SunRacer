# Ordinary dialogue comes from Core's roster; mission topics are scripted.
%{
  npc: "operations",
  station: "sol:base:mercury",
  name: "Orin Dask",
  revision: 1,
  topics: [
    %{
      id: "refinery",
      label: "What does the refinery produce?",
      response: "Rare ores and refined minerals, and rather more of the second than the first. Everything else we need arrives on somebody else's ship. That is the standing trouble with an industrial posting."
    },
    %{
      id: "following_money.refinery_access_log",
      label: "Request the operational access log",
      response: """
      You have an authorization reference. You want to know whether it was actually used against our loading schedules. That's different from asking what we sell.

      I'll pull it, and I'll tell you why. We run to tight standards here because the alternative kills people, and a standard you can buy your way around isn't one.

      The authorization was exercised against our schedules for months. The clearing house can tell you what somebody paid for; it can't tell you what happened on my loading floor. Look at this associated handling instruction: a Jovian contractor, with a registered handling point, on a consignment we never dispatched. There's no matching entry in our manifests.

      Signed offline extract transferred locally to your ship. Five hundred credits, on the Helios account, not mine.
      """
    }
  ]
}
