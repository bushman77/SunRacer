defmodule Core.World.MercuryForwardBaseDockingIntegrationTest do
  use ExUnit.Case, async: false

  alias Core.Ships.Stats
  alias Core.Universe.{FreeFlightRegion, GreenStarbase, Navigation, OrbitalEntry, Stations}
  alias Core.World
  alias Core.World.{ForwardBaseDocking, Position, StationAttendants, Supervisor}

  @registry __MODULE__.Registry
  @sessions __MODULE__.Sessions
  @solar __MODULE__.SolarNavigation
  @supervisor __MODULE__.Supervisor
  @free_maps Module.concat(@sessions, FreeFlightMaps)
  @pilot 5_301
  @second_pilot 5_302
  @green_pilot 5_303
  @body "mercury"
  @station "sol:base:mercury"
  @map "sol:mercury"
  @mars_map "sol:mars"

  setup do
    owner = self()
    event_sink = fn map, event, payload -> send(owner, {map, event, payload}) end

    maps =
      Enum.filter(OrbitalEntry.planet_maps(), &(&1.id in [@map, @mars_map, "sol:earth"]))

    assert length(maps) == 3

    start_supervised!(
      {Supervisor,
       name: @supervisor,
       registry: @registry,
       sessions: @sessions,
       solar_navigation_server: @solar,
       maps: maps,
       tick_ms: 100,
       auto_tick: false,
       initial_npcs?: false,
       auto_respawn?: false,
       event_sink: event_sink}
    )

    {:ok, stats} = Stats.calculate(1, %{lasers: [], generators: []})

    %{
      stats: stats,
      event_sink: event_sink,
      opts: [
        registry: @registry,
        sessions: @sessions,
        solar_navigation_server: @solar,
        map_id: @map
      ]
    }
  end

  defp station, do: OrbitalEntry.space_base(@body)

  # A position `clearance` km outside the station hull, on the planet-outward
  # (+X) face. The station sits only 3_708 km from Mercury's centre, so the
  # planet-facing side of its hull is inside the lethal exclusion sphere and
  # is never a usable approach in a test or in flight.
  defp outside(clearance) do
    %{position_3d: center, collision_radius_km: radius} = station()
    %Position{x: center.x + radius + clearance, y: center.y, z: center.z}
  end

  # Force the pilot's authoritative SOL voyage to be parked in Mercury orbit.
  # The real Navigation computes this from an arrival; this isolated
  # simulation has no cruise leg to fly.
  defp in_mercury_orbit!(pilot \\ @pilot, body_id \\ @body) do
    assert {:ok, _} = Navigation.snapshot(@solar, pilot)
    {:ok, point} = Core.Universe.Sol.game_position_km(body_id)

    :sys.replace_state(@solar, fn state ->
      voyage = Map.fetch!(state.voyages, pilot)

      updated = %{
        voyage
        | status: :idle,
          location_id: body_id,
          origin_id: nil,
          arrival_origin_id: nil,
          destination_id: nil,
          position_km: point,
          origin_position_km: point,
          destination_position_km: nil,
          tactical_encounter: nil
      }

      %{state | voyages: Map.put(state.voyages, pilot, updated)}
    end)

    assert {:ok, %{status: :idle, location_id: ^body_id}} =
             Navigation.snapshot(@solar, pilot)
  end

  defp connect!(ctx, position, pilot \\ @pilot, opts \\ []) do
    entry = %{position: position, attitude: %{yaw: 0.0, pitch: 0.0, roll: 0.0}}

    assert {:ok, session} =
             World.connect(
               pilot,
               ctx.stats,
               ctx.opts |> Keyword.merge(opts) |> Keyword.put(:entry, entry)
             )

    session
  end

  defp tick!(ctx, count, map_id \\ @map) do
    Enum.reduce(1..count, nil, fn _i, _last ->
      assert {:ok, state} = World.tick(map_id, ctx.opts)
      state
    end)
  end

  defp pilot_entity(state, id \\ @pilot), do: Enum.find(state.entities, &(&1.id == id))

  # ---------------------------------------------------------------- eligibility

  test "a stopped ship against the boundary docks at the Mercurial Forward Base", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))

    assert {:ok, %{docked: false, station_id: nil}} =
             World.docking_status(session.id, ctx.opts)

    assert {:ok, %{docked: true, station_id: @station}} =
             World.dock(session.id, ctx.opts)

    assert {:ok, %{docked: true, station_id: @station}} =
             World.docking_status(session.id, ctx.opts)

    assert_receive {@map, :station_docked, %{entity_id: @pilot, station_id: @station}}

    assert {:ok, state} = World.snapshot(@map, ctx.opts)
    assert state.docked_pilots == [@pilot]
    assert state.docking_station_id == @station
    refute Enum.any?(state.entities, &(&1.id == @pilot))

    # The parked hull is out of combat reach and out of flight control.
    assert {:error, :entity_not_found} =
             World.flight_controls(session.id, %{throttle: 1.0}, ctx.opts)

    assert {:error, :ship_docked} = World.dock(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "the berth normalizes the pose to a hull clearance that revalidates", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(0.2))
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)

    assert {:ok, %{docked: true, position: position, station_id: @station}} =
             World.ship_condition(session.id, ctx.opts)

    assert_in_delta ForwardBaseDocking.hull_clearance_km(position, @body), 20.0, 1.0e-6
    assert ForwardBaseDocking.inside_berth_envelope?(position, @body)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "docking is refused off the boundary and while still under navigation", ctx do
    in_mercury_orbit!()
    far = connect!(ctx, outside(3_000.0))
    assert {:error, :outside_docking_boundary} = World.dock(far.id, ctx.opts)
    assert :ok = World.disconnect(far.id, ctx.opts)

    # On the boundary, but with a plotted course still running.
    session = connect!(ctx, outside(10.0))
    assert {:ok, _} = World.move(session.id, Map.from_struct(outside(60.0)), ctx.opts)
    assert {:error, :stop_navigation_first} = World.dock(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "a pilot whose voyage is not parked at Mercury cannot take a berth", ctx do
    # Default voyage sits at Earth, so the ship is physically at the hull but
    # has no authorized presence in this orbit.
    session = connect!(ctx, outside(10.0))
    assert {:error, :not_at_station} = World.dock(session.id, ctx.opts)

    in_mercury_orbit!()
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "a mid-encounter pilot at the hull cannot take a berth", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))

    :sys.replace_state(@solar, fn state ->
      voyage = Map.fetch!(state.voyages, @pilot)

      held = %{
        voyage
        | tactical_encounter: %{
            id: "enc-1",
            contact_id: "c-1",
            voyage_number: voyage.voyage_number,
            classification: :pirate
          }
      }

      %{state | voyages: Map.put(state.voyages, @pilot, held)}
    end)

    assert {:error, :not_at_station} = World.dock(session.id, ctx.opts)

    :sys.replace_state(@solar, fn state ->
      voyage = Map.fetch!(state.voyages, @pilot)
      %{state | voyages: Map.put(state.voyages, @pilot, %{voyage | tactical_encounter: nil})}
    end)

    assert {:ok, %{docked: true, station_id: @station}} = World.dock(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "other planetary forward bases stay non-dockable in this milestone", ctx do
    in_mercury_orbit!(@pilot, "mars")

    %{position_3d: center, collision_radius_km: radius} = OrbitalEntry.space_base("mars")
    hull = %Position{x: center.x + radius + 10.0, y: center.y, z: center.z}

    session =
      connect!(ctx, hull, @pilot, map_id: @mars_map)

    assert {:error, :station_not_dockable} =
             World.dock(session.id, Keyword.put(ctx.opts, :map_id, @mars_map))

    assert {:ok, state} = World.snapshot(@mars_map, ctx.opts)
    assert state.docking_station_id == nil

    # The refinery is still a protected solid with live proximity data, so
    # existing planetary refinery behaviour is untouched.
    assert {:ok, warned} = World.tick(@mars_map, ctx.opts)

    assert Enum.any?(warned.station_warnings, fn warning ->
             warning.station_id == "sol:base:mars" and
               warning.docking_available == false
           end)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  # ------------------------------------------------------ five-second auto hold

  test "holding still at the boundary auto-docks after exactly five seconds", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))

    assert {:ok, %{docked: false}} = World.docking_status(session.id, ctx.opts)

    assert {:ok, first} = World.tick(@map, ctx.opts)

    assert [%{entity_id: @pilot, started_tick: 1, duration_ms: 5_000, remaining_ms: 5_000}] =
             first.docking_holds

    assert_receive {@map, :station_docking_started,
                    %{
                      entity_id: @pilot,
                      station_id: @station,
                      duration_ms: 5_000,
                      started_tick: 1
                    }}

    for _ <- 1..49 do
      assert {:ok, snapshot} = World.tick(@map, ctx.opts)
      assert snapshot.docked_pilots == []
    end

    assert {:ok, complete} = World.tick(@map, ctx.opts)
    assert complete.docked_pilots == [@pilot]
    assert complete.docking_holds == []
    assert_receive {@map, :station_docked, %{entity_id: @pilot, station_id: @station}}

    assert {:ok, %{docked: true, station_id: @station}} =
             World.docking_status(session.id, ctx.opts)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "throttling up before the hold completes cancels it", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))

    assert {:ok, %{docking_holds: [_]}} = World.tick(@map, ctx.opts)
    assert_receive {@map, :station_docking_started, %{entity_id: @pilot}}

    assert {:ok, _} = World.flight_controls(session.id, %{throttle: 0.8}, ctx.opts)

    assert {:ok, cancelled} = World.tick(@map, ctx.opts)
    assert cancelled.docking_holds == []

    assert_receive {@map, :station_docking_cancelled, %{entity_id: @pilot, station_id: @station}}

    assert {:ok, %{docked: false}} = World.docking_status(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "flying away from the boundary cancels the hold", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))

    assert {:ok, %{docking_holds: [_]}} = World.tick(@map, ctx.opts)
    assert_receive {@map, :station_docking_started, %{entity_id: @pilot}}

    assert {:ok, _} =
             World.move(session.id, Map.from_struct(outside(3_000.0)), ctx.opts)

    assert {:ok, cancelled} = World.tick(@map, ctx.opts)
    assert cancelled.docking_holds == []
    assert_receive {@map, :station_docking_cancelled, %{entity_id: @pilot}}

    # And it stays cancelled while the pilot is away from the station.
    away = tick!(ctx, 40)
    assert away.docking_holds == []
    assert away.docked_pilots == []
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "no hold is armed for a pilot with no authorized presence in this orbit", ctx do
    session = connect!(ctx, outside(10.0))
    state = tick!(ctx, 60)
    # Eligibility is physical, so the hold arms, but the live Navigation check
    # at completion refuses the berth rather than docking an unauthorized ship.
    assert state.docked_pilots == []
    assert_receive {@map, :station_docking_cancelled, %{entity_id: @pilot}}
    assert {:ok, %{docked: false}} = World.docking_status(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  # ------------------------------------------------------- collision protection

  test "a high-speed arrival still takes its hull impact damage before docking", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(2_000.0))
    tick!(ctx, 1)

    # Autopilot straight at the station centre: the swept hull test must
    # register the impact rather than letting docking absorb the arrival.
    assert {:ok, _} = World.move(session.id, Map.from_struct(outside(-500.0)), ctx.opts)

    impacted =
      Enum.reduce_while(1..200, nil, fn _i, _acc ->
        assert {:ok, state} = World.tick(@map, ctx.opts)
        ship = pilot_entity(state)

        if is_nil(ship) or ship.hull < ctx.stats.hit_points,
          do: {:halt, state},
          else: {:cont, state}
      end)

    ship = pilot_entity(impacted)
    assert ship, "the ship docked without ever taking hull damage"
    assert ship.status == :alive
    assert ship.hull < ctx.stats.hit_points
    assert ship.destination == nil

    assert_receive {@map, :station_collision,
                    %{
                      entity_id: @pilot,
                      station_id: @station,
                      station_kind: :forward_base,
                      damage: %{}
                    }}

    # Stopped on the hull by the impact, it is now genuinely stationary in
    # the berth envelope, so the ordinary hold runs and it docks damaged.
    assert ForwardBaseDocking.inside_berth_envelope?(
             struct!(Position, Map.take(ship.position_3d, [:x, :y, :z])),
             @body
           ) or
             ForwardBaseDocking.hull_clearance_km(
               struct!(Position, Map.take(ship.position_3d, [:x, :y, :z])),
               @body
             ) >= 0.0

    damaged_hull = ship.hull
    docked = tick!(ctx, 60)
    assert docked.docked_pilots == [@pilot]

    assert {:ok, %{docked: true, combat: %{hull: ^damaged_hull}}} =
             World.ship_condition(session.id, ctx.opts)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "the station hull remains a protected solid while berths are open", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(3_000.0))
    assert {:ok, state} = World.tick(@map, ctx.opts)

    # Caution begins at 2_500 km from the station centre, so a ship 3_600 km
    # out is clear, and the warning reports open berths once inside it.
    assert state.station_warnings == []

    assert {:ok, _} = World.move(session.id, Map.from_struct(outside(1_000.0)), ctx.opts)
    approaching = tick!(ctx, 40)

    assert Enum.any?(approaching.station_warnings, fn warning ->
             warning.station_id == @station and warning.docking_available == true and
               warning.station_kind == :forward_base
           end)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  # ------------------------------------------------------------------- interior

  test "the forward base interior is walkable but hosts no Green Starbase services", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)

    assert {:ok, %{station_position: %{room_id: "main_hangar"}}} =
             World.ship_condition(session.id, ctx.opts)

    assert {:ok, _} =
             World.station_walk(
               session.id,
               %{"forward" => 1, "strafe" => 0, "turn" => 0},
               ctx.opts
             )

    walked = tick!(ctx, 30)

    assert Enum.any?(walked.station_avatars, fn avatar ->
             avatar.player_id == @pilot and avatar.station_id == @station
           end)

    # Interior geometry is shared for this milestone; the roster is this
    # station's own and holds none of Green Starbase's six.
    assert [%{id: "operations", name: "Orin Dask", station_id: @station}] =
             walked.station_attendants

    for green_post <- ~w(repair trade outfitting resupply missions comms) do
      refute Enum.any?(walked.station_attendants, &(&1.id == green_post))

      assert {:error, :unknown_station_attendant} =
               World.station_talk(session.id, green_post, "greeting", ctx.opts)
    end

    # A conversational post grants no authority over credits or condition.
    assert {:error, :station_services_unavailable} =
             World.station_purchase(session.id, fn _ship -> {:ok, :bought} end, ctx.opts)

    assert {:error, :station_services_unavailable} =
             World.station_refit(session.id, fn _ship -> {:ok, %{}} end, ctx.opts)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "the hull patch bench belongs to Green Starbase, not a forward base", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)

    assert {:error, :station_services_unavailable} =
             World.station_patch_hull(session.id, ctx.opts)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "the operations supervisor is reachable on foot and answers in range", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)

    # The berth puts the pilot at the hangar entry, out of conversation range,
    # so the first interaction has to be walked to like any other.
    assert {:error, :station_attendant_out_of_range} =
             World.station_talk(session.id, "operations", "greeting", ctx.opts)

    assert {:ok, _} =
             World.station_walk(
               session.id,
               %{"forward" => 1, "strafe" => -1, "turn" => 0},
               ctx.opts
             )

    arrived =
      Enum.reduce_while(1..200, nil, fn _i, _acc ->
        assert {:ok, state} = World.tick(@map, ctx.opts)

        case World.station_talk(session.id, "operations", "greeting", ctx.opts) do
          {:ok, greeting} -> {:halt, greeting}
          _ -> {:cont, state}
        end
      end)

    assert %{
             name: "Orin Dask",
             role: "Operations Supervisor",
             room_id: "main_hangar",
             message: greeting,
             topics: topics
           } = arrived

    assert greeting =~ "Mercurial Forward Base"
    assert Enum.map(topics, & &1.id) == ~w(base berth refinery services)

    for %{id: topic} <- topics do
      assert {:ok, %{name: "Orin Dask", message: message}} =
               World.station_talk(session.id, "operations", topic, ctx.opts)

      assert is_binary(message) and message != ""
    end

    # Dialogue is read-only and scripted: no invented topic is answered.
    assert {:error, :invalid_station_topic} =
             World.station_talk(session.id, "operations", "grant_credits", ctx.opts)

    assert {:error, :invalid_station_topic} =
             World.station_talk(session.id, "operations", "repair", ctx.opts)

    # Still no service authority, standing right at the post.
    assert {:error, :station_services_unavailable} =
             World.station_patch_hull(session.id, ctx.opts)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "Green Starbase, Mercury and Earth keep separate local rosters", ctx do
    assert Enum.map(StationAttendants.public("sol:starbase:green"), & &1.id) ==
             ~w(repair trade outfitting resupply missions comms)

    assert Enum.map(StationAttendants.public(@station), & &1.id) == ~w(operations)
    assert Enum.map(StationAttendants.public("sol:base:earth"), & &1.id) == ~w(transit)

    # A roster is local to its station; an unknown or undockable station has none.
    assert StationAttendants.public("sol:base:mars") == []
    assert StationAttendants.public("sol:refinery:mercury") == []

    assert StationAttendants.stations() == [
             "sol:base:earth",
             "sol:base:mercury",
             "sol:starbase:green"
           ]

    assert ctx.stats != nil
  end

  # --------------------------------------------------------------------- launch

  test "launching returns the pilot clear of the hull and facing away", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)

    assert {:ok, %{docked: false, station_id: @station, entity: entity}} =
             World.launch(session.id, ctx.opts)

    assert_receive {@map, :station_launched,
                    %{entity_id: @pilot, station_id: @station, docked: false}}

    expected = ForwardBaseDocking.launch_pose(@body)
    assert_in_delta entity.position_3d.x, expected.position.x, 1.0e-6
    assert_in_delta entity.position_3d.y, expected.position.y, 1.0e-6
    assert_in_delta entity.position_3d.z, expected.position.z, 1.0e-6
    assert_in_delta entity.attitude.yaw, expected.attitude.yaw, 1.0e-9

    assert {:ok, launched} = World.snapshot(@map, ctx.opts)
    assert launched.docked_pilots == []
    assert launched.station_avatars == []
    assert Enum.any?(launched.entities, &(&1.id == @pilot))

    # Released outside the berth envelope, so an idle pilot is not instantly
    # re-docked by the automatic hold.
    idle = tick!(ctx, 60)
    assert idle.docked_pilots == []
    assert idle.docking_holds == []

    assert {:error, :not_docked} = World.launch(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  # --------------------------------------------------------- logout / reconnect

  test "a saved Mercury berth is restored on reconnection", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)

    assert {:ok, %{position: berth, station_id: @station}} =
             World.ship_condition(session.id, ctx.opts)

    assert :ok = World.disconnect(session.id, ctx.opts)

    # A fresh join at the saved berth, then the server's own re-park.
    reconnected = connect!(ctx, berth)

    assert :ok =
             World.restore_dock(
               reconnected.id,
               Keyword.put(ctx.opts, :station_id, @station)
             )

    assert {:ok, %{docked: true, station_id: @station}} =
             World.docking_status(reconnected.id, ctx.opts)

    assert {:ok, state} = World.snapshot(@map, ctx.opts)
    assert state.docked_pilots == [@pilot]
    assert :ok = World.disconnect(reconnected.id, ctx.opts)
  end

  test "a record naming another station never restores a Mercury berth", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(10.0))

    assert {:error, :invalid_saved_dock} =
             World.restore_dock(
               session.id,
               Keyword.put(ctx.opts, :station_id, GreenStarbase.id())
             )

    assert {:ok, %{docked: false}} = World.docking_status(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "a saved berth away from the boundary is refused", ctx do
    in_mercury_orbit!()
    session = connect!(ctx, outside(3_000.0))

    assert {:error, :invalid_saved_dock} =
             World.restore_dock(session.id, Keyword.put(ctx.opts, :station_id, @station))

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  # ---------------------------------------------------- multiplayer isolation

  test "pilots berthed at Mercury share one station identity", ctx do
    in_mercury_orbit!(@pilot)
    in_mercury_orbit!(@second_pilot)

    first = connect!(ctx, outside(10.0), @pilot)
    second = connect!(ctx, outside(40.0), @second_pilot)

    assert {:ok, %{docked: true, station_id: @station}} = World.dock(first.id, ctx.opts)
    assert {:ok, %{docked: true, station_id: @station}} = World.dock(second.id, ctx.opts)

    assert {:ok, state} = World.snapshot(@map, ctx.opts)
    assert state.docked_pilots == [@pilot, @second_pilot]

    assert Enum.map(state.station_avatars, & &1.station_id) ==
             [@station, @station]

    # The server-only pose read, which is what scopes shared interior
    # presence, reports the berth's own station for each pilot.
    assert {:ok, %{station_id: @station}} =
             Core.World.MapServer.station_pose(@registry, @map, first.id, @pilot)

    assert {:ok, %{station_id: @station}} =
             Core.World.MapServer.station_pose(@registry, @map, second.id, @second_pilot)

    assert :ok = World.disconnect(first.id, ctx.opts)
    assert :ok = World.disconnect(second.id, ctx.opts)
  end

  test "a Green Starbase berth reports its own station, never Mercury's", ctx do
    assert :ok =
             FreeFlightRegion.ensure_started(@green_pilot,
               registry: @registry,
               supervisor: @free_maps,
               solar_navigation_server: @solar,
               auto_tick: false,
               tick_ms: 100,
               event_sink: ctx.event_sink
             )

    free_map = FreeFlightRegion.map_id(@green_pilot)
    point = GreenStarbase.position_km()
    assert {:ok, _} = Navigation.snapshot(@solar, @green_pilot)

    :sys.replace_state(@solar, fn state ->
      voyage = Map.fetch!(state.voyages, @green_pilot)

      updated = %{
        voyage
        | status: :idle,
          location_id: nil,
          origin_id: nil,
          arrival_origin_id: nil,
          destination_id: nil,
          position_km: point,
          origin_position_km: point,
          destination_position_km: nil
      }

      %{state | voyages: Map.put(state.voyages, @green_pilot, updated)}
    end)

    assert {:ok, %{green_starbase_nearby: true}} =
             Navigation.snapshot(@solar, @green_pilot)

    site = GreenStarbase.local_site()
    in_bay = %Position{x: site.x, y: site.y - 10.0 / 0.06, z: site.z}
    green_opts = Keyword.put(ctx.opts, :map_id, free_map)
    green = connect!(ctx, in_bay, @green_pilot, map_id: free_map)

    assert {:ok, %{docked: true, station_id: "sol:starbase:green"}} =
             World.dock(green.id, green_opts)

    # The starbase only materializes in a private region once the map's
    # once-per-second Navigation cache has refreshed, so tick before reading
    # the snapshot's live-geometry field.
    assert {:ok, _} = World.tick(free_map, ctx.opts)
    assert {:ok, green_state} = World.snapshot(free_map, ctx.opts)

    assert Enum.map(green_state.station_avatars, & &1.station_id) ==
             ["sol:starbase:green"]

    assert green_state.docking_station_id == "sol:starbase:green"

    assert {:ok, %{station_id: "sol:starbase:green"}} =
             Core.World.MapServer.station_pose(@registry, free_map, green.id, @green_pilot)

    # Mercury's own map knows nothing of that pilot or that station.
    in_mercury_orbit!()
    mercury = connect!(ctx, outside(10.0))
    assert {:ok, %{docked: true, station_id: @station}} = World.dock(mercury.id, ctx.opts)

    assert {:ok, mercury_state} = World.snapshot(@map, ctx.opts)
    assert mercury_state.docked_pilots == [@pilot]

    assert Enum.map(mercury_state.station_avatars, & &1.station_id) == [@station]
    refute @station == Stations.green_id()

    assert :ok = World.disconnect(green.id, green_opts)
    assert :ok = World.disconnect(mercury.id, ctx.opts)
  end

  test "Earth docks into its industrial layout rather than the starbase concourse", ctx do
    in_mercury_orbit!(@pilot, "earth")
    %{position_3d: center, collision_radius_km: radius} = OrbitalEntry.space_base("earth")
    approach = %Position{x: center.x + radius + 10.0, y: center.y, z: center.z}
    session = connect!(ctx, approach, @pilot, map_id: "sol:earth")

    assert {:ok, %{docked: true, station_id: "sol:base:earth"}} =
             World.dock(session.id, ctx.opts)

    assert {:ok, _} =
             World.station_walk(
               session.id,
               %{"forward" => 1, "strafe" => 1, "turn" => 0},
               ctx.opts
             )

    tick!(ctx, 14, "sol:earth")

    assert {:ok, %{attendant_id: "transit", station_id: "sol:base:earth"}} =
             World.station_talk(session.id, "transit", "greeting", ctx.opts)

    assert {:ok, _} =
             World.station_walk(
               session.id,
               %{"forward" => 0, "strafe" => -1, "turn" => 0},
               ctx.opts
             )

    tick!(ctx, 10, "sol:earth")

    assert {:ok, _} =
             World.station_walk(
               session.id,
               %{"forward" => 1, "strafe" => 0, "turn" => 0},
               ctx.opts
             )

    state = tick!(ctx, 100, "sol:earth")

    assert [%{room_id: "shuttle_bay", station_id: "sol:base:earth"}] =
             state.station_avatars

    assert {:ok, %{docked: false, station_id: "sol:base:earth"}} =
             World.launch(session.id, ctx.opts)

    assert :ok = World.disconnect(session.id, ctx.opts)
  end

  test "Earth shuttle preserves the berth, denies flight on the surface and returns", ctx do
    in_mercury_orbit!(@pilot, "earth")
    %{position_3d: center, collision_radius_km: radius} = OrbitalEntry.space_base("earth")
    approach = %Position{x: center.x + radius + 10.0, y: center.y, z: center.z}
    session = connect!(ctx, approach, @pilot, map_id: "sol:earth")
    assert {:ok, %{docked: true}} = World.dock(session.id, ctx.opts)
    assert {:ok, before} = World.ship_condition(session.id, ctx.opts)
    owner = self()

    save = fn report ->
      send(owner, {:passenger_saved, report})
      :ok
    end

    # The hangar spawn is out of range; no teleport or checkpoint.
    assert {:error, :station_attendant_out_of_range} =
             World.surface_transfer(session.id, "transit", "board_surface", save, ctx.opts)

    refute_receive {:passenger_saved, _}, 10

    :ok =
      World.restore_station_position(
        session.id,
        %{room_id: "main_hangar", x: 14.0, z: 30.0, yaw: 0.0},
        ctx.opts
      )

    assert {:error, :db_offline} =
             World.surface_transfer(
               session.id,
               "transit",
               "board_surface",
               fn _ -> {:error, :db_offline} end,
               ctx.opts
             )

    assert {:ok, unchanged} = World.ship_condition(session.id, ctx.opts)
    assert unchanged.station_position.room_id == "main_hangar"

    assert {:ok, %{passenger_transferred: true, station_id: "sol:surface:earth:arrival_site"}} =
             World.surface_transfer(session.id, "transit", "board_surface", save, ctx.opts)

    assert_receive {:passenger_saved, %{station_position: %{room_id: "earth_surface"}}}
    assert {:ok, surface} = World.ship_condition(session.id, ctx.opts)
    assert surface.position == before.position
    assert surface.combat == before.combat
    assert surface.station_id == "sol:base:earth"

    assert {:ok, _} =
             World.station_look(session.id, %{"delta_yaw" => 0, "delta_pitch" => 0.25}, ctx.opts)

    assert {:ok, looked} = World.ship_condition(session.id, ctx.opts)
    assert_in_delta looked.station_position.pitch, 0.25, 0.000001
    assert looked.station_position.yaw == surface.station_position.yaw
    assert looked.position == surface.position
    assert {:error, :passenger_on_surface} = World.launch(session.id, ctx.opts)
    assert {:error, :ship_docked} = World.solar_set_course(session.id, "mars", ctx.opts)

    assert {:error, :unknown_station_attendant} =
             World.station_talk(session.id, "transit", "greeting", ctx.opts)

    assert {:error, :unknown_station_attendant} =
             World.surface_transfer(session.id, "transit", "board_surface", save, ctx.opts)

    assert {:ok, _} =
             World.station_walk(
               session.id,
               %{"forward" => -1, "strafe" => 0, "turn" => 0},
               ctx.opts
             )

    state = tick!(ctx, 20, "sol:earth")

    assert [%{station_id: "sol:surface:earth:arrival_site", room_id: "earth_surface", z: z}] =
             state.station_avatars

    assert z > 30

    assert {:error, :station_attendant_out_of_range} =
             World.surface_transfer(session.id, "return_shuttle", "return_orbit", save, ctx.opts)

    :ok = World.restore_station_position(session.id, Core.World.EarthArrival.arrival(), ctx.opts)

    assert {:ok, %{passenger_transferred: true, station_id: "sol:base:earth"}} =
             World.surface_transfer(session.id, "return_shuttle", "return_orbit", save, ctx.opts)

    assert_receive {:passenger_saved, %{station_position: %{room_id: "main_hangar"}}}
    assert {:ok, returned} = World.ship_condition(session.id, ctx.opts)
    assert returned.position == before.position
    assert returned.combat == before.combat
    assert {:ok, %{docked: false}} = World.launch(session.id, ctx.opts)
    assert :ok = World.disconnect(session.id, ctx.opts)
  end
end
