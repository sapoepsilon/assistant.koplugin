# AGENTS.md

Guidance for AI agents working in `assistant.koplugin` (KOReader AI assistant plugin). This file holds only the rules no check can catch; deep guidance lives in `docs/`. Read the relevant doc before editing:

| Before you touch… | Read |
|---|---|
| tests, stubs, headless behavior, test runner | `docs/TESTING.md` |
| modules, request flow, handlers, config | `docs/ARCHITECTURE.md` |
| provider/search registry, UI settings CRUD | `docs/REGISTRIES.md` |
| dialogs, widgets, layout | `docs/UI_DIALOGS.md` |
| translations, `l10n/*.po`, `l10n/helper/*.py`, gettext, msgids | `l10n/README.md` |

## Environment

- Debian/Ubuntu with KOReader from the official `.deb` (runtime at `/usr/lib/koreader/`). Target the latest stable only — the version pinned in `.github/workflows/test.yml`. If the local install differs, fix the environment; never adapt code to old or hypothetical upstream behavior, never add version fallbacks.
- Read `/usr/lib/koreader/` (`frontend/`, `plugins/`, `ffi/util`) for upstream APIs and reuse its helpers, dropping the replaced local helper. **Never modify anything there.**
- `configuration.lua` is gitignored and holds real secrets: **never read or modify it**. Update `configuration.sample.lua` instead.
- Exclude `l10n/` from code searches/reads (40+ languages, no code insight).

## Checks

- `./test/run.sh [module]` runs `test/check_invariants.sh` (rapidjson only, `ui_*` settings written only by `core/*_registry.lua`, every Lua file parses) and then the LuaJIT suite. CI (`.github/workflows/test.yml`) runs it on every PR plus `test/check_po_commits.sh`. Run `./test/run_diagnose.sh` after it. Detail: `docs/TESTING.md`.
- Never `luajit -bl` (the stripped build lacks `jit.*`).

## Principles

- Lean on what the project or upstream already has before writing your own or adding packages; check docs and type definitions before assuming a library lacks a capability.
- Study how KOReader's plugins and widgets solve the problem and adopt their patterns. Decide for the long term; no stopgaps.
- The plugin ships and updates atomically: refactor, rename or delete internal modules freely and update every call site in one go. No compatibility shims, fallbacks or migration layers for internal code.
- Comments state what the code does now, never its history (no "moved from", "formerly", "now allows", "instead of"); the commit message owns the why. `---` doc comments: the contract in 1-3 lines. Inline comments only where the code cannot speak for itself.
- Polish non-native English wording into idiomatic English without changing intent.

## Invariants (never break)

1. **Config**: read/write `CONFIGURATION` only via `assistant.config` getters/mutators; UI provider/search CRUD only via `Registry`/`SearchRegistry` (the `ui_*` write path is checked).
2. **JSON**: `rapidjson` only (checked). `null` is `rapidjson.null` — compare `== nil or == rapidjson.null`, fall back via `utils/base.json_default`.
3. **Nested reads**: `assistant.config:get*` or `koutil.tableGetValue(t, ...)` (also for API responses, incl. numeric keys), never `t and t.foo and t.foo.bar`. `koutil.tableMerge(t1, t2)` mutates `t1` and returns nil.
4. **gettext**: every user-facing string in `_()` (plurals `N_()`), contiguous inside `T(_("..."))`. Msgids are US-ASCII words plus the custom `<b>` tag only; build real markup and non-ASCII glyphs outside `_()` via `T()` placeholders or concatenation. ASCII is guarded by `test/test_gettext_ascii_msgids.lua`.
5. **No `_` as a discarded loop variable** — guarded by `test/test_gettext_loop_shadow.lua`.
6. **Dialogs**: cancel/close on the **left**, actions (Save/OK) on the **right**. Title Case labels; short words (`to`, `for`, `as`, `and`, `in`) lowercase. Reuse `ResultViewer` / `dialogs/dialog.lua` before hand-building (`docs/UI_DIALOGS.md`); KOReader widget internals only as a last resort.
7. **Notifications**: `Notification:notify(msg, Notification.SOURCE_ALWAYS_SHOW)` only for transient success; errors/failures/acks → `UIManager:show(InfoMessage:new{...})`.
8. **Credentials**: normalized only in `Registry.validate`/`SearchRegistry.validate` via `utils/doc.validate_credential_field` (`test/test_credential_validation.lua`), never per handler or at header build.
9. **Modules**: `require` the owning module directly (one hop); split by domain. `main.lua` keeps only KOReader entry points (init, addToMainMenu, onDispatcherRegisterActions, onClose, onFlushSettings, on* handlers, isConfigured) — no thin delegates. Where a top-level require would cycle (settings_menu<->provider_registry/search_registry/provider) or break headless loads (hooks/settings_menu), use a function-local require as existing code does.
10. **Style**: Lua 5.1 / LuaJIT 2.1, `string.buffer` in hot loops. 4 spaces (vendored `lib/` keeps upstream formatting); `snake_case` modules, `PascalCase` classes, `camelCase` methods, `UPPER_CASE` consts. Errors return `nil, err`. Formatting: `T = require("ffi/util").template`, bold via `utils/text.bold_format`, message metadata via `utils/base.set_attr`/`get_attr`.
11. **EmmyLua**: new functions with more than 3 params document every `@param`/`@return`, as in `utils/net.fetchJSON`.

## Git / Versioning

- Conventional Commits on `main`, one topic per commit; commit directly when asked. `fix:` defect, `refactor:` behavior-preserving, `add:` new capability or tooling, `feat:` user-visible feature, `test:` tests only, `docs:` docs or comment-only, `l10n:` generated translation updates.
- Subject: imperative, lowercase first word, no trailing period; two facets of one change join with `;`. Body wrapped at ~76 columns, **why** first, then what; bullets only for multi-topic `docs:`/`test:` commits. ASCII only.
- Amend small same-topic follow-ups into the unpushed tip; never rewrite a pushed commit.
- `_meta.lua` stays `X.Y-dev`. Release: tag `vX.Y`; `release.yml` packages from the tag (excluding `.releaseignore` paths, which the OTA updater also reads), then bump the repo to `X.(Y+1)-dev`.

## Translation

- Never run `make template/update/translate/ai-translate` (developer-run). `make check` only when asked. After changing many user-facing strings, run the read-only `make stats` and report the pending load (languages, remaining entries).
- **Never hand-edit a `.po` to fix a translation — empty the msgstr** and let the next `make` refill it (`translate_file()` only fills empty or fuzzy entries, so a hand patch counts as done forever). CI rejects `.po`/`.mo` changes outside `l10n: ` commits that touch only `l10n/`. Run `make check-langs` after changing msgids or language tables.
- Per-locale terminology belongs in `l10n/<lang>/ai_note.txt`, not in the helper scripts. An endonym alone does not anchor a language for a model (`Slovenčina` read as Slovene); `LANG_EN` supplies the English name.
