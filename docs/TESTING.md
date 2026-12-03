# Testing Nv4J

```sh
tests/run.sh                          # every check, each in its own headless Neovim
NV4J_CHECKS=30 tests/run.sh           # only checks whose file name starts with 30
NV4J_CHECKS='3*' tests/run.sh         # a glob works too
NV4J_CHECKS='30_* 32_* 62_*' tests/run.sh  # several globs, run in the order given
XDG_CONFIG_HOME=/some/dir tests/run.sh   # /some/dir/nv4j -> <checkout>/nvim: tests THAT checkout (default ~/.config/nv4j, which may be another one; the log's `config:` line says which)
NV4J_CHECK_TIMEOUT=600 tests/run.sh      # seconds one check may run before it is killed and counts as FAIL (default 1200); NV4J_REAP_GRACE (30) = seconds leftover servers get to exit; NV4J_REAP=0 only lists them
NV4J_PATH_JDK=25 tests/run.sh         # friendly case: JDK 25 first on PATH (default is the hostile 21)
NV4J_FIXTURE_DIRTY=restore tests/run.sh  # restore a fixture an aborted run left changed (default: stop with the command)
NV4J_CHECKS='67*' tests/run.sh         # Gradle (P4): resolves tests/fixtures/gradle-boot first (offline, then online); prints SKIP when Gradle cannot
NV4J_67_CONTROL=markers NV4J_CHECKS='67*' tests/run.sh  # a negative control of 67 (names in the file header; the run must FAIL)
```

It needs `~/.config/nv4j` linked (above), a JDK 25 (to compile the fixture) and Maven. It installs jdt.ls and `vscode-spring-boot-tools` into Nv4J's own Mason directory if they are missing, prints only PASS/FAIL/SKIP lines plus one `DONE <check> <passed> <failed>` line per check, and writes the full output to `/tmp/nv4j/logs/test-<timestamp>.log`. Exit code is 0 only if everything passed. A check that stops before its `DONE` line (an error outside its guarded cases) counts as FAIL, with its last output lines shown, so missing cases never pass silently. Each run moves the previous `latency.jsonl` to `latency.prev.jsonl`, so the samples file holds one run.

The checks (each file lists its cases at the top):

