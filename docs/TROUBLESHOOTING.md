# Troubleshooting

| Symptom | What to do |
|---------|-----------|
| jdt.ls does not start | `<leader>cl` (LSP info), then read `/tmp/nv4j/logs/lsp-<project>-<pid>.log` (`:LspLog`) and `~/.cache/nv4j/jdtls-data/<project>-<hash>/.metadata/.log`. Check `:Mason` that `jdtls` is installed. |
| Error "jdt.ls needs a JDK >= 25 to run" (or `jdt.ls exit 13: it needs JDK >= 25` after a start) | Install one: `sdk install java 25-amzn`, or set `JAVA_HOME` to a JDK 25+ before starting. Your project JDK can stay 21 or 23. The message lists the JDKs found and the folders searched. The message lists the folders searched. |
| Several `java` processes of jdt.ls, GBs of memory, or a warning "Not starting a second jdt.ls" / "Starting a second jdt.ls" | A project without a build file: each folder wants its own jdt.ls. By default (`vim.g.nv4j_loose_max = 1`) only the first loose folder gets one; the next opens as a plain buffer without LSP and the warning says so. Put an empty `.nv4j` in the project's top folder (How to use: Projects without a build file) and restart Neovim. |
| A warning "jdt.ls for ... uses N MB" | A jdt.ls reached 2 GB RSS (`vim.g.nv4j_jdtls_warn_mb`). There is no memory limit; it only warns, once per jdt.ls. Check for several jdt.ls (`ps`), put an empty `.nv4j` in the project's top folder, or restart it with `:LspRestart` / quit and reopen. |
| `/tmp/nv4j/logs` is big, or an old log is gone | At each start Nv4J renames `lsp.log`, `spring-route.log` and `spring-boot-ls.log` above `vim.g.nv4j_log_max_mb` (20 MB) to `<name>.1` (only one old copy is kept) and deletes `test-*.log` and `lsp-capture-*.bin` older than `vim.g.nv4j_log_keep_days` (14 days). A Neovim that was already running keeps writing to the renamed `.1` file until it quits. Look in `<name>.1` for what happened before the last rotation. |
| No ranking boost from project usage | `rg` is not on `PATH`. `brew install ripgrep`. Everything else still works. |
| Java files show strange old errors, or the project looks stuck | Quit Neovim, delete that project's workspace `~/.cache/nv4j/jdtls-data/<project>-<hash>` (or all of `~/.cache/nv4j/jdtls-data`), start again (the next start re-imports, about 15 s). |
| Red `pom.xml` notification | Read it, it is jdt.ls's reason (malformed XML, missing artifact). Fix the pom; it reloads on save with no prompt. |
| First start errors about tree-sitter parsers | Install the CLI: `brew install tree-sitter-cli`, then `:TSUpdate`. |
| `tests/run.sh`: "symlink missing" | Run the `ln -s` step from Install. |
| `tests/run.sh`: "the fixture has uncommitted changes" | An aborted run left edits in `tests/fixtures/demo`. Run the printed `git -C ... checkout ... && git -C ... clean ...` command (it touches only the fixture's `src` and `pom.xml`), or rerun with `NV4J_FIXTURE_DIRTY=restore` (does the same) or `NV4J_FIXTURE_DIRTY=allow` (keeps your fixture changes). |
| `tests/run.sh`: "JDK 25 not found" | `sdk install java 25-amzn`; the fixture needs a JDK 25 compiler. |
