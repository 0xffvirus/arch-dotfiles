return {
  -- Godot editor integration (indent, filetype, helpers)
  {
    "habamax/vim-godot",
  },

  -- Godot LSP connection (from the Godot editor itself)
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        gdscript = {
          cmd = { "nc", "localhost", "6005" },
          filetypes = { "gd", "gdscript", "gdscript3" },
        },
      },
    },
  },
}
