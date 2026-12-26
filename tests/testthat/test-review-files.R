test_that("blind files protect identifiers, validate labels and detect changed sheets", {
  tasks <- data.frame(person = c("001", "-A", "NA"), words = c("=B2", "'quoted", "a,b"),
                      hidden = "secret")
  d <- foundry_gold_design(tasks, 3, id = person, text = "words", seed = 140)
  book <- foundry_codebook("test", "1.0.0", "Read.",
                           foundry_schema(a = schema_boolean(), b = schema_integer(),
                                          c = schema_enum(c("No", "Yes"))))
  f <- withr::local_tempfile()
  foundry_gold_export(d, f, book)
  expect_error(foundry_gold_export(d, f), "exists")
  rows <- utils::read.csv(f, colClasses = "character", na.strings = character())
  expect_false("hidden" %in% names(rows))
  expect_equal(rows$words[1], "'=B2")
  expect_error(foundry_gold_import(f, d, book), "Missing")
  rows$a <- "TRUE"
  rows$b <- 1:3
  rows$c <- c("Yes", "No", "Yes")
  import <- function(tab) {
    utils::write.csv(tab, f, row.names = FALSE)
    foundry_gold_import(f, d, book)
  }
  labels <- import(rows[3:1, ])
  expect_equal(labels$person, tasks$person)
  expect_identical(labels$b, 1:3)
  expect_identical(labels$a, rep(TRUE, 3))
  expect_error(import(transform(rows, b = 1.5)), "invalid")
  expect_error(import(transform(rows, c = "other")), "invalid")
  expect_error(import(transform(rows, words = "replaced")), "text")
  expect_error(import(transform(rows, .review_key = "wrong")), "key")
  expect_error(import(rows[-1, ]), "IDs")
  expect_error(import(rows[c(1, 1, 2), ]))
})


test_that("disputed ratings need explicit valid decisions", {
  d <- foundry_gold_design(data.frame(unit = 1:4, text = letters[1:4]), 4, seed = 10)
  f <- withr::local_tempfile()
  foundry_gold_export(d, f, study_book())
  sheet <- utils::read.csv(f)
  fill <- function(ratings) {
    sheet$help <- ratings
    utils::write.csv(sheet, f, row.names = FALSE, na = "")
    foundry_gold_import(f, d, study_book(), allow_missing = TRUE)
  }
  a <- fill(c(TRUE, TRUE, FALSE, FALSE))
  b <- fill(c(FALSE, TRUE, FALSE, NA))
  check <- foundry_adjudicate(one = a, two = b[4:1, ])
  expect_equal(check$agreement$agreement, 2 / 3)
  expect_equal(check$agreement$compared, 3)
  expect_equal(check$unresolved$unit, c(1L, 4L))
  expect_equal(nrow(check$disagreements), 4L)
  choices <- transform(check$unresolved, decision = c(TRUE, FALSE))
  resolved <- foundry_adjudicate(one = a, two = b, decisions = choices)
  expect_equal(nrow(resolved$unresolved), 0)
  expect_equal(resolved$human$help, a$help)
  expect_equal(check$agreement, resolved$agreement)
  expect_equal(nrow(foundry_adjudicate(a = a, b = b, c = a)$agreement), 3)
  expect_equal(nrow(foundry_adjudicate(a = a, b = a)$disagreements), 0)
  expect_error(foundry_adjudicate(a, b), "named")
  expect_error(foundry_adjudicate(a = a, b = b, decisions = transform(choices, unit = 2:3)), "disputed")
  expect_error(foundry_adjudicate(a = a, b = b, decisions = transform(choices, decision = "x")), "invalid")
  attr(b, "codebook_hash") <- "wrong"
  expect_error(foundry_adjudicate(a = a, b = b), "same sample")
})
