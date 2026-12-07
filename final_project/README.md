# Final project: Who Builds Federal AI?

A report, slide deck, and interactive app for a hypothetical client, the Partnership for Public Service, built from the OMB Federal Agency AI Use Case Inventories (2023–2025).

**Central claim.** AI that agencies buy is deployed far more often than AI they build (83% against 55% of 2025 pilot and deployed use cases), but at least half of that gap reflects which agencies build. Within the same agency, topic, and type of AI, the gap is about 14 points, and it is concentrated in a few agencies, led by Health and Human Services. Capacity advice should go agency by agency.

## What is here

| File | What it is |
|---|---|
| `final_report.qmd` / `.html` | The report: summary, nine figures with their role in the story, the explorer, implications, next steps, design system, reproduction steps, AI disclosure |
| `final_presentation.qmd` / `.html` | Slides (Quarto revealjs), using the figures the report saves |
| `presentation_script.md` | Word-for-word script for the 10–20 minute Panopto recording, with on-screen cues |
| `app/` | The Shiny agency explorer: `app.R`, `explorer_functions.R`, its own copies of the data and theme, and `manifest.json` for deployment |
| `theme_project.R` | The design system, final version (revised after the design brief feedback) |
| `slides.scss` | Slide colors and fonts, from the same design system |
| `figures/` | Every figure as a PNG, plus two screenshots of the app |

## How the deliverables map to the instructions

| Requirement | Where |
|---|---|
| At least 6 varied, high-quality figures in one visual system, each with a role | Report Figures 1–9: column, stacked bar, dot plot, alluvial flow, dumbbell, heatmap, scatter, bar with intervals; each has a "Role in the story" paragraph |
| Interactive app, deployed at a working link | <https://5hch1x-nora-zhan.shinyapps.io/federal-ai-agency-explorer/> (code in `app/`) |
| 10–20 minute presentation with a narrative arc | `final_presentation.html` + `presentation_script.md` (about 14 minutes) |
| "Next steps" section | Report, "Next steps"; slide 21 |
| All files to reproduce | This folder plus `../code/` and `../data/` (see below) |
| AI use disclosure | Report, "AI use disclosure" |

## Reproducing everything

From the project root (`OPM-OMB/`):

1. Knit the four notebooks in `code/` in order (`01_download_data.Rmd` to `04_build_map_data.Rmd`). They download the raw files and write `data/processed/ai_use_cases.csv` and `proposal/tableau_data/*.csv`.
2. Render `final_project/final_report.qmd`. It reads those tables, draws every figure, and saves them to `final_project/figures/`.
3. Render `final_project/final_presentation.qmd`.

Packages: `tidyverse`, `ggalluvial`, `ggrepel`, `sandwich`, `colorspace`, `systemfonts`, `ragg`; the app also needs `shiny`, `bslib`, and `DT`. Any Quarto 1.4 or later works (RStudio's bundled Quarto is fine).

If the data in `data/processed/` change, copy the new `ai_use_cases.csv` into `app/` as well, and copy `theme_project.R` there if the theme changes.

## Deploying the app

The app folder is self-contained. Two options:

- **shinyapps.io:** in R, connect your account once with `rsconnect::setAccountInfo(...)` (token from shinyapps.io → Account → Tokens), then run `rsconnect::deployApp("final_project/app", appName = "who-builds-federal-ai")`.
- **Posit Connect Cloud:** push the repository to GitHub and point Connect Cloud at `final_project/app/`; it reads `manifest.json`. After changing packages, refresh it with `rsconnect::writeManifest("final_project/app")`.

Then paste the link into the report ("The interactive explorer") and slide 18, and re-render both.

## Still to do before submitting

- [x] Deploy the app and add the link (report and slide 18)
- [ ] Fill the two "[Nora to fill]" lines in the report's AI disclosure
- [ ] Record the presentation from `presentation_script.md`
