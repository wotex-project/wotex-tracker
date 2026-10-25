defmodule Wotex.Tracker.UI.AnalyticsLive do
  @moduledoc """
  Runs bounded measurement queries for one authorized asset.

  The screen builds a closed `Wotex.Tracker.QuerySpec` from available retained
  measurements and asks the service to execute it under current authority.
  Charts keep empty buckets as gaps and provide an exact values table. An
  optional follow mode checks committed scope events and shifts the selected
  duration to the newest retained asset state before rerunning. Historical
  navigation and form changes stop following explicitly. An
  administrator can save the displayed query with a stable operation reference;
  an optional prompt provider cannot bypass query admission.
  """

  use Phoenix.LiveView, log: false
  import Wotex.Tracker.UI.Components
  alias Wotex.Tracker.QuerySpec
  alias Wotex.Tracker.Service.Identifier
  alias Wotex.Tracker.UI.{Auth, Chart, Presenter, Prompt, QueryExport, QueryWindow}

  @buckets %{"hour" => 3_600_000, "six_hours" => 21_600_000, "day" => 86_400_000}
  @aggregations %{
    "count" => :count,
    "min" => :min,
    "max" => :max,
    "mean" => :mean,
    "last" => :last
  }
  @quality_filters %{
    "valid" => [:valid],
    "suspect" => [:suspect],
    "valid_suspect" => [:valid, :suspect]
  }
  @follow_interval_ms 5_000

  @impl true
  def mount(_, _, socket) do
    {:ok,
     assign(socket,
       id: nil,
       asset: nil,
       state: nil,
       measurements: [],
       query: %{},
       result: nil,
       chart: nil,
       save_operation: nil,
       save_generation: nil,
       save_title: nil,
       save_outcome: nil,
       save_error: nil,
       prompt_enabled: Prompt.configured?(socket),
       prompt_question: "",
       prompt_explanation: nil,
       prompt_clarification: nil,
       prompt_error: nil,
       follow_epoch: 0,
       follow_timer: nil,
       follow_status: nil,
       follow_error: nil,
       follow_cursor: nil,
       error: nil
     )}
  end

  @impl true
  def handle_params(%{"id" => id} = params, _, socket) do
    socket =
      if socket.assigns.id == id and socket.assigns.asset do
        socket
      else
        socket
        |> stop_follow()
        |> assign(id: id, result: nil, chart: nil, error: nil, save_generation: nil)
        |> load()
      end

    {:noreply, socket |> activate_save(params["save_operation"]) |> recover_save()}
  end

  @impl true
  def handle_event("refresh", _, socket),
    do:
      {:noreply, socket |> stop_follow() |> assign(result: nil, chart: nil, error: nil) |> load()}

  def handle_event("run", %{"query" => input}, %{assigns: %{state: %{}, asset: %{}}} = socket)
      when is_map(input) do
    {:noreply,
     socket
     |> stop_follow()
     |> assign(prompt_explanation: nil, prompt_clarification: nil)
     |> run_query(input)}
  end

  def handle_event("start-follow", _, socket) do
    if socket.assigns.result && is_nil(socket.assigns.follow_timer) &&
         is_nil(socket.assigns.save_operation) do
      socket =
        socket
        |> assign(follow_epoch: socket.assigns.follow_epoch + 1)
        |> schedule_follow()
        |> follow_latest()

      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  def handle_event("stop-follow", _, socket), do: {:noreply, stop_follow(socket)}

  def handle_event("ask", %{"prompt" => %{"question" => question}}, socket)
      when is_binary(question) do
    socket =
      socket
      |> stop_follow()
      |> assign(
        prompt_question: question,
        prompt_error: nil,
        prompt_clarification: nil,
        prompt_explanation: nil
      )

    if socket.assigns.asset && socket.assigns.measurements != [] do
      case Prompt.propose(
             socket,
             question,
             socket.assigns.measurements,
             System.system_time(:millisecond)
           ) do
        {:query, input, explanation} ->
          {:noreply, prompt_query(socket, input, explanation)}

        {:clarify, clarification} ->
          {:noreply, assign(socket, prompt_clarification: clarification)}

        {:error, error} ->
          {:noreply, assign(socket, prompt_error: error)}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("navigate", %{"direction" => direction}, %{assigns: %{result: %{}}} = socket) do
    socket = stop_follow(socket)

    with {:ok, from_at} <- utc_milliseconds(socket.assigns.query["from"]),
         {:ok, to_at} <- utc_milliseconds(socket.assigns.query["to"]),
         {:ok, {new_from, new_to}} <- QueryWindow.move(direction, from_at, to_at) do
      input =
        socket.assigns.query
        |> Map.put("from", iso8601(new_from))
        |> Map.put("to", iso8601(new_to))

      {:noreply, run_query(socket, input)}
    else
      _ -> {:noreply, assign(socket, error: %{"code" => "invalid_request"})}
    end
  end

  def handle_event(
        "prepare-save",
        _,
        %{
          assigns: %{
            result: %{},
            save_operation: nil,
            identity: %{"can_manage_queries" => true}
          }
        } = socket
      ) do
    socket = stop_follow(socket)

    case Auth.request(socket, :list, %{"resource" => "saved_queries", "params" => %{"limit" => 1}}) do
      {:ok, %{"generation" => generation}} ->
        socket =
          assign(socket,
            save_generation: generation,
            save_title:
              socket.assigns.asset["title"] <>
                " " <>
                Presenter.label(socket.assigns.result["spec"]["measurement"]),
            save_error: nil
          )

        {:noreply,
         push_patch(socket,
           to:
             Presenter.path(:asset, socket.assigns.id) <>
               "/analytics?save_operation=" <>
               Identifier.uuid()
         )}

      {:error, error} ->
        {:noreply, assign(socket, save_error: error)}
    end
  end

  def handle_event("prepare-save", _, socket),
    do: {:noreply, assign(socket, save_error: %{"code" => "forbidden"})}

  def handle_event(
        "save",
        %{"save" => %{"title" => title, "window" => window}},
        %{
          assigns: %{
            result: %{},
            save_operation: operation,
            save_generation: generation,
            save_outcome: nil,
            identity: %{"can_manage_queries" => true}
          }
        } = socket
      )
      when is_binary(title) and is_binary(operation) and is_binary(generation) and
             window in ~w(absolute rolling snapshot) do
    socket = assign(socket, save_title: title)
    request = save_request(socket, title, window)

    result =
      Auth.request(socket, :save_query, %{"operation" => operation, "request" => request})

    {:noreply, save_result(socket, result)}
  end

  def handle_event("save", _, socket),
    do:
      {:noreply,
       if(socket.assigns.save_outcome,
         do: socket,
         else: assign(socket, save_error: %{"code" => "forbidden"})
       )}

  def handle_event("check-save", _, socket), do: {:noreply, recover_save(socket)}

  def handle_event("export-result", _, %{assigns: %{result: result}} = socket)
      when is_map(result) do
    case QueryExport.verify(socket, result) do
      :ok ->
        {:noreply, QueryExport.push(socket, result)}

      {:error, %{"code" => code} = error}
      when code in ~w(forbidden unauthorized not_found conflict) ->
        {:noreply,
         socket
         |> stop_follow()
         |> assign(result: nil, chart: nil, error: error)}

      {:error, error} ->
        {:noreply, assign(socket, error: error)}
    end
  end

  def handle_event("export-result", _, socket),
    do: {:noreply, assign(socket, error: %{"code" => "invalid_request"})}

  def handle_event("run", _, socket),
    do: {:noreply, assign(socket, error: %{"code" => "invalid_request"})}

  def handle_event(_, _, socket), do: {:noreply, socket}

  @impl true
  def handle_info({:follow, epoch}, socket) do
    if is_reference(socket.assigns.follow_timer) and epoch == socket.assigns.follow_epoch do
      {:noreply, socket |> check_follow_changes() |> reschedule_follow()}
    else
      {:noreply, socket}
    end
  end

  def handle_info(_, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <main id="main" class="workspace">
      <a :if={@id} href={Presenter.path(:asset, @id)}>← Asset details</a>
      <p class="eyebrow">Measurement history · structured query</p>
      <div class="heading">
        <div>
          <h1>{if @asset, do: @asset["title"] <> " analytics", else: "Asset analytics"}</h1>
          <p>Query qualified retained readings at one committed snapshot.</p>
        </div>
        <button class="secondary" phx-click="refresh">Refresh asset</button>
      </div>
      <.notice error={@error} />
      <p :if={@asset && is_nil(@state)} class="notice">
        Provision this asset's Thing to record measurements before querying history.
      </p>
      <p :if={@state && @measurements == []} class="notice">
        This retained state has no numeric measurement available for a structured query.
      </p>
      <section :if={@asset && @measurements != [] && @prompt_enabled} class="panel">
        <h2>Ask for a graph</h2>
        <p>
          The configured provider receives your question, measurement names and units, and current UTC time. It does not receive readings or your service credential. Review the interpreted query below.
        </p>
        <.form for={%{}} id="analytics-prompt" phx-submit="ask">
          <label for="prompt-question">Question</label>
          <input
            id="prompt-question"
            name="prompt[question]"
            type="text"
            value={@prompt_question}
            maxlength="512"
            required
          />
          <button type="submit" phx-disable-with="Interpreting…">Ask</button>
        </.form>
        <.notice error={@prompt_error} />
        <p :if={@prompt_clarification} role="status">{@prompt_clarification}</p>
        <p :if={@prompt_explanation} role="status">{@prompt_explanation}</p>
      </section>
      <section :if={@asset && @measurements != []} class="panel">
        <h2>Choose a query</h2>
        <p>
          The default window ends just after the latest retained observation. Times are UTC; the start is included and the end is excluded.
        </p>
        <.form for={%{}} id="analytics-query" phx-submit="run">
          <label for="query-measurement">Measurement</label>
          <.select_control id="query-measurement" name="query[measurement]">
            <:option
              :for={measurement <- @measurements}
              value={measurement["kind"]}
              selected={@query["measurement"] == measurement["kind"]}
            >
              {Presenter.label(measurement["kind"])} · {Presenter.unit(measurement["unit"])}
            </:option>
          </.select_control>
          <label for="query-aggregation">Aggregation</label>
          <.select_control id="query-aggregation" name="query[aggregation]">
            <:option
              :for={name <- ~w(last mean min max count)}
              value={name}
              selected={@query["aggregation"] == name}
            >
              {name}
            </:option>
          </.select_control>
          <label for="query-quality">Reading quality</label>
          <.select_control id="query-quality" name="query[quality]">
            <:option value="valid" selected={@query["quality"] == "valid"}>Valid only</:option>
            <:option value="suspect" selected={@query["quality"] == "suspect"}>Suspect only</:option>
            <:option value="valid_suspect" selected={@query["quality"] == "valid_suspect"}>
              Valid and suspect
            </:option>
          </.select_control>
          <label for="query-from">From (UTC, inclusive)</label>
          <input id="query-from" name="query[from]" type="text" value={@query["from"]} required />
          <label for="query-to">To (UTC, exclusive)</label>
          <input id="query-to" name="query[to]" type="text" value={@query["to"]} required />
          <label for="query-bucket">Bucket width</label>
          <.select_control id="query-bucket" name="query[bucket]">
            <:option value="hour" selected={@query["bucket"] == "hour"}>1 hour</:option>
            <:option value="six_hours" selected={@query["bucket"] == "six_hours"}>6 hours</:option>
            <:option value="day" selected={@query["bucket"] == "day"}>1 day</:option>
          </.select_control>
          <label for="query-view">Graph view</label>
          <.select_control id="query-view" name="query[view]">
            <:option value="line" selected={@query["view"] == "line"}>Line</:option>
            <:option value="area" selected={@query["view"] == "area"}>Area</:option>
            <:option value="points" selected={@query["view"] == "points"}>Points</:option>
          </.select_control>
          <button type="submit" phx-disable-with="Querying…">Run query</button>
        </.form>
        <p class="muted">
          Queries are limited to 31 days and 1,000 requested buckets. Counter readings cannot be averaged.
        </p>
      </section>
      <div :if={@result} class="chart-controls" role="group" aria-label="Explore time window">
        <button class="secondary" phx-click="navigate" phx-value-direction="earlier">Earlier</button>
        <button class="secondary" phx-click="navigate" phx-value-direction="later">Later</button>
        <button class="secondary" phx-click="navigate" phx-value-direction="zoom_in">Zoom in</button>
        <button class="secondary" phx-click="navigate" phx-value-direction="zoom_out">Zoom out</button>
      </div>
      <.query_result :if={@result} result={@result} chart={@chart} view={@query["view"]} />
      <section :if={@result} class="panel" aria-label="Follow live analytics">
        <h2>Follow committed changes</h2>
        <p>
          Follow mode checks for committed scope changes every 5 seconds. After a change, it keeps
          this query's duration and moves its UTC window to the newest retained state for this asset.
          Manual query or time-window changes stop follow mode.
        </p>
        <button :if={is_nil(@follow_timer)} phx-click="start-follow">Start follow mode</button>
        <button :if={@follow_timer} class="secondary" phx-click="stop-follow">
          Stop follow mode
        </button>
        <p :if={@follow_timer && @follow_status == :current} role="status">
          Follow mode active; displaying the latest successful committed snapshot.
        </p>
        <p :if={@follow_timer && @follow_status == :stale} role="status">
          The displayed result is stale. Follow mode will retry in 5 seconds.
        </p>
        <.notice error={@follow_error} />
      </section>
      <button :if={@result} class="secondary" phx-click="export-result">
        Export result JSON
      </button>
      <.notice error={@save_error} />
      <section :if={(@result && @identity["can_manage_queries"]) || @save_operation} class="panel">
        <h2>Save this query</h2>
        <p :if={@result}>Save the admitted query and graph choice for later authorized runs.</p>
        <button
          :if={@result && @identity["can_manage_queries"] && is_nil(@save_operation)}
          phx-click="prepare-save"
        >Prepare save</button>
        <.form
          :if={
            @result && @identity["can_manage_queries"] && @save_operation && @save_generation &&
              is_nil(@save_outcome)
          }
          for={%{}}
          id="save-dashboard"
          phx-submit="save"
        >
          <label for="save-title">Dashboard title</label>
          <input id="save-title" type="text" name="save[title]" value={@save_title} required />
          <label for="save-window">Window policy</label>
          <.select_control id="save-window" name="save[window]">
            <:option value="absolute">Fixed time range, rerun on the latest data</:option>
            <:option value="rolling">Rolling window ending at each run</:option>
            <:option value="snapshot">Incident snapshot of this exact result</:option>
          </.select_control>
          <button type="submit" phx-disable-with="Saving…">Save dashboard</button>
        </.form>
        <p :if={@save_outcome} role="status">
          {if @save_outcome["outcome"] == "committed",
            do: "Dashboard saved",
            else: "Save outcome unknown"}
        </p>
        <a
          :if={@save_outcome && @save_outcome["outcome"] == "committed"}
          href={Presenter.dashboard_path(saved_id(@save_operation))}
        >Open saved dashboard</a>
        <p :if={@save_outcome && @save_outcome["outcome"] != "committed"}>
          Keep this page's address and check the operation outcome before saving again.
        </p>
        <p :if={@save_operation} class="identifier">Save operation {@save_operation}</p>
        <p :if={@save_operation && is_nil(@result) && is_nil(@save_outcome)}>
          Rerun a query to finish this prepared save.
        </p>
        <button :if={@save_operation} class="secondary" phx-click="check-save">
          Check save outcome
        </button>
      </section>
    </main>
    """
  end

  # The event cursor is captured before the run. It advances only after a
  # successful query, so a commit racing that query is observed on the next check.
  defp follow_latest(socket) do
    case Auth.request(socket, :list, %{"resource" => "state", "params" => %{"limit" => 1}}) do
      {:ok, %{"stream_cursor" => cursor}} when is_binary(cursor) ->
        socket = refresh_follow(socket)

        if socket.assigns.follow_status == :current and
             is_reference(socket.assigns.follow_timer),
           do: assign(socket, follow_cursor: cursor),
           else: socket

      {:error, error} ->
        follow_failure(socket, error)

      _ ->
        follow_failure(socket, %{"code" => "storage_unavailable"})
    end
  end

  defp check_follow_changes(%{assigns: %{follow_cursor: nil}} = socket),
    do: follow_latest(socket)

  # A stale result retries from a fresh snapshot even if the triggering event
  # cursor has since expired or a quiet scope has no additional commit.
  defp check_follow_changes(%{assigns: %{follow_status: :stale}} = socket),
    do: follow_latest(socket)

  defp check_follow_changes(socket) do
    case Auth.request(socket, :events, %{"cursor" => socket.assigns.follow_cursor}) do
      {:ok, %{"items" => []}} ->
        socket

      {:ok, %{"items" => [_ | _]}} ->
        follow_latest(socket)

      {:error, %{"code" => code}} when code in ~w(cursor_expired invalid_cursor) ->
        follow_latest(socket)

      {:error, error} ->
        follow_failure(socket, error)

      _ ->
        follow_failure(socket, %{"code" => "storage_unavailable"})
    end
  end

  defp refresh_follow(socket) do
    case Auth.request(socket, :get, %{"resource" => "state", "id" => socket.assigns.id}) do
      {:ok, %{"value" => state}} ->
        measurements = numeric_measurements(state)

        with {:ok, input} <- follow_input(socket.assigns.query, state),
             {:ok, document} <- document(assign(socket, measurements: measurements), input),
             {:ok, result} <- Auth.request(socket, :analytics, %{"query" => document}) do
          assign(socket,
            state: state,
            measurements: measurements,
            query: input,
            result: result,
            chart: Chart.project(result),
            error: nil,
            follow_status: :current,
            follow_error: nil
          )
        else
          {:error, error} -> follow_failure(socket, error)
        end

      {:error, error} ->
        follow_failure(socket, error)

      _ ->
        follow_failure(socket, %{"code" => "storage_unavailable"})
    end
  end

  defp follow_input(query, %{"observed_at" => %{"value" => observed_at}})
       when is_integer(observed_at) do
    with {:ok, from_at} <- utc_milliseconds(query["from"]),
         {:ok, to_at} <- utc_milliseconds(query["to"]),
         true <- to_at > from_at do
      live_to = observed_at + 1

      {:ok,
       query
       |> Map.put("from", iso8601(max(0, live_to - (to_at - from_at))))
       |> Map.put("to", iso8601(live_to))}
    else
      _ -> {:error, %{"code" => "invalid_request"}}
    end
  end

  defp follow_input(_, _), do: {:error, %{"code" => "storage_unavailable"}}

  defp follow_failure(socket, %{"code" => code} = error)
       when code in ~w(forbidden unauthorized not_found) do
    socket
    |> stop_follow()
    |> assign(
      asset: nil,
      state: nil,
      measurements: [],
      query: %{},
      result: nil,
      chart: nil,
      error: error
    )
  end

  defp follow_failure(socket, error),
    do: assign(socket, follow_status: :stale, follow_error: error)

  defp schedule_follow(socket) do
    timer =
      Process.send_after(self(), {:follow, socket.assigns.follow_epoch}, @follow_interval_ms)

    assign(socket, follow_timer: timer)
  end

  defp reschedule_follow(%{assigns: %{follow_timer: timer}} = socket)
       when is_reference(timer),
       do: schedule_follow(socket)

  defp reschedule_follow(socket), do: socket

  defp stop_follow(%{assigns: %{follow_timer: timer}} = socket)
       when is_reference(timer) do
    Process.cancel_timer(timer)

    assign(socket,
      follow_epoch: socket.assigns.follow_epoch + 1,
      follow_timer: nil,
      follow_status: nil,
      follow_error: nil,
      follow_cursor: nil
    )
  end

  defp stop_follow(socket), do: socket

  defp load(socket) do
    case Auth.request(socket, :get, %{
           "resource" => "enrollments",
           "id" => socket.assigns.id
         }) do
      {:ok, asset} ->
        case Auth.request(socket, :get, %{"resource" => "state", "id" => socket.assigns.id}) do
          {:ok, %{"value" => state}} ->
            measurements = numeric_measurements(state)

            assign(socket,
              asset: asset["value"],
              state: state,
              measurements: measurements,
              query: default_query(state, measurements),
              error: nil
            )

          {:error, %{"code" => "not_found"}} ->
            assign(socket, asset: asset["value"], state: nil, measurements: [], query: %{})

          {:error, error} ->
            assign(socket, asset: asset["value"], state: nil, measurements: [], error: error)
        end

      {:error, error} ->
        assign(socket, asset: nil, state: nil, measurements: [], query: %{}, error: error)
    end
  end

  defp numeric_measurements(state) do
    state["measurements"]
    |> Enum.filter(&is_number(get_in(&1, ["value", "value"])))
    |> Enum.uniq_by(& &1["kind"])
  end

  defp default_query(state, [first | _]) do
    end_at = state["observed_at"]["value"] + 1

    %{
      "measurement" => first["kind"],
      "aggregation" =>
        if(QuerySpec.aggregation_allowed?(first["kind"], :mean), do: "mean", else: "last"),
      "quality" => "valid",
      "from" => iso8601(max(0, end_at - 86_400_000)),
      "to" => iso8601(end_at),
      "bucket" => "hour",
      "view" => "line"
    }
  end

  defp default_query(_, []), do: %{}

  defp activate_save(socket, nil) do
    assign(socket,
      save_operation: nil,
      save_generation: nil,
      save_title: nil,
      save_outcome: nil,
      save_error: nil
    )
  end

  defp activate_save(socket, operation) do
    cond do
      not Identifier.operation?(operation) ->
        assign(socket, save_operation: nil, save_error: %{"code" => "invalid_request"})

      socket.assigns.save_operation == operation ->
        socket

      true ->
        prepared? = is_nil(socket.assigns.save_operation) and is_map(socket.assigns.result)

        assign(socket,
          save_operation: operation,
          save_generation: if(prepared?, do: socket.assigns.save_generation, else: nil),
          save_title: if(prepared?, do: socket.assigns.save_title, else: nil),
          save_outcome: nil,
          save_error: nil
        )
    end
  end

  defp recover_save(%{assigns: %{save_operation: nil}} = socket), do: socket

  defp recover_save(socket) do
    case Auth.request(socket, :operation, %{"id" => socket.assigns.save_operation}) do
      {:error, %{"code" => "not_found"}} -> socket
      result -> save_result(socket, result)
    end
  end

  defp save_result(socket, {:ok, %{"outcome" => "committed", "data" => data} = receipt}) do
    expected = saved_id(socket.assigns.save_operation)

    if data == %{"query_id" => expected, "action" => "saved"} do
      verify_saved(socket, expected, receipt)
    else
      unrelated_save(socket)
    end
  end

  defp save_result(socket, {:ok, %{"outcome" => "unknown"} = result}),
    do: assign(socket, save_outcome: result, save_error: nil)

  defp save_result(socket, {:ok, _}), do: unrelated_save(socket)

  defp save_result(socket, {:error, %{"outcome" => "not_committed"} = error}),
    do: assign(socket, save_error: error)

  defp save_result(socket, {:error, error}),
    do: assign(socket, save_outcome: %{"outcome" => "unknown"}, save_error: error)

  defp verify_saved(socket, id, receipt) do
    asset = socket.assigns.id

    case Auth.request(socket, :get, %{"resource" => "saved_queries", "id" => id}) do
      {:ok, %{"value" => %{"query" => %{"series" => [^asset]}}}} ->
        assign(socket, save_outcome: receipt, save_error: nil)

      {:error, error} ->
        assign(socket, save_outcome: %{"outcome" => "unknown"}, save_error: error)

      _ ->
        unrelated_save(socket)
    end
  end

  defp unrelated_save(socket),
    do:
      assign(socket,
        save_outcome: %{"outcome" => "unrelated"},
        save_error: %{"code" => "operation_mismatch"}
      )

  defp saved_id(operation), do: "dashboard-" <> operation

  defp save_request(socket, title, window) do
    query = socket.assigns.result["spec"]

    request = %{
      "id" => saved_id(socket.assigns.save_operation),
      "title" => title,
      "query" => query,
      "visualization" => %{
        "type" => socket.assigns.query["view"],
        "show_legend" => true,
        "show_points" => true
      },
      "expected_generation" => socket.assigns.save_generation
    }

    case window do
      "rolling" ->
        Map.put(request, "window", %{
          "kind" => "rolling",
          "duration_ms" => query["to_at"] - query["from_at"]
        })

      # The service accepts the snapshot only if this result is reproduced at the prepared generation.
      "snapshot" ->
        Map.put(request, "window", %{
          "kind" => "snapshot",
          "generation" => socket.assigns.save_generation,
          "result_identity" => socket.assigns.result["identity"]
        })

      "absolute" ->
        request
    end
  end

  defp load_save_generation(%{assigns: %{save_operation: nil}} = socket), do: socket
  defp load_save_generation(%{assigns: %{save_outcome: %{}}} = socket), do: socket

  defp load_save_generation(%{assigns: %{save_generation: generation}} = socket)
       when is_binary(generation),
       do: socket

  defp load_save_generation(socket) do
    case Auth.request(socket, :list, %{"resource" => "saved_queries", "params" => %{"limit" => 1}}) do
      {:ok, %{"generation" => generation}} ->
        assign(socket,
          save_generation: generation,
          save_title:
            socket.assigns.asset["title"] <>
              " " <>
              Presenter.label(socket.assigns.result["spec"]["measurement"]),
          save_error: nil
        )

      {:error, error} ->
        assign(socket, save_error: error)
    end
  end

  defp document(socket, input) do
    with %{"unit" => unit} = measurement <-
           Enum.find(socket.assigns.measurements, &(&1["kind"] == input["measurement"])),
         {:ok, aggregation} <- aggregation(input["aggregation"], measurement["kind"]),
         {:ok, qualities} <- Map.fetch(@quality_filters, input["quality"]),
         {:ok, from_at} <- utc_milliseconds(input["from"]),
         {:ok, to_at} <- utc_milliseconds(input["to"]),
         bucket_ms when is_integer(bucket_ms) <- @buckets[input["bucket"]],
         {:ok, spec} <-
           QuerySpec.new(%{
             id: "browser-measurement-history",
             revision: "service-query-v1",
             dataset: :measurements,
             measurement: measurement["kind"],
             unit: unit,
             series: [socket.assigns.id],
             qualities: qualities,
             from_at: from_at,
             to_at: to_at,
             timezone: "Etc/UTC",
             bucket_ms: bucket_ms,
             aggregation: aggregation,
             order: :ascending,
             max_points: 1_000
           }),
         {:ok, document} <- QuerySpec.to_map(spec) do
      {:ok, document}
    else
      _ -> {:error, %{"code" => "invalid_request"}}
    end
  end

  defp run_query(socket, input) do
    socket = assign(socket, query: input, result: nil, chart: nil, error: nil)

    with view when view in ~w(line area points) <- input["view"],
         {:ok, document} <- document(socket, input),
         {:ok, result} <- Auth.request(socket, :analytics, %{"query" => document}) do
      socket |> assign(result: result, chart: Chart.project(result)) |> load_save_generation()
    else
      {:error, %{"code" => _} = error} -> assign(socket, error: error)
      _ -> assign(socket, error: %{"code" => "invalid_request"})
    end
  end

  defp prompt_query(socket, input, explanation) do
    case document(socket, input) do
      {:ok, _} ->
        socket = run_query(socket, input)

        if socket.assigns.result,
          do: assign(socket, prompt_explanation: explanation),
          else: socket

      _ ->
        assign(socket, prompt_error: %{"code" => "prompt_invalid"})
    end
  end

  defp aggregation(value, kind) do
    with {:ok, aggregation} <- Map.fetch(@aggregations, value),
         true <- QuerySpec.aggregation_allowed?(kind, aggregation) do
      {:ok, aggregation}
    else
      _ -> :error
    end
  end

  defp utc_milliseconds(value) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, 0} -> {:ok, DateTime.to_unix(datetime, :millisecond)}
      _ -> :error
    end
  end

  defp utc_milliseconds(_), do: :error

  defp iso8601(value) do
    {:ok, datetime} = DateTime.from_unix(value, :millisecond)
    DateTime.to_iso8601(datetime)
  end
end
