test_that("Scene changing works in the most basic case.", {
  test_result <- change_scene(
    set_scene(ui = "default ui")
  )
  expect_type(test_result, "closure")
  expect_identical(
    attr(test_result, "http_methods_supported"),
    "GET"
  )
  expect_identical(
    test_result(list(a = 1)),
    "default ui"
  )
})

test_that("Scene change functions work as expected", {
  # The environment of the returned function changes. Right now I don't *think*
  # we need to avoid that (via rlang) but I'm noting it. And it means snapshots
  # won't work. That's fine because it's the RESULT that actually matters.
  testkey_ui_a <- "testkey ui a"
  testkey_ui_b <- "testkey ui b"
  default_ui <- "default ui"
  test_result <- change_scene(
    set_scene(
      ui = testkey_ui_a,
      req_has_query("testkey", "a")
    ),
    set_scene(
      ui = testkey_ui_b,
      req_has_query("testkey", "b")
    ),
    set_scene(ui = default_ui)
  )
  expect_type(test_result, "closure")
  expect_identical(
    attr(test_result, "http_methods_supported"),
    "GET"
  )

  # As with actions, different queries should yield different outputs.
  query_missing <- list()
  query_empty <- list(QUERY_STRING = NULL)
  query_no_testkey <- list(QUERY_STRING = "?other=1")
  query_testkey_a1 <- list(QUERY_STRING = "?testkey=a&other=1")
  query_testkey_a2 <- list(QUERY_STRING = "?other=1&testkey=a")
  query_testkey_b <- list(QUERY_STRING = "?testkey=b&other=1")
  query_testkey_z <- list(QUERY_STRING = "?testkey=z&other=1")

  # It should return different "UIs" depending on the request.
  expect_identical(
    test_result(query_missing),
    default_ui
  )
  expect_identical(
    test_result(query_empty),
    default_ui
  )
  expect_identical(
    test_result(query_no_testkey),
    default_ui
  )
  expect_identical(
    test_result(query_testkey_a1),
    testkey_ui_a
  )
  expect_identical(
    test_result(query_testkey_a2),
    testkey_ui_a
  )
  expect_identical(
    test_result(query_testkey_b),
    testkey_ui_b
  )
  expect_identical(
    test_result(query_testkey_z),
    default_ui
  )
})

test_that("Scene changes work for ui functions.", {
  simple_ui_function <- function() {
    return("0-arg ui")
  }
  test_result <- change_scene(
    set_scene(ui = simple_ui_function)
  )
  expect_type(test_result, "closure")
  expect_identical(
    attr(test_result, "http_methods_supported"),
    "GET"
  )
  expect_identical(
    test_result(),
    "0-arg ui"
  )

  req_ui_function <- function(request) {
    return(as.character(length(request)))
  }
  test_result2 <- change_scene(
    set_scene(ui = req_ui_function)
  )
  expect_type(test_result2, "closure")
  expect_identical(
    attr(test_result2, "http_methods_supported"),
    "GET"
  )
  expect_identical(
    test_result2(list(a = 1)),
    "1"
  )
})

test_that("The default ui works as expected.", {
  expect_snapshot(default_ui())
})

test_that("README login-wrapper example runs without missing symbols.", {
  readme_path <- testthat::test_path("..", "..", "README.md")
  skip_if_not(file.exists(readme_path))

  lines <- readLines(readme_path)
  chunk_starts <- grep("^``` r$", lines)
  chunk_ends <- grep("^```$", lines)
  login_idx <- which(vapply(
    seq_along(chunk_starts),
    function(i) {
      end_line <- chunk_ends[chunk_ends > chunk_starts[i]][1]
      any(grepl("change_scene\\(", lines[chunk_starts[i]:end_line]))
    },
    logical(1)
  ))
  expect_length(login_idx, 1)

  start_line <- chunk_starts[login_idx] + 1
  end_line <- chunk_ends[chunk_ends > chunk_starts[login_idx]][1] - 1
  code <- lines[start_line:end_line]

  rmd_path <- testthat::test_path("..", "..", "README.Rmd")
  if (file.exists(rmd_path)) {
    rmd_lines <- readLines(rmd_path)
    rmd_start <- grep("^```\\{r login-wrapper", rmd_lines)[1] + 1
    rmd_end <- rmd_start - 1 + grep("^```$", rmd_lines[rmd_start:length(rmd_lines)])[1] - 1
    expect_identical(code, rmd_lines[rmd_start:rmd_end])
  }

  code <- code[!grepl("^shinyApp\\(", code)]

  before <- search()
  on.exit(
    for (pkg in setdiff(search(), before)) {
      detach(pkg, character.only = TRUE, unload = FALSE)
    },
    add = TRUE
  )

  env <- new.env(parent = globalenv())
  for (expr in parse(text = code)) {
    eval(expr, envir = env)
  }

  expect_type(env$ui, "closure")
  expect_type(env$server, "closure")

  login_ui_out <- env$ui(list())
  expect_match(as.character(login_ui_out), "Login")

  empty_cookie_out <- env$ui(list(HTTP_COOKIE = "validate_login="))
  expect_match(as.character(empty_cookie_out), "Login")

  main_ui_out <- env$ui(list(HTTP_COOKIE = "validate_login=alice"))
  expect_match(as.character(main_ui_out), "Welcome")

  collect_dep_names <- function(x) {
    if (inherits(x, "html_dependency")) {
      return(x$name)
    }
    deps <- attr(x, "html_dependencies")
    dep_names <- if (length(deps)) {
      unlist(lapply(deps, collect_dep_names))
    } else {
      character()
    }
    if (is.list(x)) {
      dep_names <- c(dep_names, unlist(lapply(x, collect_dep_names)))
    }
    dep_names
  }

  login_deps <- collect_dep_names(login_ui_out)
  main_deps <- collect_dep_names(main_ui_out)
  expect_true(all(c("js-cookie", "cookie_input") %in% login_deps))
  expect_true(all(c("js-cookie", "cookie_input") %in% main_deps))

  collect_calls <- function(expr) {
    if (!is.call(expr)) {
      return(character())
    }
    fn <- expr[[1]]
    found <- character()
    if (is.symbol(fn)) {
      found <- as.character(fn)
    } else if (
      is.call(fn) &&
        length(fn) == 3 &&
        identical(as.character(fn[[1]]), "::")
    ) {
      found <- paste0(as.character(fn[[2]]), "::", as.character(fn[[3]]))
    }
    unlist(c(list(found), lapply(as.list(expr)[-1], collect_calls)))
  }

  server_calls <- unique(collect_calls(body(env$server)))
  for (fn_name in server_calls) {
    if (grepl("::", fn_name, fixed = TRUE)) {
      parts <- strsplit(fn_name, "::", fixed = TRUE)[[1]]
      expect_true(
        parts[2] %in% getNamespaceExports(parts[1]) &&
          is.function(getExportedValue(parts[1], parts[2])),
        info = fn_name
      )
    } else {
      expect_true(
        exists(fn_name, envir = env, mode = "function") ||
          exists(fn_name, envir = environment(env$server), mode = "function"),
        info = fn_name
      )
    }
  }
})
