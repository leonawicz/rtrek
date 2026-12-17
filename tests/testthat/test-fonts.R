test_that("font listing reports when trekfont is unavailable", {
  local_mocked_bindings(
    .font_available = function(package) FALSE,
    .package = "rtrek"
  )

  expect_message(x <- st_font(), "trekfont", fixed = TRUE)
  expect_null(x)
})

test_that("font listing reports when showtext is unavailable", {
  local_mocked_bindings(
    .font_available = function(package) identical(package, "trekfont"),
    .package = "rtrek"
  )

  expect_message(x <- st_font(), "showtext", fixed = TRUE)
  expect_null(x)
})

test_that("installed optional font data give usable family names", {
  skip_if_not_installed("trekfont")
  skip_if_not_installed("showtext")

  x <- st_font()
  expect_type(x, "character")
  expect_gt(length(x), 0L)
  expect_false(anyNA(x))
  expect_true("Federation" %in% x)
  expect_false(any(grepl("\\.(ttf|otf)$", x, ignore.case = TRUE)))
})
