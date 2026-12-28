group_frame <- function(ann, g, group, data) {
  id <- g$meta$id_col
  ids <- ann[[id]][g$first]
  if (identical(group, id)) cli::cli_abort("Choose a group distinct from the ID.")
  if (is.null(data)) {
    x <- ann[[group]]
  } else {
    if (!is.data.frame(data) || anyDuplicated(names(data)) || !id %in% names(data)) {
      cli::cli_abort("Supply a population table with the annotation ID.")
    }
    foundry_check_ids(data[[id]])
    keys <- as.character(data[[id]])
    if (!setequal(keys, as.character(ids))) cli::cli_abort("Group data must match all population IDs.")
    if (!is.null(dim(data[[group]]))) cli::cli_abort("Supply a vector of group labels.")
    x <- data[[group]][match(as.character(ann[[id]]), keys)]
  }
  if (is.null(x) || !is.atomic(x) || !is.null(dim(x)) || anyNA(x) ||
        any(!nzchar(trimws(as.character(x))))) {
    cli::cli_abort("Supply a group column with nonmissing values.")
  }
  values <- as.character(x[g$first])
  if (any(as.character(x) != values[g$index]) || anyDuplicated(as.character(unique(x)))) {
    cli::cli_abort("Supply exactly one distinct group per unit.")
  }
  frame <- data.frame(ids, values, stringsAsFactors = FALSE)
  names(frame) <- c(id, group)
  frame
}


subgroup_tables <- function(ann, human, joined, g, fields, level, boot, conf, seed,
                            threshold, group, data) {
  frame <- group_frame(ann, g, group, data)
  id <- g$meta$id_col
  ids <- frame[[id]]
  values <- frame[[group]]
  groups <- unique(values)
  parts <- lapply(groups, function(label) {
    keep <- values == label
    rows <- keep[g$index]
    subset <- ann[rows, , drop = FALSE]
    h <- if (!is.null(human)) {
      human[as.character(human[[id]]) %in% as.character(ids[keep]), , drop = FALSE]
    }
    j <- if (!is.null(joined)) joined[rows, , drop = FALSE]
    tab <- reliability_tables(subset, h, j, measurement_groups(subset), fields, level, boot,
                              conf, seed, threshold, grouped = TRUE)
    for (type in c("summary", "per_class", "confusion")) {
      tab[[type]] <- tibble::add_column(tab[[type]], group = label, .before = 1)
    }
    names(tab$agreement) <- paste(label, fields, sep = " / ")
    tab
  })
  combine <- function(key) dplyr::bind_rows(lapply(parts, `[[`, key))
  s <- combine("summary")
  s$resolution <- 1 - s$unresolved / s$units
  s$review_coverage <- s$reviewed / s$units
  s$comparison_coverage <- s$compared / s$units
  s$diagnostic <- vapply(seq_len(nrow(s)), function(i) {
    notes <- c(
      if (is.na(s$alpha[i])) "Alpha undefined.",
      if (s$unresolved[i]) "Unresolved predictions.",
      if (s$missing_reviews[i]) "Missing reviews.",
      if (!s$compared[i]) "No comparisons." else if (s$compared[i] < 30) "Fewer than 30 comparisons."
    )
    if (length(notes)) paste(notes, collapse = " ") else NA_character_
  }, character(1))
  list(summary = s, per_class = combine("per_class"), confusion = combine("confusion"),
       agreement = do.call(c, lapply(parts, `[[`, "agreement")), group_by = group, group_data = frame)
}
