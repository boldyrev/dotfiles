local builds = setmetatable({}, { __mode = "k" })
local frames = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }

local function current()
  local client = vim.lsp.get_clients({ bufnr = 0, name = "elixirls" })[1]
  if client then
    return builds[client] or { text = "ElixirLS: Starting", color = "DiagnosticWarn" }
  end
end

local function animate(client, build)
  if builds[client] == build and not client:is_stopped() then
    if current() == build then
      require("lualine").refresh({ place = { "statusline" } })
    end
    vim.defer_fn(function()
      animate(client, build)
    end, 120)
  end
end

local function log_message(err, params, ctx, config)
  local client = vim.lsp.get_client_by_id(ctx.client_id)
  if client and params and params.message:find("Starting build with MIX_ENV:", 1, true) then
    local build = { started = vim.uv.now(), color = "DiagnosticInfo" }
    builds[client] = build
    vim.defer_fn(function()
      animate(client, build)
    end, 120)
  end
  return vim.lsp.handlers["window/logMessage"](err, params, ctx, config)
end

local function telemetry(_, params, ctx)
  local client = vim.lsp.get_client_by_id(ctx.client_id)
  if not client or not params or params.name ~= "build" then
    return
  end

  local result = params.properties["elixir_ls.build_result"]
  local ms = params.measurements["elixir_ls.build_time"]
  if result == "mix_compile_ok" or result == "mix_compile_noop" then
    builds[client] = { text = ("✓ Built %.1fs"):format(ms / 1000), color = "DiagnosticOk" }
  elseif result == "mix_compile_disabled" or result == "no_mixfile" then
    builds[client] = { text = "ElixirLS: Idle", color = "DiagnosticInfo" }
  else
    builds[client] = { failed = true, text = "✗ Build failed ↻", color = "DiagnosticError" }
    vim.notify(
      "Ошибка сборки "
        .. (client.root_dir or "")
        .. " ("
        .. result
        .. ")\nПересобрать: :ElixirRebuild",
      vim.log.levels.ERROR,
      {
        title = "ElixirLS",
      }
    )
  end
end

local function status()
  local build = current()
  if not build then
    return ""
  end
  if build.started then
    local elapsed = vim.uv.now() - build.started
    return ("%s Building %ds"):format(frames[math.floor(elapsed / 120) % #frames + 1], math.floor(elapsed / 1000))
  end
  return build.text
end

local pending = {}

local function warn(message)
  vim.notify(message, vim.log.levels.WARN, { title = "ElixirLS" })
end

local function cache_path(client)
  local root = client.root_dir
  local settings = (client.settings or {}).elixirLS or {}
  if not root or root == "/" or root:sub(1, 1) ~= "/" or (settings.projectDir or "") ~= "" then
    return
  end
  if vim.fn.filereadable(root .. "/mix.exs") == 0 then
    return
  end
  local dir = root .. "/.elixir_ls"
  for _, path in ipairs({ dir, dir .. "/build" }) do
    local stat, _, code = vim.uv.fs_lstat(path)
    if (stat and stat.type ~= "directory") or (not stat and code ~= "ENOENT") then
      return
    end
  end
  return dir .. "/build"
end

local function rebuild()
  local clients = vim.lsp.get_clients({ bufnr = 0, name = "elixirls" })
  if #clients ~= 1 then
    return warn("Для текущего буфера нужен один активный ElixirLS")
  end
  local client = clients[1]
  if pending[client.id] then
    return
  end
  if not cache_path(client) then
    return warn("Невозможно безопасно определить каталог сборки ElixirLS")
  end
  pending[client.id] = { client = client, buffers = vim.tbl_keys(client.attached_buffers) }
  builds[client] = { text = "ElixirLS: Restarting", color = "DiagnosticWarn" }
  client:stop(5000)
end

-- Neovim detaches buffers on exit. Wait for that before attaching the new client.
local function on_exit(_, _, id)
  local job = pending[id]
  if not job then
    return
  end
  pending[id] = nil
  vim.schedule(function()
    if vim.v.exiting ~= vim.NIL then
      return
    end
    local path = cache_path(job.client)
    for _, other in ipairs(vim.lsp.get_clients({ name = "elixirls", _uninitialized = true })) do
      if other.id ~= id and other.root_dir == job.client.root_dir then
        path = nil
      end
    end
    if not path or (vim.uv.fs_lstat(path) and vim.fn.delete(path, "rf") ~= 0) then
      warn(
        "Не удалось очистить кеш ElixirLS. Перезапускаю сервер без очистки"
      )
    end
    local config = vim.tbl_extend("force", job.client.config, { cmd_cwd = job.client.root_dir })
    for _, buf in ipairs(job.buffers) do
      if vim.api.nvim_buf_is_loaded(buf) then
        vim.lsp.start(config, { bufnr = buf })
      end
    end
  end)
end

return {
  {
    "neovim/nvim-lspconfig",
    init = function()
      vim.api.nvim_create_user_command(
        "ElixirRebuild",
        rebuild,
        { desc = "Очистить кеш сборки и перезапустить ElixirLS" }
      )
    end,
    opts = {
      servers = {
        elixirls = {
          on_exit = on_exit,
          handlers = {
            ["window/logMessage"] = log_message,
            ["telemetry/event"] = telemetry,
          },
        },
      },
    },
  },
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      table.insert(opts.sections.lualine_x, 1, {
        status,
        on_click = function(clicks, button)
          local build = current()
          if clicks == 1 and button == "l" and build and build.failed then
            vim.cmd("ElixirRebuild")
          end
        end,
        color = function()
          local build = current()
          return build and build.color
        end,
      })
    end,
  },
}
