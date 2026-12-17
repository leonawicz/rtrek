test_that("the light and dark themes can be applied to a plot", {
  p <- ggplot2::ggplot(mtcars, ggplot2::aes(wt, mpg)) +
    ggplot2::geom_point()

  light <- theme_rtrek()
  dark <- theme_rtrek_dark()
  expect_false(identical(light$panel.background$fill, dark$panel.background$fill))
  expect_no_error(ggplot2::ggplot_build(p + light))
  expect_no_error(ggplot2::ggplot_build(p + dark))
})
