skip_unless_live <- function() {
  skip_on_cran()
  if (!identical(Sys.getenv("RTREK_RUN_LIVE_TESTS"), "true")) {
    skip("Set RTREK_RUN_LIVE_TESTS=true to run live integration tests.")
  }
}

test_that("both live wikis return article content", {
  skip_unless_live()

  a <- ma_article("Azetbur", content_format = "character")
  b <- mb_article("Azetbur,_daughter_of_Gorkon", content_format = "character")
  expect_gt(length(a$content[[1]]), 0L)
  expect_gt(length(b$content[[1]]), 0L)
})

test_that("live portals and a nested endpoint return entries", {
  skip_unless_live()

  for (id in memory_alpha("portals")$id) {
    x <- memory_alpha(id)
    expect_gt(nrow(x), 0L)
    expect_true(all(c("id", "url", "group") %in% names(x)))
  }
  expect_true("Worf" %in% memory_alpha("people/Klingons")$url)
})

test_that("live wiki images can be decoded", {
  skip_unless_live()

  expect_true(inherits(ma_image("File:Gowron_attempts_to_recruit_Worf.jpg"), "ggplot"))
  expect_true(inherits(mb_image("File:DataBlaze.jpg"), "ggplot"))
})

test_that("live Memory Beta chronology returns events", {
  skip_unless_live()

  for (window in list(2360, "2360s", "past", "future")) {
    x <- mb_timeline(window)
    expect_named(x, c("events", "stories"))
    expect_gt(nrow(x$events), 0L)
  }
})

test_that("live STAPI returns character records", {
  skip_unless_live()

  x <- stapi("character")
  expect_gt(nrow(x), 0L)
  expect_true("uid" %in% names(x))
})
