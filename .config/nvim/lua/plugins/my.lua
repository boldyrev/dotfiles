return {
  {
    "webhooked/kanso.nvim",
    lazy = false,
    priority = 1000,
    config = function()
      vim.cmd.colorscheme("kanso-ink")
    end,
  },
  {
    "zenbones-theme/zenbones.nvim",
    dependencies = "rktjmp/lush.nvim",
    lazy = false,
    priority = 1000,
    config = function() end,
  },
  {
    "folke/snacks.nvim",
    keys = {
      { "<leader>dps", false },
    },
    opts = {
      picker = {
        ---@class snacks.picker.sources.Config
        sources = {
          files = {
            hidden = true, -- show hidden files
            ignored = true,
          },
          explorer = {
            hidden = true,
            ignored = true,
          },
        },
      },
      styles = {
        -- LazyGit full screen
        lazygit = {
          width = 0,
          height = 0,
        },
      },
    },
  },
  {
    "saghen/blink.cmp",
    -- Make blink.cmp toogleable
    opts = function(_, opts)
      vim.b.completion = false

      Snacks.toggle({
        name = "Completion",
        get = function()
          return vim.b.completion
        end,
        set = function(state)
          vim.b.completion = state
        end,
      }):map("<leader>uk")

      opts.enabled = function()
        return vim.b.completion ~= false
      end
      return opts
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        elixirls = {
          settings = {
            elixirLS = {
              dialyzerEnabled = true,
              fetchDeps = false,
            },
          },
        },
      },
    },
  },
  {
    "folke/which-key.nvim",
    opts = function(_, opts)
      opts.spec = vim.tbl_filter(function(item)
        if type(item) ~= "table" then
          return true
        end
        local key = item[1]
        return not (
          (key == "<leader>d" and (item.group == "debug" or item.group == "profiler"))
          or (key == "<leader>dp" and item.group == "profiler")
        )
      end, opts.spec or {})
    end,
  },
  {
    "dlyongemallo/diffview.nvim",
    version = "*",
    cmd = "DiffviewOpen",
    keys = {
      {
        "<leader>d",
        function()
          if next(require("diffview.lib").views) == nil then
            vim.cmd("DiffviewOpen")
          else
            vim.cmd("DiffviewClose")
          end
        end,
        desc = "Toggle Diffview",
      },
    },
    config = function()
      require("diffview").setup({
        enhanced_diff_hl = true,
        use_icons = true,
        view = {
          default = { layout = "diff2_horizontal" },
          merge_tool = { layout = "diff3_horizontal" },
        },
        file_panel = {
          listing_style = "tree",
          win_config = { position = "left", width = 35 },
        },
      })
    end,
  },
  { "tpope/vim-dadbod" },
  { "kristijanhusak/vim-dadbod-completion" },
  { "kristijanhusak/vim-dadbod-ui" },
}
