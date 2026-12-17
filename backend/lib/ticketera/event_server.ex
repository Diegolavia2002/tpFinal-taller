defmodule Ticketera.EventServer do
  @moduledoc """
  GenServer que es dueño del estado en memoria de un evento.

  Se ejecuta como un proceso independiente por evento para que una caída no
  detenga las operaciones de los demás. El reinicio automático queda pendiente
  hasta incorporar persistencia del estado.
  """

  use GenServer

  alias Ticketera.Event

  def start_link(%Event{id: event_id} = event) do
    GenServer.start_link(__MODULE__, event,
      name: {:via, Registry, {Ticketera.EventRegistry, event_id}}
    )
  end

  def child_spec(%Event{id: event_id} = event) do
    %{
      id: {__MODULE__, event_id},
      start: {__MODULE__, :start_link, [event]},
      restart: :temporary,
      shutdown: 5_000,
      type: :worker
    }
  end

  @impl true
  def init(event), do: {:ok, event}

  @impl true
  def handle_call(:fetch, _from, event), do: {:reply, {:ok, event}, event}

  def handle_call({:put_category, name, price, capacity}, _from, event) do
    update(Event.put_category(event, name, price, capacity), event)
  end

  def handle_call({:remove_category, name}, _from, event) do
    update(Event.remove_category(event, name), event)
  end

  def handle_call(:open_sale, _from, event), do: update(Event.open_sale(event), event)
  def handle_call(:end_sale, _from, event), do: update(Event.end_sale(event), event)
  def handle_call(:cancel, _from, event), do: update(Event.cancel(event), event)

  defp update({:ok, updated_event}, _event), do: {:reply, {:ok, updated_event}, updated_event}
  defp update({:error, reason}, event), do: {:reply, {:error, reason}, event}
end
