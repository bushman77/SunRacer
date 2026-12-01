defmodule Core.World.ForwardBaseDocking do
  @moduledoc """
  Server-owned berth envelope and launch geometry for a planetary forward base.

  The forward base keeps the protected bounding-sphere hull that
  `Core.World.StationSafety` enforces. This module adds nothing to that hull
  and removes nothing from it: it only describes a thin berth envelope just
  outside the sphere, so a pilot who brings the ship to a genuine stop in
  contact with the authorized docking boundary becomes eligible for the
  MapServer's five-second automatic docking hold.

  Because the hull test still runs first, every arrival is resolved before
  docking is ever considered. A high-speed approach therefore takes its
  swept-hull impact and speed-dependent damage exactly as before, and only
  then — stopped at the hull by that impact — can it begin the hold. Docking
  cannot be used to arrive anywhere faster or more cheaply than flying there.

  The V1 refinery hull has no modelled bay aperture, so the envelope is the
  full spherical shell around it rather than an approach corridor. A parked
  ship is normalized onto a canonical berth radius on the bearing it arrived
  from, which keeps the saved pose clear of the hull by a real margin instead
  of resting on the collision boundary, and keeps it independently
  revalidatable on reconnection. Station-specific approach corridors arrive
  with each station's own interior layout.
  """

  alias Core.Universe.OrbitalEntry
  alias Core.World.{Entity, Orientation, Position}

  # Contact tolerance outside the hull: about a fifth of the 600 km hull
  # radius, comparable to the Green Starbase bay's own hundreds-of-km mouth,
  # and far inside the 1_200 km CRITICAL proximity band so a berth is only
  # ever claimed by a pilot who has actually flown up to the station.
  @berth_envelope_km 120.0
  # Canonical parked radius above the hull. Large enough that the saved pose
  # revalidates with positive hull clearance on every reconnection.
  @berth_clearance_km 20.0
  # Release radius above the hull: clear of the hull, clear of the berth
  # envelope (so a launch cannot immediately re-arm the docking hold), and
  # outside the CRITICAL band.
  @launch_clearance_km 800.0

  # The manual emergency request keeps the older safe-speed tolerance; the
  # automatic sequence requires an actually stationary vessel.
  @maximum_speed 15.0
  @automatic_stop_speed 0.5

  @zero_vector %{x: 0.0, y: 0.0, z: 0.0}
  @zero_rotation %{yaw: 0.0, pitch: 0.0, roll: 0.0}

  @doc "Immutable server-owned station record, or nil for an unknown body."
  @spec station(String.t()) :: map() | nil
  def station(body_id), do: OrbitalEntry.space_base(body_id)

  @doc "Distance from the hull surface in km; negative inside the hull."
  @spec hull_clearance_km(Position.t(), String.t()) :: float() | nil
  def hull_clearance_km(%Position{} = position, body_id) do
    case station(body_id) do
      %{position_3d: center, collision_radius_km: radius} ->
        distance(position, center) - radius

      _ ->
        nil
    end
  end

  @doc """
  True when a position is in contact with the authorized docking boundary:
  outside the protected hull, but within the berth envelope around it.
  """
  @spec inside_berth_envelope?(Position.t(), String.t()) :: boolean()
  def inside_berth_envelope?(%Position{} = position, body_id) do
    case hull_clearance_km(position, body_id) do
      clearance when is_number(clearance) ->
        clearance >= 0.0 and clearance <= @berth_envelope_km

      _ ->
        false
    end
  end

  def inside_berth_envelope?(_position, _body_id), do: false

  @doc "Berth eligibility for the manual docking request."
  @spec ready?(Entity.t(), String.t()) :: :ok | {:error, atom()}
  def ready?(%Entity{status: :destroyed}, _body_id), do: {:error, :ship_destroyed}

  def ready?(%Entity{} = ship, body_id) do
    cond do
      not inside_berth_envelope?(ship.position, body_id) ->
        {:error, :outside_docking_boundary}

      ship.destination != nil or ship.route_waypoints != [] or
          ship.navigation_mode != :manual ->
        {:error, :stop_navigation_first}

      abs(ship.throttle) > 0.001 or abs(ship.cruise_speed) > @maximum_speed or
          velocity_speed(ship.velocity) > @maximum_speed ->
        {:error, :reduce_speed_to_dock}

      ship.engaged_target_id != nil ->
        {:error, :disengage_combat_first}

      true ->
        :ok
    end
  end

  @doc "Stricter stationary check for the timed, automatic docking sequence."
  @spec auto_ready?(Entity.t(), String.t()) :: :ok | {:error, atom()}
  def auto_ready?(%Entity{} = ship, body_id) do
    with :ok <- ready?(ship, body_id) do
      if abs(ship.cruise_speed) <= @automatic_stop_speed and
           velocity_speed(ship.velocity) <= @automatic_stop_speed do
        :ok
      else
        {:error, :ship_still_moving}
      end
    end
  end

  @doc """
  Canonical parked pose for a ship that docked from `approach`.

  The arrival bearing is preserved so a pilot stays on the face they flew to,
  while the radius is normalized to a berth that clears the hull.
  """
  @spec berth_pose(Position.t(), String.t()) :: map() | nil
  def berth_pose(%Position{} = approach, body_id) do
    case station(body_id) do
      %{position_3d: center, collision_radius_km: radius} ->
        {ox, oy} = berth_bearing(approach, center, body_id)
        distance = radius + @berth_clearance_km
        # Parked nose-in at the berth, facing the station it is moored to.
        attitude = %{yaw: :math.atan2(-ox, oy), pitch: 0.0, roll: 0.0}

        %{
          position: %Position{
            x: center.x + ox * distance,
            y: center.y + oy * distance,
            z: center.z
          },
          attitude: attitude
        }

      _ ->
        nil
    end
  end

  def berth_pose(_approach, _body_id), do: nil

  @doc """
  Server-owned release pose: clear of the station hull and of the planet's
  lethal exclusion sphere, facing away from the station.

  The release bearing is radially outward from the planet through the
  station, not the pilot's arrival bearing. A pilot who moored on the
  planet-facing side would otherwise be launched toward the planet, and on
  the compressed SOL bodies that direction can reach the exclusion sphere.
  """
  @spec launch_pose(String.t()) :: map() | nil
  def launch_pose(body_id) do
    case station(body_id) do
      %{position_3d: center, collision_radius_km: radius} ->
        {ox, oy} = outward_bearing(body_id, center)
        distance = radius + @launch_clearance_km

        %{
          position: %Position{
            x: center.x + ox * distance,
            y: center.y + oy * distance,
            z: center.z
          },
          attitude: %{yaw: :math.atan2(ox, -oy), pitch: 0.0, roll: 0.0}
        }

      _ ->
        nil
    end
  end

  @doc """
  Moor a ship at its berth. Flight, navigation, targeting and all residual
  momentum are cleared, so a parked hull cannot drift or carry a stale
  combat engagement into the station.
  """
  @spec park(Entity.t(), String.t()) :: Entity.t()
  def park(%Entity{} = ship, body_id) do
    case berth_pose(ship.position, body_id) do
      %{position: position, attitude: attitude} ->
        %{
          stopped(ship)
          | position: position,
            attitude: attitude,
            orientation: Orientation.from_angles(attitude)
        }

      nil ->
        stopped(ship)
    end
  end

  @doc "Envelope and berth constants, for tests and architecture docs."
  def geometry do
    %{
      berth_envelope_km: @berth_envelope_km,
      berth_clearance_km: @berth_clearance_km,
      launch_clearance_km: @launch_clearance_km,
      maximum_speed: @maximum_speed,
      automatic_stop_speed: @automatic_stop_speed
    }
  end

  defp stopped(%Entity{} = ship) do
    %{
      ship
      | docked: true,
        destination: nil,
        target_id: nil,
        engaged_target_id: nil,
        route_waypoints: [],
        navigation_mode: :manual,
        throttle: 0.0,
        cruise_speed: 0.0,
        velocity: @zero_vector,
        drift_velocity: @zero_vector,
        angular_velocity: @zero_rotation,
        rotation_input: @zero_rotation
    }
  end

  # Bearing from the station to the arriving ship, falling back to the
  # planet-outward bearing for a degenerate pose exactly on the station axis.
  defp berth_bearing(%Position{} = approach, center, body_id) do
    dx = approach.x - center.x
    dy = approach.y - center.y
    length = :math.sqrt(dx * dx + dy * dy)

    if length > 1.0e-6 do
      {dx / length, dy / length}
    else
      outward_bearing(body_id, center)
    end
  end

  defp outward_bearing(body_id, center) do
    case OrbitalEntry.center(body_id) do
      %{} = planet ->
        dx = center.x - planet.x
        dy = center.y - planet.y
        length = :math.sqrt(dx * dx + dy * dy)
        if length > 1.0e-6, do: {dx / length, dy / length}, else: {1.0, 0.0}

      _ ->
        {1.0, 0.0}
    end
  end

  defp distance(%Position{} = position, center) do
    dx = position.x - center.x
    dy = position.y - center.y
    dz = position.z - center.z
    :math.sqrt(dx * dx + dy * dy + dz * dz)
  end

  defp velocity_speed(%{x: x, y: y, z: z})
       when is_number(x) and is_number(y) and is_number(z),
       do: :math.sqrt(x * x + y * y + z * z)

  defp velocity_speed(_), do: 1.0e12
end
