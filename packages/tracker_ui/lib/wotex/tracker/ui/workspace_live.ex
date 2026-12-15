defmodule Wotex.Tracker.UI.WorkspaceLive do
  @moduledoc """
  Owns the persistent Tracker map workspace and its contextual task flows.

  Existing workflow callbacks retain their validated service operations. This
  owner selects them through a closed route registry, cleans their local state
  on task transitions and keeps the map island alive during live navigation.
  """
  use Phoenix.LiveView, log: false
  alias Wotex.Tracker.UI

  alias Wotex.Tracker.UI.{
    Auth,
    Components,
    Journey,
    Presenter,
    ProtectionPreview,
    RuleForm,
    WorkspaceMap
  }

  @screens %{
    assets: {UI.BrowseLive, :assets},
    observations: {UI.BrowseLive, :observations},
    asset: {UI.AssetLive, :show},
    observation: {UI.ObservationLive, :show},
    dashboard_index: {UI.DashboardIndexLive, :index},
    dashboard_compare: {UI.DashboardCompareLive, :new},
    dashboard: {UI.DashboardLive, :show},
    operational: {UI.OperationalLive, :index},
    access: {UI.AccessLive, :index},
    privacy: {UI.PrivacyLive, :index},
    activity: {UI.ActivityLive, :index},
    protection: {UI.ProtectionLive, :index},
    alert_index: {UI.AlertIndexLive, :index},
    alert: {UI.AlertLive, :show},
    rule: {UI.RuleLive, :show},
    association_select: {UI.AssociationSelectLive, :index},
    association: {UI.AssociationLive, :show},
    analytics: {UI.AnalyticsLive, :show},
    route: {UI.RouteLive, :show},
    trip: {UI.TripLive, :show},
    trip_summary: {UI.TripSummaryLive, :show},
    arming: {UI.ArmingLive, :show},
    presence: {UI.PresenceLive, :show},
    interaction: {UI.InteractionLive, :show},
    provisioning: {UI.ProvisioningLive, :show},
    rule_create: {UI.RuleCreateLive, :new},
    asset_remove: {UI.AssetRemoveLive, :edit}
  }

  @impl true
  def mount(_, _, socket) do
    if connected?(socket), do: Process.send_after(self(), :workspace_live_refresh, 3000)

    {:ok,
     assign(socket,
       workspace_screen: nil,
       workspace_theme: "system",
       workspace_menu: false,
       workspace_version: 0,
       workspace_cursor: nil,
       workspace_entries: [],
       workspace_device: nil,
       workspace_subject: nil,
       workspace_zone: %{},
       workspace_review: nil,
       workspace_rule_kind: nil,
       workspace_rule_input: %{},
       workspace_rule_parameters: %{},
       workspace_scene: WorkspaceMap.project([], nil, 0)
     )}
  end

  @impl true
  def handle_params(params, uri, socket) do
    route = socket.assigns.live_action
    {module, action} = Map.fetch!(@screens, route)
    socket = activate(socket, route, module, action, params)
    {:noreply, socket} = module.handle_params(params, uri, socket)

    subject =
      if route in ~w(asset analytics route trip trip_summary arming presence interaction provisioning rule_create asset_remove association_select)a,
        do: params["id"],
        else: params["thing_id"] || get_in(socket.assigns, [:alert, "thing_id"])

    {:noreply,
     socket |> select_subject(subject) |> assign(workspace_menu: false) |> refresh_map()}
  end

  @impl true
  def handle_event("workspace:menu", _, socket),
    do: {:noreply, assign(socket, workspace_menu: !socket.assigns.workspace_menu)}

  def handle_event("workspace:close-menu", _, socket),
    do: {:noreply, assign(socket, workspace_menu: false)}

  def handle_event("workspace:theme", %{"theme" => theme}, socket)
      when theme in ~w(system light dark contrast),
      do: {:noreply, assign(socket, workspace_theme: theme)}

  def handle_event("workspace:select", %{"asset" => id}, socket) when is_binary(id) do
    if Enum.any?(socket.assigns.workspace_entries, &(&1.id == id)) do
      {:noreply, push_patch(socket, to: Presenter.path(:asset, id))}
    else
      {:noreply, socket}
    end
  end

  def handle_event("workspace:resync", _, socket), do: {:noreply, refresh_map(socket)}

  def handle_event(
        "workspace:zone",
        %{"latitude" => lat, "longitude" => lon, "radius" => radius} = input,
        %{
          assigns: %{
            workspace_screen: :rule_create,
            thing: %{},
            outcome: nil,
            workspace_review: nil,
            identity: %{"can_manage_queries" => true}
          }
        } =
          socket
      ) do
    {:noreply, socket} = zone_draft(socket, input, lat, lon, radius)
    {:noreply, refresh_map(socket)}
  end

  def handle_event("workspace:edit-review", _, socket),
    do: {:noreply, socket |> assign(workspace_review: nil) |> refresh_map()}

  def handle_event(
        "workspace:change-rule",
        %{"rule" => input},
        %{
          assigns: %{
            workspace_screen: :rule_create,
            thing: %{},
            outcome: nil,
            workspace_review: nil,
            identity: %{"can_manage_queries" => true}
          }
        } = socket
      )
      when is_map(input) do
    if bounded_input?(input) do
      {:noreply, socket |> remember_rule(input) |> refresh_map()}
    else
      {:noreply, socket}
    end
  end

  def handle_event(
        "workspace:confirm",
        _,
        %{
          assigns: %{
            workspace_review: %{subject: id, operation: operation, input: input},
            id: id,
            operation: operation
          }
        } = socket
      ) do
    {:noreply, socket} =
      socket.assigns.workspace_module.handle_event("save", %{"rule" => input}, socket)

    {:noreply, socket |> assign(workspace_review: nil) |> refresh_map()}
  end

  def handle_event("workspace:" <> _, _, socket), do: {:noreply, socket}

  def handle_event(
        "save",
        %{"rule" => input},
        %{
          assigns: %{
            workspace_screen: :rule_create,
            operation: operation,
            generation: generation,
            outcome: nil,
            identity: %{"can_manage_queries" => true}
          }
        } = socket
      )
      when is_map(input) and is_binary(operation) and is_binary(generation) do
    with true <- bounded_input?(input),
         {:ok, parameters} <- RuleForm.parameters(input["kind"], input) do
      review = %{
        subject: socket.assigns.id,
        operation: operation,
        input: input,
        parameters: parameters
      }

      {:noreply,
       socket
       |> assign(
         workspace_review: review,
         workspace_rule_kind: input["kind"],
         workspace_rule_input: input,
         workspace_rule_parameters: parameters,
         error: nil
       )
       |> refresh_map()}
    else
      _ ->
        socket = if bounded_input?(input), do: remember_rule(socket, input), else: socket
        {:noreply, socket |> assign(error: %{"code" => "invalid_request"}) |> refresh_map()}
    end
  end

  def handle_event(event, params, socket) do
    {:noreply, next} = socket.assigns.workspace_module.handle_event(event, params, socket)
    {:noreply, refresh_map(next)}
  end

  @impl true
  def handle_info(:workspace_live_refresh, socket) do
    Process.send_after(self(), :workspace_live_refresh, 3000)

    # Refresh the live workspace only. Drafts and recorded-history snapshots stay
    # owned by their journeys, so a cellular upload cannot interrupt a replay.
    changed = live_changed?(socket)
    {:noreply, if(changed, do: refresh_live_map(socket), else: socket)}
  end

  def handle_info(message, socket) do
    module = socket.assigns.workspace_module

    if function_exported?(module, :handle_info, 2) do
      {:noreply, socket} = module.handle_info(message, socket)
      {:noreply, refresh_map(socket)}
    else
      {:noreply, socket}
    end
  end

  defp live_changed?(%{assigns: %{workspace_cursor: nil}}), do: true

  defp live_changed?(socket) do
    case Auth.request(socket, :events, %{"cursor" => socket.assigns.workspace_cursor}) do
      {:ok, %{"items" => []}} ->
        false

      {:error, %{"code" => code}}
      when code not in ~w(cursor_expired invalid_cursor unauthorized forbidden) ->
        false

      _ ->
        true
    end
  end

  defp refresh_live_map(%{assigns: %{workspace_screen: :assets}} = socket) do
    {:noreply, refreshed} = UI.BrowseLive.handle_event("refresh", %{}, socket)
    refresh_map(refreshed)
  end

  defp refresh_live_map(socket), do: refresh_map(socket)

  @impl true
  def render(assigns) do
    ~H"""
    <div
      class="tracker-workspace wotex-lab"
      data-tracker-workspace
      data-wotex-design-system
      data-wotex-theme={@workspace_theme}
      data-screen={@workspace_screen}
    >
      <div id="mob-bridge" phx-hook="MobHook" hidden></div>
      <div id="workspace-map" data-tracker-map>
        <div class="tracker-map-fallback" aria-label="Reported positions">
          <svg viewBox="0 0 1440 900" role="img" aria-label="Last reported positions">
            <path
              :for={line <- @workspace_scene.lines}
              d={line.path}
              fill-rule="evenodd"
              class={"geography-" <> line.class}
            />
            <text
              :for={label <- @workspace_scene.labels}
              x={label.x}
              y={label.y}
              class={"geography-label geography-label-" <> label.class}
            >
              {label.text}
            </text>
            <circle
              :for={marker <- @workspace_scene.markers}
              cx={marker.x}
              cy={marker.y}
              r="6"
              class="geography-marker-dot"
            />
          </svg>
          <p :if={@workspace_scene.attribution} class="tracker-map-attribution">
            {@workspace_scene.attribution}
          </p>
        </div>
        <div
          id="workspace-map-island"
          phx-hook="TrackerMap"
          phx-update="ignore"
          data-scene={Jason.encode!(@workspace_scene)}
        >
        </div>
      </div>
      <header class="tracker-board-chrome" phx-click-away="workspace:close-menu">
        <button
          id="tracker-board-toggle"
          class="tracker-board-toggle"
          phx-click="workspace:menu"
          aria-label="Board menu"
          aria-expanded={to_string(@workspace_menu)}
          aria-controls="tracker-board-menu"
        >
          <img src="/assets/brand/wotex.svg" width="28" height="20" alt="WoTEx" />
          <span>Tracker</span><img src="/assets/icons/chevron-down.svg" width="14" height="14" alt="" />
        </button>
        <nav
          hidden={!@workspace_menu}
          id="tracker-board-menu"
          class="tracker-board-menu"
          aria-label="Tracker"
          phx-window-keydown="workspace:close-menu"
          phx-key="Escape"
        >
          <p class="tracker-menu-context">
            {@identity["scope"]}<span>Self-hosted asset tracking</span>
          </p>
          <.link patch="/">Your tracker</.link>
          <.link patch="/dashboards">Saved views</.link>
          <.link patch="/protection/alerts">Alerts</.link>
          <.link patch="/activity">Activity</.link>
          <.link patch="/access">Access</.link>
          <.link patch="/privacy">Privacy</.link>
          <.link href="/safety">Safety</.link>
          <form id="workspace-appearance" phx-change="workspace:theme">
            <label for="workspace-theme">Appearance</label>
            <Components.select_control id="workspace-theme" name="theme">
              <:option
                :for={theme <- ~w(system light dark contrast)}
                value={theme}
                selected={theme == @workspace_theme}
              >
                {theme}
              </:option>
            </Components.select_control>
          </form>
          <.form for={%{}} action="/session/logout" method="post">
            <button type="submit" class="text-button">Sign out</button>
          </.form>
        </nav>
      </header>
      <nav class="tracker-tool-rail" aria-label="Tracker tools">
        <.link
          patch="/"
          aria-label="Find your tracker"
          title="Find your tracker"
          aria-current={if @workspace_screen == :assets, do: "page"}
        ><img src="/assets/icons/mouse-pointer-2.svg" alt="" /></.link>
        <.link
          patch="/setup"
          aria-label="Add tracker"
          title="Add tracker"
          aria-current={if @workspace_screen == :observations, do: "page"}
        ><img src="/assets/icons/plus.svg" alt="" /></.link>
        <.link patch="/protection" aria-label="Protection" title="Protection"><img
          src="/assets/icons/settings-2.svg"
          alt=""
        /></.link>
        <.link patch="/protection/alerts" aria-label="Alerts" title="Alerts"><img
          src="/assets/icons/zap.svg"
          alt=""
        /></.link>
        <.link
          patch="/dashboards"
          aria-label="Analytics and saved views"
          title="Analytics and saved views"
        ><img src="/assets/icons/chart-no-axes-combined.svg" alt="" /></.link>
      </nav>
      <div
        id="tracker-task-panel"
        phx-hook="TrackerTask"
        data-task-stage={task_stage(assigns)}
        class={["tracker-task", @workspace_screen == :assets && "tracker-asset-list"]}
      >
        <.link
          :if={@workspace_screen != :assets}
          patch="/"
          class="tracker-task-close"
          aria-label="Close task and return to map"
        >×</.link>
        <Journey.progress task={
          if @workspace_review,
            do: %{Journey.context(@workspace_screen) | current: 2},
            else: journey_context(assigns)
        } />
        <nav
          :if={@workspace_subject && is_nil(@workspace_scene.review)}
          class="tracker-subject-nav"
          aria-label="Asset tasks"
        >
          <.link
            :for={
              {label, suffix, screen} <- [
                {"Overview", "", :asset},
                {"Route", "/route", :route},
                {"Trips", "/trips", :trip},
                {"Protection", "/protection", :rule_create},
                {"Statistics", "/analytics", :analytics},
                {"Setup", "/provisioning", :provisioning}
              ]
            }
            patch={Presenter.path(:asset, @workspace_subject) <> suffix}
            aria-current={if @workspace_screen == screen, do: "page"}
          >{label}</.link>
        </nav>
        <%= if @workspace_review do %>
          <Journey.review review={@workspace_review} boundary={@workspace_scene.boundary} />
        <% else %>
          <%= if @workspace_screen == :assets do %>
            <Journey.home
              device={@workspace_device}
              entries={@workspace_entries}
              summaries={@summaries}
              error={@error}
              projection={@page}
            />
          <% else %>
            {@workspace_module.render(assigns)}
          <% end %>
        <% end %>
      </div>
    </div>
    """
  end

  defp bounded_input?(input) do
    case Jason.encode(input) do
      {:ok, bytes} ->
        map_size(input) <= 64 && byte_size(bytes) <= 16_384 &&
          Enum.all?(input, fn {key, value} -> is_binary(key) && is_binary(value) end)

      _ ->
        false
    end
  end

  defp select_subject(%{assigns: %{workspace_subject: subject}} = socket, subject), do: socket

  defp select_subject(socket, subject) do
    assign(socket,
      workspace_subject: subject,
      workspace_zone: %{},
      workspace_review: nil,
      workspace_rule_kind: nil,
      workspace_rule_input: %{},
      workspace_rule_parameters: %{}
    )
  end

  defp activate(socket, route, module, action, params) do
    socket = assign(socket, :live_action, action)

    if socket.assigns.workspace_screen == route do
      socket
    else
      socket = clean_task(socket)
      {:ok, socket} = module.mount(params, %{}, socket)

      assign(socket,
        workspace_screen: route,
        workspace_module: module,
        workspace_zone: %{},
        workspace_review: nil,
        workspace_rule_kind: nil,
        workspace_rule_input: %{},
        workspace_rule_parameters: %{}
      )
    end
  end

  defp clean_task(socket) do
    for key <- [:follow_timer, :refresh_timer, :ble_timer],
        timer = socket.assigns[key],
        is_reference(timer),
        do: Process.cancel_timer(timer)

    socket =
      Enum.reduce([:observation, :fact], socket, fn key, socket ->
        if Map.has_key?(socket.assigns[:uploads] || %{}, key),
          do: disallow_upload(socket, key),
          else: socket
      end)

    keep =
      Enum.filter(Map.keys(socket.assigns), fn key ->
        key in [:__changed__, :flash, :identity, :sessions, :session_id, :live_action] ||
          String.starts_with?(Atom.to_string(key), "workspace_")
      end)

    %{socket | assigns: Map.take(socket.assigns, keep)}
  end

  defp zone_draft(socket, input, lat, lon, radius) do
    if map_size(input) == 3 && coordinate?(lat, 90) && coordinate?(lon, 180) && radius?(radius) do
      assign = %{
        "shape" => %{
          "kind" => "circle",
          "latitude" => lat,
          "longitude" => lon,
          "radius_m" => radius
        }
      }

      raw =
        Map.merge(socket.assigns.workspace_rule_input, %{
          "kind" => "geofence",
          "shape_kind" => "circle",
          "latitude" => to_string(lat),
          "longitude" => to_string(lon),
          "radius_m" => to_string(radius)
        })

      socket =
        assign(socket,
          workspace_zone: assign,
          workspace_review: nil,
          workspace_rule_kind: "geofence",
          workspace_rule_input: raw,
          workspace_rule_parameters: Map.merge(socket.assigns.workspace_rule_parameters, assign)
        )

      if socket.assigns.operation,
        do: {:noreply, socket},
        else: socket.assigns.workspace_module.handle_event("prepare", %{}, socket)
    else
      {:noreply, socket}
    end
  end

  defp coordinate?(value, limit), do: is_number(value) && abs(value) <= limit
  defp radius?(value), do: is_number(value) && value >= 25 && value <= 5000

  defp remember_rule(socket, input) do
    parameters =
      case RuleForm.parameters(input["kind"], input) do
        {:ok, parameters} -> parameters
        :error -> socket.assigns.workspace_rule_parameters
      end

    assign(socket,
      workspace_rule_kind: input["kind"],
      workspace_rule_input: input,
      workspace_rule_parameters: parameters,
      error: nil
    )
  end

  defp refresh_map(socket) do
    case map_result(socket) do
      {:ok, page} ->
        project_map(socket, page)

      {:error, _} ->
        assign(socket,
          workspace_entries: [],
          workspace_device: nil,
          workspace_scene: WorkspaceMap.project([], nil, socket.assigns.workspace_version)
        )
    end
  end

  defp map_result(%{assigns: %{error: %{"code" => code}}})
       when code in ~w(forbidden unauthorized),
       do: {:error, :denied}

  defp map_result(%{assigns: %{workspace_screen: :assets, page: %{} = page}}), do: {:ok, page}
  defp map_result(%{assigns: %{workspace_screen: :assets}}), do: {:error, :unavailable}

  defp map_result(socket),
    do: Auth.request(socket, :list, %{"resource" => "enrollments", "params" => %{}})

  defp project_map(socket, page) do
    entries = Enum.flat_map(page["items"], &entry(socket, &1))
    requested = socket.assigns.workspace_subject || selected_id(socket.assigns.workspace_device)
    device = Enum.find(entries, &(&1.id == requested)) || only_device(entries)
    version = socket.assigns.workspace_version + 1
    pack = socket.endpoint.config(:tracker_ui)[:map_pack]
    route = if socket.assigns.workspace_screen == :route, do: socket.assigns[:chart]

    assign(socket,
      workspace_entries: entries,
      workspace_device: device,
      workspace_version: version,
      workspace_cursor: page["stream_cursor"] || socket.assigns.workspace_cursor,
      workspace_scene:
        WorkspaceMap.project(
          if(device, do: [device], else: []),
          pack,
          version,
          route,
          map_mode(socket.assigns),
          protection_preview(socket.assigns),
          UI.RecordingJourney.scene(socket.assigns)
        )
    )
  end

  defp selected_id(nil), do: nil
  defp selected_id(device), do: device.id

  defp map_mode(%{
         workspace_screen: :rule_create,
         workspace_review: nil,
         thing: %{},
         outcome: nil,
         identity: %{"can_manage_queries" => true}
       }),
       do: "protect"

  defp map_mode(%{workspace_screen: :route}), do: "review"
  defp map_mode(_), do: "inspect"

  defp protection_preview(%{
         workspace_screen: :rule_create,
         saved: %{"kind" => "geofence", "parameters" => parameters}
       }),
       do: ProtectionPreview.project(parameters["shape"], "saved")

  defp protection_preview(%{
         workspace_screen: :rule_create,
         workspace_review: %{input: %{"kind" => "geofence"}, parameters: parameters}
       }),
       do: ProtectionPreview.project(parameters["shape"], "review")

  defp protection_preview(
         %{workspace_screen: :rule_create, workspace_rule_kind: "geofence"} = assigns
       ) do
    case RuleForm.shape(assigns.workspace_rule_input) do
      {:ok, shape} ->
        ProtectionPreview.project(shape, if(assigns.outcome, do: "unknown", else: "draft"))

      _ ->
        nil
    end
  end

  defp protection_preview(_), do: nil

  defp entry(%{assigns: %{workspace_screen: :assets, summaries: summaries}}, row) do
    state =
      case summaries[row["id"]] do
        %{status: :recorded, state: state} -> state
        _ -> nil
      end

    [
      %{
        id: row["id"],
        title: row["value"]["title"],
        href: Presenter.path(:asset, row["id"]),
        observed_at: state && state["observed_at"],
        positions: if(state, do: Map.get(state, "positions", []), else: []),
        state: state,
        enrollment: Map.put(row["value"], "id", row["id"])
      }
    ]
  end

  defp entry(socket, row) do
    case Auth.request(socket, :get, %{"resource" => "state", "id" => row["id"]}) do
      {:ok, %{"value" => state}} ->
        [
          %{
            id: row["id"],
            title: row["value"]["title"],
            href: Presenter.path(:asset, row["id"]),
            observed_at: state["observed_at"],
            positions: Map.get(state, "positions", []),
            state: state,
            enrollment: Map.put(row["value"], "id", row["id"])
          }
        ]

      {:error, %{"code" => "not_found"}} ->
        [
          %{
            id: row["id"],
            title: row["value"]["title"],
            href: Presenter.path(:asset, row["id"]),
            observed_at: nil,
            positions: [],
            state: nil,
            enrollment: Map.put(row["value"], "id", row["id"])
          }
        ]

      _ ->
        []
    end
  end

  defp journey_context(%{workspace_screen: :route, history: %{view: "report"}}),
    do: %{Journey.context(:route) | current: 3}

  defp journey_context(assigns) do
    context = Journey.context(assigns.workspace_screen)

    cond do
      assigns.workspace_screen == :route && assigns[:chart] -> %{context | current: 2}
      assigns.workspace_screen == :rule_create && assigns[:outcome] -> %{context | current: 3}
      true -> context
    end
  end

  defp task_stage(%{workspace_screen: :rule_create} = assigns) do
    cond do
      assigns.workspace_review -> "protection:review"
      assigns[:saved] -> "protection:saved"
      assigns[:outcome] -> "protection:receipt"
      assigns[:operation] -> "protection:edit"
      true -> "protection:choose"
    end
  end

  defp task_stage(assigns),
    do: to_string(assigns.workspace_screen) <> ":" <> to_string(assigns.workspace_subject)

  defp only_device([device]), do: device
  defp only_device(_), do: nil
end
