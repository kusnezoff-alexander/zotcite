-- Library-level checks: key parsing, reference lookup, .bib generation.
-- Run via tests/run.sh (or nvim --headless -u tests/init.lua -l this file).
local h = require("helpers")
local bufname = h.setup("zotero")
local zotero = require("zotcite.zotero")

local s = h.sample(bufname, true)
if not s then h.skip("no reference with an author in the library") end
io.write(
    ("sample: alastnm=%q year=%s zotkey=%s citekey=%s\n"):format(
        s.alastnm,
        tostring(s.year),
        s.zotkey,
        tostring(s.citekey)
    )
)

h.group("get_match")
-- alastnm is a comma-separated string; indexing it as a list of {last, first}
-- pairs silently disables author search (upstream regression).
h.check("alastnm is a string", type(s.alastnm) == "string", type(s.alastnm))
local author_prefix = s.alastnm:sub(1, 4):lower()
local by_author = zotero.get_match(author_prefix, bufname)
local author_hit = false
for _, e in pairs(by_author) do
    if e.zotkey == s.zotkey then author_hit = true end
end
h.check("matches by author-name prefix '" .. author_prefix .. "'", author_hit, #by_author)
h.check(
    "matches by citekey prefix '" .. s.citekey:sub(1, 5):lower() .. "'",
    #zotero.get_match(s.citekey:sub(1, 5):lower(), bufname) > 0
)

-- The search text is literal. As a Lua pattern, "High-Order" never matched the
-- title "High-Order-Preserving ..." (`h-` is a lazy quantifier), and "(" raised
-- "unfinished capture", so any hyphenated or punctuated title was unfindable.
local hyph
for _, e in pairs(zotero.get_match("", bufname)) do
    local w = e.title and e.title:match("%S*%a%-%a%S*")
    if w then
        hyph = { e = e, w = w }
        break
    end
end
if hyph then
    local hits = zotero.get_match(hyph.w:lower(), bufname)
    local found = false
    for _, e in pairs(hits) do
        if e.zotkey == hyph.e.zotkey then found = true end
    end
    h.check("matches a hyphenated title word '" .. hyph.w .. "'", found, #hits)
end
h.check("a lone '(' is a literal, not a pattern error", (pcall(zotero.get_match, "(", bufname)))
h.check("'%' is a literal, not a pattern escape", (pcall(zotero.get_match, "%", bufname)))

h.group("parse_key (zotero key_type)")
local k1, sc1 = zotero.parse_key(s.zotkey .. "#" .. s.citekey)
h.check("legacy '<zotkey>#<suffix>' -> zotero scheme", k1 == s.zotkey and sc1 == "zotero", {
    k1,
    sc1,
})
local k2, sc2 = zotero.parse_key(s.zotkey)
h.check("bare item key -> zotero scheme", k2 == s.zotkey and sc2 == "zotero", { k2, sc2 })
local k3, sc3 = zotero.parse_key(s.citekey)
h.check("template citekey -> template scheme", k3 == s.citekey and sc3 == "template", {
    k3,
    sc3,
})

h.group("citation key formatting")
h.check(
    "zotero mode inserts '<zotkey>#<citekey>'",
    zotero.format_citation_key(s.zotkey, s.citekey, "zotero") == s.zotkey .. "#" .. s.citekey
)
h.check(
    "template mode inserts the citekey",
    zotero.format_citation_key(s.zotkey, s.citekey, "template") == s.citekey
)

h.group("reference resolution")
h.check("get_ref_data(<zotkey>)", zotero.get_ref_data(s.zotkey) ~= nil)
h.check("get_ref_data(<zotkey>#<citekey>)", zotero.get_ref_data(s.zotkey .. "#" .. s.citekey) ~= nil)
h.check("get_ref_data(<template citekey>)", zotero.get_ref_data(s.citekey) ~= nil)
local ac = zotero.get_all_citations()
h.check("get_all_citations indexes the zotkey", ac[s.zotkey] ~= nil)
h.check("get_all_citations indexes the template citekey", ac[s.citekey] ~= nil)

h.group(".bib generation")
local bibf = vim.fn.tempname() .. ".bib"
zotero.update_bib({ s.zotkey, s.zotkey .. "#" .. s.citekey, s.citekey }, bibf, "zotero", false)
local bibtxt = table.concat(vim.fn.readfile(bibf), "\n")
h.check(
    "legacy and bare keys share one entry keyed by the item key",
    bibtxt:find("{" .. s.zotkey .. ",", 1, true) ~= nil
)
h.check(
    "template keys get an entry keyed by the citekey",
    bibtxt:find("{" .. s.citekey .. ",", 1, true) ~= nil
)
h.check("internal zotkey/citekey fields are not emitted", not bibtxt:find("\n  zotkey = "))

h.finish()
