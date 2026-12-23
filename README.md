
<!-- README.md is generated from README.Rmd. Please edit that file -->

# scenes <a href="https://shinyworks.github.io/scenes/"><img src="man/figures/logo.svg" align="right" height="424" /></a>

<!-- badges: start -->

[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![CRAN
status](https://www.r-pkg.org/badges/version/scenes)](https://CRAN.R-project.org/package=scenes)
[![Codecov test
coverage](https://codecov.io/gh/shinyworks/scenes/branch/main/graph/badge.svg)](https://app.codecov.io/gh/shinyworks/scenes?branch=main)
[![R-CMD-check](https://github.com/shinyworks/scenes/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/shinyworks/scenes/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

The goal of {scenes} is to make it easy to switch a {shiny} app between
alternative UIs. It was designed to abstract the login-wrapper concept
implemented in [{shinyslack}](https://github.com/r4ds/shinyslack).

## Installation

Install the released version of {scenes} from CRAN:

``` r
install.packages("scenes")
```

Or install the development version of scenes from
[GitHub](https://github.com/) with:

``` r
# install.packages("remotes")
remotes::install_github("shinyworks/scenes")
```

## Use Cases

You can see a demonstration of {scenes}
[here](https://shinyworkscommunity.shinyapps.io/scenes/).

Some examples of how you might use {scenes} to switch between different
UIs in a Shiny app:

- **Login Wrapper**: Use {scenes} to switch between a login page and the
  main content of the app. This is the original use case for {scenes}.
  It ws designed to abstract the login-wrapper concept implemented in
  [{shinyslack}](https://github.com/r4ds/shinyslack).

- **App Modes**: Use {scenes} to switch between different modes of the
  app, such as a view-only mode and an edit mode, via a query parameter
  (`yourapp.shinyapps.io?mode=edit`).

- **User Roles**: Use {scenes} to switch between different UIs based on
  user roles. For example, a non-admin user might see a different UI
  than an admin user.

The **Login Wrapper** example might look like this:

``` r
library(shiny)
library(scenes)

# Define the different scenes for the app, wrapped with
# `cookies::add_cookie_handlers()` so cookies can be read and written.
login_ui <- cookies::add_cookie_handlers(
  fluidPage(
    textInput("username", "Username"),
    passwordInput("password", "Password"),
    actionButton("login", "Login")
  )
)

main_ui <- cookies::add_cookie_handlers(
  fluidPage(
    h1("Welcome"),
    textOutput("username")
  )
)

# Replace this placeholder with real validation for your auth cookie.
my_validation_fn <- function(cookie_value) {
  nzchar(cookie_value)
}

# Use the `set_scene()` function to define the different scenes, and
# `change_scene()` to switch between them.
ui <- change_scene(
  set_scene(
    main_ui,
    req_has_cookie(
      "validate_login",
      validation_fn = my_validation_fn
    )
  ),
  fall_through = login_ui
)

server <- function(input, output, session) {
  observeEvent(input$login, {
    req(input$username, input$password)
    cookies::set_cookie("validate_login", input$username)
    session$reload()
  })

  output$username <- renderText({
    cookies::get_cookie("validate_login")
  })
}

shinyApp(ui = ui, server = server)
```

See `vignette("scenes")` on the [package
website](https://scenes.shinyworks.org/articles/scenes.html) or
[{shinyslack}](https://github.com/r4ds/shinyslack) for more complete
examples.

## Similar Packages

Other packages have implemented features in this domain.

- [{brochure}](https://github.com/ColinFay/brochure): This package
  appears to have a great deal of overlap with {scenes}. Colin Fay’s
  implementation appears to potentially be more robust and more complete
  than {scenes}, but at the cost of diverging farther from a “normal”
  shiny app.
- [{shiny.router}](https://appsilon.com/shiny-router-020/): This package
  from [Appsilon](https://appsilon.com) appears to be conceptually
  similar to {scenes}, but focused on routing based on URL. Of the three
  packages listed here, this is the only one available on CRAN.
- [{blaze}](https://github.com/nteetor/blaze): This package from Nate
  Teetor also focuses on routing based on URL. The resulting shiny apps
  are switched via the server function.

## Code of Conduct

Please note that the scenes project is released with a [Contributor Code
of
Conduct](https://contributor-covenant.org/version/2/1/CODE_OF_CONDUCT.html).
By contributing to this project, you agree to abide by its terms.
