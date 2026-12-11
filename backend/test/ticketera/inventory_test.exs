defmodule Ticketera.InventoryTest do
  use ExUnit.Case, async: true

  alias Ticketera.Inventory

  test "new crea el inventario con todo disponible" do
    {:ok, inventory} = Inventory.new(100)

    assert Inventory.available(inventory) == 100
    assert inventory.reserved == 0
    assert inventory.sold == 0
  end

  test "new rechaza capacidades inválidas" do
    assert Inventory.new(0) == {:error, :invalid_capacity}
    assert Inventory.new(-5) == {:error, :invalid_capacity}
    assert Inventory.new("100") == {:error, :invalid_capacity}
  end

  test "reserve descuenta de las disponibles" do
    {:ok, inventory} = Inventory.new(10)
    {:ok, inventory} = Inventory.reserve(inventory, 3)

    assert inventory.reserved == 3
    assert Inventory.available(inventory) == 7
  end

  test "reserve rechaza entera la operación si no alcanzan" do
    {:ok, inventory} = Inventory.new(5)
    {:ok, inventory} = Inventory.reserve(inventory, 3)

    assert Inventory.reserve(inventory, 3) == {:error, :insufficient_stock}
  end

  test "solo una reserva se queda con la última entrada" do
    {:ok, inventory} = Inventory.new(1)
    {:ok, inventory} = Inventory.reserve(inventory, 1)

    assert Inventory.available(inventory) == 0
    assert Inventory.reserve(inventory, 1) == {:error, :insufficient_stock}
  end

  test "reserve rechaza cantidades inválidas" do
    {:ok, inventory} = Inventory.new(10)

    assert Inventory.reserve(inventory, 0) == {:error, :invalid_quantity}
    assert Inventory.reserve(inventory, -3) == {:error, :invalid_quantity}
    assert Inventory.reserve(inventory, "2") == {:error, :invalid_quantity}
  end

  test "release devuelve las entradas a disponibles" do
    {:ok, inventory} = Inventory.new(10)
    {:ok, inventory} = Inventory.reserve(inventory, 4)
    inventory = Inventory.release(inventory, 4)

    assert inventory.reserved == 0
    assert Inventory.available(inventory) == 10
  end

  test "sell pasa reservadas a vendidas" do
    {:ok, inventory} = Inventory.new(10)
    {:ok, inventory} = Inventory.reserve(inventory, 4)
    inventory = Inventory.sell(inventory, 4)

    assert inventory.reserved == 0
    assert inventory.sold == 4
    assert Inventory.available(inventory) == 6
  end

  test "release y sell crashean si se pasa de lo reservado" do
    {:ok, inventory} = Inventory.new(10)
    {:ok, inventory} = Inventory.reserve(inventory, 2)

    assert_raise FunctionClauseError, fn -> Inventory.release(inventory, 3) end
    assert_raise FunctionClauseError, fn -> Inventory.sell(inventory, 3) end
  end

  test "se cumple el invariante después de varias operaciones" do
    {:ok, inventory} = Inventory.new(20)
    {:ok, inventory} = Inventory.reserve(inventory, 5)
    {:ok, inventory} = Inventory.reserve(inventory, 8)
    inventory = Inventory.sell(inventory, 5)
    inventory = Inventory.release(inventory, 3)

    assert inventory.capacity ==
             Inventory.available(inventory) + inventory.reserved + inventory.sold
  end
end
