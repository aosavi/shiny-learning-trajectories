# Learning Trajectories in Behavioural Data Science

An interactive Shiny app that visualizes the learning trajectories of the Master's
program in Behavioural Data Science (BDS) at the University of Amsterdam. It shows
how the learning goals of the BDS courses contribute to the learning trajectory goals.

## Features

- Horizontal stacked bars per learning trajectory (or per trajectory goal when one
  trajectory is selected), with bar segments for course learning goals.
- Highlight a single course or a period (1.1 – 2.3); other courses are desaturated.
- Hover over segments to read the learning goals.
- Light/dark mode, "Clear all", and "I'm feeling lucky".

## Repository structure

```
.
└── shiny-learning-trajectories/        # the deployed app
    ├── app.R                           # UI + server
    ├── manifest.json                   # dependency snapshot for Posit Connect Cloud
    └── data/
        └── visual_learning_trajectories_learning_goals.xlsx
```

## Run locally

```r
install.packages(c("shiny", "shinyBS", "tidyverse", "khroma", "colorspace", "plotly", "readxl"))
shiny::runApp("shiny-learning-trajectories")
```

## Data

`data/visual_learning_trajectories_learning_goals.xlsx` (sheet `learning_goals`) has one
row per (course learning goal × trajectory goal) with the required columns `course`,
`learning_goal`, `learning_trajectory`, `trajectory_goal`, and `periods`
(comma-separated, e.g. `"1.3, 2.1"`). Other columns are ignored.

To update the app, edit the spreadsheet, commit, and push: course, period and trajectory
menus are built from the data automatically. Learning goals and trajectory goals should
start with their number (e.g. `"2. The student can …"`), which sets their order.
The only setting in the code is `trajectory_order` at the top of `app.R`, which controls
the display order of trajectories; new trajectories not listed there appear at the bottom.
If a required column is missing or a cell is empty, the app refuses to start and names
the offending Excel row — check the Connect Cloud logs if a redeploy fails.

## Deployment (Posit Connect Cloud)

The app is deployed from this GitHub repository on
[Posit Connect Cloud](https://connect.posit.cloud), with
`shiny-learning-trajectories/app.R` as the primary file.

To update the app:

1. Edit the code or data and push to GitHub.
2. If you added, removed, or updated R packages, first regenerate the manifest
   and commit it: `rsconnect::writeManifest("shiny-learning-trajectories")`.
3. Republish in Connect Cloud (or enable *Automatically publish on push*).

## Disclaimer

No rights can be derived from the information contained in this app. See the official
[learning trajectories](https://datanose.nl/#program[SMA_PS]/trajectories) page.
Questions: Alexander Savi, BDS learning trajectories coordinator.
