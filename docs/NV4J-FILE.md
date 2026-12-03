# The `.nv4j` project file

An empty `.nv4j` at a project folder marks the root (one jdt.ls for the whole folder). Optional JSON inside it holds this project's settings. Bad JSON: one warning, the file still marks the root. Each key falls back to the global default when absent.

```json
{
  "format_profile": "google",
  "null_analysis": "automatic",
  "java": 21,
  "spring_boot": true,
  "maven_download_sources": false,
  "run": { "profile": "dev", "env": { "FOO": "bar" }, "vm_args": ["-Xmx512m"] }
}
```

| Key | Values | Without it |
|-----|--------|-----------|
| `format_profile` | `intellij`, `eclipse`, `google`, or an Eclipse XML path (`:Nv4JFormatter --project` writes it) | the saved choice, `vim.g.nv4j_format_profile`, then `intellij` |
| `null_analysis` | `automatic` (only where @Nullable/@NonNull are on the classpath), `interactive`, `disabled` | `vim.g.nv4j_null_analysis`, then `automatic` |
| `java` | JDK major to run and compile with (8, 11, 17, 21, 25...); must be installed (SDKMAN or system) | `.sdkmanrc`, then pom / Gradle versions, then `JAVA_HOME`, then the newest |
| `spring_boot` | `true` or a module folder | detection from the build files |
| `maven_download_sources` | `true` fetches sources jars at import (slow import) | off; sources download lazily on navigation |
| `run` | profile, env, vm_args, args for `<leader>rs` / `<leader>rd` | asks |

SDKMAN: JDKs are found in `$SDKMAN_CANDIDATES_DIR`, `$SDKMAN_DIR/candidates` or `~/.sdkman/candidates` (never by running `java`, which is a shell function there). A `.sdkmanrc` with `java=21.0.2-tem` is read for the version; `"java": 21` in `.nv4j` wins over it.

Machine-wide switches (`vim.g.nv4j_*`, set in `lua/config/options.lua`) stay global: key modifier, log retention, warmup, Spring LS version, timeouts.
