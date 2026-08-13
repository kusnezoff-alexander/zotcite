-- Minimal runtimepath for the headless test suite.
--
-- Dependencies are looked up in lazy.nvim's plugin directory by default; set
-- ZOTCITE_TEST_PLUGIN_DIR to point somewhere else.
local plugin_dir = os.getenv("ZOTCITE_TEST_PLUGIN_DIR")
    or vim.fn.expand("~/.local/share/nvim/lazy")

vim.opt.runtimepath:append(vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h"))
for _, p in ipairs({ "telescope.nvim", "plenary.nvim", "nvim-treesitter" }) do
    vim.opt.runtimepath:append(plugin_dir .. "/" .. p)
end
