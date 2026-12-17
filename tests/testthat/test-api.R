test_that("STAPI counts pages, combines results and extracts a UID", {
  requests <- character()
  local_mocked_bindings(
    rtrek_api_time = new.env(parent = emptyenv()),
    .antidos = function(...) invisible(0),
    .stapi_json = function(url) {
      requests <<- c(requests, url)
      if (grepl("?uid=", url, fixed = TRUE)) {
        return(list(character = list(uid = "CH-FIXTURE", name = "Q")))
      }
      page <- as.integer(sub(".*pageNumber=([0-9]+).*", "\\1", url))
      list(
        page = list(totalPages = 5L),
        sort = list(),
        characters = data.frame(
          uid = paste0("CH-", page),
          profile = I(data.frame(name = paste("Character", page)))
        )
      )
    },
    .package = "rtrek"
  )

  expect_output(
    count <- stapi("character", page_count = TRUE),
    "Total pages to retrieve all results: 5", fixed = TRUE
  )
  expect_null(count)
  expect_length(requests, 1L)

  first <- stapi("character")
  expect_s3_class(first, "tbl_df")
  expect_identical(first$uid, "CH-0")
  expect_identical(first$profile.name, "Character 0")

  expect_identical(stapi("character", page = 2)$uid, "CH-2")
  expect_identical(stapi("character", page = c(2, 4))$uid, c("CH-2", "CH-4"))
  expect_identical(stapi("character", page = 1:2)$uid, c("CH-0", "CH-2"))
  expect_identical(
    stapi("character", uid = "CH-FIXTURE"),
    list(uid = "CH-FIXTURE", name = "Q")
  )

  n <- length(requests)
  expect_error(stapi("not-an-entity"), "Invalid `id`.", fixed = TRUE)
  expect_length(requests, n)
})

test_that("the request throttle enforces its interval without real sleeping", {
  time <- as.POSIXct("2020-01-01", tz = "UTC")
  slept <- numeric()
  local_mocked_bindings(
    rtrek_api_time = new.env(parent = emptyenv()),
    .rtrek_now = function() time,
    .rtrek_sleep = function(seconds) {
      slept <<- c(slept, seconds)
      time <<- time + seconds
    },
    .package = "rtrek"
  )

  withr::local_options(list(rtrek_antidos = 0))
  expect_warning(.antidos("stapi"), "less than one", fixed = TRUE)
  expect_length(slept, 0L)

  options(rtrek_antidos = 5)
  expect_equal(.antidos("stapi"), 5)
  expect_equal(slept, 5)
  expect_equal(.antidos("mediawiki_alpha"), 0)
  time <- time + 10
  expect_equal(.antidos("stapi"), 0)
  expect_equal(slept, 5)
})

test_that("startup preserves an existing throttle option", {
  withr::local_options(list(rtrek_antidos = 10))
  on_load <- getFromNamespace(".onLoad", "rtrek")

  on_load(NULL, "rtrek")
  expect_identical(getOption("rtrek_antidos"), 10)

  options(rtrek_antidos = NULL)
  on_load(NULL, "rtrek")
  expect_identical(getOption("rtrek_antidos"), 1)
})
