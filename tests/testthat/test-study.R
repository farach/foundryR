test_that("a private study verifies all inputs and exports only aggregate results", {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  d <- foundry_gold_design(demo$tasks, 60, seed = 14)
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  h$extra <- "DO-NOT-SHARE"
  frame <- demo$tasks
  frame$job <- rep(c("PRIVATE-A", "PRIVATE-B"), length.out = nrow(frame))
  r <- foundry_reliability(demo$a, h, group_by = job, data = frame, boot = 20, seed = 14)
  p <- foundry_plan(demo$a, h, 10000, .03, accuracy = .8)
  x <- foundry_study(demo$book, demo$a, d, h, reliability = r, plan = p,
                     runs = list(secret_deployment = demo$b), boot = 10)
  expect_output(print(x), "Private measurement")
  expect_true(foundry_validate_study(x))
  public <- withr::local_tempfile()
  files <- foundry_export_study(x, public)
  expect_setequal(basename(files), c("methods.md", "manifest.json", "design.csv", "plan.csv",
                                     "reliability.csv", "runs.csv", "pairs.csv", "reproduce.R"))
  content <- paste(unlist(lapply(files, readLines)), collapse = " ")
  for (s in c(h$text[1], demo$book$instructions, "DO-NOT-SHARE", "secret_deployment", "PRIVATE-")) {
    expect_false(grepl(s, content, fixed = TRUE))
  }
  m <- jsonlite::read_json(file.path(public, "manifest.json"))
  expect_equal(m$study_sha256, x$sha256)
  expect_false(m$private)
  expect_equal(utils::read.csv(file.path(public, "plan.csv"))$reviews, p$reviews)
  expect_error(foundry_export_study(x, public), "new directory")
  private <- withr::local_tempfile()
  foundry_export_study(x, private, include_private = TRUE)
  expect_true(foundry_validate_study(readRDS(file.path(private, "study.rds"))))
  x$annotations$help[1] <- !x$annotations$help[1]
  expect_error(foundry_validate_study(x), "changed")
  bad <- h
  bad$help[1] <- !bad$help[1]
  expect_error(foundry_study(demo$book, demo$a, d, bad, reliability = r), "Reliability")
  expect_error(foundry_study(demo$book, demo$a, d, bad, plan = p), "Plan")
  expect_error(foundry_study(study_book(), demo$a, d, h), "codebook")
  expect_error(foundry_study(demo$book, demo$a, foundry_gold_design(demo$tasks, 60, seed = 10), h), "design")
})


test_that("adjudication is replayed from imported reviews and explicit decisions", {
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  d <- foundry_gold_design(demo$tasks, 60, seed = 14)
  path <- withr::local_tempfile()
  foundry_gold_export(d, path, demo$book)
  sheet <- utils::read.csv(path)
  sheet$help <- startsWith(sheet$text, "Summarize")
  utils::write.csv(sheet, path, row.names = FALSE)
  a <- foundry_gold_import(path, d, demo$book)
  b <- a
  b$help[1] <- !a$help[1]
  cases <- data.frame(id = a$id[1], field = "help", decision = a$help[1])
  audit <- foundry_adjudicate(first = a, second = b, decisions = cases)
  build <- function(z) foundry_study(demo$book, demo$a, d, list(first = a, second = b), z)
  x <- build(audit)
  expect_true(foundry_validate_study(x))
  expect_true("agreement.csv" %in% basename(foundry_export_study(x, withr::local_tempfile())))
  audit$human$help[1] <- !a$help[1]
  expect_error(build(audit), "Adjudication")
})


test_that("a design-based estimate and a separate pilot replay offline", {
  skip_if_not_installed("survey")
  demo <- readRDS(system.file("extdata", "comparison.rds", package = "foundryR"))
  tasks <- demo$tasks
  tasks$group <- rep(c("A", "B"), c(90, 30))
  d <- foundry_gold_design(tasks, 60, group, seed = 14, allocation = c(A = 40, B = 20))
  h <- d$sample
  h$help <- startsWith(h$text, "Summarize")
  fit <- foundry_estimate(demo$a, h, method = "difference")
  p <- foundry_plan(demo$a, demo$human, 5000, .03)
  x <- foundry_study(demo$book, demo$a, d, h, estimate = fit, plan = p,
                     pilot = list(annotations = demo$a, human = demo$human))
  expect_true(foundry_validate_study(x))
  expect_true("estimate.csv" %in% basename(foundry_export_study(x, withr::local_tempfile())))
  fit$estimate <- 0
  expect_error(foundry_study(demo$book, demo$a, d, h, estimate = fit), "Estimate")
})
