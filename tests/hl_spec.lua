-- Highlighting checks: mixed key schemes, stale marks, insert-mode virtual text.
local h = require("helpers")
local bufname = h.setup("zotero")
local hl = require("zotcite.hl")

local s = h.sample(bufname)
if not s then h.skip("empty library") end

h.group("mixed citation key schemes")
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "Legacy @" .. s.zotkey .. "#" .. s.citekey .. " and bare @" .. s.zotkey .. ".",
    "Template @" .. s.citekey .. " and a URL https://example.org/@notakey here.",
})
local ok, err = pcall(hl.citations)
h.check("hl.citations() runs on a mixed-key buffer", ok, err)
h.check("hl.citations() sets extmarks", h.count_live_marks() > 0)

h.group("stale marks after a normal-mode edit")
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "line one",
    "cite @" .. s.zotkey .. " here",
    "line three",
})
hl.set_insert_line(nil)
hl.citations()
local before = h.count_live_marks()
h.check("the citation line is marked", before > 0, before)
-- Delete the line the way `dd` does, without re-running hl.citations().
vim.api.nvim_buf_set_lines(0, 1, 2, false, {})
h.check("no marks survive the deletion", h.count_live_marks() == 0, h.count_live_marks())

h.group("virtual text on the line being edited")
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
    "first @" .. s.zotkey .. " line",
    "second @" .. s.zotkey .. " line",
})
hl.set_insert_line(nil)
hl.citations()
h.check("both lines get virtual text outside insert mode", h.count_virt_text() == 2, h.count_virt_text())
hl.set_insert_line(1)
hl.citations()
h.check("editing line 1 suppresses only its virtual text", h.count_virt_text() == 1, h.count_virt_text())
hl.set_insert_line(2)
hl.citations()
h.check("editing line 2 suppresses only its virtual text", h.count_virt_text() == 1, h.count_virt_text())
hl.set_insert_line(nil)
hl.citations()
h.check("leaving insert mode restores both", h.count_virt_text() == 2, h.count_virt_text())

h.finish()
