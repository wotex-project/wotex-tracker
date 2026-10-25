defmodule Wotex.Tracker.UI.RecordingView do
  @moduledoc "Renders the guided recorded-history panel with exact report alternatives."
  use Phoenix.Component
  import Wotex.Tracker.UI.Components
  alias Phoenix.LiveView.JS
  alias Wotex.Tracker.UI.{Presenter, RecordingJourney, RecordingPage}

  @months ~w(January February March April May June July August September October November December)

  def render(assigns) do
    history = assigns.history || RecordingJourney.initial()
    month = history.month || Date.utc_today() |> Date.beginning_of_month()

    assigns =
      assign(assigns,
        h: history,
        rows: RecordingPage.rows(history.page),
        selected: RecordingPage.selected(history.page, history.selected),
        calendar: calendar(month, history.days),
        month_label: Enum.at(@months, month.month - 1) <> " " <> to_string(month.year)
      )

    ~H"""
    <main
      id="main"
      class="workspace tracker-history"
      data-map-selection={@h.scroll_command}
      data-report-view={@h.view}
    >
      <div class="history-heading">
        <div>
          <p class="eyebrow">Your tracker · movement</p><h1>History</h1>
        </div>
        <button class="secondary" phx-click="history:refresh" disabled={is_nil(@h.day)}>Refresh</button>
      </div>
      <p class="history-recording">
        <span aria-hidden="true"></span> Reports are saved when this service receives them.
      </p>
      <.notice error={@error} />
      <details
        :if={@identity["can_manage_queries"] && @h.day}
        class="history-management"
        phx-mounted={JS.ignore_attributes("open")}
      >
        <summary phx-click="history:manage">Manage route history</summary>
        <p>Retention and deletion remove route-history position copies. Operational evidence,
          backups and files already exported follow their separate privacy policies.</p>
        <p>
          Deletion uses the day reports were received, in UTC. A position-free gap marker remains.
        </p>
        <p :if={@h.management_notice} role="status">{@h.management_notice}</p>
        <div :if={@h.management_operation}>
          <p>The save outcome is unknown. Check its result before trying again.</p>
          <code>{@h.management_operation.id}</code>
          <button class="secondary" phx-click="history:management-result">Check operation result</button>
        </div>
        <form phx-submit="history:retention">
          <label for="history-retention">Keep route recordings</label>
          <.select_control id="history-retention" name="history[days]">
            <:option value="forever" selected={is_nil(@h.retention)}>Until I delete them</:option>
            <:option
              :if={is_integer(@h.retention) && @h.retention not in [7, 30, 90, 365]}
              value={to_string(@h.retention)}
              selected
            >
              {@h.retention} days
            </:option>
            <:option
              :for={days <- [7, 30, 90, 365]}
              value={to_string(days)}
              selected={@h.retention == days}
            >
              {days} days
            </:option>
          </.select_control>
          <button class="secondary" disabled={!is_nil(@h.management_operation)}>Save retention</button>
        </form>
        <button
          :if={@h.management != :confirm_delete}
          class="secondary"
          phx-click="history:delete-review"
        >Delete recordings received on this day…</button>
        <div :if={@h.management == :confirm_delete} role="group" aria-label="Confirm route deletion">
          <p>
            Delete route recordings received on {Date.to_iso8601(@h.day)} UTC? This cannot be undone.
          </p>
          <button phx-click="history:delete-confirm" disabled={!is_nil(@h.management_operation)}>Delete this day's recordings</button>
          <button class="secondary" phx-click="history:delete-cancel">Cancel</button>
        </div>
      </details>
      <.offline_status projection={@h.page} />
      <aside :if={@h.alert} class="history-alert-context" aria-label="Alert context">
        <strong>{String.replace(@h.alert.kind, "_", " ")}</strong>
        <span>Alert recorded {Presenter.timestamp(%{"value" => @h.alert.at})}</span>
        <a href={Presenter.alert_path(@h.alert.id)}>Return to alert →</a>
      </aside>
      <div :if={@h.day} class="history-date-navigation">
        <button
          class="secondary history-day-arrow"
          phx-click="history:shift-day"
          phx-value-offset="-1"
          aria-label="Previous day"
        >←</button>
        <details
          id="history-calendar"
          class="history-calendar"
          phx-mounted={JS.ignore_attributes("open")}
          phx-window-keydown={
            JS.focus(to: "#history-calendar[open] > summary")
            |> JS.remove_attribute("open", to: "#history-calendar[open]")
          }
          phx-key="Escape"
          phx-click-away={JS.remove_attribute("open", to: "#history-calendar[open]")}
        >
          <summary aria-label="Choose history date">{date_label(@h.day)} <span>UTC⌄</span></summary>
          <div class="history-calendar-popup">
            <div class="history-calendar-heading">
              <button
                class="secondary"
                phx-click="history:month"
                phx-value-offset="-1"
                aria-label="Previous month"
              >←</button>
              <strong>{@month_label}</strong>
              <button
                class="secondary"
                phx-click="history:month"
                phx-value-offset="1"
                aria-label="Next month"
              >→</button>
            </div>
            <div class="history-calendar-grid" role="group" aria-label={@month_label}>
              <span :for={day <- ~w(Mo Tu We Th Fr Sa Su)} aria-hidden="true">{day}</span>
              <button
                :for={day <- @calendar}
                class="history-calendar-day"
                phx-click={
                  JS.push("history:day")
                  |> JS.remove_attribute("open", to: "#history-calendar")
                  |> JS.focus(to: "#history-calendar > summary")
                }
                phx-value-date={Date.to_iso8601(day.date)}
                data-outside={day.outside}
                data-reports={day.reports > 0}
                data-selected={day.date == @h.day}
                aria-label={Date.to_iso8601(day.date) <> if(day.reports > 0, do: ", recorded reports available", else: ", no recorded reports in the loaded availability window")}
                aria-pressed={to_string(day.date == @h.day)}
              >{day.date.day}<i :if={day.reports > 0} aria-hidden="true"></i></button>
            </div>
            <button class="secondary history-today" phx-click="history:today">Today</button>
          </div>
        </details>
        <button
          class="secondary history-day-arrow"
          phx-click="history:shift-day"
          phx-value-offset="1"
          aria-label="Next day"
        >→</button>
      </div>
      <div :if={@h.day} class="history-time-basis">
        <span>{if @h.basis == "reported_fix",
          do: "Device time · unverified",
          else: "Qualified time policy"}</span>
        <span>UTC</span>
      </div>
      <details class="history-evidence-settings" phx-mounted={JS.ignore_attributes("open")}>
        <summary>Time and evidence</summary>
        <.form for={%{}} id="history-policy" phx-change="history:policy">
          <label for="history-clock">Report time</label>
          <.select_control id="history-clock" name="history[basis]">
            <:option value="reported_fix" selected={@h.basis == "reported_fix"}>
              Device-reported time · unverified
            </:option>
            <:option value="trusted_fix" selected={@h.basis == "trusted_fix"}>
              Trusted fix only
            </:option>
            <:option value="trusted_fix_or_receiver" selected={@h.basis == "trusted_fix_or_receiver"}>
              Trusted fix, or receiver when absent
            </:option>
          </.select_control>
        </.form>
        <p>
          Valid positions only. A gap over 30 minutes or 10 km starts a separate segment. Lines connect reported endpoints; they do not establish the path travelled.
        </p>
      </details>
      <%= if @h.page do %>
        <div class="history-stats" aria-label="History page summary">
          <span><strong>{@h.page["route"]["record_count"]}</strong> reports</span>
          <span><strong>{@h.page["route"]["segment_count"]}</strong> segments</span>
          <span><strong>{@h.page["route"]["break_count"]}</strong> gaps</span>
        </div>
        <%= if @h.view == "report" && @selected do %>
          <section class="history-report" aria-labelledby="history-report-title">
            <button class="text-button" phx-click="history:back">← Back to movement</button>
            <h2 id="history-report-title">Report at {time(@selected["event_at"])}</h2>
            <p :if={@selected["reason"]} class="notice">{reason(@selected["reason"])}</p>
            <dl>
              <dt>Reported time</dt><dd>
                {Presenter.timestamp(@selected["event_at"])} · {basis(@selected)}
              </dd>
              <dt>Received by service</dt><dd>{Presenter.timestamp(@selected["received_at"])}</dd>
              <dt>Fix clock</dt><dd>{@selected["fix_clock"]}</dd>
            </dl>
            <p :if={@selected["positions"] == []}>
              This report has no position. An earlier location is never substituted.
            </p>
            <dl :for={position <- @selected["positions"]} class="history-report-position">
              <dt>Coordinates</dt><dd>
                <%= if is_nil(position["latitude"]["value"]) do %>
                  Unavailable
                <% else %>
                  {position["latitude"]["value"]}, {position["longitude"]["value"]}
                <% end %>
              </dd>
              <dt>Source and quality</dt><dd>{position["source"]} · {position["quality"]}</dd>
              <dt>Horizontal accuracy</dt><dd>
                {if is_nil(position["horizontal_accuracy_m"]["value"]),
                  do: "Unknown",
                  else: to_string(position["horizontal_accuracy_m"]["value"]) <> " m"} · {position[
                  "accuracy_kind"
                ]}
              </dd>
              <dt>Fix time</dt><dd>{Presenter.timestamp(position["fix_at"])}</dd>
            </dl>
          </section>
        <% else %>
          <ol class="history-timeline" aria-label="Chronological movement history">
            <li
              :for={row <- @rows}
              data-kind={row.kind}
              data-selected={row.kind == :segment && @h.selected in row.ids}
            >
              <%= if row.kind == :segment do %>
                <span class="history-timeline-symbol" aria-hidden="true"></span>
                <button
                  class="history-segment"
                  phx-click="history:segment"
                  phx-value-id={row.id}
                  aria-pressed={to_string(@h.selected in row.ids)}
                >
                  <span class="history-segment-time">{time(row.first["event_at"])}<span>{time(
                    row.last["event_at"]
                  )}</span></span>
                  <span><strong>Movement segment {row.index + 1}</strong><small>{row.count} reports · {duration(
                    row.first,
                    row.last
                  )}</small></span>
                </button>
                <button
                  class="history-replay-button secondary"
                  phx-click="history:play"
                  phx-value-id={row.id}
                  aria-label={"Replay segment " <> to_string(row.index + 1)}
                >▶</button>
              <% else %>
                <span class="history-timeline-symbol" aria-hidden="true"></span>
                <div class="history-gap">
                  <strong>{reason(row.reason)}</strong>
                  <p :if={row.kind == :break}>
                    {duration_label(row.gap["gap_ms"]["value"])} between these reports.
                  </p>
                  <button
                    :if={row.kind == :gap}
                    class="text-button"
                    phx-click="history:report"
                    phx-value-id={row.id}
                  >Inspect report · {time(row.record["event_at"])}</button>
                </div>
              <% end %>
            </li>
          </ol>
          <section :if={@rows == []} class="history-empty">
            <h2>No reports for this day</h2>
            <p :if={@h.page["coverage"] != "unattributable_legacy_data"}>
              Choose another recorded day. New reports are saved as they arrive.
            </p>
            <p :if={@h.page["coverage"] == "unattributable_legacy_data"}>
              Older captures have no proven recording interval. Confirm the source from a new report before attaching its history.
            </p>
          </section>
          <p :if={@h.page["route"]["point_count"] == 0 && @rows != []} class="notice">
            No positions qualify under this time policy. The reports and their reasons remain available above.
          </p>
          <div
            :if={@selected && @selected["eligibility"] == "eligible"}
            class="history-selected-report"
          >
            <span>Selected report · {time(@selected["event_at"])}</span>
            <button class="text-button" phx-click="history:report" phx-value-id={@selected["id"]}>Inspect exact report →</button>
          </div>
        <% end %>
        <div class="history-pagination">
          <button
            :if={@h.back == [] && @h.request["anchor_report"]}
            class="secondary"
            phx-click="history:start"
          >Start of day</button>
          <button :if={@h.back != []} class="secondary" phx-click="history:previous">Previous reports</button>
          <button :if={@h.page["cursor"]} class="secondary" phx-click="history:next">Next reports →</button>
        </div>
        <p :if={@h.page["coverage"] in ~w(more_pages page_only)} class="muted">
          This is one page of this day's reports. Page boundaries are never connected.
        </p>
        <details class="history-exact-reports" phx-mounted={JS.ignore_attributes("open")}>
          <summary>All reports and snapshot</summary>
          <p class="muted">Snapshot {@h.page["generation"]} · {@h.page["continuity"]}</p>
          <ol>
            <li :for={record <- @h.page["records"]}>
              <button class="text-button" phx-click="history:report" phx-value-id={record["id"]}>{time(
                record["event_at"]
              )} · {if record["reason"], do: reason(record["reason"]), else: "Reported position"}</button>
            </li>
          </ol>
          <button class="secondary" phx-click="history:export-all">Export complete day</button>
          <button class="secondary" phx-click="history:export">Export this page</button>
        </details>
        <.link patch={Presenter.path(:asset, @id) <> "/trips"} class="history-trip-link">Confirmed trips and events →</.link>
      <% end %>
    </main>
    """
  end

  defp calendar(month, days) do
    first = Date.add(month, 1 - Date.day_of_week(month))
    counts = Map.new(days, &{&1["from_at"], &1["report_count"]})

    Enum.map(0..41, fn index ->
      date = Date.add(first, index)

      %{
        date: date,
        outside: date.month != month.month,
        reports: counts[RecordingJourney.midnight(date)] || 0
      }
    end)
  end

  defp date_label(date),
    do:
      Enum.at(@months, date.month - 1) <>
        " " <> to_string(date.day) <> ", " <> to_string(date.year)

  defp time(%{"value" => at}) when is_integer(at) do
    case DateTime.from_unix(at, :millisecond) do
      {:ok, time} -> Calendar.strftime(time, "%H:%M:%S")
      _ -> "Unknown time"
    end
  end

  defp time(_), do: "Unknown time"

  defp duration(a, b), do: duration_label(b["event_at"]["value"] - a["event_at"]["value"])
  defp duration_label(ms) when ms < 60_000, do: to_string(div(ms, 1000)) <> " s"
  defp duration_label(ms) when ms < 3_600_000, do: to_string(div(ms, 60_000)) <> " min"

  defp duration_label(ms),
    do:
      to_string(div(ms, 3_600_000)) <>
        " h " <> to_string(div(rem(ms, 3_600_000), 60_000)) <> " min"

  defp basis(%{"event_time_basis" => "reported_fix"}), do: "Device time · unverified"
  defp basis(record), do: String.replace(record["event_time_basis"], "_", " ")
  def reason("missing_position"), do: "Position unavailable"
  def reason("history_deleted"), do: "Recording deleted"
  def reason("history_expired"), do: "Recording expired"
  def reason("ambiguous_positions"), do: "Several position candidates"
  def reason("untrusted_fix_clock"), do: "Device clock is unverified"
  def reason("fix_after_reception"), do: "Fix time is after reception"
  def reason("missing_fix_time"), do: "Fix time unavailable"
  def reason("time_gap"), do: "Reporting gap"
  def reason("distance_gap"), do: "Positions too far apart"
  def reason("source_association_changed"), do: "Tracker source changed"
  def reason(value), do: String.replace(value, "_", " ")
end
