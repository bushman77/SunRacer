defmodule Core.World.PassengerCheckpoint do
  @moduledoc """
  Versioned passenger checkpoint contract, independent of the orbital
  ship pose and voyage. Validation is structural, not boarding permission.
  This module does not create trips, reserve berths, or write a database.
  Runtime commissioning must atomically reconcile these checkpoints with
  actual ship ownership, docking, destination readiness and pilot presence.
  """

  alias Core.Universe.{SurfaceCoordinates, SurfaceTransit}

  @phases ~w(outbound_transit surface return_transit)

  def load(
        %{
          "version" => 1,
          "player_id" => player,
          "ship_id" => ship,
          "voyage_number" => voyage,
          "trip_id" => trip,
          "route_id" => route_id,
          "route_revision" => revision,
          "station_id" => station,
          "region_id" => region,
          "phase" => phase,
          "surface_address" => address
        } = data
      )
      when map_size(data) == 11 do
    with true <- positive?(player) and positive?(ship),
         true <- is_integer(voyage) and voyage >= 0,
         true <- is_binary(trip) and byte_size(trip) in 1..96,
         true <- phase in @phases,
         {:ok, route} <- SurfaceTransit.route_from(station),
         true <-
           route.id == route_id and route.revision === revision and
             route.destination_id == region,
         :ok <- validate_address(phase, address, route.body_id) do
      {:ok, data}
    else
      _ -> {:error, :invalid_passenger_checkpoint}
    end
  end

  def load(_), do: {:error, :invalid_passenger_checkpoint}

  # Outbound travel has not arrived. Surface and return travel retain the
  # last known ground address for recovery; this does not make it walkable.
  defp validate_address("outbound_transit", nil, _), do: :ok

  defp validate_address(phase, saved, body)
       when phase in ["surface", "return_transit"] do
    case SurfaceCoordinates.load(saved) do
      {:ok, %{body_id: ^body}} -> :ok
      _ -> :error
    end
  end

  defp validate_address(_, _, _), do: :error
  defp positive?(n), do: is_integer(n) and n > 0
end
