# explorer_functions.R
# Data and chart for the agency explorer (Visualization Exercise 4, PPOL 5202).
# app.R sources this file to run the app; viz4_agency_explorer.qmd sources it
# to draw the same chart as a static figure.

options(tidyverse.quiet = TRUE)
library(tidyverse)

# My project's colors, fonts, and theme (a copy of design_brief/theme_project.R)
source("theme_project.R")

# Two thresholds, set once
min_row   <- 10   # an agency gets a row only with at least this many use cases per builder
min_solid <- 30   # a group smaller than this is drawn as a hollow mark

# Step 1: read the data
use_cases    <- read_csv("ai_use_cases.csv", show_col_types = FALSE)
agency_names <- read_csv("agency_names.csv", show_col_types = FALSE)

# Step 2: keep 2025 pilot and deployed use cases that were built in-house or bought
# outright. Agencies answer the build question only for these two stages, and use
# cases built by both a vendor and agency staff are left out of the comparison
built <- use_cases %>%
  filter(year == 2025,
         stage %in% c("Pilot", "Deployed"),
         build %in% c("In-house", "Vendor")) %>%
  left_join(agency_names, by = "agency")

# Step 3: for each agency, count use cases and deployed use cases for each builder
agency_counts <- built %>%
  group_by(agency, agency_name, short_name) %>%
  summarise(n_in    = sum(build == "In-house"),
            dep_in  = sum(build == "In-house" & stage == "Deployed"),
            n_buy   = sum(build == "Vendor"),
            dep_buy = sum(build == "Vendor" & stage == "Deployed"),
            .groups = "drop") %>%
  mutate(share_in  = dep_in / n_in,       # NaN when an agency built nothing in-house
         share_buy = dep_buy / n_buy,
         gap       = share_buy - share_in,
         plotted   = n_in >= min_row & n_buy >= min_row)

# Step 4: the two summary rows
# (a) all agencies together
all_in  <- mean(built$stage[built$build == "In-house"] == "Deployed")
all_buy <- mean(built$stage[built$build == "Vendor"] == "Deployed")
n_all_in  <- sum(built$build == "In-house")
n_all_buy <- sum(built$build == "Vendor")

# (b) the same agencies, same mix: keep the agencies on the chart (at least min_row
# use cases per builder), then weight each agency by how much AI it builds in-house.
# This asks how far in-house AI trails the AI its own agency buys, which is the
# question users bring. Agencies with one or two bought use cases are left out,
# because their bought share is too noisy to carry weight (NASA: 41 in-house, 1 bought)
both       <- agency_counts %>% filter(n_in > 0, n_buy > 0)   # agencies with both builders
same_set   <- agency_counts %>% filter(plotted)
same_in    <- sum(same_set$share_in * same_set$n_in) / sum(same_set$n_in)
same_buy   <- sum(same_set$share_buy * same_set$n_in) / sum(same_set$n_in)
same_gap   <- same_buy - same_in

# Step 5: one row of the chart per summary line and per agency, top to bottom
chart_rows <- bind_rows(
  tibble(agency = "ALL", label = "All agencies", kind = "summary",
         share_in = all_in, n_in = n_all_in, share_buy = all_buy, n_buy = n_all_buy),
  tibble(agency = "SAME", label = "Same agency mix", kind = "summary",
         share_in = same_in, n_in = NA, share_buy = same_buy, n_buy = NA),
  agency_counts %>%
    filter(plotted) %>%
    arrange(desc(gap)) %>%
    transmute(agency, label = short_name, kind = "agency",
              share_in, n_in, share_buy, n_buy)
) %>%
  mutate(y = row_number())

# Agencies that report AI of both kinds but too little to plot, named under the chart
not_plotted <- agency_counts %>%
  filter(!plotted) %>%
  arrange(short_name) %>%
  pull(short_name)

# Step 6: helpers for the text
pct <- function(x) paste0(round(100 * x), "%")
pts <- function(x) round(100 * x)