| Check | Covers |
|-------|--------|
| `00_boot`, `01_jdtls_ready` | config loads as `nv4j`, paths (logs in `/tmp/nv4j`, jdt.ls workspace in `~/.cache/nv4j`), jdt.ls attaches and imports with zero errors |
| `10_completion_latency` | warm and cold latency against budgets |
| `11_completion_ranking` | where the expected item sits, noise and snippet rules |
| `12_usage_index` | the ripgrep counts, their failure handling, no count for a loose file outside a project |
| `20_java25` | JDK selection, Java 25 and Java 21 projects |
| `30_diagnostics` | diagnostics, build file errors, unused imports with errors |
| `31_imports` | auto-import, grouping, organize imports |
| `32_code_actions` | quick fixes, generate, extract, Lombok |
| `40_debug` | debug a main class and a JUnit test: breakpoints, project JDK, no orphan, classpath race |
| `41_run` | run Spring Boot: start, env, profile, port in use, stop (process tree), debug with profile and env, quit stops apps, detection (also multi-module), build-tool path and its cwd, keys (27 cases) |
| `50_spring_ls` | Spring Boot language server: attach, properties completion and hover, memory, gating, server JDK, off switch, Mason/plugin only for Boot, two-project jdt.ls routing, route-log lines, Mason `is_installing` guard (28 cases) |
| `51_spring_completion` | Spring completion in blink: properties, yml, `@Value`, `@Profile`, broken files, latency, `@` regression |
| `52_spring_nav` | Spring hover, `@Value` go to definition, beans and request mappings, `<leader>sp` picker |
| `60_tests_runner` | test runner: nearest/class/file/project/failed/last, counts with parameterized, nested, `@Disabled`, failure in quickfix and diagnostics, debug, non-compiling class, no JUnit, bounded time, keys, one session name per launch, timeout backstop (35 cases since 2026-11-05: JUnit 4, TestNG refusal and mixed/only projects, a real TestNG run through `<leader>tT`, multi-module Maven) |
| `64_project_marker` | `.nv4j` project marker: root order (unit), parent pom + modules vs child poms only, one jdt.ls and one workspace for 3 sibling folders under one `.nv4j`, its memory, the cap of one loose-folder jdt.ls with its once-only warning (`cap_unit`, `warn`, `warn_off`), the 2 GB memory warning (`memwatch_unit`, and `memwatch_live` with a real jdt.ls and a 50 MB threshold), the cap minors (`cap_canon`, `cap_release`, `cap_release_live`, `guard_reload`), the debug-only LSP stdout capture (`capture_off`, `capture_json`, `capture_tail`, `capture_exit`, `capture_scope`, `capture_live`) |
| `65_dotfiles_merge` | the dotfiles merge (D26) and the Mac/Linux modifier: `<C-/>` terminal and `<C-j>` window navigation, `<D-/>` comment, Nv4J keys kept (`<leader>co`, `<leader>cO`, `<leader>tp`), AI keys and lazy loading, one indent provider and the `<leader>uI` toggle, Markdown keys and extras, ported-not list, startup time (report-only), Claude panel restore |
| `67_gradle` | Gradle (P4 T1/T2, D28): `tests/fixtures/gradle-boot` (Spring Boot 3.5.13, Gradle 9.7.1 wrapper committed): jdt.ls import and root, Spring LS mapping/bean/property, `<leader>tr/tt/tp` counts and the shown failure, `<leader>rs` (java -cp), `<leader>rS` (`./gradlew bootRun`), `<leader>rd`; the JUnit launcher found in the Gradle cache layout and a plain Gradle project without the launcher dependency; a test JVM that dies is an error naming the cause, never `0 passed, 0 failed, 0 skipped` (stub twins). Skipped with a `SKIP` line when Gradle cannot resolve the fixture (needs the network once, ~100 MB in `~/.gradle`, D31) |
| `68_gradle_root` | Gradle root rule (P4 T3, G7+G2, D29): nearest build file wins (pom above a nearer build.gradle.kts), nearest `settings.gradle(.kts)` above a Gradle sub-project is the root (bounded by git root, `.nv4j`, $HOME; Maven untouched), loose-file cap ignores Gradle roots; live: two sub-projects of a throwaway multi-project build open exactly one jdt.ls (15 cases) |
| `69_gradle_jdk` | project JDK from Gradle files (P4 T4, D30), no Gradle process: toolchain `languageVersion`, `jvmToolchain(N)`, `sourceCompatibility`/`targetCompatibility` forms (Groovy and Kotlin), order, comments, strings, non-literals skipped, version catalog and `gradle.properties` lookups, convention plugins in `buildSrc`/`build-logic`, `.sdkmanrc` and pom first, `include`d sub-projects, `jdk.runtimes` default, live `<leader>rs` with a toolchain JDK (22 cases; controls `tests/lib/control_69.sh`, `tests/lib/control_gaps.sh`) |
| `71_gradle_broken` | Broken `build.gradle` (P4 T6, G6): a jdt.ls error on the project folder ("Could not compile build file") gives one "Build file" notification with the line, a save re-imports the project, Neovim stays idle; the test harness's ready wait is bounded on a failed import (stub twin); gated like `67` (7 cases) |
| `74_diag_guard` | opening a file with a stored diagnostic past its end (shortened on disk while closed) must not abort `BufReadPost` (`nv4j/diagfix.lua`, Neovim 0.12.4 `E5108 ... diagnostic.lua:1845 Index out of bounds`): real files and `:edit`; the unguarded Neovim handler throws (informational case), `vim.diagnostic.set` on an unloaded buffer and a stubbed `publishDiagnostics` for a closed file open cleanly with the autocmd chain intact, valid entries keep their underline, `lnum == line count` dropped and `line count - 1` kept, loaded buffer, reset and re-set before the load, `diagfix.fit` against buffer or file, tests.lua/unused_imports.lua/init.lua wiring, idempotent setup. No jdt.ls. Controls: `tests/lib/control_74.sh` (7 patches) |
| `73_logrotate` | log housekeeping at start (`nv4j/logrotate.lua`), in a temp dir: rotation over the cap to one `.1`, nothing under it, old `test-*.log`/`lsp-capture-*.bin` deleted and only those, fresh and symlinked/directory entries kept, missing or unreadable dir, the options, twice in a row, wired in `init.lua` (12 cases) |
| `121_replace` | replace panel (`nv4j/replace.lua`), headless, no LSP, real key presses into the panel: plain `/dev/` to `/qa/` without escaping (`/devops/` untouched), IntelliJ default (case ignored) and the option that flips it, counter, replace one then next, skip and back, replace all and one `u` restores the text, whole word, match case, regex `$1`, invalid regex shown not thrown, selection scope, all open buffers (on, off, replace in both, undo), empty Replace, `<Esc>` clears the highlights; the form: Tab / Space / Enter on the options, radio buttons, buttons (Next, Replace, Replace all), the click hit-test, form lines repaired when edited, no Ctrl keys needed; `<leader>sr` opens grug-far with Paths = the current file (spaces escaped, none for a non-file buffer); `<leader>sR` and the app key are Nv4J's after Telescope loads (22 cases). Driven by hand in a private tmux (form drawn, Tab to a checkbox, Space, Tab to Replace all, Enter, saved file right); not run: a real mouse click, kitty, Linux |
| `72_gradle_detect` | Gradle Boot and JUnit detection (P4 T7, G8/G9), no Gradle process: `apply plugin:`, catalog aliases of the Boot plugin or a Boot library, convention plugins in `buildSrc`/`build-logic`, `buildSrc` never the Boot module; root `subprojects {}`/`allprojects {}`/`project(":x") {}` blocks, class plugins registered in `buildSrc`/`build-logic`, the `.nv4j` `spring_boot` field; the JUnit flavour of a new test from the module's build file, the root's `subprojects {}` and the catalog (14 cases; controls `tests/lib/control_gaps.sh`) |
| `70_gradle_run` | `<leader>rS` on Gradle (P4 T5, D32), no Gradle process: `vm_args` and `.nv4j` run settings reach `bootRun` as `JAVA_TOOL_OPTIONS` (merged with an existing value, notified), a `gradlew` without the exec bit runs as `sh gradlew`, `gradle` only when executable else a warning naming the wrapper and SDKMAN's shell function, Maven unchanged (12 cases, 5 controls); gated like `67`. |
| `66_settings` | `.nv4j` run defaults: empty marker, JSON profile/env/vm_args, caller opts win, bad JSON warn, `:Nv4jMark` at cwd, `rs` uses the file, `rp`/opts do not write it (13 cases) |
| `61_scaffold` | scaffolding: 9 type kinds, package, dotted name, test class, prompts, default package, test dir, `:e` and neo-tree templates on disk, refusals (existing file, invalid name, outside a source root, test of a test), every created file compiles, keys (27 cases) |

