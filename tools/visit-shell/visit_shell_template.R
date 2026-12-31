# ============================================================
# By-Visit Summary Table with a Complete Shell — SAS >> R
# Author  : Winkle Lu | WinSual (winklelu.github.io/WinSual)
# Version : 1.0
# Output  : PNG preview + RTF (via reporter package)
# ============================================================
#
# WHY A SHELL?
# ------------
# Source data only holds the records that were collected. If one arm has
# no results at a visit, that row simply disappears from the summary table.
# Pairing every subject with every planned parameter/visit first (a
# Cartesian product) keeps the row, so the table shows n = 0 instead.
#
# ORIGINAL SAS LOGIC
# ------------------
#   data shell;
#     set adsl(keep=usubjid trt01pn trt01p);      /* one subject at a time   */
#     do _row = 1 to _total;                      /* loop over every row     */
#       set param_visit point=_row nobs=_total;   /* jump to row number _row */
#       output;                                   /* one record per match    */
#     end;
#   run;
#
#   SAS                         R (dplyr)
#   --------------------------  ------------------------------------
#   outer SET                   left-hand table of cross_join()
#   POINT= / NOBS= in DO loop   right-hand table of cross_join()
#   OUTPUT inside the loop      one row per combination, automatically
#
# WATCH OUT
# ---------
#   - Same column name in both tables: SAS silently overwrites it with the
#     value from param_visit; cross_join() keeps both as .x / .y.
#   - POINT= cannot be combined with WHERE. Subset param_visit beforehand.
#   - tidyr::crossing() also works, but it sorts and de-duplicates.
#
# QUICK START
# -----------
# Step 1: Run as-is with built-in dummy data.
# Step 2: Replace Section 1 with your own datasets:
#
#   adsl        : USUBJID, TRT01PN (numeric arm order), TRT01P (arm label)
#   param_visit : PARAMCD, PARAM, AVISITN, AVISIT (planned assessments)
#   advs        : USUBJID, PARAMCD, AVISITN, AVAL (one record per
#                 subject/parameter/visit)
#
# OUTPUT FILES
# ------------
#   preview.png            — table without vs with the shell
#   visit_shell_table.rtf  — RTF table (via reporter package)
#
# ============================================================

# ============================================================
# 0. LOAD PACKAGES
# ============================================================
suppressPackageStartupMessages({
  library(dplyr)      # data manipulation, cross_join()
  library(tibble)     # tribble()
  library(ggplot2)    # PNG preview
  library(reporter)   # RTF output
})

# ============================================================
# 1. DUMMY DATA — Replace this section with your own data
# ============================================================
set.seed(2026)
N_PER_ARM <- 20

adsl <- tibble(
  USUBJID = sprintf("001-%03d", seq_len(2 * N_PER_ARM)),
  TRT01PN = rep(1:2, each = N_PER_ARM),
  TRT01P  = rep(c("Treatment A", "Treatment B"), each = N_PER_ARM)
)

param_visit <- tribble(
  ~PARAMCD, ~PARAM,                           ~AVISITN, ~AVISIT,
  "SYSBP",  "Systolic Blood Pressure (mmHg)",        0, "Baseline",
  "SYSBP",  "Systolic Blood Pressure (mmHg)",        4, "Week 4",
  "SYSBP",  "Systolic Blood Pressure (mmHg)",        8, "Week 8",
  "SYSBP",  "Systolic Blood Pressure (mmHg)",       12, "Week 12"
)

# Collected results: a few random missed visits, and nobody in Treatment B
# has reached Week 12 yet
advs <- tibble(
  USUBJID = rep(adsl$USUBJID, times = nrow(param_visit)),
  PARAMCD = rep(param_visit$PARAMCD, each = nrow(adsl)),
  AVISITN = rep(param_visit$AVISITN, each = nrow(adsl))
) |>
  mutate(AVAL = round(rnorm(n(), mean = 132 - 0.6 * AVISITN, sd = 11))) |>
  filter(AVISITN == 0 | runif(n()) > 0.12) |>
  filter(!(USUBJID %in% adsl$USUBJID[adsl$TRT01PN == 2] & AVISITN == 12))

# ============================================================
# 2. BUILD THE SHELL — the R equivalent of the DATA step above
# ============================================================
shell <- adsl |>
  select(USUBJID, TRT01PN, TRT01P) |>
  cross_join(param_visit)

# The row count must equal the product of the two inputs
stopifnot(nrow(shell) == nrow(adsl) * nrow(param_visit))

full <- shell |>
  left_join(advs, by = c("USUBJID", "PARAMCD", "AVISITN"),
            relationship = "one-to-one")

# ============================================================
# 3. SUMMARISE BY VISIT AND TREATMENT
# ============================================================
summarise_visits <- function(data) {
  data |>
    group_by(PARAM, AVISITN, AVISIT, TRT01PN, TRT01P) |>
    summarise(
      n       = sum(!is.na(AVAL)),
      missing = sum(is.na(AVAL)),
      mean_sd = if (n > 1) {
        sprintf("%.1f (%.2f)", mean(AVAL, na.rm = TRUE), sd(AVAL, na.rm = TRUE))
      } else if (n == 1) {
        sprintf("%.1f (-)", mean(AVAL, na.rm = TRUE))
      } else {
        "-"
      },
      .groups = "drop"
    ) |>
    arrange(PARAM, AVISITN, TRT01PN)
}

