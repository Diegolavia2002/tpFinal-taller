defmodule Ticketera.WaitingRoomTest do
  use ExUnit.Case, async: true

  alias Ticketera.WaitingRoom

  defp room_con(batch_size, user_ids) do
    {:ok, room} = WaitingRoom.new(batch_size)

    Enum.reduce(user_ids, room, fn user_id, room ->
      {:ok, room, _position} = WaitingRoom.join(room, user_id)
      room
    end)
  end

  test "new crea una sala vacía" do
    {:ok, room} = WaitingRoom.new(3)

    assert room.batch_size == 3
    assert WaitingRoom.size(room) == 0
  end

  test "new rechaza tamaños de lote inválidos" do
    assert WaitingRoom.new(0) == {:error, :invalid_batch_size}
    assert WaitingRoom.new(-1) == {:error, :invalid_batch_size}
    assert WaitingRoom.new("3") == {:error, :invalid_batch_size}
  end

  test "join respeta el orden FIFO" do
    {:ok, room} = WaitingRoom.new(5)

    {:ok, room, 1} = WaitingRoom.join(room, "ana")
    {:ok, room, 2} = WaitingRoom.join(room, "beto")
    {:ok, room, 3} = WaitingRoom.join(room, "carla")

    assert WaitingRoom.position(room, "ana") == {:ok, 1}
    assert WaitingRoom.position(room, "beto") == {:ok, 2}
    assert WaitingRoom.position(room, "carla") == {:ok, 3}
    assert WaitingRoom.size(room) == 3
  end

  test "join rechaza a un usuario que ya está en la cola" do
    room = room_con(5, ["ana"])

    assert WaitingRoom.join(room, "ana") == {:error, :already_in_queue}
  end

  test "leave de alguien que no está devuelve error" do
    room = room_con(5, ["ana"])

    assert WaitingRoom.leave(room, "beto") == {:error, :not_in_queue}
  end

  test "position se actualiza después de un leave" do
    room = room_con(5, ["ana", "beto", "carla"])

    {:ok, room} = WaitingRoom.leave(room, "ana")

    assert WaitingRoom.position(room, "ana") == {:error, :not_in_queue}
    assert WaitingRoom.position(room, "beto") == {:ok, 1}
    assert WaitingRoom.position(room, "carla") == {:ok, 2}
    assert WaitingRoom.size(room) == 2
  end

  test "quien se fue puede volver a entrar al final" do
    room = room_con(5, ["ana", "beto"])

    {:ok, room} = WaitingRoom.leave(room, "ana")
    {:ok, room, 2} = WaitingRoom.join(room, "ana")

    assert WaitingRoom.position(room, "beto") == {:ok, 1}
  end

  test "admit saca hasta batch_size usuarios en orden FIFO" do
    room = room_con(2, ["ana", "beto", "carla"])

    {admitted, room} = WaitingRoom.admit(room, 5)

    assert admitted == ["ana", "beto"]
    assert WaitingRoom.size(room) == 1
    assert WaitingRoom.position(room, "carla") == {:ok, 1}
    assert WaitingRoom.position(room, "ana") == {:error, :not_in_queue}
  end

  test "admit con menos gente que batch_size admite a todos" do
    room = room_con(10, ["ana", "beto"])

    {admitted, room} = WaitingRoom.admit(room, 10)

    assert admitted == ["ana", "beto"]
    assert WaitingRoom.size(room) == 0
  end

  test "admit con la cola vacía no admite a nadie" do
    {:ok, room} = WaitingRoom.new(3)

    assert {[], ^room} = WaitingRoom.admit(room, 3)
  end

  test "admit deja pasar a uno solo si se liberó un solo lugar" do
    room = room_con(10, ["ana", "beto", "carla"])

    {admitted, room} = WaitingRoom.admit(room, 1)

    assert admitted == ["ana"]
    assert WaitingRoom.size(room) == 2
    assert WaitingRoom.position(room, "beto") == {:ok, 1}
  end

  test "admit sin lugares libres no admite a nadie" do
    room = room_con(10, ["ana", "beto"])

    assert {[], ^room} = WaitingRoom.admit(room, 0)
  end

  test "admit crashea con una cantidad de lugares inválida" do
    room = room_con(10, ["ana"])

    assert_raise FunctionClauseError, fn -> WaitingRoom.admit(room, -1) end
  end
end
