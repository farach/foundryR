test_that("provenance preserves methods and denominators without raw records", {
  ann <- study_rows(rbind(c(TRUE, FALSE, TRUE), c(FALSE, FALSE, FALSE), c(TRUE, TRUE, TRUE)))
  design <- foundry_gold_design(data.frame(unit = 1:3), 3, seed = 42)
  human <- design$sample
  human$help <- c(FALSE, FALSE, TRUE)
  rel <- foundry_reliability(ann, human, boot = 0)
  expect_equal(rel$summary$kappa, .4)
  p <- foundry_provenance(ann, rel)
  expect_identical(p$gold$seed, 42L)
  expect_equal(p$usage$requests, 9)
  expect_null(p$usage$est_cost_usd)
  expect_equal(p$codebook$sha256, attr(ann, "codebook")$hash)
  expect_true(is.null(foundry_provenance(ann = ann)$reliability))
  expect_match(methods_paragraph(p, "apa"), "N = 3")
  expect_equal(methods_paragraph(p), methods_paragraph(p))
  expect_error(foundry_provenance(ann[-1, ]), "original")
  changed <- ann
  changed$help[1] <- FALSE
  expect_error(foundry_provenance(changed, rel), "same annotation")
  path <- tempfile()
  files <- write_provenance(p, path)
  expect_error(write_provenance(p, path), "already exists")
  json <- jsonlite::read_json(files[1])
  expect_equal(json$data$n_units, 3)
  expect_equal(json$gold$n, 3)
  expect_null(json$estimate)
  expect_true(is.list(json$codebook$schema$required))
  expect_false(any(grepl("example.org|text 1|Classify", readLines(files[1]))))
  expect_equal(readLines(files[2]), methods_paragraph(p))
  expect_snapshot({
    print(rel)
    cat(sub("foundryR [0-9.]+", "foundryR VERSION", methods_paragraph(p)), "\n", sep = "")
    json$created <- json$session <- NULL
    json$parameters$started <- json$parameters$finished <- NULL
    json$gold$design_sha256 <- json$gold$sample_sha256 <- json$data$sha256 <- "HASH"
    json$model$endpoint_sha256 <- json$codebook$sha256 <- "HASH"
    cat(jsonlite::toJSON(json, auto_unbox = TRUE, pretty = TRUE, null = "null"), "\n", sep = "")
  })
})
