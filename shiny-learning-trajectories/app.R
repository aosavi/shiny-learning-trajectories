#
# This is a Shiny web application. You can run the application by clicking
# the 'Run App' button above.
#
# Find out more about building applications with Shiny here:
#
#    https://shiny.posit.co/
#

library("shiny")
library("shinyBS")
library("tidyverse")
library("khroma")
library("colorspace")
library("plotly")

# ---- Data -------------------------------------------------------------------
# To update the app, edit the spreadsheet and redeploy. Courses, periods, and
# learning trajectories are all derived from the data.
data_file  <- "data/visual_learning_trajectories_learning_goals.xlsx"
data_sheet <- "learning_goals"

# Preferred display order of learning trajectories (top to bottom). Trajectories
# in the data that are not listed here are appended at the bottom.
trajectory_order <- c(
  "Scientific Reasoning",
  "Methodology & Technical Skills",
  "Scientific Communication",
  "Self-Regulation & Integrity")

required_cols <- c("course", "learning_goal", "periods", "learning_trajectory", "trajectory_goal")

bds_raw <- readxl::read_xlsx(data_file, sheet = data_sheet, col_types = "text")

missing_cols <- setdiff(required_cols, names(bds_raw))
if (length(missing_cols) > 0) {
  rlang::abort(stringr::str_glue(
    "Sheet '{data_sheet}' in {data_file} is missing column(s): ",
    "{stringr::str_flatten_comma(missing_cols)}"))
}

incomplete_rows <- bds_raw |>
  dplyr::mutate(excel_row = dplyr::row_number() + 1) |>
  dplyr::filter(dplyr::if_any(dplyr::all_of(required_cols), is.na)) |>
  dplyr::pull(excel_row)
if (length(incomplete_rows) > 0) {
  rlang::abort(stringr::str_glue(
    "Empty cells in {data_file} (Excel rows {stringr::str_flatten_comma(incomplete_rows)})"))
}

# menu choices, derived from the data
trajectories <- bds_raw |>
  dplyr::distinct(learning_trajectory) |>
  dplyr::arrange(match(learning_trajectory, trajectory_order)) |>  # unlisted go last
  dplyr::pull(learning_trajectory)

courses <- bds_raw |>
  dplyr::distinct(course) |>
  dplyr::pull(course)

periods <- bds_raw |>
  tidyr::separate_longer_delim(periods, delim = ",") |>
  dplyr::mutate(periods = stringr::str_trim(periods)) |>
  dplyr::distinct(periods) |>
  dplyr::arrange(periods) |>
  dplyr::pull(periods)

# tidy data
bds <- bds_raw |>
  dplyr::mutate(
    learning_trajectory = factor(learning_trajectory, levels = rev(trajectories)),
    period_list = purrr::map(stringr::str_split(periods, ","), stringr::str_trim),
    period_start = stringr::str_trim(stringr::str_extract(periods, "^[^,]+")),
    period_end = stringr::str_trim(stringr::str_extract(periods, "[^,]+$")),
    trajectory_goal = stringr::str_wrap(trajectory_goal, width = 75),
    trajectory_goal = forcats::fct_rev(trajectory_goal),
    learning_goal_number = as.numeric(stringr::str_extract(learning_goal, "^[0-9]+"))) |>
  dplyr::group_by(course) |>
  dplyr::arrange(learning_goal_number, .by_group = TRUE) |>
  dplyr::mutate(
    learning_goal = factor(learning_goal, levels = unique(learning_goal))) |>
  dplyr::ungroup() |>
  dplyr::mutate(
    learning_goal_hover = stringr::str_wrap(learning_goal, width = 30),
    learning_goal_hover = factor(learning_goal_hover, levels = rev(unique(learning_goal_hover))))

# course colors, assigned in alphabetical order of course name.
# Okabe-Ito supports up to 8 courses; fall back to HCL beyond that.
courses_sorted <- stringr::str_sort(courses, locale = "C")
course_colors <- if (length(courses) <= 8) {
  khroma::color("okabeito", reverse = TRUE)(length(courses))
} else {
  scales::hue_pal()(length(courses))
}
course_colors <- purrr::set_names(as.character(course_colors), courses_sorted)
course_colors_desaturated <- colorspace::desaturate(course_colors)

