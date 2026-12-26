prune_fixture <- function(root, key, bytes, age, hash = study_book()$hash) {
  dir <- file.path(annotation_cache_root(root), hash)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  path <- file.path(dir, paste0(annotation_sha(key), ".json"))
  writeBin(raw(bytes), path)
  Sys.setFileTime(path, Sys.time() - age)
  path
}


test_that("pruning previews the oldest entries across codebooks and honors an exact limit", {
  root <- withr::local_tempdir()
  book <- study_book()
  expect_equal(foundry_cache_prune(root)$entries, 0)
  expect_false(dir.exists(annotation_cache_root(root)))
  old <- prune_fixture(root, "old", 6, 200)
  other <- prune_fixture(root, "other", 2, 100, annotation_sha("other"))
  fresh <- prune_fixture(root, "fresh", 4, 0)
  unrelated <- c(file.path(root, "embedding.rds"), file.path(dirname(old), "notes.json"))
  file.create(unrelated)
  folder <- file.path(dirname(old), paste0(annotation_sha("directory"), ".json"))
  dir.create(folder)
  plan <- foundry_cache_prune(root, max_bytes = 6)
  expect_equal(plan, tibble::tibble(entries = 3L, bytes = 12, selected = 1L,
                                    selected_bytes = 6, removed = 0L, failed = 0L))
  expect_true(file.exists(old))
  expect_equal(foundry_cache_prune(root, book, max_bytes = 4, dry_run = FALSE)$removed, 1)
  expect_false(file.exists(old))
  expect_equal(foundry_cache_status(root)$bytes, 6)
  expect_equal(foundry_cache_prune(root, max_bytes = 6)$selected, 0)
  expect_equal(foundry_cache_prune(root, max_bytes = 4, dry_run = FALSE)$removed, 1)
  expect_false(file.exists(other))
  expect_true(file.exists(fresh))
  expect_equal(foundry_cache_prune(root, max_bytes = 0, dry_run = FALSE)$removed, 1)
  expect_true(all(file.exists(c(folder, unrelated))))
  expect_equal(foundry_cache_status(root)$entries, 0)
})


test_that("invalid arguments never remove records and tied times have a stable order", {
  root <- withr::local_tempdir()
  x <- prune_fixture(root, "x", 4, 0)
  y <- prune_fixture(root, "y", 4, 0)
  Sys.setFileTime(y, file.mtime(x))
  for (limit in list(-1, NA_real_, Inf, c(1, 2), "1")) {
    expect_error(foundry_cache_prune(root, max_bytes = limit, dry_run = FALSE), "max_bytes")
  }
  expect_error(foundry_cache_prune(root, max_bytes = 0, dry_run = NA), "dry_run")
  expect_equal(foundry_cache_status(root)$entries, 2)
  expect_equal(foundry_cache_prune(root, max_bytes = 4, dry_run = FALSE)$removed, 1)
  expect_true(file.exists(sort(c(x, y), method = "radix")[1]))
})


test_that("automatic maintenance runs only after real default-cache work", {
  root <- withr::local_tempdir()
  project <- withr::local_tempdir()
  withr::local_options(foundryR.cache_dir = NULL)
  calls <- character()
  prune <- foundry_cache_prune
  testthat::local_mocked_bindings(
    annotation_default_dir = function() root,
    foundry_cache_prune = function(cache_dir, dry_run, ...) {
      calls <<- c(calls, cache_dir)
      prune(cache_dir, max_bytes = 0, dry_run = dry_run)
    },
    foundry_extract = function(...) {
      tibble::tibble(.data = list(list(help = TRUE)), raw_response = list(list()),
                     .error = FALSE, .error_msg = NA_character_)
    }
  )
  data <- data.frame(id = "1", text = "a")
  run <- function(...) {
    foundry_annotate(data, text, study_book(), "demo", id,
                     endpoint = "https://example.org", verbose = FALSE, ...)
  }
  expect_equal(run(dry_run = TRUE)$requests, 1)
  expect_error(run(max_requests = 0), "max_requests")
  expect_true(run(cache = FALSE)$help)
  expect_true(run(cache_dir = project)$help)
  expect_true(withr::with_options(list(foundryR.cache_dir = project), run(max_requests = 0))$.from_cache)
  expect_length(calls, 0)
  expect_true(run()$help)
  expect_identical(calls, root)
  expect_equal(foundry_cache_status(root)$entries, 0)
  expect_equal(foundry_cache_status(project)$entries, 1)

  data$text <- ""
  job <- run(mode = "batch")
  saved <- prune_fixture(root, "old", 6, 200)
  expect_length(calls, 1)
  withr::local_options(foundryR.cache_dir = project)
  foundry_annotate_collect(job)
  expect_identical(calls, c(root, root))
  expect_false(file.exists(saved))
  foundry_annotate_collect(run(mode = "batch"))
  job$managed <- NULL
  foundry_annotate_collect(job)
  expect_length(calls, 2)
  expect_equal(foundry_cache_status(project)$entries, 1)
})


test_that("cache maintenance does not follow symbolic links", {
  root <- withr::local_tempdir()
  outside <- withr::local_tempdir()
  x <- prune_fixture(outside, "study", 4, 0)
  local <- prune_fixture(root, "local", 4, 0, annotation_sha("local"))
  linked <- file.path(annotation_cache_root(root), study_book()$hash)
  # Windows permits junctions even where creating symlinks requires elevation.
  make_link <- if (.Platform$OS.type == "windows") Sys.junction else file.symlink
  expect_true(unname(make_link(dirname(x), linked)))
  withr::defer(fs::link_delete(linked))
  expect_equal(foundry_cache_prune(root, max_bytes = 0, dry_run = FALSE)$removed, 1)
  expect_false(file.exists(local))
  expect_true(file.exists(x))
  expect_equal(foundry_cache_clear(root, codebook = study_book()), 0)
  expect_true(file.exists(x))

  # Also exercise a native directory symlink on Windows hosts that allow it.
  if (.Platform$OS.type == "windows") {
    alias <- file.path(annotation_cache_root(root), annotation_sha("alias"))
    if (suppressWarnings(file.symlink(dirname(x), alias))) {
      withr::defer(fs::link_delete(alias))
      expect_equal(foundry_cache_prune(root, max_bytes = 0, dry_run = FALSE)$removed, 0)
      expect_true(file.exists(x))
    }
  }
})
