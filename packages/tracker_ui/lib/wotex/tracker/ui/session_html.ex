defmodule Wotex.Tracker.UI.SessionHTML do
  @moduledoc false

  use Phoenix.Component

  def new(assigns) do
    ~H"""
    <main id="main" class="sign-in">
      <img src="/assets/brand/wotex.svg" alt="" width="42" height="30" />
      <h1>Sign in to WoTEx Tracker</h1>
      <p>Use the scope and access token from your operator.</p>
      <p :if={@message} class="notice" role="alert">{@message}</p>
      <.form for={%{}} id="sign-in" action="/session" method="post">
        <label for="scope">Scope</label>
        <input id="scope" name="scope" required maxlength="128" autocomplete="organization" />
        <label for="token">Access token</label>
        <input
          id="token"
          name="token"
          type="password"
          required
          maxlength="256"
          autocomplete="current-password"
        />
        <button type="submit">Sign in</button>
      </.form>
      <p class="muted">Sign out when you finish on a shared display.</p>
    </main>
    """
  end
end