# Define UI for application that draws a histogram
ui <- fluidPage(
  tags$head(
    tags$style(HTML("
      .tooltip-inner {
        max-width: min(400px, 90vw);
        text-align: left;
        padding: 8px 10px;
      }
      body.light-mode {
        background-color: white;
        color: black;
      }
      body.dark-mode {
        background-color: #2c2c2c;
        color: white;
      }
      .light-mode .btn {
        background-color: #f0f0f0;
        color: black;
      }
      .dark-mode .btn {
        background-color: #444;
        color: white;
      }
      .light-mode .selectize-input {
        background-color: white;
        color: black;
      }
      .dark-mode .selectize-input {
        background-color: #444;
        color: white;
      }
      .light-mode .form-control {
        background-color: white;
        color: black;
      }
      .dark-mode .form-control {
        background-color: #444;
        color: white;
      }
      .light-mode .shiny-input-container {
        background-color: white;
        color: black;
      }
      .dark-mode .shiny-input-container {
        background-color: #444;
        color: white;
      }
      .light-mode .well {
        background-color: white;
        color: black;
      }
      .dark-mode .well {
        background-color: #444;
        color: white;
      }
      .light-mode .sidebar {
        background-color: white;
        color: black;
      }
      .dark-mode .sidebar {
        background-color: #2c2c2c;
        color: white;
      }
    "))
  ),
  titlePanel("Learning Trajectories in Behavioural Data Science"),
  p("This visualization shows the learning trajectories in the Master's program in Behavioural Data Science (BDS).
    It shows how the learning goals (bar segments) of the BDS courses (colors) contribute to learning trajectory goals (horizontal bars).", style = "width: 750px; word-wrap: break-word;"),
  sidebarLayout(
    sidebarPanel(
      selectInput(
        inputId = "learning_trajectory",
        label = "Learning Trajectory",
        choices = c("All", trajectories),
        selected = "All"
      ),
      selectInput(
        inputId = "highlight_course",
        label = "Highlight Course",
        choices = c("All", courses),
        selected = "All"
      ),
      selectInput(
        inputId = "highlight_period",
        label = "Highlight Period",
        choices = c("All", periods),
        selected = "All"
      ),
      actionButton("reset_button", "Clear all", icon = icon("eraser")),
      actionButton("lucky_button", "I'm feeling lucky", icon = icon("dice")),
      actionButton("theme_toggle", label = NULL, icon = icon("moon"), class = "btn btn-default"),
      actionButton("info_button", label = NULL, icon = icon("info-circle"), class = "btn btn-default"),
      shinyBS::bsTooltip("info_button", "The horizontal stacked bars represent either the learning trajectories (if all are selected) or the learning trajectory goals (if one is selected). Use the dropdowns to filter by learning trajectory, highlight a specific course, or highlight a specific period. Hover over the bar segments to view the learning goals.", placement = "bottom", trigger = "hover", options = list(container = "body")),
      actionButton("palette_button", label = NULL, icon = icon("palette"), class = "btn btn-default"),
      shinyBS::bsTooltip("palette_button", "Do you think you could do a better job of visualizing learning trajectories? In the Behavioral Data Science Toolbox course, you will learn the components of effective data visualizations, how to create them in R, how to build Shiny apps, and how to use GitHub to suggest changes to existing apps like this one, or host your own.", placement = "bottom", trigger = "hover", options = list(container = "body"))
    ),
    mainPanel(
      plotlyOutput("course_plot")
    )
  ),
  p("🏛", tags$em("️ No rights can be derived from the information contained in this app.
  More information can be found on the official ", tags$a(href = "https://datanose.nl/#program[SMA_PS]/trajectories", "learning trajectories"), "page.
  For questions about the BDS learning trajectories or this app, please contact Alexander Savi, the BDS learning trajectories coordinator."), style = "width: 750px; word-wrap: break-word;"),
  tags$script(HTML("
    $(document).ready(function() {
      $('#theme_toggle').on('click', function() {
        $('body').toggleClass('dark-mode light-mode');
        var icon = $(this).find('i');
        if ($('body').hasClass('dark-mode')) {
          icon.removeClass('fa-moon').addClass('fa-sun');
          Shiny.setInputValue('theme', 'dark');
        } else {
          icon.removeClass('fa-sun').addClass('fa-moon');
          Shiny.setInputValue('theme', 'light');
        }
      });
    });
  "))
)

# Define server logic required to draw a histogram
server <- function(input, output, session) {
  
  rv <- reactiveValues(
    highlight_period = "All",
    highlight_course = "All",
    theme = "light"
  )

  observeEvent(input$theme, {
    rv$theme <- input$theme
  })

  # Course and period highlighting are mutually exclusive: selecting a course
  # sets the period to "All" and vice versa. Selecting "All" only clears that
  # dropdown and leaves the other one untouched.
  set_highlight <- function(type, value) {
    other <- if (type == "period") "course" else "period"
    rv[[stringr::str_c("highlight_", type)]] <- value
    if (value != "All") {
      rv[[stringr::str_c("highlight_", other)]] <- "All"
      updateSelectInput(session, stringr::str_c("highlight_", other), selected = "All")
    }
  }

  observeEvent(input$highlight_period, set_highlight("period", input$highlight_period))
  observeEvent(input$highlight_course, set_highlight("course", input$highlight_course))

  observeEvent(input$reset_button, {
    updateSelectInput(session, "highlight_period", selected = "All")
    updateSelectInput(session, "highlight_course", selected = "All")
    updateSelectInput(session, "learning_trajectory", selected = "All")
  })
  
  observeEvent(input$lucky_button, {
    random_trajectory <- sample(c("All", trajectories), 1)

    # highlight either a random period or a random course (or nothing)
    random_type <- sample(c("period", "course"), 1)
    selected <- list(period = "All", course = "All")
    selected[[random_type]] <- sample(c("All", if (random_type == "period") periods else courses), 1)

    purrr::iwalk(selected, \(value, type) {
      updateSelectInput(session, stringr::str_c("highlight_", type), selected = value)
      rv[[stringr::str_c("highlight_", type)]] <- value
    })
    
    updateSelectInput(session, "learning_trajectory", selected = random_trajectory)
  })
  
  output$course_plot <- renderPlotly({
    print("Triggering plot update")

    assign_colors <- function(data, highlight_period, highlight_course, colors, colors_desaturated) {
      print(paste("highlight_period:", highlight_period))  # Debug line
      print(paste("highlight_course:", highlight_course))  
      data |>
        dplyr::mutate(
          is_highlighted = if (!highlight_period %in% c("All", "")) {
            purrr::map_lgl(period_list, \(p) highlight_period %in% p)
          } else if (!highlight_course %in% c("All", "")) {
            course == highlight_course
          } else {
            TRUE
          },
          course_color = unname(dplyr::if_else(is_highlighted, colors[course], colors_desaturated[course])))
    }
    
    # select period
    highlight_period <- rv$highlight_period
    highlight_course <- rv$highlight_course
    highlighted_data <- assign_colors(bds, highlight_period, highlight_course, course_colors, course_colors_desaturated)

    # filter by learning trajectory if a specific one is selected
    if (input$learning_trajectory != "All") {
      highlighted_data <- highlighted_data |> 
        dplyr::filter(learning_trajectory == input$learning_trajectory)
    }
    
    highlighted_data <- highlighted_data |>
      dplyr::mutate(learning_goal = factor(learning_goal, levels = rev(levels(learning_goal))))
    
    highlighted_data <- highlighted_data |>
      dplyr::arrange(desc(period_end), desc(period_start)) |>
      dplyr::mutate(course = factor(course, levels = unique(course)))
    
    # assign colors
    colors_plotted <- highlighted_data |>
      dplyr::distinct(course, course_color) |>
      tibble::deframe()
    
    # create plot
    p <- highlighted_data |>
      ggplot(aes(
        x = if (input$learning_trajectory == "All") learning_trajectory else trajectory_goal,
        fill = course,
        text = learning_goal_hover)) +
      ggplot2::geom_bar(position = "fill", lwd = .2, colour = "white") +
      ggplot2::theme_minimal() +
      ggplot2::theme(
        legend.position = "bottom",
        legend.box.margin = margin(t = 0, r = 0, b = 0, l = -150),
        axis.text.x = ggplot2::element_text(angle = 0, hjust = 1)) +
      ggplot2::scale_y_continuous(
        labels = scales::percent_format(),
        limits = c(0, 1)) +
      ggplot2::scale_fill_manual(values = colors_plotted) +
      ggplot2::labs(
        x = NULL,
        y = NULL,
        fill = NULL) +
      ggplot2::coord_flip()
    
    plotly_obj <- plotly::ggplotly(p, tooltip = "text")
    
    plotly_obj <- plotly_obj |>
      plotly::layout(
        paper_bgcolor = ifelse(rv$theme == 'dark', '#2c2c2c', 'white'),
        plot_bgcolor = ifelse(rv$theme == 'dark', '#2c2c2c', 'white'),
        font = list(color = ifelse(rv$theme == 'dark', 'white', 'black')),
        legend = list(
          orientation = "h",
          xanchor = "center",
          x = 0.5,
          yanchor = "top",
          y = -0.3,
          traceorder = 'reversed',
          font = list(color = ifelse(rv$theme == 'dark', 'white', 'black'))
        ),
        xaxis = list(
          tickfont = list(color = ifelse(rv$theme == 'dark', 'white', 'black'))
        ),
        yaxis = list(
          tickfont = list(color = ifelse(rv$theme == 'dark', 'white', 'black'))
        )
      )
    
    plotly_obj
  })
}

# Run the application 
shinyApp(ui = ui, server = server)
