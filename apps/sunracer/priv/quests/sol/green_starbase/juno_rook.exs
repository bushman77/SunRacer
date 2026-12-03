%{
  npc: "missions",
  station: "sol:starbase:green",
  name: "Juno Rook",
  revision: 1,
  topics: [
    %{
      id: "following_money.offer_account_holder",
      label: "About the clearing account",
      response: """
      A clearing account paid to process access to your route. Tarek can identify the operators offering schedule access through that clearing house. Sera can demonstrate how a normal depot record is released. Three hundred credits gross for both records. Sera's forty-credit fee comes out of your budget, or Helios advances it against your reward.
      """
    },
    %{
      id: "following_money.accept_account_holder",
      label: "Accept the audit",
      response: "Speak to Tarek Sol and Sera Vale at Green Starbase."
    },
    %{
      id: "following_money.report_account_holder",
      label: "Report the billing records",
      response: """
      That fee tells us how the mechanism works, not whether our depot was involved in the original purchase. Tarek has given us three places to look. No one is cleared and no one is accused. Mercury's operations office may have an independent record of when that access was used.
      """
    }
  ]
}
