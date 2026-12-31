test_that("unweighted external ipd regression cannot be attributed to stratified reviews", {
  skip_if_not_installed("ipd", "0.4.1")
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  tasks <- demo$tasks
  tasks$office <- rep(1:0, c(90, 30))
  d <- foundry_gold_design(tasks, 60, office, seed = 14)
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  dat <- foundry_to_ipd(demo$a, h)
  dat$office <- tasks$office[match(dat$id, tasks$id)]
  fit <- ipd::ipd(Y - f ~ office, method = "ppi_plusplus", model = "ols", data = dat, label = "set_label")
  expect_error(foundry_provenance(demo$a, estimate = fit), "stratified")
})


test_that("an edited external predictor is detected on either partition", {
  skip_if_not_installed("ipd", "0.4.1")
  s <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  dat <- foundry_to_ipd(s$ann, s$human, data = s$features)
  fit <- ipd::ipd(Y - f ~ office, method = "ppi_plusplus", model = "ols", data = dat, label = "set_label")
  prov <- foundry_provenance(s$ann, estimate = fit)
  expect_equal(prov$estimate$method, "ppi_plusplus")
  manual <- foundry_to_ipd(s$ann, s$human)
  manual$office <- dat$office
  raw <- ipd::ipd(Y - f ~ office, method = "ppi_plusplus", model = "ols", data = manual, label = "set_label")
  expect_error(foundry_provenance(s$ann, estimate = raw), "Register")
  if (requireNamespace("jsonvalidate", quietly = TRUE) && utils::packageVersion("jsonvalidate") >= "1.5.0") {
    prov$gold$design <- "proportional stratified"
    prov$gold$strata <- "office"
    expect_error(foundry_validate_provenance(prov), "stratified")
  }
  changed <- fit
  changed@data_u$office[1] <- 1 - changed@data_u$office[1]
  expect_error(foundry_provenance(s$ann, estimate = changed), "covariate")
  changed <- fit
  changed@data_l$office[1] <- 1 - changed@data_l$office[1]
  expect_error(foundry_provenance(s$ann, estimate = changed), "covariate")
})

test_that("external regression records agree with the fitted design and coefficients", {
  skip_if_not_installed("ipd", "0.4.1")
  s <- readRDS(system.file("extdata", "inference.rds", package = "foundryR"))
  f <- s$features
  f$hours <- 1 + seq_len(nrow(f)) %% 20
  d <- foundry_to_ipd(s$ann, s$human, data = f)
  fit <- function(form) {
    ipd::ipd(form, method = "ppi_plusplus", model = "ols", data = d, label = "set_label")
  }
  bad <- fit(Y - f ~ office * log(hours))
  expect_error(foundry_provenance(s$ann, estimate = bad), "foundry_regress")
  good <- fit(Y - f ~ office + hours)
  p <- foundry_provenance(s$ann, estimate = good)
  good@coefficients[2] <- good@coefficients[2] + 1
  expect_error(foundry_provenance(s$ann, estimate = good), "coefficient")
  skip_if_not_installed("jsonvalidate", "1.5.0")
  expect_true(foundry_validate_provenance(p))
  changed <- p
  changed$estimate$coefficients$estimate[2] <- good@coefficients[2]
  expect_error(foundry_validate_provenance(changed), "coefficient")
  changed <- p
  changed$estimate$coefficients$std.error[2] <- 10
  expect_error(foundry_validate_provenance(changed), "coefficient")
  path <- withr::local_tempfile()
  p$estimate$formula <- "Y - f ~ office * log(hours)"
  json <- write_provenance(p, path)
  expect_error(foundry_validate_provenance(json[1]), "formula")
  expect_error(foundry_validate_provenance(p), "formula")
})
