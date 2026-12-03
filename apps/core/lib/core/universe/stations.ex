defmodule Core.Universe.Stations do
  @moduledoc """
  Canonical station identity for every protected or dockable SOL station.

  One identifier names one physical station for the whole server. Berth
  records, interior presence, saved docking state and story objectives are
  all keyed by it, never by a map identifier, a session or a planet body,
  so a pilot parked at one station can never be mistaken for a pilot parked
  at another. The independent Green Starbase and the nine planetary forward
  bases share this single namespace:

      Green Starbase            sol:starbase:green
      Mercurial Forward Base    sol:base:mercury

  Dockability is a deliberate per-station milestone decision, not a property
  of the geometry. Every forward base keeps its server-owned collision hull;
  only the bodies listed in `@dockable_forward_bases` accept pilots, and the
  rest refuse a berth request while remaining a protected solid.
  """

  alias Core.Universe.{GreenStarbase, Sol}

  @forward_base_prefix "sol:base:"

  # Mercury and Earth are the dockable planetary forward bases. Opening another
  # body's berths is this one list plus that station's own approved interior
  # layout and NPC assignments; nothing in the docking lifecycle changes.
  @dockable_forward_bases ["mercury", "earth"]

  # Pilot-facing names that are not simply "<planet> Forward Base".
  @forward_base_names %{"mercury" => "Mercurial Forward Base"}

  @type kind :: :starbase | :forward_base

  @doc "The independent starbase's canonical identifier."
  @spec green_id() :: String.t()
  def green_id, do: GreenStarbase.id()

  @doc "Canonical identifier of a planet's orbital forward base."
  @spec forward_base_id(String.t()) :: String.t()
  def forward_base_id(body_id) when is_binary(body_id),
    do: @forward_base_prefix <> body_id

  @doc """
  The registered planet a forward base identifier belongs to.

  Returns `:error` for the starbase, for an unregistered body and for any
  client-supplied string, so this is the only place that has to parse a
  station identifier.
  """
  @spec forward_base_body(term()) :: {:ok, String.t()} | :error
  def forward_base_body(@forward_base_prefix <> body_id) when byte_size(body_id) > 0 do
    if Sol.destination?(body_id), do: {:ok, body_id}, else: :error
  end

  def forward_base_body(_), do: :error

  @doc "True only for a station whose berths are open in this milestone."
  @spec dockable?(term()) :: boolean()
  def dockable?(station_id) when is_binary(station_id) do
    station_id == green_id() or match?({:ok, _}, dockable_body(station_id))
  end

  def dockable?(_), do: false

  @doc "True only for a registered planet whose forward base accepts pilots."
  @spec dockable_forward_base?(term()) :: boolean()
  def dockable_forward_base?(body_id) when is_binary(body_id),
    do: Sol.destination?(body_id) and body_id in @dockable_forward_bases

  def dockable_forward_base?(_), do: false

  @doc "The registered planet of a forward base that is open for docking."
  @spec dockable_body(term()) :: {:ok, String.t()} | :error
  def dockable_body(station_id) do
    with {:ok, body_id} <- forward_base_body(station_id) do
      if dockable_forward_base?(body_id), do: {:ok, body_id}, else: :error
    end
  end

  @doc "Station class, used by proximity, collision and docking events."
  @spec kind(term()) :: kind() | nil
  def kind(station_id) when is_binary(station_id) do
    cond do
      station_id == green_id() -> :starbase
      match?({:ok, _}, forward_base_body(station_id)) -> :forward_base
      true -> nil
    end
  end

  def kind(_), do: nil

  @doc "Pilot-facing station name, or nil for an unrecognized identifier."
  @spec name(term()) :: String.t() | nil
  def name(station_id) when is_binary(station_id) do
    if station_id == green_id() do
      GreenStarbase.name()
    else
      case forward_base_body(station_id) do
        {:ok, body_id} -> forward_base_name(body_id)
        :error -> nil
      end
    end
  end

  def name(_), do: nil

  @doc """
  Whether a station hosts the shared attendant roster, mission office and
  kiosk transactions.

  The Mercury and Earth forward bases reuse Green Starbase interior *geometry* for
  this milestone without inheriting its NPCs or service transactions, so its
  pilots walk the same rooms but cannot repair, outfit or trade there. Each
  station gets its own layout and permanent assignments later.
  """
  @spec attendant_services?(term()) :: boolean()
  def attendant_services?(station_id) when is_binary(station_id),
    do: station_id == green_id()

  def attendant_services?(_), do: false

  @doc "Every station currently accepting pilots, in a stable order."
  @spec dockable_ids() :: [String.t()]
  def dockable_ids,
    do: [green_id() | Enum.map(@dockable_forward_bases, &forward_base_id/1)]

  defp forward_base_name(body_id) do
    case Map.fetch(@forward_base_names, body_id) do
      {:ok, name} ->
        name

      :error ->
        case Sol.fetch(body_id) do
          {:ok, %{name: name}} -> name <> " Forward Base"
          :error -> nil
        end
    end
  end
end
