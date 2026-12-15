-- Listen only for new app tabs in a session that already has a dashboard.
-- Never replay existing tabs, so closing a panel remains a deliberate choice.
local function app_owner(owner)
  if not owner then return false end
  for _, client in ipairs(rex.call("client.list", {}).clients or {}) do
    if client.client_id == owner then return client.info.kind == "app" end
  end
  return false
end

rex.on("window_created", function(ctx, event)
  local session = ctx.session_id or event.session_id
  if not session or not event.window_id then return end
  local view = rex.call("session.view", { session_id = session })
  local shell, dashboard
  for _, window in ipairs(view.windows) do
    for _, layer in ipairs(window.layers) do
      for _, block in ipairs(layer.blocks or {}) do
        if window.window_id == event.window_id then
          if shell or block.flavor ~= "com.superlogical.terminal.shell"
              or block.label ~= "shell" then return end
          shell = block
        elseif block.label == "Subscriptions" or block.label == "rex-github" then
          dashboard = true
        end
      end
    end
  end
  if not dashboard or not shell or not app_owner(shell.owner) then return end

  local function panel(action)
    local result = rex.exec({ "rex", "do", "-s", session, "-b", shell.block_id, action })
    if not result.ok then rex.log("warn", action .. ": " .. result.stderr) end
  end
  panel("github_panel")
  panel("subscription_usage")
  -- GitHub focuses itself when opened. Don't switch back if the user moved on.
  if rex.call("session.view", { session_id = session }).active_window_id == event.window_id then
    rex.exec({ "rex", "focus", "-s", session, shell.block_id })
  end
end)

-- Keep the project stable when focus moves to a dashboard or a second shell.
local tabs = dofile(os.getenv("HOME") .. "/.local/share/rex/engineering/rex-extensions/tabs/lib.lua")
local function project(session, window)
  for _, layer in ipairs(window.layers or {}) do
    for _, block in ipairs(layer.blocks or {}) do
      if block.label == "shell" and block.creator_name == "com.superlogical.terminal" then
        local args = { session_id = session, block_id = block.block_id }
        local function read(method)
          local ok, result = pcall(rex.block.call, block.creator_name, method, args)
          if ok then return result end
        end
        local _, folder = tabs.locate({ process = read("process"), pwd = read("pwd") })
        if folder then
          return folder:lower()
        end
      end
    end
  end
end

local pending = {}
local function refresh(session)
  if not session or pending[session] then return end
  pending[session] = rex.after(0.1, function()
    pending[session] = nil
    local view = rex.call("session.view", { session_id = session })
    if not view then return end
    local counts = {}
    for _, window in ipairs(view.windows) do
      local name = project(session, window)
      if name then
        counts[name] = (counts[name] or 0) + 1
        local suffix = counts[name] > 1 and (" (" .. counts[name] .. ")") or ""
        local active = view.active_window_id == window.window_id and "▶ " or ""
        local label = tabs.tab_label(active .. name .. suffix)
        if label ~= window.label then
          rex.call("session.set_window_label", {
            session_id = session, window_id = window.window_id, label = label,
          })
        end
      end
    end
  end)
end

for _, event in ipairs({ "session_view_changed", "terminal.pwd_changed", "terminal.process_changed" }) do
  rex.on(event, function(ctx, ev) refresh(ctx.session_id or ev.session_id) end)
end
rex.after(0, function()
  for _, session in ipairs(rex.call("session.list", {}).sessions or {}) do
    refresh(session.session_id)
  end
end)
