source("scripts/_init.R")
Sys.setenv(RATELENS_MODE = parse_mode())
shiny::runApp("app", host = "127.0.0.1", port = as.integer(Sys.getenv("PORT", "3838")), launch.browser = interactive())