# Step 7: the chart. selected = an agency code, or "" for the overview
plot_explorer <- function(selected = "") {

  # When an agency is selected, fade the other agency rows. Summary rows never fade
  rows <- chart_rows %>%
    mutate(alpha = if_else(selected != "" & kind == "agency" & agency != selected, 0.25, 1))

  # Two marks per row, one for each builder
  marks <- bind_rows(
    rows %>% transmute(y, alpha, build = "In-house", share = share_in,  n = n_in,
                       left = share_in <= share_buy),
    rows %>% transmute(y, alpha, build = "Vendor",   share = share_buy, n = n_buy,
                       left = share_buy < share_in)
  ) %>%
    mutate(
      # A group with fewer than min_solid use cases gets a white (hollow) fill
      fill = if_else(!is.na(n) & n < min_solid, "white", pal_build[build]),
      # The label: percent, then the count in parentheses
      text = if_else(is.na(n), pct(share), paste0(pct(share), " (", n, ")")),
      # The lower share's label goes to its left, the higher share's to its right
      label_x = 100 * share + if_else(left, -4, 4),
      hjust   = if_else(left, 1, 0)
    )

  # The selected row, for the gray box behind it (no rows when nothing is selected)
  picked <- rows %>% filter(agency == selected)

  ggplot() +
    # Gray box behind the selected agency
    geom_rect(data = picked,
              aes(xmin = -60, xmax = 112, ymin = y - 0.45, ymax = y + 0.45),
              fill = "#F1F2F3", colour = proj_colors[["ink"]], linewidth = 0.6) +
    # Dashed line between the summary rows and the agency rows
    geom_hline(yintercept = 2.5, colour = proj_colors[["context"]], linetype = "dashed") +
    # The line between the two marks
    geom_segment(data = rows,
                 aes(x = 100 * share_in, xend = 100 * share_buy, y = y, yend = y, alpha = alpha),
                 colour = proj_colors[["ink_soft"]], linewidth = 0.8) +
    # Circles for in-house, squares for bought, so the two differ without color too
    geom_point(data = marks,
               aes(x = 100 * share, y = y, colour = build, shape = build, fill = fill, alpha = alpha),
               size = 4, stroke = 1.4) +
    # Percent and count next to each mark
    geom_text(data = marks,
              aes(x = label_x, y = y, label = text, hjust = hjust, alpha = alpha),
              size = size_annotation, colour = proj_colors[["ink_soft"]]) +
    # Row names on the left, bold for the two summary rows
    geom_text(data = rows,
              aes(x = -6, y = y, label = label, alpha = alpha,
                  fontface = if_else(kind == "summary", "bold", "plain")),
              hjust = 1, size = size_label) +
    scale_colour_manual(values = pal_build, name = NULL,
                        labels = c("In-house" = "Built in-house", "Vendor" = "Bought from a vendor")) +
    scale_shape_manual(values = c("In-house" = 21, "Vendor" = 22), name = NULL,
                       labels = c("In-house" = "Built in-house", "Vendor" = "Bought from a vendor")) +
    scale_fill_identity() +     # use the fill and alpha columns as they are
    scale_alpha_identity() +
    scale_x_continuous(breaks = c(0, 25, 50, 75, 100),
                       labels = function(x) paste0(x, "%"), position = "top") +
    scale_y_reverse() +         # first row at the top
    coord_cartesian(xlim = c(0, 100), clip = "off") +
    # Fill the legend's two marks with their colors
    guides(colour = guide_legend(override.aes = list(fill = pal_build[c("In-house", "Vendor")]))) +
    labs(x = "Share of pilot and deployed use cases that are deployed", y = NULL) +
    theme_project(grid = "x") +
    theme(axis.text.y = element_blank(),
          plot.margin = margin(8, 70, 8, 165))
}

# Step 8: the detail panel for one agency

# (a) its row of counts
agency_detail <- function(code) {
  agency_counts %>% filter(agency == code)
}

# (b) its counts by type of AI and builder. complete() adds a row of zeros when
# an agency has a type for one builder only, so every type gets two bars
type_counts <- function(code) {
  built %>%
    filter(agency == code) %>%
    mutate(type = coalesce(classification, "Not reported")) %>%
    group_by(type, build) %>%
    summarise(n = n(), dep = sum(stage == "Deployed"), .groups = "drop") %>%
    complete(type, build = c("In-house", "Vendor"), fill = list(n = 0, dep = 0))
}

# (c) the same counts as bars. Bar length = number of use cases; the dark part is
# deployed, the pale part is still in pilot. Counts, not percentages, because most
# types have only a handful of use cases
plot_types <- function(code) {
  bars <- type_counts(code) %>%
    mutate(type  = fct_reorder(type, n, .fun = sum),              # biggest type on top
           build = factor(build, levels = c("Vendor", "In-house")),  # in-house bar above
           text  = if_else(n == 0, "none", paste0(dep, " of ", n)))
  side_by_side <- position_dodge(width = 0.8)

  ggplot(bars, aes(y = type, group = build)) +
    # Pale bar: every pilot and deployed use case
    geom_col(aes(x = n, fill = build, colour = build), alpha = 0.25, width = 0.75,
             position = side_by_side) +
    # Dark bar on top of it: the deployed ones
    geom_col(aes(x = dep, fill = build), width = 0.75, position = side_by_side) +
    # "deployed of total" at the end of each bar
    geom_text(aes(x = n, label = paste0("  ", text)), hjust = 0, position = side_by_side,
              size = size_annotation, colour = proj_colors[["ink_soft"]]) +
    scale_fill_manual(values = pal_build, guide = "none") +
    scale_colour_manual(values = pal_build, guide = "none") +
    scale_x_continuous(expand = expansion(mult = c(0, 0.35))) +   # room for the labels
    labs(x = NULL, y = NULL) +
    theme_project(grid = "none") +
    theme(axis.text.x = element_blank(),
          axis.text.y = element_text(size = 10, colour = proj_colors[["ink"]]),
          plot.margin = margin(0, 0, 0, 0))
}

# (d) its in-house use cases that are still in pilot
pilot_list <- function(code) {
  built %>%
    filter(agency == code, build == "In-house", stage == "Pilot") %>%
    transmute(`Use case`   = use_case_name,
              `Type of AI` = coalesce(classification, "Not reported"),
              `Topic`      = coalesce(topic_area, "Not reported")) %>%
    arrange(`Use case`)
}
