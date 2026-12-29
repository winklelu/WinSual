# _post-render.R
# 每次 quarto render 後自動執行
# 從根目錄複製 winviz.html、my-journey.html、tools/、files/ 到 docs/

# --- 1. winviz.html ---
if (file.exists("winviz.html")) {
  file.copy("winviz.html", "docs/winviz.html", overwrite = TRUE)
  cat("✅ docs/winviz.html restored from root\n")
} else {
  cat("⚠️  winviz.html not found in root directory\n")
}

# --- 1b. my-journey.html ---
if (file.exists("my-journey.html")) {
  file.copy("my-journey.html", "docs/my-journey.html", overwrite = TRUE)
  cat("✅ docs/my-journey.html restored from root\n")
} else {
  cat("⚠️  my-journey.html not found in root directory\n")
}

# --- 2. tools/ ---
if (dir.exists("tools")) {
  tool_dirs <- list.dirs("tools", recursive = FALSE)
  for (d in tool_dirs) {
    dest <- file.path("docs", d)
    if (!dir.exists(dest)) dir.create(dest, recursive = TRUE)
    files <- list.files(d, full.names = TRUE)
    if (length(files) > 0) {
      file.copy(files, dest, overwrite = TRUE)
    }
  }
  cat("✅ docs/tools/ restored from root\n")
} else {
  cat("⚠️  tools/ not found in root directory\n")
}

# --- 3. files/ ---
if (dir.exists("files")) {
  if (!dir.exists("docs/files")) dir.create("docs/files", recursive = TRUE)
  files <- list.files("files", full.names = TRUE)
  if (length(files) > 0) {
    file.copy(files, "docs/files", overwrite = TRUE)
  }
  cat("✅ docs/files/ restored from root\n")
} else {
  cat("⚠️  files/ not found in root directory\n")
}

# --- 4. WinWin：Quarto 以外的獨立頁面也加上 WinWin ---
# Quarto 頁面已由 _quarto.yml 的 include-after-body 加入；這裡補上 winviz、my-journey 和 images/ 裡的獨立頁
if (file.exists("_winwin-widget.html")) {
  widget <- paste(readLines("_winwin-widget.html", encoding = "UTF-8", warn = FALSE), collapse = "\n")
  targets <- c("docs/winviz.html", "docs/my-journey.html",
               list.files("docs/images", pattern = "\\.html$", full.names = TRUE))
  for (f in targets[file.exists(targets)]) {
    page <- paste(readLines(f, encoding = "UTF-8", warn = FALSE), collapse = "\n")
    if (grepl('id="ripple-widget"', page, fixed = TRUE)) next
    pos <- regexpr("</body>", page, ignore.case = TRUE)
    if (pos < 0) next
    page <- paste0(substr(page, 1, pos - 1), widget, "\n", substr(page, pos, nchar(page)))
    con <- file(f, open = "w", encoding = "UTF-8"); writeLines(page, con, sep = ""); close(con)
  }
  cat("✅ WinWin added to standalone pages\n")
}

# --- 5. WinWin 索引：相關文章、新文章、站內搜尋用 ---
if (file.exists("_winwin_index.py")) {
  status <- system2("python3", "_winwin_index.py")
  if (!identical(status, 0L)) cat("⚠️  _winwin_index.py failed; WinWin search will only use search.json\n")
}
