<div align="center">

# Nv4J

**A fast, lightweight Neovim setup for Java and Spring, with IntelliJ as the reference.**

![Neovim 0.12+](https://img.shields.io/badge/Neovim-0.12%2B-57A143?logo=neovim&logoColor=white)
![Built on LazyVim](https://img.shields.io/badge/built%20on-LazyVim-2f9fd0)
![Java 25](https://img.shields.io/badge/Java-8%20to%2025-ED8B00?logo=openjdk&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring%20Boot-supported-6DB33F?logo=springboot&logoColor=white)
![Maven](https://img.shields.io/badge/Maven-first%20class-C71A36?logo=apachemaven&logoColor=white)
![Gradle](https://img.shields.io/badge/Gradle-supported-02303A?logo=gradle&logoColor=white)
![Tests](https://img.shields.io/badge/checks-headless%20suite-brightgreen)

[Install](#install) · [Features](#features) · [Quick start](#quick-start) · [How it fits together](#how-it-fits-together) · [Documentation](#documentation) · [Tests](#tests)

</div>

---

Nv4J runs next to your normal Neovim (`NVIM_APPNAME=nv4j`), so your own `~/.config/nvim` is never touched. Every feature has a priority and a pass/fail check, and a headless test suite you can run yourself re-measures the numbers.

> [!NOTE]
> The author verified the features with the headless suite, and some by hand in a private tmux. Screens, colors and mouse behavior were not judged by eye for every feature. [docs/LIMITATIONS.md](docs/LIMITATIONS.md) and [docs/ROADMAP.md](docs/ROADMAP.md) say what is not verified or not built.

## Table of contents

- [Features](#features)
- [Install](#install)
- [Quick start](#quick-start)
- [Everyday keys](#everyday-keys)
- [How it fits together](#how-it-fits-together)
- [Project settings: `.nv4j`](#project-settings-nv4j)
- [Documentation](#documentation)
- [Tests](#tests)
- [Roll back](#roll-back)

## Features

| Area | What you get |
|------|--------------|
| **Completion** | Warm p95 about 40 to 50 ms, ranked like IntelliJ (locals first, most used members up), import added on accept |
| **Diagnostics and imports** | Errors and unused code while you type, organize imports, no wildcard imports |
| **Code actions** | Quick fixes, generate (getters, constructors, `toString`, `equals`/`hashCode`), extract variable, constant, method |
| **JDK handling** | Java 25 support, every installed JDK registered, the project JDK follows `.sdkmanrc` or the build file |
| **Spring Boot** | Spring language server: `application.properties`/`yml` completion and hover, `@Value`, `@Profile`, beans and request mappings; run and debug with profile and env |
| **Debugging** | Persistent breakpoints, conditions and log messages checked by the compiler, a breakpoints window, IntelliJ debugger keys, a debug UI with a key reminder |
| **Tests** | Run the test at the cursor, a class, the project or the failed ones; results in the editor; debug a test |
| **Refactors** | Rename class or package, move, inline, change signature, safe delete, new-file scaffolding |
| **Build tools** | Maven and Gradle (multi-project roots), a goals picker, one `.nv4j` file for project settings |
| **Search and replace** | IntelliJ-style replace panel in the buffer, project-wide replace with grug-far |

Measured numbers and the check behind each row: [docs/CAPABILITIES.md](docs/CAPABILITIES.md).

## Install

**Requirements**

| Needed | Why |
|--------|-----|
| Neovim 0.12 or newer | the config targets 0.12 |
| JDK 25 or newer | runs jdt.ls only; your projects can use any JDK |
| Maven, `git`, internet on first start | plugins and tools download once |
| ripgrep, tree-sitter CLI (optional) | usage ranking, parsers |

```sh
# from the repo root (the folder that holds nvim/, specs/, tests/)
ln -s "$PWD/nvim" ~/.config/nv4j
echo 'alias nv4j="NVIM_APPNAME=nv4j nvim"' >> ~/.zshrc   # then open a new shell
nv4j path/to/a/Maven/project/src/main/java/com/example/App.java
```

The first start is slow once (plugins and Mason tools download). Full details: [docs/INSTALL.md](docs/INSTALL.md).

## Quick start

1. Open a file inside a Maven or Gradle project: `nv4j src/main/java/.../App.java`.
2. Wait until the progress messages stop (jdt.ls is importing; about 15 s the first time, 6 s after).
3. Write code. Completion opens as you type, `<CR>` accepts and adds the import.
4. Fix errors with `<leader>ca`, tidy imports with `<leader>co`.
5. `<leader>rs` runs the Spring Boot app, `<leader>tr` runs the test at the cursor.

`<leader>` is Space. More recipes: [docs/GUIDE.md](docs/GUIDE.md).

## Everyday keys

| Key | Does |
|-----|------|
| `<leader>ca` / `<leader>co` | code actions / organize imports |
| `gd` / `gr` / `K` | definition / references / hover |
| `<leader>jn` | new class, record, Spring controller, test... |
| `<leader>jr` `jm` `ji` `js` `jd` | rename, move, inline, change signature, safe delete |
| `<leader>rs` / `<leader>rd` | run / debug the Spring Boot app |
| `<leader>tr` / `<leader>tt` / `<leader>tp` | test at the cursor / class / project |
| `<leader>db` / `<leader>dB` | breakpoint / conditional breakpoint |
| `<leader>dv` | breakpoints window |
| `<leader>sR` / `<leader>sr` | replace in the buffer / in many files |
| `<leader>rm` | Maven or Gradle goals picker |

Every key: [docs/KEYS.md](docs/KEYS.md).

## How it fits together

```mermaid
flowchart LR
    subgraph Neovim["Neovim (NVIM_APPNAME=nv4j)"]
        LV["LazyVim base<br/>blink.cmp, Telescope, neo-tree"]
        NV["nv4j/*.lua<br/>ranking, refactors, run, tests,<br/>debug extras, replace"]
    end
    NV --> JDT["jdt.ls<br/>(JDK 25+)"]
    NV --> SPR["Spring Boot<br/>language server"]
    NV --> DAP["nvim-dap +<br/>java-debug + java-test"]
    JDT --> PRJ[("Your project<br/>Maven / Gradle<br/>any JDK")]
    DAP --> PRJ
    SPR -. "classpath from" .-> JDT
    NV -. "reads" .-> CFG[".nv4j<br/>project settings"]
```

```mermaid
flowchart LR
    A["Open a Java file"] --> B["jdt.ls imports<br/>the project"]
    B --> C["Edit: completion,<br/>diagnostics, actions"]
    C --> D{"Run or test?"}
    D -->|"run"| E["&lt;leader&gt;rs / rd"]
    D -->|"test"| F["&lt;leader&gt;tr / tt / tp"]
    E --> G["Breakpoints,<br/>debug UI"]
    F --> G
```

## Project settings: `.nv4j`

One optional file in the project root holds the project's settings. An empty file is only a marker (one jdt.ls for a folder of loose `.java` files).

```json
{
  "java": 21,
  "null_analysis": "automatic",
  "format_profile": "intellij",
  "spring_boot": true,
  "run": { "profile": "dev", "env": { "SERVER_PORT": "0" }, "vm_args": ["-Xmx512m"] }
}
```

Every key: [docs/NV4J-FILE.md](docs/NV4J-FILE.md).

## Documentation

| Document | What is in it |
|----------|---------------|
| [docs/GUIDE.md](docs/GUIDE.md) | Short recipes: open a project, create a class, run tests, refactor, debug |
| [docs/KEYS.md](docs/KEYS.md) | Every key in one place |
| [docs/USAGE.md](docs/USAGE.md) | Workflow and per-feature notes (replace, Gradle, JDK switching, completion filters) |
| [docs/NV4J-FILE.md](docs/NV4J-FILE.md) | The `.nv4j` project file: every setting |
| [docs/CONFIGURATION.md](docs/CONFIGURATION.md) | `vim.g` options and the config map of the repo |
| [docs/CAPABILITIES.md](docs/CAPABILITIES.md) | What each feature gives, measured, with the check that proves it |
| [docs/ROADMAP.md](docs/ROADMAP.md), [docs/TODO.md](docs/TODO.md) | Priorities, what is not built, open items |
| [docs/LIMITATIONS.md](docs/LIMITATIONS.md) | Known limitations |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | Symptoms and fixes |
| [docs/TESTING.md](docs/TESTING.md) | Running the test suite, the checks, logs |
| [specs/](specs/) | Architecture, decisions and one spec per feature |

## Tests

```sh
tests/run.sh                         # every check, each in its own headless Neovim
NV4J_CHECKS='30 62_*' tests/run.sh   # only some checks
```

More options and the list of checks: [docs/TESTING.md](docs/TESTING.md).

## Roll back

Nothing of your old setup changed: use `nvim` instead of `nv4j`. To remove Nv4J, delete the `~/.config/nv4j` symlink, the alias, and `~/.local/share/nv4j`, `~/.local/state/nv4j`, `~/.cache/nv4j`.
