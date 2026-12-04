defmodule Core.World.StationAttendantsTest do
  use ExUnit.Case, async: true
  alias Core.World.{StationAttendants, StationInterior}

  @green "sol:starbase:green"

  @ship %{hull: 205, max_hull: 300, shields: 12, max_shields: 50}

  test "exactly six unique, named staff appear in the appropriate service rooms" do
    people = StationAttendants.public(@green)
    assert length(people) == 6
    assert length(Enum.uniq(Enum.map(people, & &1.id))) == 6
    assert length(Enum.uniq(Enum.map(people, & &1.room_id))) == 6

    for npc <- people do
      assert is_binary(npc.name) and byte_size(npc.name) > 0
      assert is_binary(npc.role) and byte_size(npc.role) > 0
      assert StationInterior.room_at(npc.x, npc.z) == npc.room_id
      refute Map.has_key?(npc, :responses)
    end
  end

  test "dialogues are within each room's actual kiosk range and use fixed topics" do
    for npc <- StationAttendants.public(@green) do
      position = %{room_id: npc.room_id, x: npc.x, z: npc.z}

      assert {:ok, %{name: name, topics: topics}} =
               StationAttendants.talk(@green, position, @ship, npc.id, "greeting")

      assert name == npc.name

      assert length(topics) ==
               if(npc.id in ["repair", "outfitting", "trade"], do: 3, else: 2)

      for topic <- topics do
        assert {:ok, %{message: message}} =
                 StationAttendants.talk(@green, position, @ship, npc.id, topic.id)

        assert byte_size(message) > 20
      end

      assert {:error, :invalid_station_topic} =
               StationAttendants.talk(@green, position, @ship, npc.id, "grant_credits")

      assert {:error, :station_attendant_out_of_range} =
               StationAttendants.talk(
                 @green,
                 %{position | x: npc.x + 100},
                 @ship,
                 npc.id,
                 "greeting"
               )

      assert {:error, :station_attendant_out_of_range} =
               StationAttendants.talk(
                 @green,
                 %{position | room_id: "concourse"},
                 @ship,
                 npc.id,
                 "greeting"
               )
    end
  end

  test "successful dialogue carries the canonical station and contact identity" do
    for station <- ["sol:starbase:green", "sol:base:mercury", "sol:base:earth"] do
      for npc <- StationAttendants.public(station) do
        pose = %{room_id: npc.room_id, x: npc.x, z: npc.z}

        assert {:ok, %{station_id: ^station, attendant_id: id}} =
                 StationAttendants.talk(station, pose, @ship, npc.id, "greeting")

        assert id == npc.id
      end
    end
  end

  test "repair engineer reports actual parked ship condition without modifying it" do
    repair = Enum.find(StationAttendants.public(@green), &(&1.id == "repair"))
    pose = %{room_id: "repair_bay", x: repair.x, z: repair.z}

    assert {:ok, %{message: text}} =
             StationAttendants.talk(@green, pose, @ship, "repair", "condition")

    assert text =~ "205/300"
    assert text =~ "12/50"
    assert text =~ "no repairs have been performed"
  end

  test "Mara offers a complimentary repair topic while dialogue stays read-only" do
    mara = Enum.find(StationAttendants.public(@green), &(&1.id == "repair"))
    pose = %{room_id: "repair_bay", x: mara.x, z: mara.z}

    assert {:ok, %{topics: topics}} =
             StationAttendants.talk(@green, pose, @ship, "repair", "greeting")

    assert Enum.any?(topics, &(&1.id == "repair"))

    assert {:ok, %{message: text}} =
             StationAttendants.talk(@green, pose, @ship, "repair", "repair")

    assert text =~ "No credits"
  end

  test "Earth transit enquiries are local and boarding requires a separate service" do
    assert [desk] = StationAttendants.public("sol:base:earth")
    assert desk.id == "transit"
    assert StationInterior.room_at(desk.x, desk.z) == desk.room_id
    pose = %{room_id: desk.room_id, x: desk.x, z: desk.z}

    assert {:ok, %{topics: topics}} =
             StationAttendants.talk("sol:base:earth", pose, @ship, desk.id, "greeting")

    assert Enum.any?(topics, &(&1.id == "surface_taxi"))

    assert {:ok, %{message: message}} =
             StationAttendants.talk("sol:base:earth", pose, @ship, desk.id, "surface_taxi")

    assert message =~ "complimentary"
    assert Enum.any?(topics, &(&1.id == "board_surface"))

    assert {:ok, %{message: boarding}} =
             StationAttendants.talk("sol:base:earth", pose, @ship, desk.id, "board_surface")

    assert boarding =~ "authorized passenger transfer service"

    assert {:error, :invalid_station_topic} =
             StationAttendants.talk("sol:base:earth", pose, @ship, desk.id, "board")

    assert {:error, :station_attendant_out_of_range} =
             StationAttendants.talk(
               "sol:base:earth",
               %{pose | x: desk.x + 30},
               @ship,
               desk.id,
               "surface_taxi"
             )

    assert {:error, :unknown_station_attendant} =
             StationAttendants.talk("sol:base:mercury", pose, @ship, desk.id, "surface_taxi")
  end
end
