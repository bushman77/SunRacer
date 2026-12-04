defmodule Core.Universe.SurfaceCoordinates do
  @moduledoc """
  Planet-scale, body-fixed surface addresses, independent of compressed
  orbital gameplay coordinates. Six cube faces projected onto a sphere
  cover the entire solid body's reference surface, including the poles.
  A level-14 face has 16,384 cells on each axis. Cell sizes vary with
  projection and body radius; this is addressing, not a terrain generator.

  A position consists of face, integer cell indices, fractions inside the
  cell, and height in metres above the reference sphere. Rendering must
  convert to a nearby local origin before uploading float32 vertices.
  No map, landing permission or walking authority follows from an address.
  """

  alias Core.Universe.{Sol, SurfaceTransit}

  @cells 16_384
  @faces ~w(px nx py ny pz nz)
  @max_height_m 100_000.0

  def cells_per_face, do: @cells
  def faces, do: @faces

  @doc "Canonical address from latitude and longitude in degrees."
  def from_lat_lon(body, latitude, longitude, height_m \\ 0.0) do
    if SurfaceTransit.surface_capable?(body) and
         bounded?(latitude, 90.0) and bounded?(longitude, 180.0) and
         bounded?(height_m, @max_height_m) do
      lat = latitude * :math.pi() / 180.0
      lon = longitude * :math.pi() / 180.0
      cos_lat = :math.cos(lat)

      vector =
        cond do
          latitude == 90 -> {0.0, 0.0, 1.0}
          latitude == -90 -> {0.0, 0.0, -1.0}
          abs(longitude) == 180 -> {-cos_lat, 0.0, :math.sin(lat)}
          true -> {cos_lat * :math.cos(lon), cos_lat * :math.sin(lon), :math.sin(lat)}
        end

      from_direction(body, vector, height_m)
    else
      {:error, :invalid_surface_coordinates}
    end
  end

  @doc "Encode a nonzero body-fixed direction. Ties choose X, then Y, then Z."
  def from_direction(body, {x, y, z}, height_m) do
    if SurfaceTransit.surface_capable?(body) and
         Enum.all?([x, y, z], &bounded?(&1, 1.0e12)) and
         bounded?(height_m, @max_height_m) and
         max(abs(x), max(abs(y), abs(z))) > 0 do
      {face, u, v} = face_uv(x, y, z)
      {i, s} = cell(u)
      {j, t} = cell(v)
      {:ok, %{body_id: body, face: face, i: i, j: j, s: s, t: t, height_m: height_m * 1.0}}
    else
      {:error, :invalid_surface_coordinates}
    end
  end

  def from_direction(_, _, _), do: {:error, :invalid_surface_coordinates}

  @doc "Structural address validation. Does not authorize a playable location."
  def valid?(%{body_id: body, face: face, i: i, j: j, s: s, t: t, height_m: h}) do
    SurfaceTransit.surface_capable?(body) and face in @faces and
      is_integer(i) and i >= 0 and i < @cells and
      is_integer(j) and j >= 0 and j < @cells and
      fraction?(s, i) and fraction?(t, j) and bounded?(h, @max_height_m)
  end

  def valid?(_), do: false

  @doc "Convert a validated address to body-centred Cartesian metres."
  def cartesian(address) do
    if valid?(address) do
      {:ok, radius_km} = Sol.planet_radius_km(address.body_id)
      u = 2.0 * (address.i + address.s) / @cells - 1.0
      v = 2.0 * (address.j + address.t) / @cells - 1.0
      {x, y, z} = direction(address.face, u, v)

      scale =
        (radius_km * 1_000.0 + address.height_m) /
          :math.sqrt(x * x + y * y + z * z)

      {:ok, %{x: x * scale, y: y * scale, z: z * scale}}
    else
      {:error, :invalid_surface_coordinates}
    end
  end

  @doc "Convert a body-fixed Cartesian point in metres to a surface address."
  def from_cartesian(body, %{x: x, y: y, z: z}) do
    with true <- SurfaceTransit.surface_capable?(body),
         true <- Enum.all?([x, y, z], &bounded?(&1, 1.0e12)),
         {:ok, radius} <- Sol.planet_radius_km(body) do
      height = :math.sqrt(x * x + y * y + z * z) - radius * 1_000.0
      from_direction(body, {x, y, z}, height)
    else
      _ -> {:error, :invalid_surface_coordinates}
    end
  end

  def from_cartesian(_, _), do: {:error, :invalid_surface_coordinates}

  @doc "East/up/north tangent-frame offset in metres from a nearby origin."
  def local_offset(%{body_id: body} = origin, %{body_id: body} = target) do
    with {:ok, a} <- cartesian(origin), {:ok, b} <- cartesian(target) do
      horizontal = :math.sqrt(a.x * a.x + a.y * a.y)
      radius = :math.sqrt(horizontal * horizontal + a.z * a.z)
      up = {a.x / radius, a.y / radius, a.z / radius}

      east =
        if horizontal > 1.0e-8,
          do: {-a.y / horizontal, a.x / horizontal, 0.0},
          else: {0.0, 1.0, 0.0}

      north = cross(up, east)
      delta = {b.x - a.x, b.y - a.y, b.z - a.z}

      {:ok, %{east_m: dot(delta, east), up_m: dot(delta, up), north_m: dot(delta, north)}}
    end
  end

  def local_offset(_, _), do: {:error, :invalid_surface_coordinates}

  defp cross({a, b, c}, {x, y, z}), do: {b * z - c * y, c * x - a * z, a * y - b * x}
  defp dot({a, b, c}, {x, y, z}), do: a * x + b * y + c * z

  @doc """
  Move along a great circle by a local east/north displacement in metres.
  The address crosses cube faces, the antimeridian and poles without a
  region wall. Height is retained; terrain authority must sample it again.
  This is coordinate math, not permission to move or traverse water.
  """
  def advance(address, east_m, north_m) do
    with true <- valid?(address),
         true <- bounded?(east_m, 40_000_000.0) and bounded?(north_m, 40_000_000.0),
         {:ok, radius_km} <- Sol.planet_radius_km(address.body_id),
         {:ok, p} <- cartesian(address) do
      distance = :math.sqrt(east_m * east_m + north_m * north_m)

      if distance == 0.0 do
        {:ok, address}
      else
        up = normalize({p.x, p.y, p.z})
        horizontal = :math.sqrt(p.x * p.x + p.y * p.y)

        east =
          if horizontal > 1.0e-8,
            do: {-p.y / horizontal, p.x / horizontal, 0.0},
            else: {0.0, 1.0, 0.0}

        north = cross(up, east)
        tangent = add(scale(east, east_m / distance), scale(north, north_m / distance))
        angle = distance / (radius_km * 1_000.0 + address.height_m)
        target = add(scale(up, :math.cos(angle)), scale(tangent, :math.sin(angle)))
        from_direction(address.body_id, target, address.height_m)
      end
    else
      _ -> {:error, :invalid_surface_coordinates}
    end
  end

  @doc "Great-circle distance along the body's reference sphere, in metres."
  def distance_m(%{body_id: body} = first, %{body_id: body} = last) do
    with {:ok, a} <- cartesian(first),
         {:ok, b} <- cartesian(last),
         {:ok, radius_km} <- Sol.planet_radius_km(body) do
      u = normalize({a.x, a.y, a.z})
      v = normalize({b.x, b.y, b.z})
      {x, y, z} = cross(u, v)
      angle = :math.atan2(:math.sqrt(x * x + y * y + z * z), dot(u, v))
      {:ok, radius_km * 1_000.0 * angle}
    end
  end

  def distance_m(_, _), do: {:error, :invalid_surface_coordinates}

  @doc """
  Conservative spherical-cap tile query at a quadtree level (0..14).
  Includes all potentially intersecting cells, not merely cells whose
  centres fall inside the radius. False positives near edges are allowed.
  Bounded output: callers must choose a coarser level or smaller radius
  if the explicit budget is exceeded. Never allocates the global grid.
  Tile keys are {body_id, face, level, i, j}.
  """
  def tiles_within(address, radius_m, level, budget \\ 512) do
    with true <- valid?(address),
         true <- bounded?(radius_m, 20_000_000.0) and radius_m >= 0,
         true <- is_integer(level) and level in 0..14,
         true <- is_integer(budget) and budget in 1..4096,
         {:ok, p} <- cartesian(address),
         {:ok, radius_km} <- Sol.planet_radius_km(address.body_id) do
      centre = normalize({p.x, p.y, p.z})
      cap = radius_m / (radius_km * 1_000.0)
      roots = Enum.map(@faces, &{&1, 0, 0, 0})
      collect_tiles(roots, address.body_id, centre, cap, level, budget, [])
    else
      _ -> {:error, :invalid_tile_query}
    end
  end

  defp collect_tiles([], _body, _centre, _cap, _target, _remaining, acc),
    do: {:ok, Enum.reverse(acc)}

  defp collect_tiles([{face, level, i, j} | rest], body, centre, cap, target, remaining, acc) do
    size = :math.pow(2, level)
    u = -1.0 + (2.0 * i + 1.0) / size
    v = -1.0 + (2.0 * j + 1.0) / size
    tile_centre = normalize(direction(face, u, v))
    # The normalization map on each face has differential norm <= 1,
    # hence the angular distance from centre to any tile point is bounded
    # by the Euclidean half-diagonal in face coordinates.
    bound = :math.sqrt(2.0) / size
    threshold = :math.cos(min(:math.pi(), cap + bound + 1.0e-12))

    cond do
      dot(centre, tile_centre) < threshold ->
        collect_tiles(rest, body, centre, cap, target, remaining, acc)

      level == target and remaining == 0 ->
        {:error, :tile_budget_exceeded}

      level == target ->
        collect_tiles(rest, body, centre, cap, target, remaining - 1, [
          {body, face, level, i, j} | acc
        ])

      true ->
        children =
          for dj <- 0..1, di <- 0..1, do: {face, level + 1, i * 2 + di, j * 2 + dj}

        collect_tiles(children ++ rest, body, centre, cap, target, remaining, acc)
    end
  end

  defp normalize({x, y, z}) do
    scale({x, y, z}, 1.0 / :math.sqrt(x * x + y * y + z * z))
  end

  defp scale({x, y, z}, n), do: {x * n, y * n, z * n}
  defp add({a, b, c}, {x, y, z}), do: {a + x, b + y, c + z}

  @doc """
  Locate a canonical surface address in a quadtree tile at the requested level.
  Returns the existing tile key and normalized within-tile fractions u/v.
  The outer face boundary belongs to the final tile with fraction 1.0.
  """
  def tile_position(address, level) do
    if valid?(address) and is_integer(level) and level in 0..14 do
      size = Integer.pow(2, level)
      scale = size / @cells
      x = (address.i + address.s) * scale
      y = (address.j + address.t) * scale
      i = min(size - 1, floor(x))
      j = min(size - 1, floor(y))

      {:ok, %{key: {address.body_id, address.face, level, i, j}, u: x - i, v: y - j}}
    else
      {:error, :invalid_tile_query}
    end
  end

  @doc "Stable terrain-cell identity; altitude and within-cell fractions are excluded."
  def chunk_key(address) do
    if valid?(address) do
      {:ok, {address.body_id, address.face, address.i, address.j}}
    else
      {:error, :invalid_surface_coordinates}
    end
  end

  @doc "JSON-safe representation, independent of orbital checkpoint fields."
  def dump(address) do
    if valid?(address) do
      {:ok,
       %{
         "body_id" => address.body_id,
         "face" => address.face,
         "i" => address.i,
         "j" => address.j,
         "s" => address.s,
         "t" => address.t,
         "height_m" => address.height_m
       }}
    else
      {:error, :invalid_surface_coordinates}
    end
  end

  def load(
        %{
          "body_id" => body,
          "face" => face,
          "i" => i,
          "j" => j,
          "s" => s,
          "t" => t,
          "height_m" => h
        } = data
      )
      when map_size(data) == 7 do
    address = %{body_id: body, face: face, i: i, j: j, s: s, t: t, height_m: h}
    if valid?(address), do: {:ok, address}, else: {:error, :invalid_surface_coordinates}
  end

  def load(_), do: {:error, :invalid_surface_coordinates}

  defp face_uv(x, y, z) do
    ax = abs(x)
    ay = abs(y)
    az = abs(z)

    cond do
      ax >= ay and ax >= az and x > 0 -> {"px", y / ax, z / ax}
      ax >= ay and ax >= az -> {"nx", -y / ax, z / ax}
      ay >= az and y > 0 -> {"py", -x / ay, z / ay}
      ay >= az -> {"ny", x / ay, z / ay}
      z > 0 -> {"pz", y / az, -x / az}
      true -> {"nz", y / az, x / az}
    end
  end

  defp direction("px", u, v), do: {1.0, u, v}
  defp direction("nx", u, v), do: {-1.0, -u, v}
  defp direction("py", u, v), do: {-u, 1.0, v}
  defp direction("ny", u, v), do: {u, -1.0, v}
  defp direction("pz", u, v), do: {-v, u, 1.0}
  defp direction("nz", u, v), do: {v, u, -1.0}

  defp cell(uv) do
    coord = min(@cells * 1.0, max(0.0, (uv + 1.0) * @cells / 2.0))
    i = min(@cells - 1, floor(coord))
    {i, coord - i}
  end

  defp fraction?(n, index),
    do: bounded?(n, 1.0) and n >= 0 and (n < 1.0 or index == @cells - 1)

  defp bounded?(n, limit) when is_number(n), do: n == n and abs(n) <= limit
  defp bounded?(_, _), do: false
end