Budgets: warm completion p95 at most 150 ms per case; first completion after ready at most 400 ms; expected item in the top 5 plus a relative rule per case; diagnostics at most 3 s from edit to screen; import accept at most 1.5 s (P3: item text in at most 100 ms after the accept, its import at most 1.5 s, `63_async_import`; nearest test result at most 10 s warm, `60_tests_runner`; new file on disk and opened at most 300 ms, no jdt.ls error within 3 s, `61_scaffold`); one code action round trip at most 1 s. P2: breakpoint hit at most 20 s from launch, no JVM 10 s after terminate, Spring LS initialized at most 10 s after jdt.ls is ready, `application.properties`/yml/`@Value` first completion at most 400 ms and warm p95 at most 150 ms, Spring hover and go to definition at most 500 ms, Spring LS memory at most 1 GB (hard limit 1.5 GB). D25: one jdt.ls per `.nv4j` project; its memory is measured and printed by `64_project_marker` `rss` (1257 to 1294 MB on the check's project), report-only: the proposed 2 GB is not applied as a budget. `NV4J_SPRING=0 tests/run.sh` starts every check with the Spring LS off (A/B timing). The fixture is `tests/fixtures/demo`, planted broken sources are in `tests/fixtures/planted/*.java.txt` and are loaded into a buffer in memory only, never written to disk.

### What is measured and what you must judge

Measured by the checks: everything in the Capabilities tables, as time from request or edit until the data is in Neovim (including blink.cmp's own sort and the diagnostic store).

Not measurable headless, so you decide by feel in a real session: menu drawing and colors, how typing feels at your real project's size, documentation popup timing and its `completionItem/resolve`, signature help, ghost text, inline diagnostic redraw, and the real keystroke to screen time. If something feels slow, use `:CompletionProfile on`, reproduce, and look at the file. The fixture is small; a project 10 times bigger can behave differently.

## Logs

Logs and test output are under `/tmp/nv4j/` (macOS clears `/tmp` on reboot and after a few days; none of it is needed after a run). The jdt.ls workspace and config copy are not temporary (losing them means a full re-import), so they live in Neovim's cache dir, `~/.cache/nv4j/` (`stdpath("cache")` for `NVIM_APPNAME=nv4j`):

| Path | Content |
|------|---------|
| `/tmp/nv4j/logs/test-<timestamp>.log` | full output of `tests/run.sh` |
| `/tmp/nv4j/logs/lsp-<project>-<pid>.log` | Neovim LSP client log, one file per Neovim session and project (named after the nearest build file, `.git` or `.nv4j` dir of the first file or the cwd; files older than `vim.g.nv4j_log_keep_days` are deleted at start). The test runner keeps the fixed `lsp.log`. |
| `/tmp/nv4j/logs/latency.jsonl` | timing samples of the last `tests/run.sh` (the run before: `latency.prev.jsonl`) |
| `~/.cache/nv4j/jdtls-data/<project>-<hash>/` | jdt.ls workspace (project index), kept across reboots; its own log is `.metadata/.log` inside |
| `~/.cache/nv4j/jdtls-config/<project>-<hash>/` | jdt.ls writable config copy, kept across reboots |

The checks' temporary Maven projects (`/tmp/nv4j/pomcase`, `lombokcase`, `proj21`) also get their own workspace there (`<name>-<hash>`); deleting one only costs its next import.

The test run keeps its blink.cmp state in `/tmp/nv4j/state` so your own accepted completions never change test results, and never receives yours.
