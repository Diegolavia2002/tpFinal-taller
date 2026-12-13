defmodule Ticketera.WaitingRoom do
  @moduledoc """
  Sala de espera para la venta de entradas.

  Es una cola FIFO de usuarios. `members` permite saber en O(log n) si un
  usuario ya está en la cola, y `batch_size` es la cantidad máxima de usuarios
  que se dejan pasar en cada admisión.
  """

  defstruct queue: :queue.new(), members: MapSet.new(), batch_size: 1

  @doc "Crea una sala vacía. El tamaño del lote tiene que ser un entero positivo."
  def new(batch_size) when is_integer(batch_size) and batch_size > 0 do
    {:ok, %Ticketera.WaitingRoom{batch_size: batch_size}}
  end

  def new(_batch_size), do: {:error, :invalid_batch_size}

  @doc "Agrega al usuario al final de la cola y devuelve su posición (1 = primero)."
  def join(%Ticketera.WaitingRoom{} = room, user_id) do
    if MapSet.member?(room.members, user_id) do
      {:error, :already_in_queue}
    else
      room = %{
        room
        | queue: :queue.in(user_id, room.queue),
          members: MapSet.put(room.members, user_id)
      }

      {:ok, room, size(room)}
    end
  end

  @doc "Saca al usuario de la cola, esté donde esté."
  def leave(%Ticketera.WaitingRoom{} = room, user_id) do
    if MapSet.member?(room.members, user_id) do
      {:ok,
       %{
         room
         | queue: :queue.delete(user_id, room.queue),
           members: MapSet.delete(room.members, user_id)
       }}
    else
      {:error, :not_in_queue}
    end
  end

  @doc "Posición del usuario en la cola (1 = el próximo en entrar)."
  def position(%Ticketera.WaitingRoom{} = room, user_id) do
    case room.queue |> :queue.to_list() |> Enum.find_index(&(&1 == user_id)) do
      nil -> {:error, :not_in_queue}
      index -> {:ok, index + 1}
    end
  end

  @doc """
  Deja pasar usuarios en orden FIFO, sin superar free_slots ni batch_size.

  free_slots es la cantidad de lugares libres para comprar en este momento. La
  calcula quien lleva la cuenta de los compradores habilitados, así nunca se
  supera el límite de compradores simultáneos.

  Devuelve los ids admitidos y la sala sin ellos. Si no hay lugares libres o la
  cola está vacía, devuelve una lista vacía.
  """
  def admit(%Ticketera.WaitingRoom{} = room, free_slots)
      when is_integer(free_slots) and free_slots >= 0 do
    count = room.batch_size |> min(free_slots) |> min(size(room))
    {taken, rest} = :queue.split(count, room.queue)
    admitted = :queue.to_list(taken)

    {admitted,
     %{room | queue: rest, members: MapSet.difference(room.members, MapSet.new(admitted))}}
  end

  @doc "Cantidad de usuarios esperando."
  def size(%Ticketera.WaitingRoom{members: members}), do: MapSet.size(members)
end
