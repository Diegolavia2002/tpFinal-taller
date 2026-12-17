defmodule Ticketera.Events do
  @moduledoc """
  API para crear y consultar eventos administrados por procesos OTP.

  Cada evento vive en su propio `Ticketera.EventServer`, registrado por id y
  supervisado de forma dinámica.
  """

  alias Ticketera.{Event, EventServer}

  def create(event_id, attrs) do
    with {:ok, event} <- Event.new(event_id, attrs) do
      case DynamicSupervisor.start_child(Ticketera.EventSupervisor, {EventServer, event}) do
        {:ok, _pid} -> {:ok, event}
        {:error, {:already_started, _pid}} -> {:error, :already_exists}
        {:error, {:already_present, _child_id}} -> {:error, :already_exists}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  def fetch(event_id), do: call(event_id, :fetch)

  def put_category(event_id, name, price, capacity),
    do: call(event_id, {:put_category, name, price, capacity})

  def remove_category(event_id, name), do: call(event_id, {:remove_category, name})
  def open_sale(event_id), do: call(event_id, :open_sale)
  def end_sale(event_id), do: call(event_id, :end_sale)
  def cancel(event_id), do: call(event_id, :cancel)

  def stop(event_id) do
    case Registry.lookup(Ticketera.EventRegistry, event_id) do
      [{pid, _value}] -> DynamicSupervisor.terminate_child(Ticketera.EventSupervisor, pid)
      [] -> {:error, :not_found}
    end
  end

  defp call(event_id, message) do
    case Registry.lookup(Ticketera.EventRegistry, event_id) do
      [{pid, _value}] -> GenServer.call(pid, message)
      [] -> {:error, :not_found}
    end
  end
end
