-- Shared scaffolding for the headless test suite.
local M = {}

M.failures = 0

--- Record a check.
---@param name string
---@param ok boolean
---@param extra any Shown when the check fails
function M.check(name, ok, extra)
    if ok then
        io.write("  PASS  " .. name .. "\n")
    else
        M.failures = M.failures + 1
        io.write(
            "  FAIL  " .. name .. (extra ~= nil and (" :: " .. vim.inspect(extra)) or "") .. "\n"
        )
    end
end

function M.group(name) io.write("\n" .. name .. "\n") end

function M.skip(reason)
    io.write("SKIP: " .. reason .. "\n")
    os.exit(2)
end

function M.finish()
    io.write(
        M.failures == 0 and "\nALL CHECKS PASSED\n"
            or ("\n" .. M.failures .. " CHECK(S) FAILED\n")
    )
    os.exit(M.failures == 0 and 0 or 1)
end

M.sqlite_path = os.getenv("ZOTCITE_TEST_SQLITE") or vim.fn.expand("~/Zotero/zotero.sqlite")

--- Start zotcite against the test library and wait until it has loaded.
---@param key_type string "zotero" | "template" | "better-bibtex"
---@return string bufname
function M.setup(key_type)
    if vim.fn.filereadable(M.sqlite_path) == 0 then
        M.skip("no Zotero database at " .. M.sqlite_path .. " (set ZOTCITE_TEST_SQLITE)")
    end
    if vim.fn.executable("sqlite3") == 0 then M.skip("sqlite3 executable not found") end

    require("zotcite").setup({
        key_type = key_type,
        citation_template = "{title}{year}",
        zotero_sqlite_path = M.sqlite_path,
    })

    local doc = vim.fn.tempname() .. ".md"
    vim.cmd("edit " .. doc)
    vim.bo.filetype = "markdown"
    require("zotcite.config").init()
    -- zotcite defers global_init to VimEnter; in `nvim -l` script mode that has
    -- not fired yet, so trigger it and pump the loop until the library is in.
    if vim.v.vim_did_enter == 0 then vim.cmd("doautocmd VimEnter") end
    local loaded = vim.wait(30000, function()
        local i = require("zotcite.zotero").info()
        return i ~= nil and (i["n refs"] or 0) > 0
    end, 100)
    if not loaded then M.skip("Zotero library did not load (0 references)") end
    return vim.api.nvim_buf_get_name(0)
end

--- First reference in the library, optionally one that has an author.
---@param bufname string
---@param with_author boolean|nil
---@return table|nil
function M.sample(bufname, with_author)
    for _, e in pairs(require("zotcite.zotero").get_match("", bufname)) do
        if not with_author or (e.alastnm and e.alastnm ~= "") then return e end
    end
    return nil
end

M.ns = function() return vim.api.nvim_create_namespace("ZCitation") end

--- Count extmarks in the citation namespace that carry inline virtual text.
function M.count_virt_text()
    local n = 0
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, M.ns(), 0, -1, { details = true })) do
        if m[4] and m[4].virt_text then n = n + 1 end
    end
    return n
end

--- Count extmarks in the citation namespace that have not been invalidated.
function M.count_live_marks()
    local n = 0
    for _, m in ipairs(vim.api.nvim_buf_get_extmarks(0, M.ns(), 0, -1, { details = true })) do
        if not (m[4] and m[4].invalid) then n = n + 1 end
    end
    return n
end

--- Drive the Telescope picker opened by `cmd` and confirm the first entry.
--- Headless feedkeys never reaches Telescope's prompt loop, so the <CR>
--- mapping's callback -- the very closure the user's Enter runs -- is invoked
--- directly.
---@param cmd string Ex command that opens the picker
---@return boolean opened
function M.pick_first(cmd)
    vim.cmd(cmd)
    if not vim.wait(15000, function() return vim.bo.filetype == "TelescopePrompt" end, 50) then
        return false
    end
    local prompt_buf = vim.api.nvim_get_current_buf()
    local state = require("telescope.actions.state")
    if not vim.wait(15000, function() return state.get_selected_entry() ~= nil end, 50) then
        return false
    end
    local cr
    for _, m in ipairs(vim.api.nvim_buf_get_keymap(prompt_buf, "i")) do
        if m.lhs == "<CR>" and m.callback then cr = m.callback end
    end
    if not cr then return false end
    cr()
    vim.wait(5000, function() return vim.bo.filetype ~= "TelescopePrompt" end, 50)
    -- get.citation() may end with feedkeys("a"); flush it and return to normal.
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "x", false)
    vim.wait(200)
    return true
end

return M
