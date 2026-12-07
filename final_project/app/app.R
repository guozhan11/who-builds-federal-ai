# app.R
# Agency explorer: does the AI an agency builds itself reach regular use as often
# as the AI it buys? (final project, PPOL 5202, Who Builds Federal AI?)
# Run it from RStudio with "Run App", or with shiny::runApp("final_project/app").

library(shiny)
library(bslib)
library(DT)

# The data, the chart, and the detail-panel helpers
source("explorer_functions.R")

# Draw the charts with ragg so the project font shows up
options(shiny.useragg = TRUE)

# Choices for the agency menu: every agency, plotted or not, in alphabetical order.
# The menu shows the short name and returns the agency code
menu_rows      <- agency_counts %>% arrange(short_name)
agency_choices <- setNames(menu_rows$agency, menu_rows$short_name)

# ---- 1. Layout: what is on the page -------------------------------------------
ui <- page_fluid(
  theme = bs_theme(base_font = font_collection("Public Sans", "Helvetica Neue", "Arial", "sans-serif")),

  # A: takeaway text, always visible
  h3("Bought AI gets deployed more often than AI agencies build. ",
     "Half of that gap is the agency, not the builder.", class = "mt-3"),
  p(class = "text-muted",
    paste0("Of 2025 pilot and deployed federal AI use cases, ", pct(all_buy), " of bought AI is deployed against ",
           pct(all_in), " of in-house AI, a ", pts(all_buy - all_in), "-point gap. Comparing within the same ",
           "agencies, it is ", pts(same_gap), " points. Pick an agency to see its own.")),

  layout_columns(
    col_widths = c(7, 5),

    # B: the main chart. fill = FALSE keeps its height when the panel beside it grows
    card(fill = FALSE,
      plotOutput("chart", height = "470px", click = "chart_click", fill = FALSE),
      p(class = "text-muted small",
        paste0("Agencies with at least ", min_row, " use cases built in-house and ", min_row,
               " bought, sorted by gap. Hollow mark: fewer than ", min_solid, " use cases. ",
               "Not plotted (too few to compare): ", paste(not_plotted, collapse = ", "), "."))
    ),

    # Right column: the menu and the clear button side by side, then the detail panel
    div(
      div(class = "d-flex gap-2",
          selectInput("agency", label = NULL, width = "100%",
                      choices = c("Find an agency, or click its row" = "", agency_choices)),
          actionButton("clear", "✕ Clear", class = "btn-outline-secondary text-nowrap", style = "height: 38px;")),
      card(uiOutput("detail"))
    )
  ),

  # C: caveats on the page, not behind a click
  p(class = "text-muted small",
    "Stage and builder are self-reported by agencies. \"Deployed\" means in regular use, not that ",
    "the AI works well. Use cases built by both a vendor and agency staff are left out. \"Same agency ",
    "mix\" uses the agencies on the chart and weights each by how much AI it builds in-house, ",
    "comparing in-house AI with what its own agency buys. The Department of Defense is not in the ",
    "inventory. Source: OMB 2025 Federal Agency AI Use Case Inventory, github.com/ombegov.")
)

# ---- 2. Behavior: what happens on a click ---------------------------------------
server <- function(input, output, session) {

  # The menu holds the selection: input$agency is the agency code, or "" for the
  # overview. Everything below redraws whenever it changes

  # Interaction 1: click a row. The click's y value is the row number, so look up
  # which agency is on that row and set the menu to it. A click on a summary row
  # or on empty space finds no agency and clears the menu instead
  observeEvent(input$chart_click, {
    clicked <- chart_rows %>%
      filter(y == round(input$chart_click$y), kind == "agency")
    updateSelectInput(session, "agency",
                      selected = if (nrow(clicked) == 1) clicked$agency else "")
  })

  # Interaction 3: the way back
  observeEvent(input$clear, updateSelectInput(session, "agency", selected = ""))

  # The chart redraws whenever the selection changes
  output$chart <- renderPlot(plot_explorer(input$agency), res = 96)

  # The detail panel
  output$detail <- renderUI({

    # Before any selection: how to use the page
    if (input$agency == "") {
      return(tagList(
        h5("Pick an agency to see its numbers"),
        p(class = "text-muted small",
          "Click a row or use the menu. The panel shows how many of the agency's in-house and ",
          "bought use cases are deployed, the same counts by type of AI as bars, and the names ",
          "of its in-house pilots.")
      ))
    }

    a        <- agency_detail(input$agency)
    n_types  <- n_distinct(type_counts(input$agency)$type)
    n_pilots <- nrow(pilot_list(input$agency))

    # One line per builder, such as "41 of 81 deployed (51%)". The percent is
    # shown only when the group has at least min_row use cases
    count_line <- function(dep, n) {
      if (n == 0) return("none reported")
      paste0(dep, " of ", n, " deployed", if (n >= min_row) paste0(" (", pct(dep / n), ")"))
    }

    # The agency's gap next to the same-agency gap, if it is large enough to plot
    compare <- if (a$plotted) {
      paste0("Gap: ", pts(a$gap), " points. For comparison: ", pts(all_buy - all_in),
             " points across all agencies, and ", pts(same_gap), " in the same agency mix row.")
    } else {
      paste0("Fewer than ", min_row, " use cases for at least one builder, so this agency is ",
             "shown as counts only and is not plotted.")
    }

    tagList(
      h5(a$agency_name, class = "mb-1"),
      p(class = "mb-1",
        tags$b("Built in-house: "), count_line(a$dep_in, a$n_in), br(),
        tags$b("Bought from a vendor: "), count_line(a$dep_buy, a$n_buy)),
      p(class = "text-muted small mb-1", compare),

      p(class = "small mb-0",
        tags$b("By type of AI. "),
        "Blue = in-house, coral = bought. Bar length = use cases; dark = deployed, pale = pilot."),
      # Taller when the agency has more types, so the bars keep the same thickness
      plotOutput("types", height = 20 + 36 * n_types),

      # Interaction 2: open the list of in-house pilots (closed until clicked)
      if (n_pilots > 0) {
        accordion(open = FALSE,
                  accordion_panel(paste("List the", n_pilots, "in-house pilots"),
                                  DTOutput("pilots")))
      } else {
        p(class = "text-muted small", "No in-house use cases in pilot.")
      }
    )
  })

  output$types <- renderPlot(plot_types(input$agency), res = 96)

  output$pilots <- renderDT(
    datatable(pilot_list(input$agency), rownames = FALSE,
              options = list(pageLength = 8, dom = "ftp"))
  )
}

shinyApp(ui, server)
