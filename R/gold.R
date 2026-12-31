#' Draw a blinded human review sample
#'
#' Sample before inspecting predictions. By default, stratified samples allocate places
#' proportionally by largest remainder, breaking ties in first-seen order.
#' A small stratum can receive zero places. Save the record and preserve the
#' original row order for reproducible sampling.
#'
#' @param data Input data frame containing the original IDs and texts.
#' @param id,text Bare or quoted names of the unique ID and source text columns.
#'   When omitted, a single conventional ID (id, unit, key or a name ending
#'   in _id) and text (text, task, comment or note) are detected. Specify both
#'   explicitly for export and import when names are ambiguous.
#' @param n Number of rows (or whole clusters with `cluster`) to sample
#'   without replacement. Omit when supplying a plan.
#' @param cluster Optional bare or quoted ID for a one-stage cluster sample.
#'   Each cluster must belong to one stratum. Supply an explicit row ID if
#'   ambiguous. Both `n` and `allocation` count clusters. All rows in drawn
#'   clusters enter the review. The record counts rows in `population`,
#'   `selected` and `n`, and clusters in `clusters` and `drawn`. Row-based
#'   allocation plans cannot be used with this design.
#' @param plan Optional intact stratified [foundry_plan()] result. Supply
#'   the same population IDs and stratum assignments. Use the original
#'   row order and seed to reproduce a draw.
#' @param strata Optional bare or quoted name of a non-missing stratum column.
#' @param allocation Optional named counts for every stratum. Use an ID with custom
#'   allocation. Counts must sum to `n` and fit the available population. Omit for proportional
#'   allocation. Zero places preclude full-population difference estimation.
#'   Use [foundry_review_weights()] for the selected units.
#' @param seed Optional nonnegative integer. A generated seed is recorded if omitted.
#' @return A list containing `sample` with a `.gold` flag and a `record` tibble.
#' @export
#' @examples
#' tasks <- data.frame(id = 1:6, group = rep(c("office", "field"), each = 3))
#' review <- foundry_gold_design(tasks, 4, strata = group, seed = 42)
#' review$record
foundry_gold_design <- function(data, n = NULL, strata = NULL, seed = NULL, id = NULL, text = NULL,
                                allocation = NULL, plan = NULL, cluster = NULL) {
  id_expr <- rlang::enexpr(id)
  text_expr <- rlang::enexpr(text)
  column <- rlang::enexpr(strata)
  psu <- rlang::enexpr(cluster)
  if (!is.null(psu) && !is.null(plan)) cli::cli_abort("A row allocation plan cannot sample clusters.")
  if (!is.null(plan)) {
    if (!is.null(n) || !is.null(column) || !is.null(allocation)) {
      cli::cli_abort("A plan supplies n, strata and allocation. Omit those arguments.")
    }
    settings <- verify_allocation(plan, data)
    if (!is.null(id_expr) && !identical(rlang::as_name(id_expr), settings$id)) {
      cli::cli_abort("Use the planned ID column.")
    }
    id_expr <- settings$id
    column <- settings$strata
    allocation <- stats::setNames(plan$reviews, plan$stratum)
    n <- sum(plan$reviews)
  }
  n <- measurement_integer(n, "n")
  if (!is.data.frame(data) || n > nrow(data) || ".gold" %in% names(data)) {
    cli::cli_abort("Supply at least {.arg n} rows without an existing {.field .gold} column.")
  }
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
  membership <- match(values, unique(values))
  pool <- seq_len(nrow(data))
  if (!is.null(psu)) {
    psu <- rlang::as_name(psu)
    clusters <- data[[psu]]
    if (is.null(clusters) || !is.atomic(clusters) || !is.null(dim(clusters)) ||
          anyNA(clusters) || any(!nzchar(trimws(as.character(clusters)))) ||
          anyDuplicated(as.character(unique(clusters)))) {
      cli::cli_abort("Use distinct nonmissing cluster identifiers.")
    }
    clusters <- as.character(clusters)
    pool <- which(!duplicated(clusters))
    if (any(membership != membership[match(clusters, clusters)])) {
      cli::cli_abort("Each cluster must belong to one stratum.")
    }
    if (n > length(pool)) cli::cli_abort("Requested more clusters than available.")
  }
  groups <- unname(split(pool, membership[pool]))
  strata_names <- as.character(unique(values))
  if (anyDuplicated(strata_names)) cli::cli_abort("Stratum labels must be distinct as text.")
  quota <- lengths(groups) * as.double(n) / length(pool)
  size <- floor(quota)
  extra <- order(quota - size, decreasing = TRUE)[seq_len(n - sum(size))]
  size[extra] <- size[extra] + 1L
  if (!is.null(allocation)) {
    if (is.null(column) || !is.numeric(allocation) || !is.null(dim(allocation)) ||
          anyDuplicated(names(allocation)) || !setequal(names(allocation), strata_names) ||
          any(!is.finite(allocation) | allocation < 0 | allocation != floor(allocation)) ||
          sum(allocation) != n) {
      cli::cli_abort("Supply {.arg allocation} as named whole counts for all strata summing to {n}.")
    }
    size <- unname(allocation[strata_names])
    if (any(size > lengths(groups))) cli::cli_abort("Stratum allocation exceeds its population.")
    method <- "custom stratified"
  }
  index <- withr::with_seed(seed, unlist(lapply(seq_along(groups), function(i) {
    pool <- groups[[i]]
    pool[sample.int(length(pool), size[i])]
  }), use.names = FALSE))
  record <- tibble::tibble(method = method, n = n, strata = field, seed = seed,
                           stratum = as.character(unique(values)), population = lengths(groups),
                           selected = as.integer(size), created = foundry_utc_now())
  if (!is.null(psu)) {
    index <- which(clusters %in% clusters[index])
    record$method <- if (is.null(column)) "cluster" else "stratified cluster"
    record$cluster <- psu
    record$clusters <- record$population
    record$drawn <- record$selected
    record$population <- tabulate(membership, nrow(record))
    record$selected <- tabulate(membership[index], nrow(record))
    record$n <- length(index)
  }
  selected <- tibble::as_tibble(data)[sort(index), , drop = FALSE]
  selected$.gold <- TRUE
  record <- review_record(
    record, data, selected,
    if (!is.null(id_expr)) rlang::as_name(id_expr),
    if (!is.null(text_expr)) rlang::as_name(text_expr)
  )
  if (!is.null(allocation) && is.null(record[["id_col"]])) {
    cli::cli_abort("Supply an explicit {.arg id} with a custom review allocation.")
  }
  if (!is.null(psu)) {
    if (is.null(record[["id_col"]]) || identical(record$id_col[1], psu)) {
      cli::cli_abort("Specify a row ID distinct from the cluster identifier.")
    }
    attr(record, "psu") <- stats::setNames(clusters[index], as.character(selected[[record$id_col[1]]]))
    record$frame_sha256 <- review_hash(data[[record$id_col[1]]], paste(membership, clusters))
  }
  if ((!is.null(column) || !is.null(psu)) && !is.null(record[["id_col"]])) {
    ids <- selected[[record$id_col[1]]]
    group <- stats::setNames(membership[sort(index)], as.character(ids))
    record$probability <- sampling_counts(record)$probability
    record$membership_sha256 <- membership_hash(record, group)
    attr(record, "membership") <- group
  }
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