with_shell <- summarise_visits(full)

# For comparison only: summarising the collected records directly
without_shell <- advs |>
  left_join(adsl, by = "USUBJID") |>
  left_join(param_visit, by = c("PARAMCD", "AVISITN")) |>
  summarise_visits()

print(with_shell)
cat("Rows without shell:", nrow(without_shell),
    "| with shell:", nrow(with_shell), "\n")

# ============================================================
# 4. OUTPUT — RTF TABLE
# ============================================================
out <- with_shell |>
  mutate(n = as.character(n), missing = as.character(missing)) |>
  select(AVISIT, TRT01P, n, missing, mean_sd)

tbl <- create_table(out, first_row_blank = TRUE) |>
  define(AVISIT,  label = "Visit", width = 1.3, dedupe = TRUE, blank_after = TRUE) |>
  define(TRT01P,  label = "Treatment", width = 1.5) |>
  define(n,       label = "n", width = 0.7, align = "center") |>
  define(missing, label = "Missing", width = 0.9, align = "center") |>
  define(mean_sd, label = "Mean (SD)", width = 1.5, align = "center")

rpt <- create_report("visit_shell_table.rtf", output_type = "RTF",
                     font = "Courier", font_size = 9) |>
  titles("Table 1. Summary of Systolic Blood Pressure (mmHg) by Visit",
         "Dummy Data") |>
  add_content(tbl) |>
  footnotes("Missing = subjects in the arm with no result at the visit.")

invisible(write_report(rpt))

# ============================================================
# 5. OUTPUT — PNG PREVIEW (without vs with the shell)
# ============================================================
GREEN <- "#647D6B"; ORANGE <- "#D9763D"; INK <- "#2F3A33"

all_rows <- with_shell |> mutate(row = row_number())
key <- c("AVISITN", "TRT01PN")

panel_data <- bind_rows(
  all_rows |>
    select(row, all_of(key)) |>
    left_join(without_shell, by = key) |>
    mutate(panel = "Without shell"),
  all_rows |> mutate(panel = "With shell")
) |>
  mutate(panel = factor(panel, levels = c("Without shell", "With shell")),
         gone = is.na(AVISIT))

cells <- bind_rows(
  panel_data |> filter(!gone) |> transmute(panel, row, x = 0.0, label = AVISIT),
  panel_data |> filter(!gone) |> transmute(panel, row, x = 1.5, label = TRT01P),
  panel_data |> filter(!gone) |> transmute(panel, row, x = 3.5, label = as.character(n)),
  panel_data |> filter(!gone) |> transmute(panel, row, x = 4.3, label = mean_sd)
)
heads <- tibble(x = c(0, 1.5, 3.5, 4.3),
                label = c("Visit", "Treatment", "n", "Mean (SD)"))
flag <- panel_data |>
  filter(row %in% row[gone]) |>
  mutate(note = if_else(gone, "Row is missing from the table", NA_character_))

p <- ggplot(cells, aes(x, -row)) +
  geom_rect(data = flag, aes(xmin = -0.15, xmax = 6.1, ymin = -row - 0.45,
                             ymax = -row + 0.45, fill = panel),
            inherit.aes = FALSE, alpha = 0.22) +
  geom_text(aes(label = label), hjust = 0, size = 4, colour = INK) +
  geom_text(data = filter(flag, gone), aes(x = 0, y = -row, label = note),
            hjust = 0, size = 4, fontface = "italic", colour = ORANGE) +
  geom_text(data = heads, aes(x, 0.1, label = label), hjust = 0, size = 4,
            fontface = "bold", colour = INK) +
  annotate("segment", x = -0.15, xend = 6.1, y = -0.4, yend = -0.4,
           colour = GREEN, linewidth = 0.7) +
  facet_wrap(~panel) +
  scale_fill_manual(values = c("Without shell" = ORANGE, "With shell" = GREEN),
                    guide = "none") +
  scale_x_continuous(limits = c(-0.2, 6.2)) +
  labs(title = "By-Visit Summary Table: Keep Every Planned Row",
       subtitle = "Systolic Blood Pressure (mmHg), dummy data",
       caption = "SAS: SET with POINT= / NOBS=   |   R: dplyr::cross_join()") +
  theme_void(base_size = 13) +
  theme(
    plot.background = element_rect(fill = "white", colour = NA),
    plot.title = element_text(face = "bold", size = 17, colour = INK),
    plot.subtitle = element_text(colour = GREEN, margin = margin(t = 4, b = 14)),
    plot.caption = element_text(colour = INK, size = 11, margin = margin(t = 12)),
    strip.text = element_text(face = "bold", size = 14, colour = GREEN,
                              margin = margin(b = 8)),
    panel.spacing = unit(1.5, "lines"),
    plot.margin = margin(18, 18, 14, 18)
  )

ggsave("preview.png", p, width = 10, height = 6, dpi = 300)
