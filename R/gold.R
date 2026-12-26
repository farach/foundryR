#' Draw a blinded human review sample
#'
#' Sample before inspecting predictions. Stratified samples allocate places
#' proportionally by largest remainder, breaking ties in first-seen order.
#' A small stratum can receive zero places. Save the record and preserve the
#' original row order for reproducible sampling.
#'
#' @param data Input data frame containing the original IDs and texts.
#' @param id,text Bare or quoted names of the unique ID and source text columns.
#'   When omitted, a single conventional ID (id, unit, key or a name ending
#'   in _id) and text (text, task, comment or note) are detected. Specify both
#'   explicitly for export and import when names are ambiguous.
#' @param n Number of rows to sample without replacement.
#' @param strata Optional bare or quoted name of a non-missing stratum column.
#' @param seed Optional nonnegative integer. A generated seed is recorded if omitted.
#' @return A list containing `sample` with a `.gold` flag and a `record` tibble.
#' @export
#' @examples
#' tasks <- data.frame(id = 1:6, group = rep(c("office", "field"), each = 3))
#' review <- foundry_gold_design(tasks, 4, strata = group, seed = 42)
#' review$record
foundry_gold_design <- function(data, n, strata = NULL, seed = NULL, id = NULL, text = NULL) {
  id_expr <- rlang::enexpr(id)
  text_expr <- rlang::enexpr(text)
  n <- measurement_integer(n, "n")
  if (!is.data.frame(data) || n > nrow(data) || ".gold" %in% names(data)) {
    cli::cli_abort("Supply at least {.arg n} rows without an existing {.field .gold} column.")
  }
  column <- rlang::enexpr(strata)
  if (is.null(column)) {
    field <- NA_character_
    values <- rep("all", nrow(data))
    method <- "simple random"
  } else {
    field <- rlang::as_name(column)
    values <- data[[field]]
    if (is.null(values) || !is.atomic(values) || !is.null(dim(values)) || anyNA(values)) {
      cli::cli_abort("Supply a valid stratum column without missing values.")
    }
    method <- "proportional stratified"
  }
  seed <- measurement_seed(seed)
  groups <- unname(split(seq_len(nrow(data)), match(values, unique(values))))
  quota <- lengths(groups) * as.double(n) / nrow(data)
  size <- floor(quota)
  extra <- order(quota - size, decreasing = TRUE)[seq_len(n - sum(size))]
  size[extra] <- size[extra] + 1L
  index <- withr::with_seed(seed, unlist(lapply(seq_along(groups), function(i) {
    pool <- groups[[i]]
    pool[sample.int(length(pool), size[i])]
  }), use.names = FALSE))
  record <- tibble::tibble(method = method, n = n, strata = field, seed = seed,
                           stratum = as.character(unique(values)), population = lengths(groups),
                           selected = as.integer(size), created = foundry_utc_now())
  selected <- tibble::as_tibble(data)[sort(index), , drop = FALSE]
  selected$.gold <- TRUE
  record <- review_record(
    record, data, selected,
    if (!is.null(id_expr)) rlang::as_name(id_expr),
    if (!is.null(text_expr)) rlang::as_name(text_expr)
  )
  attr(selected, "gold_design") <- record
  structure(list(sample = selected, record = record), class = "foundry_gold_design")
}


measurement_seed <- function(seed) {
  if (is.null(seed)) sample.int(.Machine$integer.max, 1L) else measurement_integer(seed, "seed", 0)
}


#' Validate and attach human labels by ID
#'
#' @param ann Replicates from [foundry_annotate()] or [foundry_consensus()].
#' @param human Data frame with one row per reviewed ID and one or more
#'   codebook fields. Missing ratings are allowed. Use logical values for
#'   booleans, numeric values for numbers and character or factor for enums.
#' @param by Optional string naming the ID column in `human`. Defaults to
#'   the annotation ID.
#' @param suffix Suffix to add to human label columns.
#' @return The original annotation with aligned human columns. Unreviewed IDs
#'   have missing human labels.
#' @export
#' @examples
#' \dontrun{
#' reviewed <- foundry_gold_join(ann, human)
#' }
foundry_gold_join <- function(ann, human, by = NULL, suffix = "_human") {
  g <- measurement_groups(ann, collapsed = TRUE)
  id <- g$meta$id_col
  by <- by %||% id
  foundry_check_character_scalar(by, "by")
  foundry_check_character_scalar(suffix, "suffix")
  if (!is.data.frame(human) || !by %in% names(human) || anyDuplicated(names(human))) {
    cli::cli_abort("Human data must contain the review ID column {.field {by}}.")
  }
  foundry_check_ids(human[[by]], "by")
  review_check(human, by, ann)
  if (!all(as.character(human[[by]]) %in% as.character(ann[[id]]))) {
    cli::cli_abort("Human data contain IDs outside the annotation.")
  }
  index <- match(as.character(ann[[id]]), as.character(human[[by]]))
  fields <- intersect(g$fields, setdiff(names(human), by))
  if (!length(fields)) cli::cli_abort("Supply human labels named after codebook fields.")
  for (field in fields) {
    name <- paste0(field, suffix)
    if (name %in% names(ann)) cli::cli_abort("Column {.field {name}} already exists.")
    x <- human[[field]]
    if (is.factor(x)) x <- as.character(x)
    if (!is.atomic(x) || !is.null(dim(x))) cli::cli_abort("Expected scalar human labels.")
    spec <- g$book$schema$properties[[field]]
    invalid <- !vapply(x, function(z) is.na(z) || annotation_scalar(z, spec), logical(1))
    if (any(invalid)) {
      bad <- unique(x[invalid])
      cli::cli_abort("Invalid human values for {.field {field}}: {.val {bad}}.")
    }
    ann[[name]] <- x[index]
  }
  attr(ann, "gold_design") <- attr(human, "gold_design")
  ann
}
