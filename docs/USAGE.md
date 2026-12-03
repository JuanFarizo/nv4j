# How to use Nv4J

Workflow, key tables and per-feature notes. Moved out of the README. All keys in one table: [KEYS.md](KEYS.md); short recipes: [GUIDE.md](GUIDE.md).

`<leader>` is Space. Every key below was read from the config and checked in a real jdt.ls session (`vim.fn.maparg` in a Java buffer). If a key does not do what is written here, that is a bug in this README.

## Daily Java and Spring workflow

1. Open a file inside the Maven project (`nv4j src/main/java/...`). Opening only a folder (`nv4j .`) reloads the last session for that folder. jdt.ls starts, you see progress in the corner, and it is ready when the progress toasts stop.
2. Write code. Completion opens as you type.
3. Accept with the keys below, the import is added for you.
4. Fix what is red or faded with `<leader>ca`, tidy with `<leader>co`.

**Completion** (blink.cmp, "enter" preset):

| Key | Does |
|-----|------|
| `<CR>` | accept the selected item (adds the import) |
| `<C-y>` | accept (select and accept) |
| `<C-n>` / `<C-p>`, `<Down>` / `<Up>` | next / previous item |
| `<C-e>` | close the menu |
| `<C-Space>` | open the menu, show or hide the docs |
| `<Tab>` / `<S-Tab>` | next / previous snippet field |

The menu also shows ghost text, a docs popup after 200 ms and signature help inside call arguments.

**Imports and code actions**

| Key | Does |
|-----|------|
| `<leader>ca` (normal and visual) | code actions: quick fixes, generate, extract |
| `<leader>co` | organize imports (also removes unused, also when the file has errors) |
| `<leader>cA` | source actions |
| `<leader>cxv` / `<leader>cxc` (normal or visual) | extract variable / constant |
| `<leader>cxm` (visual) | extract method |
| `<leader>cr`, `<F2>`, `<leader>rn` | rename symbol |
| `<leader>cf` | format |

Generate getters, constructors, `toString`, `equals`/`hashCode`: put the cursor on the class name or a field, press `<leader>ca`, pick the "Generate ..." entry. The field picker is a numbered prompt (type numbers, Enter), not a checkbox list.

**Diagnostics**

| Key | Does |
|-----|------|
| `]d` / `[d` or `<F8>` / `<S-F8>` | next / previous diagnostic (step over / out during a debug session, see IntelliJ debugger keys) |
| `]e` | next error |
| `<leader>cd` | line diagnostics popup |
| `<leader>xx` / `<leader>xX` | all diagnostics / this buffer (Trouble) |

**Navigation**

