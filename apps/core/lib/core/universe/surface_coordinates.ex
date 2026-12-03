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
      {:ok, %{body_id: body, face: face, i: i, j: j, s: s, t: t,
        height_m: height_m * 1.0}}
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
      scale = (radius_km * 1_000.0 + address.height_m) /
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
      height = :math.sqrt(x*x + y*y + z*z) - radius * 1_000.0
      from_direction(body, {x, y, z}, height)
    else
      _ -> {:error, :invalid_surface_coordinates}
    end
  end

  def from_cartesian(_, _), do: {:error, :invalid_surface_coordinates}

  @doc "East/up/north tangent-frame offset in metres from a nearby origin."
  def local_offset(%{body_id: body} = origin, %{body_id: body} = target) do
    with {:ok, a} <- cartesian(origin), {:ok, b} <- cartesian(target) do
      horizontal = :math.sqrt(a.x*a.x + a.y*a.y)
      radius = :math.sqrt(horizontal*horizontal + a.z*a.z)
      up = {a.x/radius, a.y/radius, a.z/radius}
      east = if horizontal > 1.0e-8,
        do: {-a.y/horizontal, a.x/horizontal, 0.0},
        else: {0.0, 1.0, 0.0}
      north = cross(up, east)
      delta = {b.x-a.x, b.y-a.y, b.z-a.z}

      {:ok, %{east_m: dot(delta, east), up_m: dot(delta, up),
        north_m: dot(delta, north)}}
    end
  end

  def local_offset(_, _), do: {:error, :invalid_surface_coordinates}

  defp cross({a,b,c}, {x,y,z}), do: {b*z-c*y, c*x-a*z, a*y-b*x}
  defp dot({a,b,c}, {x,y,z}), do: a*x+b*y+c*z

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
      {:ok, %{"body_id" => address.body_id, "face" => address.face,
        "i" => address.i, "j" => address.j, "s" => address.s,
        "t" => address.t, "height_m" => address.height_m}}
    else
      {:error, :invalid_surface_coordinates}
    end
  end

  def load(%{"body_id" => body, "face" => face, "i" => i, "j" => j,
      "s" => s, "t" => t, "height_m" => h} = data) when map_size(data) == 7 do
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
