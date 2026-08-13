-- End-to-end :Zseek: open the Telescope picker and insert the selection.
local h = require("helpers")
local bufname = h.setup("zotero")

local s = h.sample(bufname)
if not s then h.skip("empty library") end
local pattern = s.citekey:sub(1, 5)

h.check(":Zseek is defined", vim.fn.exists(":Zseek") == 2)

--- @param desc string
--- @param line string Buffer contents; the cursor goes to `col`
--- @param col integer 0-based cursor column
--- @param cmd string
local function seek_and_check(desc, line, col, cmd)
    h.group(desc)
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { line })
    vim.api.nvim_win_set_cursor(0, { 1, col })
    if not h.pick_first(cmd) then
        h.check(desc .. ": picker opened and a selection was confirmed", false)
        return
    end
    local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
    io.write("        buffer: " .. vim.inspect(text) .. "\n")
    h.check("a citation key was inserted", text:find("@%w") ~= nil, text)
    h.check(
        "the key is the legacy '<zotkey>#<citekey>' form",
        text:find("@[0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z][0-9A-Z]#") ~= nil,
        text
    )
    h.check("the editor is left in normal mode", vim.api.nvim_get_mode().mode == "n", vim.api.nvim_get_mode().mode)
end

seek_and_check(":Zseek <pattern>", "See  for details.", 4, "Zseek " .. pattern)
-- Repeat: the insertion position used to leak between invocations.
seek_and_check(":Zseek <pattern> again", "Again  here.", 6, "Zseek " .. pattern)
seek_and_check(":Zseek with no argument", "Bare  call.", 5, "Zseek")

h.finish()