| Key | Does |
|-----|------|
| `gd`, `<F12>`, `<C-Down>` | go to definition |
| `gr`, `<C-Up>` | references (usages) |
| `gI` / `gy` | implementation / type definition |
| `K` | hover docs |
| `<leader>cS` / `<leader>cP` | subtype / supertype hierarchy (Telescope picker: name first, preview, `<CR>` jumps) |
| `<leader>ci` / `<leader>cO` | incoming / outgoing calls (same picker; `<CR>` jumps to the first call site / the callee) |
| `<leader>cgs` / `<leader>cgS` | go to super implementation / go to test subjects |
| `<C-m>` | methods of the current file (needs a terminal with the kitty keyboard protocol, else it acts as Enter) |
| `<leader>sp` | Spring symbols: beans and request mappings of the Spring Boot project (Telescope; `<leader>ss` stays LazyVim's symbols of the file; with the snacks picker extra `<leader>sp` would collide with its plugin-spec search) |
| `<C-p>` / `<C-o>` / `<C-f>` | find files / grep project / search in file |
| `<C-b>` / `<leader>e` / `<leader>ef` | file explorer / explorer at root / reveal current file |
| `<leader>cc` / `<leader>cC` | run / refresh code lens ("n references" above methods) |

**Run, debug, test** (debugging a main class is covered by `40_debug`, the Spring Boot keys by `41_run`, the test keys by `60_tests_runner`; the rest is not checked, see Not yet):

| Key | Does |
|-----|------|
| `<leader>rs` / `<leader>rd` / `<leader>rp` | run the Spring Boot app / debug it / pick a profile and run (terminal split: `<C-c>` stops, `q` stops and closes). `rs`/`rd` use `.nv4j` run defaults when set; `rp` is this run only |
| `:Nv4jMark` | write an empty `.nv4j` in the current working directory (does not overwrite) |
| `<leader>rS` | run the Spring Boot app through Maven/Gradle (`spring-boot:run` / `bootRun`) |
| `<leader>rx` | stop every Spring Boot run |
| `<leader>rj` | run a main class with plain `java` in a terminal (picks the class if several; uses the project's JDK from jdt.ls) |
| `<leader>tr` / `<leader>tt` / `<leader>tp` | run the nearest test / the class / every test of the project, results in the editor (`<leader>tp` replaces the old `mvn test` terminal; for `mvn test` open a terminal with `<leader>tn`) |
| `<leader>tf` / `<leader>tl` / `<leader>to` | run the failed tests again / the last run again / open the results (quickfix list) |
| `<leader>td` | debug the nearest test (breakpoints stop) |
| `<leader>tT` | pick a test of the file (nvim-jdtls's picker bound by Nv4J, its own result layer; also runs TestNG) |
| `<leader>db` / `<leader>dc` / `<leader>dO` / `<leader>di` / `<leader>dB` / `<leader>dt` / `<leader>du` | toggle breakpoint / run or continue / step over / step into / conditional breakpoint / terminate / debug UI |

**New files** (checked by `61_scaffold`):

| Key | Does |
|-----|------|
| `<leader>jn` | new class / interface / record / enum / annotation / Spring controller, service, repository, entity / package / test (kind, then name; `foo.Bar` creates the package) in the current directory (neo-tree node or current file) |
| `<leader>jt` | test class of the current class: open it, or create it in `src/test/java` |

**Refactors** (checked by `62_refactor`):

| Key | Does |
|-----|------|
| `<leader>jr` | rename the class under the cursor (or the file's class): file, references, imports; on the `package` line: rename the package |
| `<leader>jp` | rename the current file's package (folders in `src/main/java` and `src/test/java` moved) |
| `<leader>jm` | move the class under the cursor to another package of the main or test root (picked, or typed: the folder is created); conflicts asked first |
| `<leader>ju` | undo the last rename, package rename or move completely (files, folders, package lines, imports) |
| `<leader>ji` | inline the method call, local variable or constant under the cursor (on a declaration: every occurrence, declaration removed) |
| `<leader>js` | change the signature of the method under the cursor (declaration or call): typed as `public int total(Invoice invoice, int discount = 0)`, call sites pass the default |
| `<leader>jd` | safe delete the method, field, constant or type under the cursor: with usages nothing is deleted and they are listed in the quickfix; without, the declaration goes (the file, for the only type of its file) |
| neo-tree `r` on a `.java` file or package folder | same rename with the code updated (`m`, move, goes the same way, not checked) |

## Terminal, comments, AI agents, guides, Markdown (merged from the user's dotfiles, D26)

| Key | Does |
|-----|------|
| `<C-/>` (`<C-_>` in terminals that send that) | toggle the terminal (LazyVim core). `<C-t>` inside it opens a new terminal tab, `<D-]>` / `<D-[>` (`<A-]>` / `<A-[>` on Linux) go to the next / previous; `<C-j>` is window navigation again |
| `<D-/>` on a Mac, `<A-/>` on Linux (normal, visual, insert) | toggle comment (`gcc` / `gc` work too). `<C-/>` no longer comments |
| `<leader>a` group "AI agents" | `ac` Claude, `ak` Cursor, `aa` toggle the active one, `ap` pick, `ab` add buffer, `as` send selection (visual), `ar` / `aC` resume / continue, `am` model, `af` focus Claude, `ay` / `an` accept / deny the Claude diff. Nothing loads at startup. If the Claude panel was open when you left a folder, it reopens on the next `nvim` / `nvim .` there |
| `<leader>uI` | toggle indent guides (hlchunk; snacks indent and scope are disabled, one provider only) |
| `<leader>cp` / `<leader>um` (Markdown) | toggle the in-buffer rendering (render-markdown.nvim) |
| `ga` / `gA` | align text (mini.align) |

`<leader>co` (organize imports), `<leader>cO` (outgoing calls) and `<leader>tp` (project tests) stay Nv4J's. Checked by `65_dotfiles_merge`; the agents themselves (`claude`, `cursor-agent`) are not run by any check.

## Find and replace in the buffer (IntelliJ style)

`<leader>sR` (Cmd+R on a Mac, Alt+R on Linux) opens a floating panel, like IntelliJ's "Replace in file". It is a small form: a Find line, a Replace line, checkboxes for Match case, Whole word and Regex, a scope choice (This file, All open files, Selection) and the buttons Next, Replace and Replace all. `<Tab>` walks through them, `<Space>` or `<CR>` presses the focused one, a mouse click works too; there are no key combinations to learn (Ctrl shortcuts exist for the same actions, in `docs/KEYS.md`). All matches are highlighted and a counter shows `3/17`. Match case is off by default, like IntelliJ. The search is plain text by default, so a path such as `/dev/` needs no escaping (`/dev/` to `/qa/` in a JSON file: `<leader>sR`, type `/dev/`, `<Tab>`, type `/qa/`, then `<Tab>` to Replace all and `<CR>`). Replace all is one undo step per buffer and nothing is saved for you. It works on any buffer (JSON, YAML, XML, Java) and needs no language server; for a Java symbol use rename. `<leader>sR` was LazyVim's Telescope "Resume" (still `:Telescope resume`). Code `nvim/lua/nv4j/replace.lua`, spec `specs/features/replace.md`, check `121_replace`.

**Many files: `<leader>sr`** (LazyVim's grug-far, with an Nv4J default). It opens scoped to the file you are editing (the Paths field is prefilled with it), and a visual selection fills Search. Clear Paths for the whole project, type a folder, or `<buflist>` for the open files. Search is a ripgrep regex (plain text for a selection), Replace takes `$1` groups, matching is case sensitive until `-i` is added to Flags, and nothing is written until `\r`. Details in `docs/KEYS.md`; code `nvim/lua/nv4j/search.lua`, `nvim/lua/plugins/grug-far.lua`, check `121_replace` `grug_default_file`.

Limits: one line per field (no multi-line search), selection scope is by whole lines, `$1` groups use Vim's regex (`\v`), not Java's, preserve-case is not built, "All open files" only touches loaded, listed file buffers, and a click was checked only through its hit-test (tmux cannot click), not by hand.

## Gradle projects

Open any Java file of the project as for Maven. What happens (checks 67 to 72, `specs/006-p4-gradle.md`):

- **One jdt.ls per build.** The nearest build file is the project; a sub-project of a multi-project build goes to the folder of the nearest `settings.gradle(.kts)` above it, so opening `app` and then `lib` keeps one jdt.ls and `<leader>tp` runs every sub-project's tests (D29). A `.nv4j` or the git root stops that search.
- **Import** takes about twice Maven's time (17 s on a new workspace, 7 to 8 s warm, measured on the fixture). Gradle daemons outlive Neovim; Gradle stops idle ones by itself (`./gradlew --stop` stops them now).
- **Tests, run, debug, scaffold, refactors** work through jdt.ls exactly as for Maven (`<leader>tr/tt/tp`, `<leader>rs/rd/rp`). `<leader>rS` runs `./gradlew bootRun` in the Boot sub-project (a wrapper without the exec bit runs through `sh`; VM args reach the app as `JAVA_TOOL_OPTIONS`; without a wrapper Nv4J needs an executable `gradle` on Neovim's `PATH`, which SDKMAN's lazy shell function is not).
- **Project JDK** for `<leader>rs`/`rd`: `.sdkmanrc`, then the toolchain `languageVersion`, `jvmToolchain(N)` or `sourceCompatibility` of the build files (D30).
- **A build file that does not compile** (say an unclosed `dependencies {`): one red "Build file" notification names the file and the line; Java features of that project are off until you fix it. Save the fixed file from Neovim and the project is imported again (about 2 s).
- **Spring Boot is recognised** from the plugin, a starter, a version-catalog alias of either, a convention plugin in `buildSrc`/`build-logic` that applies the Boot plugin (a script plugin `<id>.gradle(.kts)`, or a class registered with `gradlePlugin { ... implementationClass }` whose source applies `org.springframework.boot`), or the root script's `subprojects {}` / `allprojects {}` / `project(":app") {}` block applying it (a block with an `if` or `name ==` is not read). A new test class gets JUnit 4 when the module's build file (or the root's `subprojects {}`, or a catalog alias) names only `junit:junit`.

- **The project JDK** (after `.sdkmanrc` and the pom) is read from the build file, from the convention plugins it applies (`buildSrc`/`build-logic`, two levels), and when the value is a simple lookup also from `gradle/libs.versions.toml` `[versions]` (`jvmToolchain(libs.versions.jdk.get().toInt())`, `JavaLanguageVersion.of(libs.versions.java.get())`) or `gradle.properties` (`javaVersion=21` read as `JavaVersion.toVersion(javaVersion)`, `findProperty("javaVersion")`, `providers.gradleProperty("javaVersion")`, `val javaVersion: String by project`; the sub-project's file first, then the root's). A value that is code (`?: 17`, arithmetic), a name the build also defines itself (`def javaVersion = 8`, `ext.javaVersion`), `-P` or environment overrides and `~/.gradle/gradle.properties` are not read: nothing is guessed, the next source or the default JDK applies (`69_gradle_jdk`).
- **When Boot is applied in a way text cannot show** (a plugin from a jar or a repository, e.g. `id 'com.acme.platform' version '1.0'`), put `{ "spring_boot": true }` in the `.nv4j` next to the root build file (or `{ "spring_boot": "app" }` for the module directory `app`, relative, no `..`): that directory counts as the Spring Boot project and module (Spring server, `<leader>rs`, `<leader>rS`). Restart Neovim after adding it.

Out of scope or not read: Gradle-only test settings (`test { systemProperty ... }`, filters: tests run through jdt.ls, D28), composite builds (`includeBuild` of application code), Boot 2.x on Gradle (unverified).

## Projects without a build file (`.nv4j`)

jdt.ls takes the project root from the nearest `pom.xml`/`build.gradle*` (or the repo root when that has one). A folder of plain `.java` files with no build file has no such marker, so every folder you open a file in becomes its own project and gets its own jdt.ls (about 1.3 GB each). Mark the project instead: put an empty file named `.nv4j` in its top folder.

```sh
touch ~/code/data-structures-and-algorithms/.nv4j
```

The nearest `.nv4j` above a file is its project root, before any build file (decision D25): every folder below it shares one jdt.ls and one workspace, and classes in one folder resolve classes in the sibling folders. Empty is enough as a marker. Optional JSON (decision D27) sets the run default:

```json
{ "run": { "profile": "dev", "env": { "SERVER_PORT": "0" }, "vm_args": ["-Xmx512m"] } }
```

`<leader>rs` / `<leader>rd` read those fields. `<leader>rp` still asks for this run only and does not write the file. Edit the file to change the default. Bad JSON: one warning, the file stays a marker. `{ "spring_boot": true }` (or a module directory) marks a Spring Boot project that detection cannot see (see Gradle projects). `:Nv4jMark` writes an empty `.nv4j` in the current working directory (does not overwrite). Restart Neovim after adding or removing the file as a root marker (a running jdt.ls keeps its root); a JSON edit is seen on the next `rs` without a restart. When a second jdt.ls starts for a loose folder while another loose folder already has one, Nv4J warns once with both folders and their common parent, the place for the `.nv4j` file (when that parent is your home folder, `/` or a short path like `/opt`, it says "the project folder that holds both" instead); the second jdt.ls still starts. A `.nv4j` in your home folder or above is honoured but warned about once, and it never turns on the usage-count scan there. A `.nv4j` next to a `pom.xml` keeps Maven, Spring Boot and run as usual (a parent pom plus modules is one project). A `.nv4j` with no build file next to it still unifies loose folders, but a Maven/Gradle module sitting under it keeps its own `pom.xml` (jdt.ls cannot import Maven from a root that has no pom). Loose files under that marker: no Spring Boot server and no `mvn` run, files are scaffolded in the default package, and usage counts include the whole folder. Checked by `64_project_marker` (one client and one workspace for 3 sibling folders, jdt.ls 1257 to 1294 MB over 5 runs, proposed budget 2 GB, not yet confirmed; the warning once).

## Switch JDK with `sdk use`

The JDK that jdt.ls runs on is chosen when it starts, from `$JAVA_HOME`. Set it before you start Neovim:

```sh
sdk use java 21.0.7-amzn     # sets JAVA_HOME in this shell (SDKMAN)
nv4j path/to/File.java       # jdt.ls now runs on JDK 25
```

Checked: with that command, `JAVA_HOME` was the 21 JDK and the config picked it as the server JVM. The JDK used to compile your project is separate and follows the build file (the fixture still got JavaSE-25 as its default with `JAVA_HOME` on 21). To change the project's JDK edit `<maven.compiler.release>` or `.sdkmanrc`. After changing either of these in a running session, quit and start Neovim again.

## Hide or show more types in completion

Some JDK packages are hidden from completion by default (`com.sun.*`, `sun.*`, `jdk.internal.*`, `com.apple.*`, AspectJ internals, `java.awt.List` and a few more; the list is `DEFAULT_FILTERED_TYPES` in `nvim/lua/nv4j/completion.lua`). To change it, set this before jdt.ls starts, for example in `nvim/lua/config/options.lua`:

```lua
vim.g.nv4j_filtered_types = {
  add = { "javax.swing.*" },        -- hide these too
  remove = { "java.awt.List" },     -- show these again
}
```

Checked: the resulting list has `javax.swing.*` added and `java.awt.List` removed. Restart Neovim after changing it.

## Completion profiler

`:CompletionProfile on` starts a profiler that you turn on only when something feels slow. It records, per keystroke, the time to the menu, jdt.ls round trips, whether the list was incomplete, and UI stalls, as JSON lines in `~/.local/state/nv4j/completion-profile.jsonl`. `:CompletionProfile off` stops it, `status` shows the file and its size, `clear` deletes it (after `off`). It is always off after a restart.
