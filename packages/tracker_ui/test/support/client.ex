defmodule Wotex.Tracker.UI.TestClient do
  @moduledoc false
  @behaviour Wotex.Tracker.UI.Client
  alias Wotex.Tracker.UI.Local

  @impl true
  def request({provider, faults}, token, scope, action, args, now) do
    fault =
      Agent.get_and_update(faults, fn current ->
        value = Map.get(current, action)

        persistent =
          match?({:page, _}, value) or match?({:route_page, _}, value) or
            match?({:trip_page, _}, value) or match?({:trip_summary, _}, value) or
            match?({:get_page, _}, value) or match?({:alert_page, _}, value) or
            match?({:persistent, _}, value)

        next = if persistent, do: current, else: Map.delete(current, action)
        {value, next}
      end)

    respond(fault, provider, token, scope, action, args, now)
  end

  defp respond({:persistent, fault}, provider, token, scope, action, args, now),
    do: respond(fault, provider, token, scope, action, args, now)

  defp respond({:page, page}, provider, token, scope, :operational_history, _, now) do
    case Local.request(provider, token, scope, :authorize, %{}, now) do
      {:ok, %{"can_manage_queries" => true}} -> {:ok, page}
      {:ok, _} -> {:error, %{"code" => "forbidden"}}
      error -> error
    end
  end

  defp respond({:route_page, page}, provider, token, scope, :route_history, _, now) do
    case Local.request(provider, token, scope, :authorize, %{}, now) do
      {:ok, _} -> {:ok, page}
      error -> error
    end
  end

  defp respond({:trip_page, page}, provider, token, scope, :thing_trips, _, now) do
    case Local.request(provider, token, scope, :authorize, %{}, now) do
      {:ok, _} -> {:ok, page}
      error -> error
    end
  end

  defp respond({:trip_summary, summary}, provider, token, scope, :trip_summary, _, now) do
    case Local.request(provider, token, scope, :authorize, %{}, now) do
      {:ok, _} -> {:ok, summary}
      error -> error
    end
  end

  defp respond({:get_page, result}, provider, token, scope, :get, _, now) do
    case Local.request(provider, token, scope, :authorize, %{}, now) do
      {:ok, _} -> result
      error -> error
    end
  end

  defp respond(
         {:alert_page, result},
         provider,
         token,
         scope,
         :get,
         %{"resource" => "alerts"},
         now
       ) do
    case Local.request(provider, token, scope, :authorize, %{}, now) do
      {:ok, _} -> result
      error -> error
    end
  end

  defp respond({:alert_page, _}, provider, token, scope, action, args, now),
    do: Local.request(provider, token, scope, action, args, now)

  defp respond(fault, provider, token, scope, action, args, now) do
    case fault do
      :unavailable ->
        {:error, %{"code" => "storage_unavailable"}}

      {:deny, code} when code in ~w(forbidden unauthorized) ->
        {:error, %{"code" => code}}

      {:reply, result} ->
        result

      :lost_reply ->
        {:ok, _} = Local.request(provider, token, scope, action, args, now)
        {:ok, %{"outcome" => "unknown", "operation_id" => args["operation"]}}

      nil ->
        Local.request(provider, token, scope, action, args, now)
    end
  end
end
