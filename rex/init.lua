local extensions = os.getenv("HOME") .. "/.local/share/rex/engineering/rex-extensions/"
dofile(extensions .. "github/rex-github.lua")
dofile(extensions .. "mcc/rex-mcc.lua")

rex.bind("cmd+shift+g", "github_panel")
rex.bind("cmd+shift+u", "subscription_usage")
rex.bind("cmd+alt+u", "mcc_usage")

rex.action({
  name = "subscription_usage",
  title = "Subscription Usage",
  run = function(ctx)
    local view = rex.call("session.view", { session_id = ctx.session_id })
    for _, window in ipairs(view.windows) do
      local target, panel
      for _, layer in ipairs(window.layers) do
        for _, block in ipairs(layer.blocks or {}) do
          if block.block_id == ctx.block_id then target = block end
          if block.label == "Subscriptions" then panel = block.block_id end
        end
      end
      if target then
        if panel then
          return rex.call("block.close", { session_id = ctx.session_id, block_id = panel })
        end
        local anchor = ctx.block_id
        if target.label == "rex-github" or target.label == "rex-mcc" then
          for _, layer in ipairs(window.layers) do
            for _, block in ipairs(layer.blocks or {}) do
              if block.label ~= "rex-github" and block.label ~= "rex-mcc" then
                anchor = block.block_id
                break
              end
            end
          end
        end
        return rex.call("session.new_split", {
          session_id = ctx.session_id, anchor_id = anchor,
          direction = "vertical", side = "after", ratio = 0.78, focus = false,
          layout = { block = {
            flavor = "com.superlogical.terminal.shell", label = "Subscriptions",
            options = { command = { "python3", os.getenv("HOME") .. "/pocket-devbox/rex/usage.py", ctx.session_id, anchor } },
          } },
        })
      end
    end
  end,
})

-- The service loads this checkout via REX_CONFIG. tr3x writes its module
-- beside the default init.lua instead. Keep generated paths outside Git.
if rex.args == nil then
  local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
  local module = config .. "/rex/tr3x.lua"
  local present = rex.exec({ "test", "-f", module })
  if present and present.ok then
    local ok, err = pcall(dofile, module)
    if not ok then rex.log("warn", "Unable to load tr3x: " .. tostring(err)) end
  end
end
