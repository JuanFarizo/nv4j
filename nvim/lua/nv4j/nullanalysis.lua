-- jdt.ls null analysis (IntelliJ shows "may produce NullPointerException" from @Nullable / @NonNull). `automatic` turns it on
-- only for projects that have such an annotation on the classpath, so projects without them see no new warnings.
-- Opt out per project: `"null_analysis": "disabled"` in .nv4j (or "interactive"); global fallback vim.g.nv4j_null_analysis.
local M = {}
M.NONNULL = { "org.springframework.lang.NonNull", "jakarta.annotation.Nonnull", "javax.annotation.Nonnull", "org.jspecify.annotations.NonNull", "lombok.NonNull", "org.eclipse.jdt.annotation.NonNull" }
M.NULLABLE = { "org.springframework.lang.Nullable", "jakarta.annotation.Nullable", "javax.annotation.Nullable", "org.jspecify.annotations.Nullable", "org.eclipse.jdt.annotation.Nullable" }
M.NONNULL_BY_DEFAULT = { "org.springframework.lang.NonNullApi", "org.springframework.lang.NonNullFields", "org.jspecify.annotations.NullMarked", "org.eclipse.jdt.annotation.NonNullByDefault" }
--- `root`: the project; its `.nv4j` key `null_analysis` ("automatic" | "interactive" | "disabled") wins over vim.g.nv4j_null_analysis.
function M.settings(root)
  local p = root and require("nv4j.settings").load(root).null_analysis
  if p ~= "automatic" and p ~= "interactive" and p ~= "disabled" then p = nil end
  return { mode = p or vim.g.nv4j_null_analysis or "automatic", nonnull = M.NONNULL, nullable = M.NULLABLE, nonnullbydefault = M.NONNULL_BY_DEFAULT }
end
return M
