# Install Nv4J

Moved out of the README (the short version is there).

## Requirements

- Neovim 0.12 or newer (`nvim --version`). Developed on 0.12.4.
- A JDK 25 or newer for jdt.ls (just for the server; install with `sdk install java 25-amzn`), via SDKMAN or installed on the system. Your projects can use any JDK from 8 up that is installed; `.sdkmanrc` and the pom decide.
- Maven (`mvn`) on `PATH`. Needed for the test fixture build; jdt.ls brings its own m2e for project imports.
- ripgrep (`rg`). Used for the project usage counts that improve ranking. Without it everything works, ranking just falls back to jdt.ls order.
- The tree-sitter CLI (`tree-sitter`). `brew install tree-sitter-cli`. If it is missing, LazyVim installs it through Mason on first start.
- `git` and internet on first start (plugins and tools are downloaded).

## Steps

```sh
# from the repo root (the folder that holds nvim/, specs/, tests/)
ln -s "$PWD/nvim" ~/.config/nv4j
echo 'alias nv4j="NVIM_APPNAME=nv4j nvim"' >> ~/.zshrc   # then open a new shell
nv4j path/to/a/Maven/project/src/main/java/com/example/App.java
```

Why a symlink: with `NVIM_APPNAME=nv4j` Neovim reads `~/.config/nv4j` instead of `~/.config/nvim`, and the symlink points that at `nvim/` in this repo. Edit the repo files and you edit the config.

## First start

Expect it to be slow once. Neovim downloads the plugins (lazy.nvim, pinned by `nvim/lazy-lock.json`) into `~/.local/share/nv4j`, and Mason installs `jdtls`, `java-debug-adapter`, `java-test`, `lemminx`, `lua-language-server`, `stylua`, `shfmt` and the tree-sitter CLI if needed. `vscode-spring-boot-tools` (the Spring Boot language server, about 90 MB; its Neovim client `JavaHello/spring-boot.nvim` is pinned at commit `9880be4` in `nvim/lua/plugins/spring.lua` and `nvim/lazy-lock.json`) is installed only when the folder you opened is a Spring Boot project, or the first time you open a Boot file. Since the dotfiles merge (D26) it also installs `prettier`, `markdownlint-cli2`, `markdown-toc` (these need Node/npm on the PATH) and the `marksman` server, for the Markdown and Prettier extras; there is no switch to skip them (unlike `vim.g.nv4j_spring`): remove `lazyvim.plugins.extras.formatting.prettier` and `lang.markdown` from `nvim/lazyvim.json` to avoid them. Wait until the Mason window says it is done, then restart. One more tool is not from Mason: the CFR decompiler jar (backup when jdt.ls's bundled Fernflower fails on a library class, 2 MB, MIT, pinned `org.benf:cfr:0.152` from Maven Central, SHA-256 checked) is downloaded to `~/.local/share/nv4j/nv4j/tools/` the first time it is needed, or now with `:Nv4JInstallCfr`; offline it warns once and library classes still open with Fernflower. `:Nv4JHealth` (`:checkhealth nv4j`) shows what is missing. Mason's registry pins the Spring Boot LS to 2.2.0 (and `U` in the Mason window would move any newer one back to it): `:Nv4JSpringUpdate [latest|prerelease|<version>] [--check] [--verify]` installs a newer one from OpenVSX instead, in the background, only when you run it (the pre-release has the Gradle AOT lens); see `docs/KEYS.md`. Opening the first Java file imports the project: about 15 s for a Spring project the first time, about 6 s after. State, cache and data live in `~/.local/share/nv4j`, `~/.local/state/nv4j` and `~/.cache/nv4j`, separate from your normal Neovim.

## Roll back

Nothing of your old setup changed. Just use `nvim` instead of `nv4j`. To remove Nv4J completely: delete the `~/.config/nv4j` symlink, the `alias` line, and `~/.local/share/nv4j`, `~/.local/state/nv4j`, `~/.cache/nv4j`.
