test_that("tile coordinates map the image corners and preserve input columns", {
  tile <- stTiles[stTiles$id == "galaxy1", ]
  d <- data.frame(
    row = c(0, tile$height / 2, tile$height),
    col = c(0, tile$width / 2, tile$width),
    label = c("origin", "center", "corner")
  )
  x <- tile_coords(d, "galaxy1")

  expect_identical(x[names(d)], d)
  expect_equal(x$x, c(0, 125, 250))
  expect_equal(x$y, -c(0, 125, 250) * tile$height / tile$width)
})

test_that("tile coordinates reject missing or reserved columns", {
  expect_error(tile_coords(data.frame(row = 0), "galaxy1"),
               "must contain columns named `col` and `row`", fixed = TRUE)

  for (name in c("x", "y")) {
    d <- data.frame(row = 0, col = 0)
    d[[name]] <- 1
    expect_error(tile_coords(d, "galaxy1"),
                 "cannot contain columns named `x` or `y`", fixed = TRUE)
  }
})

test_that("tile metadata uses a URL template and matching local locations", {
  url <- st_tiles("galaxy1")
  expect_length(url, 1L)
  expect_true(startsWith(url, "https://"))
  expect_true(endsWith(url, "/{z}/{x}/{y}.png"))

  x <- st_tiles_data("galaxy1")
  expect_s3_class(x, "tbl_df")
  expect_gt(nrow(x), 0L)
  expect_true(all(x$id == "galaxy1"))
  expect_true(all(c("row", "col", "body", "category", "zone", "species") %in% names(x)))
  expect_equal(nrow(tile_coords(x, "galaxy1")), nrow(x))
})
