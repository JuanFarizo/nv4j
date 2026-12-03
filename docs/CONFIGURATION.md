# Nv4J configuration

## Options (`vim.g`, set in `nvim/lua/config/options.lua`)

| Option | Default | Effect |
|--------|---------|--------|
| `vim.g.nv4j_spring` | on (unset) | `false` at startup: spring-boot.nvim is not loaded, no Spring Boot LS, Mason does not install `vscode-spring-boot-tools`. A Boot project otherwise installs the package (cwd, or the first Boot file). Set later in a session it only stops new buffers from attaching. Checked: `50_spring_ls` `disabled`, `off_at_start`, `want_install`, `should_load` |
| `vim.g.nv4j_run_tool` | unset (`java -cp` with jdt.ls's classpath) | `"maven"` (Maven first) or `"gradle"` (Gradle first): `<leader>rs`/`<leader>rp` run through `spring-boot:run`/`bootRun`; debug always goes through jdt.ls. Checked: `41_run` `force_tool` |
| `vim.g.nv4j_replace_match_case` | `false` (unset) | `true`: the replace panel (`<leader>sR`) starts with "match case" on. Off is IntelliJ's default (case is ignored until you press `<C-l>`). Checked: `121_replace` `default_ignore_case` |
| `vim.g.nv4j_loose_max` | `1` | How many jdt.ls for loose-file folders (no build file, no `.nv4j`) may run at once. Over it, a file in another loose folder opens without LSP and one warning ("Not starting a second jdt.ls") names the folder to put an empty `.nv4j` in; `0` = no cap, only the old warning. `.nv4j` and build roots are never capped. Checked: `64_project_marker` `cap_unit`, `warn`, `warn_off` |
| `vim.g.nv4j_jdtls_warn_mb` | `2048` | A jdt.ls process that reaches this RSS (MB) gets one warning per session (title Nv4J, names the project root). Nothing is limited, blocked or restarted; `0` = no warning. Checked: `64_project_marker` `memwatch_unit` |
| `vim.g.nv4j_memwatch_ms` | `60000` | How often (ms) jdt.ls memory is sampled, one async `ps` per jdt.ls; the timer starts at the first jdt.ls attach and stops when none runs |
| `vim.g.nv4j_lsp_capture` (or env `NV4J_LSP_CAPTURE=1`) | off | Debug only, for the rare `INVALID_SERVER_JSON` error. On (set before the first Java file): the last 128 KB of raw stdout of jdt.ls and of the Spring Boot LS is kept per client, and written to `/tmp/nv4j/logs/lsp-capture-<client>-<time>.bin` (with one warning naming the path) when Neovim reports `INVALID_SERVER_JSON` and when the server exits with a non-zero code or a signal (`-exit`). Off: nothing is wrapped, no cost. Checked: `64_project_marker` `capture_off`, `capture_json`, `capture_tail`, `capture_exit`, `capture_scope`, `capture_live` |
| `vim.g.nv4j_log_max_mb` | `20` | At Neovim start (never during a session) `lsp.log`, `spring-route.log` and `spring-boot-ls.log` in `/tmp/nv4j/logs` above this size (MB) are renamed to `<name>.1` (one old copy, replaced each time) and start fresh; `0` = never rotate. `nvim/lua/nv4j/logrotate.lua`, check `73_logrotate` |
| `vim.g.nv4j_log_keep_days` | `14` | At Neovim start `test-*.log` and `lsp-capture-*.bin` in `/tmp/nv4j/logs` older than this many days are deleted (nothing else, nothing outside that folder); `0` = keep for ever |
| `vim.g.nv4j_format_profile` | `"intellij"` | Java formatter profile for `<leader>cf`: `"intellij"` (approximation of IntelliJ defaults), `"eclipse"` (jdt.ls built-in), `"google"` (downloaded once) or a path to an Eclipse formatter XML. `:Nv4JFormatter <profile>` switches and saves a global choice that wins over this option; `:Nv4JFormatter <profile> --project` writes `"format_profile"` into the project's `.nv4j`, which wins over both. See `specs/features/formatter.md`, check `97_formatter` |
| `vim.g.nv4j_maven_download_sources` | off (unset) | `true`: `java.maven.downloadSources=true` is sent to jdt.ls, which makes m2e download the `-sources.jar` of EVERY dependency at import (network during import, on every pom change). Off, jdt.ls still fetches a missing sources jar lazily when you navigate into a class (Maven projects; `java.eclipse.downloadSources=true` does the same for Eclipse projects) and shows its bundled Fernflower decompiler meanwhile; CFR is the backup when Fernflower fails. See `specs/features/library-navigation.md`, check `95_library_nav` |
| `vim.g.nv4j_filtered_types` | `DEFAULT_FILTERED_TYPES` in `nvim/lua/nv4j/completion.lua` | `{ add = {...}, remove = {...} }` types hidden from completion, see the section above |


## Configuration map

```
nvim/
  init.lua                 sets up the nv4j paths (/tmp/nv4j, ~/.cache/nv4j), rotates the logs (nv4j/logrotate.lua), guards the underline diagnostic handler (nv4j/diagfix.lua) and sets the LSP log, then lazy.nvim
  lazyvim.json             LazyVim extras: telescope, neo-tree, blink, mini-surround, dap.core, formatting.prettier, lang.markdown, lang.java
  lazy-lock.json           pinned plugin versions
  lua/config/              options.lua, keymaps.lua, autocmds.lua, lazy.lua
  lua/plugins/
    java.lua               jdt.ls settings, JDK runtimes, import order, code generation, hooks
    blink.lua              completion UI and the Java ranking hooks
    diagnostics.lua        inline diagnostics (tiny-inline-diagnostic)
    lsp.lua, xml.lua       code lens on, inlay hints off, lemminx
    spring.lua             spring-boot.nvim (pinned) + Mason vscode-spring-boot-tools
    neo-tree, telescope, gitsigns, noice, which_key, theme, treesitter, expand-region
    ai, claudecode, sidekick, hlchunk, markdown, mini-align, ts-autotag   from the user's dotfiles (D26)
  lua/nv4j/                Nv4J's own small Lua modules
    jdk.lua                JDK discovery and runtimes
    completion.lua         Java ranking, filtered types, snippet rules
    usage.lua              project usage counts (ripgrep)
    warmup.lua             warm-up completion when jdt.ls is ready
    unused_imports.lua     unused-import warnings while the file has errors
    buildfile.lua          notifications for broken pom.xml / build.gradle (also a Gradle build that cannot be imported; re-import on save)
    codegen.lua            field pickers preselect all fields
    debug.lua              debug fixes: serialized first launching calls, build before launch, no orphan
    run.lua                run/debug Spring Boot (<leader>rs/rd/rp), terminal split, process tree stop
    settings.lua           `.nv4j` JSON (run.profile / env / vm_args) and :Nv4jMark
    spring.lua             Spring Boot LS: Boot-only gating, JDK, jars, jdt.ls bundles (vim.g.nv4j_spring)
    root.lua               project root shared by jdt.ls and the Spring Boot LS
    paths.lua              log dirs (/tmp/nv4j) and jdt.ls workspace dirs (~/.cache/nv4j)
    tests.lua              test runner (<leader>tr/tt/tp/tf/tl/td/to)
    scaffold.lua           new class/package/test (<leader>jn/jt), the :e and neo-tree templates
    refactor.lua           rename class/package, move class, inline, change signature, safe delete (<leader>jr/jp/jm/ji/js/jd), neo-tree renames through jdt.ls
  lua/util/                profile.lua (:CompletionProfile), ai.lua (<leader>a agents: Claude, Cursor; Claude panel per folder)
specs/                     001 architecture, 002 P1 numbers and trial log, features/*.md
tests/                     run.sh, checks/, fixtures/, lib/
```
