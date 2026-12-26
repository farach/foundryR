test_that("sidecars do not expose arbitrary reviewer or model responses", {
  ann <- study_rows(rbind(c("canary", "canary"), c("blue", "green")), schema_string())
  human <- data.frame(unit = 1:2, help = c("private", "green"))
  rel <- foundry_reliability(ann, human, boot = 0)
  expect_true("private" %in% rel$per_class$label)
  prov <- foundry_provenance(ann, rel)
  expect_equal(nrow(prov$reliability$per_class), 0)
  files <- write_provenance(prov, tempfile())
  expect_false(any(grepl("canary|private", unlist(lapply(files, readLines)))))
})


test_that("schema validates real sidecars and rejects damaged records", {
  skip_if_not_installed("jsonvalidate", "1.5.0")
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  ann <- demo$a
  rel <- foundry_reliability(ann, demo$human, boot = 10, seed = 42)
  prov <- foundry_provenance(ann, rel)
  expect_true(foundry_validate_provenance(prov))
  expect_true(foundry_validate_provenance(write_provenance(prov, tempfile())[1]))
  expect_true(foundry_validate_provenance(foundry_provenance(ann)))
  expect_true(foundry_validate_provenance(foundry_provenance(ann, estimate = list(
    method = "custom", formula = Y ~ 1
  ))))
  bad <- prov
  bad$gold$counts$selected <- 0
  expect_error(foundry_validate_provenance(bad), "stratum")
  bad <- prov
  bad$reliability$summary$upper <- -5
  expect_error(foundry_validate_provenance(bad), "interval")
  bad <- prov
  bad$data$sha256 <- "no"
  expect_error(foundry_validate_provenance(bad), "schema")
  bad <- prov
  bad$token <- "sensitive"
  expect_error(foundry_validate_provenance(bad), "schema")
  bad <- prov
  bad$reliability$summary$compared <- 999
  expect_error(foundry_validate_provenance(bad), "counts")
  bad <- prov
  bad$provenance_version <- "2.0"
  expect_error(foundry_validate_provenance(bad), "version")
  tiny <- study_rows(c(TRUE, FALSE))
  rel <- suppressWarnings(foundry_reliability(tiny, boot = 0))
  expect_true(foundry_validate_provenance(foundry_provenance(tiny, rel)))
})


test_that("plot methods build without dropping undefined costs or ratings", {
  skip_if_not_installed("ggplot2", "3.3.0")
  withr::local_pdf(tempfile(fileext = ".pdf"))
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  rel <- foundry_reliability(demo$a, demo$human, boot = 20, seed = 5)
  for (type in c("alpha", "confusion", "agreement")) {
    expect_silent(ggplot2::ggplotGrob(plot(rel, type)))
  }
  cmp <- foundry_compare(a = demo$a, b = demo$b, human = demo$human, boot = 0)
  expect_silent(ggplot2::ggplotGrob(plot(cmp)))
  cmp$summary$usd_per_1000[1] <- NA
  expect_error(plot(cmp), "rates")
  expect_error(plot(foundry_reliability(demo$a, boot = 0), "confusion"), "human")
})


test_that("diagnostics flag sparse review outcomes, partial failures and unspecified designs", {
  skip_on_cran()
  skip_if_not_installed("ipd", "0.4.1")
  ann <- study_rows(rbind(c(TRUE, NA), c(FALSE, FALSE), c(TRUE, TRUE),
                          c(TRUE, TRUE), c(FALSE, FALSE), c(FALSE, FALSE)))
  human <- data.frame(unit = 1:4, help = c(TRUE, FALSE, FALSE, TRUE))
  fit <- foundry_estimate(ann, human)
  expect_equal(fit$n_incomplete, 1)
  expect_equal(fit$n_used, 6)
  expect_match(fit$diagnostic, "Small group.*ten reviews.*missing ratings.*unspecified")
  prov <- foundry_provenance(ann, estimate = fit)
  if (requireNamespace("jsonvalidate", quietly = TRUE) && utils::packageVersion("jsonvalidate") >= "1.5.0") {
    expect_true(foundry_validate_provenance(prov))
    prov$estimate$conf.high <- -1
    expect_error(foundry_validate_provenance(prov), "interval")
  }
  if (requireNamespace("ggplot2", quietly = TRUE) && utils::packageVersion("ggplot2") >= "3.3.0") {
    withr::local_pdf(tempfile(fileext = ".pdf"))
    expect_silent(ggplot2::ggplotGrob(plot(fit)))
  }
})
