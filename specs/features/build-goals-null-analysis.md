# Maven/Gradle picker and null analysis (2026-12-03)

## Maven / Gradle picker (`<leader>rm`, `nv4j/buildgoals.lua`, check 124)
Finds the nearest `pom.xml` / `build.gradle(.kts)` above the current file (pom wins when both exist), offers a fixed list of goals or tasks plus "custom...", and runs it in the run split (`nv4j.run.start_terminal`). Uses `mvnw` / `gradlew` searched upward (multi-module), else `mvn` / `gradle`. The module is required only when the key is pressed: no startup cost, no background work, no pom watcher (jdt.ls already reloads on pom changes).
Not verified: a real build from the picker; a goal with an argument containing spaces (use the custom entry, which splits on spaces).

## Null analysis (`nv4j/nullanalysis.lua`, checks 123)
jdt.ls `java.compile.nullAnalysis`: mode `automatic` (on only where a listed annotation is on the classpath), Spring / Jakarta / JSpecify / Lombok / Eclipse annotations. Mode per project: `.nv4j` key `null_analysis`; fallback `vim.g.nv4j_null_analysis`; default `automatic`. A bad value in `.nv4j` is ignored.
Not verified: a real "may be null" warning in a project.

## Project settings in `.nv4j`
See docs/NV4J-FILE.md (also new: `java` JDK major pin, `maven_download_sources`; check 125).
