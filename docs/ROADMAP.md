# Nv4J roadmap

Priorities and what is not built yet. Moved out of the README. Open items by date: [TODO.md](TODO.md). Measured features: [CAPABILITIES.md](CAPABILITIES.md).

Status: P1 to P3 are built and passing. P1: completion, diagnostics, imports, code actions, JDK handling. P2: debug a main class or a JUnit test (`40_debug`), run Spring Boot with profile and env (`41_run`), the Spring Boot language server (`50_spring_ls`, `51_spring_completion`, `52_spring_nav`). P3: asynchronous import (`63_async_import`), the test runner (`60_tests_runner`), scaffolding (`61_scaffold`) and the refactors (`62_refactor`). P4 (Gradle, replace panel, debug extras, `.nv4j` settings) is mostly built; P5 is planned.

## Priorities

| Priority | Scope | Status |
|----------|-------|--------|
| P1 | Completion speed and ranking, diagnostics, imports, code actions, Java 25 and JDK handling | Done ([CAPABILITIES.md](CAPABILITIES.md)) |
| P2 | Spring awareness (annotations, attributes, `application.properties`/`yml`), run and debug Spring Boot | Done (Capabilities: Debug, Run Spring Boot, Spring Boot language server, Spring completion and navigation); leftovers in Not yet |
| P3 | Tests runner polish, scaffolding (package/class creation), refactors beyond what jdt.ls already offers | Done: async import, test runner, scaffolding, all refactors (rename class/package, move class, inline, change signature, safe delete) and the `.nv4j` project marker (Capabilities: Tests, Scaffolding, Refactors); final runs and whole-branch review recorded in `specs/005` |
| P4 | Gradle, Spring navigation, JPA checks | Spring navigation (beans, request mappings, `@Value` definition) done early with P2 Task 4; Gradle and JPA checks not yet |
| P5 | Everything else | Not yet |

Maven is first class. Gradle is second, but the daily workflow is the same (P4, D28): a Gradle Spring Boot fixture (`tests/fixtures/gradle-boot`) is imported, run, debugged and tested by `67_gradle`, and checks 68 to 72 cover the multi-project root, the project JDK, `bootRun`, a broken build file and Boot/JUnit detection (How to use: Gradle projects; plan and gaps in `specs/006-p4-gradle.md`). Source of truth for decisions and numbers: `specs/001-architecture.md`, `specs/002-p1-completion.md`, `specs/features/*.md`.

## Not yet

Be aware before you rely on Nv4J for a full workday:

- **P2 leftovers: Spring awareness.** Properties/yml completion and hover, `@Value`/`@Profile` completion, `@Value` go to definition, beans and request mappings are checked (Capabilities). Not checked yet: annotation attribute checks beyond jdt.ls (`@Table(`/`@Column(` lists come from jdt.ls only), the Spring server's own diagnostics (unknown keys, bad values), `:SpringBoot` (the plugin's command; `<leader>sp` is the checked path).
- **P2 leftovers: run.** Spring Boot run and debug are checked (Capabilities). The build-tool fallback (`spring-boot:run`, `bootRun`, used only without jdt.ls) is checked as a command, not run (Maven could not reach its plugin offline here). Saved run defaults (profile, env, VM args) live in `.nv4j` (Capabilities: Run Spring Boot; `66_settings`). `<leader>rp` still asks for this run only. `<leader>rj` (plain main class) is checked by hand only.
- **P3: tests runner leftovers.** The runner is checked (Capabilities: Tests). Not done: TestNG (`<leader>tT`, nvim-jdtls's picker, still runs it), no tree view of every test (`<leader>to` is the quickfix list).
- **P3: scaffolding leftovers.** Scaffolding is checked (Capabilities: Scaffolding). Not checked: driving neo-tree's UI (its `file_added` handler is), insert mode after the keys (needs a UI), creating a file in a Gradle project end to end (its JUnit flavour is checked by `72_gradle_detect`). No Exception kind or user templates.
- **P3: refactors beyond what jdt.ls already offers.** Rename class, rename package, move class, inline and change signature are built and checked (Capabilities: Refactors); extract works through jdt.ls. Safe delete is built too (own code: jdt.ls has none). Safe delete leftovers: constructors, enum constants, record components, locals and parameters are refused, not deleted; a deleted file has no `u` (it is in the trash: `:Nv4jRestoreDeleted`). Change signature leftovers: `throws` and the delegate option are not exposed; a method with implementations/overrides takes 2.6 to 4 s, so it has a separate 5 s ceiling (`change_signature_interface_ceiling`; a ruling you can overturn). Inline leftovers: "inline this occurrence" of a local variable and "inline all but keep the declaration" are not offered by jdt.ls. Move leftovers: several classes at once, a nested class, a whole package into another, another module: not supported. Rename leftovers: the prompt path, neo-tree moves to another package, Gradle and files outside the project are not checked (`specs/features/refactors.md` open items).
- **P3: carried follow-ups.** Saved run defaults shipped (D27, Capabilities: Run Spring Boot). (Asynchronous import apply and project ranking above frecency shipped with P3 Task 1: Capabilities, Imports and Completion.)
- **P4: Gradle** (T1 to T7 and the G3/G8 rest done: How to use, Gradle projects; open: Gradle-only test settings (D28), Boot from a plugin in a jar or repository only through the `.nv4j` `spring_boot` field; `specs/006-p4-gradle.md`), JPA checks. Spring beans/request mappings navigation, planned for P4, already shipped with P2 (`<leader>sp`, Capabilities).
- **P5:** everything else.
