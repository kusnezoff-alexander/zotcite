# Fork notes

This is a fork of [jalvesaq/zotcite](https://github.com/jalvesaq/zotcite). It
tracks upstream `master` and carries a handful of changes on top, some of which
are meant to go back upstream.

This file is the map: what diverges, why, and how to get each piece upstream
without dragging the rest along.

## Branch layout

| Branch | Base | Purpose |
| --- | --- | --- |
| `master` | upstream `master` + everything below | What gets installed. Merge upstream into this. |
| `upstream-pr/author-search` | pristine upstream `master` | PR candidate: author search fix |
| `upstream-pr/stale-extmarks` | pristine upstream `master` | PR candidate: stale extmarks |
| `upstream-pr/insert-mode-virt-text` | `upstream-pr/stale-extmarks` | PR candidate: insert-mode virtual text |
| `upstream-pr/zseek-insert` | pristine upstream `master` | PR candidate: `:Zseek` inserts the key |
| `backup/pre-upstream-merge` | — | The fork as it stood before the first upstream merge |

Remotes:

```
origin    https://github.com/kusnezoff-alexander/zotcite.git
upstream  https://github.com/jalvesaq/zotcite.git
```

Each `upstream-pr/*` branch is a single self-contained commit written against
pristine upstream, so opening a PR is `git push origin <branch>` and nothing
else. They are *not* merged into `master` — `master` carries its own copy of
the same work (merged from the fork's history), so the two can drift. Before
sending a PR, re-check the branch against what `master` currently does.

## What diverges from upstream

### Ready to upstream

These are bug fixes with no fork-specific assumptions. Each has a branch and a
test that fails on pristine upstream.

- **Author-name search is dead** (`lua/zotcite/zotero.lua`, `get_match`).
  `entry.alastnm` is a comma-separated *string*, but `get_match` indexes it as
  a list of `{last, first}` pairs (`e.alastnm[1][1]`), which is always `nil`.
  Both author branches of the priority ladder are unreachable, so `:Zseek
  <lastname>` finds nothing. Verified: pristine upstream returns 0 hits for an
  author search that should match.
  → `upstream-pr/author-search`, covered by `tests/zotero_spec.lua`.

- **Stale citation extmarks** (`lua/zotcite/hl.lua`, `lua/zotcite/config.lua`).
  Marks were created without `invalidate`, and the virtual-text mark had no
  `end_col` to invalidate against, so deleting a citation line left its label
  rendered. Highlighting was also only refreshed on `InsertLeave`, so normal-mode
  edits never redrew. → `upstream-pr/stale-extmarks`, covered by
  `tests/hl_spec.lua`.

- **`:Zseek` text is treated as a Lua pattern** (`lua/zotcite/zotero.lua`,
  `get_match`). `find(ptrn)` without `plain`, so `-` is a lazy quantifier:
  `:Zseek High-Order` never matches "High-Order-Preserving ...", and `(` / `%`
  raise a pattern error. Fixed with plain `find`; covered by
  `tests/zotero_spec.lua`. No `upstream-pr/*` branch yet.

### Proposed to upstream (behaviour changes)

- **Insert-mode virtual text.** Neovim turns conceal off on the cursor line in
  insert mode, so while typing you see both the raw key and its label. Suppress
  the label on the line being edited. → `upstream-pr/insert-mode-virt-text`,
  covered by `tests/hl_spec.lua`.

- **`:Zseek` inserts the selected key.** Upstream's `:Zseek` only echoes the
  selection, so the only way to insert a citation is `<C-X><C-B>` from insert
  mode. Route `:Zseek` through `get.citation()` too; the pattern comes from the
  command argument and the user stays in normal mode afterwards.
  → `upstream-pr/zseek-insert`, covered by `tests/zseek_spec.lua`.

### Fork-only

Upstream deliberately moved the legacy citation-key format to its `pynvim`
branch, so this is unlikely to be wanted there. It exists here because existing
documents in this vault use it.

- **Legacy `@<zoterokey>#<visible>` citation keys.** `zotero.parse_key()`
  classifies a raw token as either an 8-char Zotero item key (optionally
  followed by a `#`/`-`/`+` suffix) or a `{title}{year}` template key, and
  `entry_by_token()` resolves either against the library. Both schemes can
  therefore coexist in one document. Because classification happens downstream,
  the citation-scanning patterns in `bib.lua`, `hl.lua` and `lsp.lua` are the
  generic ones for *both* key types, rather than upstream's 8-char-only pattern
  in zotero mode. **This is the thing to watch when merging upstream**: upstream
  keeps reintroducing `kt == "zotero" and "[0-9A-Z]x8" or "<generic>"`, and
  taking their side of that conflict silently breaks legacy and mixed-scheme
  documents.

- **`scripts/zotref.lua`.** Pandoc Lua filter that strips the visible suffix so
  citeproc resolves the key against the generated `.bib`. Replaces the removed
  Python `zotref.py`. Run it *before* `--citeproc`.

- **`tests/`** — see below. Upstream has no test suite; if a PR would benefit
  from one, port the relevant spec along with it.

## Merging upstream

```sh
scripts/fork-sync.sh          # fetch upstream, merge into master, run the tests
```

Or by hand:

```sh
git fetch upstream master
git checkout master
git merge upstream/master
./tests/run.sh
```

Conflicts land, predictably, in `bib.lua` / `hl.lua` / `lsp.lua` where upstream
narrows the citation pattern in zotero mode. Keep the generic pattern (see
"Fork-only" above) and take any *other* upstream improvement in the same hunk —
e.g. the non-greedy `\\%w*cit.-{` fix, which matters and is easy to lose.

## Tests

```sh
./tests/run.sh                # everything
./tests/run.sh zseek          # tests/zseek_spec.lua only
```

They run headless against a real Zotero database (`~/Zotero/zotero.sqlite` by
default, override with `ZOTCITE_TEST_SQLITE`) and need `sqlite3` plus
`telescope.nvim`. A spec that cannot run exits 2 and is reported as SKIP.

To confirm a fix is genuinely fixing something upstream gets wrong, run the
spec on both sides:

```sh
git stash && ./tests/run.sh hl; git stash pop
```
