defmodule Wotex.Tracker.UI.Journey do
  @moduledoc """
  Guided tasks for one tracker, composed around its persistent geographic map.

  Progress describes the user's task. It does not imply hardware contact,
  confirmed position, rule activation or a physical effect.
  """
  use Phoenix.Component
  alias Wotex.Tracker.UI.{Components, Presenter}

  @doc "Returns the task and progress for a closed workspace destination."
  def context(screen)
      when screen in [
             :observations,
             :observation,
             :provisioning,
             :association,
             :association_select
           ],
      do: %{
        title: "Connect your tracker",
        hint: "Choose the device, review its evidence, then finish setup.",
        steps: ["Connect", "Review", "Set up"],
        current: setup_step(screen)
      }

  def context(screen) when screen in [:route, :trip, :trip_summary],
    do: %{
      title: "Where did it go?",
      hint: "Choose a time, follow the reports and inspect what is known.",
      steps: ["Choose time", "Review movement", "Inspect reports"],
      current: if(screen == :trip_summary, do: 3, else: 1)
    }

  def context(screen) when screen in [:rule_create, :rule, :arming, :presence, :protection],
    do: %{
      title: "Keep it protected",
      hint: "Choose what to watch, review the conditions and confirm.",
      steps: ["Choose protection", "Review conditions", "Confirm"],
      current: if(screen == :arming, do: 3, else: 1)
    }

  def context(screen) when screen in [:alert, :alert_index],
    do: %{
      title: "Understand an alert",
      hint: "Read what happened, inspect its context and record your review.",
      steps: ["What happened", "Check context", "Review"],
      current: if(screen == :alert, do: 2, else: 1)
    }

  def context(screen)
      when screen in [:analytics, :dashboard, :dashboard_compare, :dashboard_index],
      do: %{
        title: "Explore its history",
        hint: "Ask a question, check the data and keep a useful view.",
        steps: ["Choose a question", "Inspect", "Save"],
        current: if(screen == :dashboard, do: 2, else: 1)
      }

  def context(_),
    do: %{
      title: "Your tracker",
      hint: "Find it, understand its movement or make a plan to protect it.",
      steps: [],
      current: 0
    }

  defp setup_step(:observations), do: 1
  defp setup_step(:provisioning), do: 3
  defp setup_step(_), do: 2

  attr(:task, :map, required: true)

  def progress(assigns) do
    ~H"""
    <header class="tracker-journey">
      <strong>{@task.title}</strong><p>{@task.hint}</p>
      <ol :if={@task.steps != []} class="tracker-steps" aria-label="Journey progress">
        <li
          :for={{step, index} <- Enum.with_index(@task.steps, 1)}
          aria-current={if index == @task.current, do: "step"}
        >
          {index}. {step}
        </li>
      </ol>
    </header>
    """
  end

  attr(:device, :any, required: true)
  attr(:entries, :list, required: true)
  attr(:summaries, :map, default: %{})
  attr(:error, :any, default: nil)
  attr(:projection, :any, default: nil)

  def home(assigns) do
    ~H"""
    <main id="main" class="workspace tracker-home">
      <Components.notice error={@error} />
      <Components.offline_status projection={@projection} />
      <button class="secondary tracker-refresh" phx-click="refresh" aria-label="Refresh tracker">Refresh</button>
      <%= if @device do %>
        <section class="card">
          <p class="eyebrow">Your tracker</p>
          <h1>{@device.title}</h1>
          <p class="muted">
            {if @device.observed_at,
              do: "Last report · " <> Presenter.timestamp(@device.observed_at),
              else: "Waiting for the first report"}
          </p>
          <p :if={@device.positions == []} class="notice">
            No reported position is available. Your tracker is never placed at a guessed location.
          </p>
        </section>
        <.link patch={Presenter.path(:asset, @device.id)} class="tracker-choice"><strong>Where is it?</strong><span>Inspect its last report and exact position.</span></.link>
        <.link patch={Presenter.path(:asset, @device.id) <> "/route"} class="tracker-choice"><strong>Where did it go?</strong><span>Choose a time and review the reports on the map.</span></.link>
        <.link patch={Presenter.path(:asset, @device.id) <> "/protection"} class="tracker-choice"><strong>Keep it protected</strong><span>Set a boundary or watch for movement and silence.</span></.link>
        <.link patch="/protection/alerts" class="tracker-choice"><strong>What needs my attention?</strong><span>Investigate alerts and review what happened.</span></.link>
        <details class="card">
          <summary>More about this tracker</summary>
          <Components.asset_summary
            :if={@summaries[@device.id]}
            summary={@summaries[@device.id]}
            enrollment={@device.enrollment}
          />
          <.report device={@device} />
          <.link patch={Presenter.provisioning_path(@device.id)}>Device setup</.link>
          <.link patch={Presenter.path(:asset, @device.id) <> "/analytics"}>Readings and statistics</.link>
          <.link patch="/dashboards">Saved views</.link>
        </details>
      <% else %>
        <h1>Bring your tracker onto the map</h1>
        <p>Connect your device, check its first report and decide how you want to protect it.</p>
        <.link patch="/setup" class="button">Connect a tracker</.link>
        <div :if={length(@entries) > 1}>
          <p>Choose the tracker for this workspace.</p>
          <article :for={entry <- @entries} class="card">
            <.link patch={Presenter.path(:asset, entry.id)} class="tracker-choice">{entry.title}</.link>
            <Components.asset_summary
              :if={@summaries[entry.id]}
              summary={@summaries[entry.id]}
              enrollment={entry.enrollment}
            />
          </article>
        </div>
      <% end %>
    </main>
    """
  end

  attr(:device, :any, required: true)
  attr(:error, :any, default: nil)

  def report(assigns) do
    ~H"""
    <section :if={@device} class="tracker-report">
      <p class="eyebrow">Reported position</p>
      <p :for={position <- @device.positions}>{Presenter.position_summary(position)}</p>
      <Components.measurements :if={@device.state} state={@device.state} />
    </section>
    """
  end

  attr(:review, :map, required: true)
  attr(:boundary, :any, default: nil)

  def review(assigns) do
    ~H"""
    <main id="main" class="workspace">
      <h1>Review your protection</h1>
      <p>Check the conditions and confirm when you are ready.</p>
      <dl>
        <dt>Watch for</dt><dd>{Presenter.rule_kind(@review.input["kind"])}</dd>
        <%= if @review.input["kind"] == "geofence" do %>
          <dt>Boundary</dt><dd>{@review.parameters["shape"]["kind"]}</dd>
          <%= if @review.parameters["shape"]["kind"] == "circle" do %>
            <dt>Centre</dt><dd>
              {@review.parameters["shape"]["latitude"]}, {@review.parameters["shape"]["longitude"]}
            </dd>
            <dt>Radius</dt><dd>{@review.parameters["shape"]["radius_m"]} m</dd>
          <% end %>
          <dt>On the boundary</dt><dd>Treat as {@review.parameters["boundary"]}</dd>
        <% end %>
        <%= if @review.input["kind"] == "heartbeat" do %>
          <dt>Maximum silence</dt><dd>{@review.parameters["maximum_silence_ms"] / 1000} seconds</dd>
        <% end %>
        <%= if @review.input["kind"] == "battery" do %>
          <dt>Low threshold</dt><dd>{@review.parameters["low_threshold"]} V</dd>
          <dt>Recovery threshold</dt><dd>{@review.parameters["clear_threshold"]} V</dd>
        <% end %>
      </dl>
      <details>
        <summary>All evaluation conditions</summary>
        <dl>
          <div :for={{name, value} <- review_conditions(@review.parameters)}>
            <dt>{Presenter.label(name)}</dt><dd>{value}</dd>
          </div>
        </dl>
      </details>
      <p :if={@review.input["kind"] == "geofence" && @boundary} class="tracker-preview-note">
        The map shows this exact boundary. To move it or adjust its radius, choose Change conditions.
      </p>
      <p :if={@review.input["kind"] == "geofence" && is_nil(@boundary)} class="tracker-preview-note">
        This boundary has no map preview. Review its exact coordinates in All evaluation conditions.
      </p>
      <div class="tracker-protection-actions">
        <p>
          The service evaluates reported evidence. Saving a rule does not contact the device or confirm a notification.
        </p>
        <button id="confirm-protection" phx-click="workspace:confirm" phx-disable-with="Applying…">Apply protection</button>
        <button class="secondary" phx-click="workspace:edit-review">Change conditions</button>
      </div>
    </main>
    """
  end

  defp review_conditions(parameters) do
    parameters
    |> Enum.sort()
    |> Enum.map(fn {name, value} -> {name, condition(value)} end)
  end

  defp condition(value) when is_map(value), do: Jason.encode!(value)
  defp condition(value), do: to_string(value)
end
