defmodule Ticketera.Inventory do
  @moduledoc """
  Inventario de una categoría de entradas.

  Guarda la capacidad, las reservadas y las vendidas. Las disponibles se
  calculan, así siempre se cumple capacidad = disponibles + reservadas + vendidas.
  """

  defstruct [:capacity, reserved: 0, sold: 0]

  @doc "Crea el inventario. La capacidad tiene que ser un entero positivo."
  def new(capacity) do
    if positive_integer?(capacity) do
      {:ok, %Ticketera.Inventory{capacity: capacity}}
    else
      {:error, :invalid_capacity}
    end
  end

  @doc "Entradas que todavía se pueden reservar."
  def available(inventory), do: inventory.capacity - inventory.reserved - inventory.sold

  @doc "Reserva `quantity` entradas. Si no alcanzan, rechaza la operación entera."
  def reserve(inventory, quantity) do
    cond do
      not positive_integer?(quantity) -> {:error, :invalid_quantity}
      quantity > available(inventory) -> {:error, :insufficient_stock}
      true -> {:ok, %{inventory | reserved: inventory.reserved + quantity}}
    end
  end

  @doc "Devuelve entradas reservadas a disponibles (reserva expirada o cancelada)."
  def release(%Ticketera.Inventory{reserved: reserved} = inventory, quantity)
      when is_integer(quantity) and quantity > 0 and quantity <= reserved do
    %{inventory | reserved: reserved - quantity}
  end

  @doc "Pasa entradas reservadas a vendidas (compra confirmada)."
  def sell(%Ticketera.Inventory{reserved: reserved, sold: sold} = inventory, quantity)
      when is_integer(quantity) and quantity > 0 and quantity <= reserved do
    %{inventory | reserved: reserved - quantity, sold: sold + quantity}
  end

  defp positive_integer?(value), do: is_integer(value) and value > 0
end
