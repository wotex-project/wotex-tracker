defmodule Wotex.Tracker.UI.RecordingJourney do
  @moduledoc "Owns the single-tracker day, segment and report history journey."
  import Phoenix.Component
  import Phoenix.LiveView
  alias Wotex.Tracker.Service.Identifier
  alias Wotex.Tracker.UI.{Auth, Presenter, RecordingPage, RouteChart, RouteExport}
  @day 86_400_000
  @bases ~w(reported_fix trusted_fix trusted_fix_or_receiver)

  def initial,
    do: %{
      day: nil,
      month: nil,
      basis: "reported_fix",
      quality: "valid",
      page: nil,
      request: nil,
      days: [],
      selected: nil,
      alert: nil,
      retention: nil,
      management: nil,
      management_notice: nil,
      management_operation: nil,
      scroll_command: 0,
      view: "segment",
      back: [],
      command: %{id: 0, type: "pause", fit: false}
    }

  def scene(%{recording: true, history: %{} = h}) do
    page = h.page

    %{
      identity: if(page, do: page["identity"], else: "recording-unavailable"),
      selected: h.selected,
      view: h.view,
      command: h.command,
      gaps:
        if(page,
          do:
            Enum.map(
              page["route"]["breaks"],
              &%{
                before: &1["before_point_id"],
                reason: &1["reason"],
                elapsed: &1["gap_ms"]["value"]
              }
            ),
          else: []
        )
    }
  end

  def scene(_), do: nil

  def navigate(socket, params) do
    history = socket.assigns.history || initial()
    socket = assign(socket, history: history)
    basis = params["basis"] || history.basis

    with {:ok, alert} <- alert_context(socket, params["alert"]),
         true <- basis in @bases,
         {:ok, date} <- chosen_day(socket, history, params["day"] || alert_day(alert), basis) do
      request = request(socket.assigns.id, date, basis, history.quality)

      same =
        history.request &&
          Map.drop(history.request, ["cursor", "anchor_report"]) == Map.drop(request, ["cursor"])

      socket = assign(socket, history: %{history | day: date, basis: basis, alert: alert})

      socket =
        if same,
          do: socket,
          else: load_page(socket, request, []) |> month(Date.beginning_of_month(date))

      select_from_params(socket, params)
    else
      {:error, %{} = error} -> failure(socket, error)
      _ -> assign(socket, error: %{"code" => "invalid_request"})
    end
  end

  def event("day", %{"date" => date}, socket) do
    case Date.from_iso8601(date) do
      {:ok, date} -> patch(socket, date: date, report: nil)
      _ -> invalid(socket)
    end
  end

  def event("shift-day", %{"offset" => offset}, socket) when offset in ["-1", "1"],
    do:
      patch(socket,
        date: Date.add(socket.assigns.history.day, String.to_integer(offset)),
        report: nil
      )

  def event("today", _, socket), do: patch(socket, date: Date.utc_today(), report: nil)

  def event("month", %{"offset" => offset}, socket) when offset in ["-1", "1"] do
    current = socket.assigns.history.month

    date =
      if offset == "1",
        do: current |> Date.end_of_month() |> Date.add(1),
        else: current |> Date.add(-1) |> Date.beginning_of_month()

    month(socket, date)
  end

  def event("policy", %{"history" => %{"basis" => basis}}, socket) when basis in @bases,
    do: patch(socket, basis: basis, report: nil)

  def event("report", %{"id" => id}, socket), do: select_patch(socket, id, "report")
  def event("segment", %{"id" => id}, socket), do: select_patch(socket, id, "segment")
  def event("back", _, socket), do: patch(socket, view: "segment")

  def event("play", %{"id" => id}, socket) do
    if eligible?(socket.assigns.history.page, id) do
      socket |> update(:history, &%{&1 | selected: id, view: "segment"}) |> command("play", true)
    else
      invalid(socket)
    end
  end

  def event("map-report", %{"id" => id, "cause" => cause}, socket)
      when cause in ~w(selection playback pause) do
    if RecordingPage.selected(socket.assigns.history.page, id) do
      socket = update(socket, :history, &%{&1 | selected: id})

      socket =
        if cause == "selection",
          do: update(socket, :history, &%{&1 | scroll_command: &1.scroll_command + 1}),
          else: socket

      if cause == "playback",
        do: socket,
        else: patch(socket, report: id, replace: cause == "pause")
    else
      invalid(socket)
    end
  end

  def event("next", _, %{assigns: %{history: %{page: %{"cursor" => cursor}} = h}} = socket)
      when is_binary(cursor),
      do:
        load_and_patch(
          socket,
          Map.put(h.request, "cursor", cursor),
          Enum.take([h.request | h.back], 32),
          h.page["generation"]
        )

  def event("previous", _, %{assigns: %{history: %{back: [request | rest]} = h}} = socket),
    do: load_and_patch(socket, request, rest, h.page["generation"])

  def event("start", _, socket) do
    h = socket.assigns.history

    socket
    |> load_page(request(socket.assigns.id, h.day, h.basis, h.quality), [])
    |> patch(report: nil, view: "segment")
  end

  def event("refresh", _, socket) do
    h = socket.assigns.history
    load_page(socket, request(socket.assigns.id, h.day, h.basis, h.quality), []) |> month(h.month)
  end

  def event("export", _, %{assigns: %{history: %{page: %{} = page, request: request}}} = socket) do
    with :ok <- RouteExport.verify(socket, page, request),
         {:ok, socket} <- RouteExport.push(socket, page) do
      socket
    else
      {:error, error} -> failure(socket, error)
    end
  end

  def event("export-all", _, %{assigns: %{history: %{request: %{} = request}}} = socket) do
    input = request |> Map.put("cursor", nil) |> Map.delete("anchor_report")

    case Auth.request(socket, :export_recordings, %{"request" => input}) do
      {:ok,
       %{"schema" => "wtr.recorded-route-export.v1", "coverage" => "complete_for_window"} =
           document} ->
        push_event(socket, "download-route-page", %{
          "content" => Jason.encode!(document),
          "filename" => "wotex-recorded-route.json"
        })

      {:error, error} ->
        failure(socket, error)

      _ ->
        failure(socket, %{"code" => "invalid_projection"})
    end
  end

  def event("manage", _, socket) do
    value =
      case Auth.request(socket, :get, %{
             "resource" => "history_policies",
             "id" => socket.assigns.id
           }) do
        {:ok, %{"value" => policy}} -> policy["retention_days"]
        _ -> nil
      end

    update(
      socket,
      :history,
      &%{&1 | management: :settings, retention: value, management_notice: nil}
    )
  end

  def event("retention", %{"history" => %{"days" => days}}, socket)
      when is_binary(days) and byte_size(days) <= 7 do
    case retention_days(days) do
      {:ok, value} ->
        manage(socket, :save_history_retention, %{
          "thing_id" => socket.assigns.id,
          "retention_days" => value
        })

      :error ->
        invalid(socket)
    end
  end

  def event("delete-review", _, socket),
    do: update(socket, :history, &%{&1 | management: :confirm_delete})

  def event("delete-cancel", _, socket),
    do: update(socket, :history, &%{&1 | management: :settings})

  def event("delete-confirm", _, socket) do
    from = midnight(socket.assigns.history.day)

    manage(socket, :delete_recordings, %{
      "thing_id" => socket.assigns.id,
      "from_at" => from,
      "to_at" => from + @day,
      "confirmation" => "delete route recordings"
    })
  end

  def event(
        "management-result",
        _,
        %{assigns: %{history: %{management_operation: %{id: id} = pending}}} = socket
      ) do
    expected_action =
      if pending.action == :save_history_retention,
        do: "retention_saved",
        else: "recordings_deleted"

    case Auth.request(socket, :operation, %{"id" => id}) do
      {:ok,
       %{
         "outcome" => "committed",
         "operation_id" => ^id,
         "data" => %{"thing_id" => thing, "action" => ^expected_action}
       }}
      when thing == socket.assigns.id ->
        management_done(socket, pending.action, pending.request)

      {:error, error} ->
        failure(socket, error)

      _ ->
        failure(socket, %{"code" => "unknown"})
    end
  end

  def event(_, _, socket), do: invalid(socket)

  defp manage(%{assigns: %{history: %{management_operation: %{}}}} = socket, _, _), do: socket

  defp manage(socket, action, request) do
    operation = Identifier.uuid()
    thing = socket.assigns.id

    expected_action =
      if action == :save_history_retention, do: "retention_saved", else: "recordings_deleted"

    with {:ok, %{"generation" => generation}} <-
           Auth.request(socket, :list, %{"resource" => "enrollments", "params" => %{"limit" => 1}}),
         {:ok,
          %{
            "outcome" => "committed",
            "operation_id" => ^operation,
            "data" => %{"thing_id" => ^thing, "action" => ^expected_action}
          }} <-
           Auth.request(socket, action, %{
             "operation" => operation,
             "request" => Map.put(request, "expected_generation", generation)
           }) do
      management_done(socket, action, request)
    else
      {:ok, %{"outcome" => "unknown"}} ->
        socket
        |> update(
          :history,
          &%{&1 | management_operation: %{id: operation, action: action, request: request}}
        )
        |> failure(%{"code" => "unknown"})

      {:error, error} ->
        failure(socket, error)

      _ ->
        failure(socket, %{"code" => "storage_unavailable"})
    end
  end

  defp management_done(socket, action, request) do
    socket = event("refresh", %{}, socket)

    update(
      socket,
      :history,
      &%{
        &1
        | management: :settings,
          management_operation: nil,
          retention:
            if(action == :save_history_retention,
              do: request["retention_days"],
              else: &1.retention
            ),
          management_notice:
            if(action == :delete_recordings,
              do: "Route recordings for this day were deleted.",
              else: "Retention saved. Expired route copies are removed automatically."
            )
      }
    )
  end

  defp retention_days("forever"), do: {:ok, nil}

  defp retention_days(value) do
    case Integer.parse(value) do
      {days, ""} when days in 1..3650 -> {:ok, days}
      _ -> :error
    end
  end

  defp chosen_day(_socket, _history, date, _basis) when is_binary(date),
    do: Date.from_iso8601(date)

  defp chosen_day(_socket, %{day: %Date{} = date}, nil, _basis), do: {:ok, date}

  defp chosen_day(socket, _history, nil, basis) do
    today = Date.utc_today()
    from = Date.add(today, -30)

    case Auth.request(socket, :route_days, %{
           "request" => days_request(socket.assigns.id, from, Date.add(today, 1), basis)
         }) do
      {:ok, %{"schema" => "wtr.route-days.v2", "latest_at" => at}} when is_integer(at) ->
        with {:ok, time} <- DateTime.from_unix(at, :millisecond),
             do: {:ok, DateTime.to_date(time)}

      {:ok, %{"schema" => "wtr.route-days.v2", "latest_at" => nil}} ->
        {:ok, today}

      {:error, error} ->
        {:error, error}

      _ ->
        {:error, :invalid_projection}
    end
  end

  defp chosen_day(_socket, _history, _date, _basis), do: {:error, :invalid_request}

  defp alert_context(_socket, nil), do: {:ok, nil}

  defp alert_context(socket, id) when is_binary(id) and byte_size(id) in 1..256 do
    with {:ok, %{"value" => %{"thing_id" => thing, "created_at" => at} = alert}} <-
           Auth.request(socket, :get, %{"resource" => "alerts", "id" => id}),
         true <- thing == socket.assigns.id and is_integer(at),
         {:ok, time} <- DateTime.from_unix(at, :millisecond) do
      {:ok,
       %{
         id: id,
         at: at,
         day: time |> DateTime.to_date() |> Date.to_iso8601(),
         kind: get_in(alert, ["event", "kind"]) || "alert"
       }}
    else
      {:error, %{} = error} -> {:error, error}
      _ -> {:error, %{"code" => "invalid_request"}}
    end
  end

  defp alert_context(_, _), do: {:error, %{"code" => "invalid_request"}}
  defp alert_day(nil), do: nil
  defp alert_day(alert), do: alert.day

  defp load_page(socket, request, back, expected \\ nil) do
    with {:ok, page} <- Auth.request(socket, :route_history, %{"request" => request}),
         {:ok, page} <- RecordingPage.validate(page, request),
         true <- is_nil(expected) or page["generation"] == expected do
      first = Enum.find(page["records"], &(&1["eligibility"] == "eligible"))

      history = %{
        socket.assigns.history
        | request: request,
          page: page,
          back: back,
          selected: if(first, do: first["id"]),
          view: "segment"
      }

      socket
      |> assign(history: history, chart: RouteChart.project(page["route"]), error: nil)
      |> command("pause")
    else
      false -> failure(socket, %{"code" => "conflict"})
      {:error, error} -> failure(socket, error)
    end
  end

  defp load_and_patch(socket, request, back, expected) do
    socket = load_page(socket, request, back, expected)

    if socket.assigns.error,
      do: socket,
      else: patch(socket, report: socket.assigns.history.selected, view: "segment", replace: true)
  end

  defp month(socket, date) do
    h = socket.assigns.history
    input = days_request(socket.assigns.id, date, Date.add(Date.end_of_month(date), 1), h.basis)

    case Auth.request(socket, :route_days, %{"request" => input}) do
      {:ok, %{"schema" => "wtr.route-days.v2", "days" => days}}
      when is_list(days) and length(days) <= 32 ->
        if Enum.all?(
             days,
             &(is_integer(&1["from_at"]) and is_integer(&1["report_count"]) and
                 &1["report_count"] > 0)
           ) do
          assign(socket, history: %{h | month: date, days: days})
        else
          failure(socket, %{"code" => "storage_unavailable"})
        end

      {:error, error} ->
        failure(socket, error)

      _ ->
        failure(socket, %{"code" => "storage_unavailable"})
    end
  end

  defp select_from_params(socket, params) do
    socket = resolve_report(socket, params["report"])
    h = socket.assigns.history
    id = params["report"] || h.selected
    view = if params["view"] == "report", do: "report", else: "segment"

    if id && RecordingPage.selected(h.page, id) do
      changed = h.selected != id
      socket = assign(socket, history: %{h | selected: id, view: view})
      if changed, do: command(socket, "pause"), else: socket
    else
      socket
    end
  end

  defp resolve_report(
         %{assigns: %{history: %{page: %{}, request: %{} = request} = h}} = socket,
         id
       )
       when is_binary(id) do
    if RecordingPage.selected(h.page, id),
      do: socket,
      else:
        load_page(socket, request |> Map.put("cursor", nil) |> Map.put("anchor_report", id), [])
  end

  defp resolve_report(socket, _id), do: socket

  defp select_patch(socket, id, view) do
    if RecordingPage.selected(socket.assigns.history.page, id),
      do: patch(socket, report: id, view: view, fit: true),
      else: invalid(socket)
  end

  defp eligible?(page, id),
    do: match?(%{"eligibility" => "eligible"}, RecordingPage.selected(page, id))

  defp patch(socket, changes) do
    h = socket.assigns.history

    params = %{
      "day" => to_string(Keyword.get(changes, :date, h.day)),
      "basis" => Keyword.get(changes, :basis, h.basis),
      "report" => Keyword.get(changes, :report, h.selected),
      "view" => Keyword.get(changes, :view, h.view),
      "alert" => if(Keyword.has_key?(changes, :date), do: nil, else: h.alert && h.alert.id)
    }

    params = Map.reject(params, fn {_key, value} -> is_nil(value) end)

    socket
    |> command("pause", Keyword.get(changes, :fit, false))
    |> push_patch(
      to: Presenter.path(:asset, socket.assigns.id) <> "/route?" <> URI.encode_query(params),
      replace: Keyword.get(changes, :replace, false)
    )
  end

  defp command(socket, type, fit \\ false),
    do: update(socket, :history, &%{&1 | command: %{id: &1.command.id + 1, type: type, fit: fit}})

  defp invalid(socket), do: assign(socket, error: %{"code" => "invalid_request"})

  defp failure(socket, %{"code" => code} = error)
       when code in ~w(forbidden unauthorized not_found cursor_expired),
       do: assign(socket, history: initial(), chart: nil, error: error)

  defp failure(socket, error), do: socket |> assign(error: error) |> command("pause")

  defp request(id, date, basis, quality),
    do: %{
      "schema" => "wtr.route-history-request.v2",
      "thing_id" => id,
      "from_at" => midnight(date),
      "to_at" => midnight(date) + @day,
      "event_time" => basis,
      "qualities" => if(quality == "valid_suspect", do: ["valid", "suspect"], else: ["valid"]),
      "max_gap_ms" => 1_800_000,
      "max_gap_m" => 10_000,
      "page_size" => 100,
      "direction" => "forward",
      "cursor" => nil
    }

  defp days_request(id, from, to, basis),
    do:
      request(id, from, basis, "valid")
      |> Map.drop(~w(page_size direction cursor))
      |> Map.merge(%{"schema" => "wtr.route-days-request.v2", "to_at" => midnight(to)})

  def midnight(date),
    do: date |> DateTime.new!(~T[00:00:00], "Etc/UTC") |> DateTime.to_unix(:millisecond)
end
