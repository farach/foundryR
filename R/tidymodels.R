#' Foundry Embedding Recipe Step
#'
#' Create text embeddings using a Microsoft Foundry model as part of a tidymodels
#' recipe. This step converts text columns into embedding features for downstream
#' modeling tasks such as classification, regression, or clustering.
#'
#' @param recipe A recipe object. The step will be added to the sequence of
#'   operations for this recipe.
#' @param ... One or more text column selectors. See [recipes::selections()] for
#'   details on how to specify columns. Only columns containing character,
#'   string, or factor data types are supported.
#' @param role Character. Role for the new embedding variables.
#'   Default: `"predictor"`.
#' @param trained Logical. Internal use only. Indicates whether the step has been
#'   trained.
#' @param model Character. The deployment name of a Microsoft Foundry embedding
#'   model (e.g., "text-embedding-ada-002", "text-embedding-3-small"). If `NULL`,
#'   defaults to the `AZURE_FOUNDRY_EMBED_MODEL` environment variable.
#' @param dimensions Integer or NULL. The number of dimensions for the output
#'   embeddings. Only supported by some models (e.g., text-embedding-3-*).
#'   If `NULL`, uses the model's default dimensionality.
#' @param prefix Character. Prefix for the new embedding column names.
#'   Default: `"emb_"`. Columns will be named `{prefix}{original_col}_{1}`,
#'   `{prefix}{original_col}_{2}`, etc.
#' @param keep_original Logical. Should the original text column(s) be retained?
#'   Default: `FALSE`.
#' @param cache Character. Embedding cache mode. `"none"` (default) always calls
#'   the API; `"disk"` caches each text's embedding on disk (keyed on the text,
#'   model, and dimensions) so cross-validation folds and repeated bakes reuse
#'   embeddings instead of re-calling the API.
#' @param cache_dir Character. Directory for the disk cache. Defaults to a
#'   package-specific directory inside [tempdir()], lasting only for the current
#'   R session. Supply a directory explicitly to persist embeddings across
#'   sessions. Clear it with [foundry_cache_clear()].
#' @param columns Character vector. Internal use only. Stores column names after
#'   training.
#' @param skip Logical. Should the step be skipped when the recipe is baked?
#'   While all operations are baked when [recipes::prep()] is run, some
#'   operations may not be applicable to new data (e.g., processing the
#'   outcome variable). Default: `FALSE`.
#' @param id Character. Unique identifier for this step. Automatically generated
#'   if not provided.
#'
#' @return An updated recipe object with the new step appended to the sequence
#'   of existing steps.
#'
#' @details
#' This step uses [foundry_embed()] to generate embeddings for each text column
#' specified. During the `bake` phase, each text value is sent to the Azure AI
#' Foundry API, and the resulting embedding vector is expanded into multiple
#' numeric columns.
#'
#' ## Column naming
#' For a text column named `"description"` with 1536-dimensional embeddings and
#' the default prefix `"emb_"`, the output columns will be named:
#' `emb_description_1`, `emb_description_2`, ..., `emb_description_1536`.
#'
#' ## Handling failures
#' If an embedding request fails for a particular row (e.g., due to API errors),
#' the corresponding embedding columns will be filled with `NA` values for that
#' row.
#'
#' ## Performance considerations
#' Embedding generation requires API calls for each unique text value. For large
#' datasets or resampling, consider:
#' - Setting `cache = "disk"` so repeated bakes and cross-validation folds reuse
#'   embeddings instead of re-calling the API
#' - Using `skip = TRUE` during cross-validation to avoid redundant API calls
#' - Using batch processing strategies for very large datasets
#'
#' @export
#'
#' @examples
#' \donttest{
#' # Loading the optional modeling packages can take more than five seconds.
#' if (requireNamespace("recipes", quietly = TRUE)) {
#' df <- data.frame(
#'   text = c("Hello world", "Machine learning is great", "R is awesome"),
#'   category = c("greeting", "tech", "tech")
#' )
#'
#' rec <- recipes::recipe(~ text, data = df) |>
#'   step_foundry_embed(text, model = "text-embedding-ada-002")
#' rec
#' }
#' }
#'
#' \dontrun{
#' # Requires recipes, an Azure embedding deployment, endpoint, and credentials.
#' df <- data.frame(text = c("Hello world", "Machine learning is great"))
#' rec <- recipes::recipe(~ text, data = df) |>
#'   step_foundry_embed(
#'     text, model = "text-embedding-3-small", dimensions = 256,
#'     cache = "disk", cache_dir = file.path(tempdir(), "example-embeddings")
#'   )
#' prepped <- recipes::prep(rec, training = df)
#' baked <- recipes::bake(prepped, new_data = df)
#' foundry_cache_clear(file.path(tempdir(), "example-embeddings"))
#' }
#'
#' @seealso [foundry_embed()] for the underlying embedding function,
#'   [recipes::recipe()] for creating recipes,
#'   [recipes::prep()] and [recipes::bake()] for processing recipes.
#'
#' @family preprocessing steps
step_foundry_embed <- function(
  recipe,
  ...,
  role = "predictor",
  trained = FALSE,
  model = NULL,
  dimensions = NULL,
  prefix = "emb_",
  keep_original = FALSE,
  cache = c("none", "disk"),
  cache_dir = NULL,
  columns = NULL,
  skip = FALSE,
  id = NULL
) {
  if (!requireNamespace("recipes", quietly = TRUE)) {
    stop(
      "Package 'recipes' required. Install with: install.packages('recipes')",
      call. = FALSE
    )
  }
  if (is.null(id)) {
    id <- recipes::rand_id("foundry_embed")
  }

  cache <- rlang::arg_match(cache)

  recipes::add_step(
    recipe,
    step_foundry_embed_new(
      terms = recipes::ellipse_check(...),
      role = role,
      trained = trained,
      model = model,
      dimensions = dimensions,
      prefix = prefix,
      keep_original = keep_original,
      cache = cache,
      cache_dir = cache_dir,
      columns = columns,
      embedding_state = new.env(parent = emptyenv()),
      skip = skip,
      id = id
    )
  )
}


#' Internal constructor for step_foundry_embed
#'
#' @param terms The terms from the recipe step
#' @param role Role for new variables
#' @param trained Whether the step has been trained
#' @param model Model deployment name
#' @param dimensions Number of embedding dimensions
#' @param prefix Column name prefix
#' @param keep_original Whether to keep original columns
#' @param columns Column names (after training)
#' @param skip Whether to skip during baking
#' @param id Unique step identifier
#'
#' @return A step_foundry_embed object
#' @noRd
step_foundry_embed_new <- function(
  terms,
  role,
  trained,
  model,
  dimensions,
  prefix,
  keep_original,
  cache,
  cache_dir,
  columns,
  embedding_state,
  skip,
  id
) {
  recipes::step(
    subclass = "foundry_embed",
    terms = terms,
    role = role,
    trained = trained,
    model = model,
    dimensions = dimensions,
    prefix = prefix,
    keep_original = keep_original,
    cache = cache,
    cache_dir = cache_dir,
    columns = columns,
    embedding_state = embedding_state %||% new.env(parent = emptyenv()),
    skip = skip,
    id = id
  )
}


#' Prepare the Foundry embedding step
#'
#' @param x A `step_foundry_embed` object
#' @param training A tibble containing the training data
#' @param info A tibble with column metadata
#' @param ... Not used
#'
#' @return An updated `step_foundry_embed` object with `trained = TRUE`
#' @exportS3Method recipes::prep
prep.step_foundry_embed <- function(x, training, info = NULL, ...) {
  col_names <- recipes::recipes_eval_select(x$terms, training, info)
  model <- x$model %||% Sys.getenv("AZURE_FOUNDRY_EMBED_MODEL")
  if (identical(model, "")) {
    cli::cli_abort(c(
      "Embedding model/deployment name is required when preparing {.fn step_foundry_embed}.",
      "i" = "Specify {.arg model} or set the {.envvar AZURE_FOUNDRY_EMBED_MODEL} environment variable."
    ))
  }

  # Validate that selected columns are text-like
  recipes::check_type(
    training[, col_names, drop = FALSE],
    types = c("string", "character", "factor", "nominal")
  )

  step_foundry_embed_new(
    terms = x$terms,
    role = x$role,
    trained = TRUE,
    model = model,
    dimensions = x$dimensions,
    prefix = x$prefix,
    keep_original = x$keep_original,
    cache = x$cache %||% "none",
    cache_dir = x$cache_dir,
    columns = col_names,
    embedding_state = x$embedding_state,
    skip = x$skip,
    id = x$id
  )
}


#' Apply the Foundry embedding step to new data
#'
#' @param object A trained `step_foundry_embed` object
#' @param new_data A tibble to apply the step to
#' @param ... Not used
#'
#' @return A tibble with embedding columns added (and optionally original
#'   text columns removed)
#' @exportS3Method recipes::bake
bake.step_foundry_embed <- function(object, new_data, ...) {
  col_names <- object$columns
  cache <- object$cache %||% "none"
  cache_dir <- object$cache_dir

  for (col_name in col_names) {
    # Convert factor to character (recipes formula interface converts char to factor)
    text_data <- as.character(new_data[[col_name]])
    text_data[text_data == ""] <- NA_character_

    # Generate embeddings (one array call per API request, disk cache optional)
    embeddings <- foundry_embed_cached(
      text = text_data,
      model = object$model,
      dimensions = object$dimensions,
      cache = cache,
      cache_dir = cache_dir
    )

    valid_idx <- vapply(
      embeddings,
      function(e) !is.null(e) && length(e) > 0,
      logical(1)
    )
    n_failed <- sum(!valid_idx)
    if (n_failed > 0L && any(valid_idx)) {
      cli::cli_warn(
        "{n_failed} row{?s} failed to embed for column {.field {col_name}}."
      )
    }

    if (!any(valid_idx)) {
      cli::cli_abort(
        "No valid embeddings generated for column {.field {col_name}}."
      )
    }

    # Build the embedding matrix in one shot instead of a per-scalar fill loop.
    n_dims <- length(embeddings[[which(valid_idx)[1]]])
    object$embedding_state <- object$embedding_state %||% new.env(parent = emptyenv())
    object$embedding_state$n_dims <- n_dims
    emb_matrix <- matrix(NA_real_, nrow = length(text_data), ncol = n_dims)
    emb_matrix[valid_idx, ] <- do.call(rbind, embeddings[valid_idx])

    emb_col_names <- paste0(object$prefix, col_name, "_", seq_len(n_dims))
    colnames(emb_matrix) <- emb_col_names
    new_data <- dplyr::bind_cols(new_data, tibble::as_tibble(emb_matrix))

    # Remove original text column if not keeping
    if (!object$keep_original) {
      new_data[[col_name]] <- NULL
    }
  }

  new_data
}


foundry_cache_dir <- function(cache_dir = NULL) {
  cache_dir <- cache_dir %||% file.path(tempdir(), "foundryR", "cache")
  foundry_check_character_scalar(cache_dir, "cache_dir")
  cache_dir
}


foundry_embed_cached <- function(
  text,
  model,
  dimensions,
  cache = "none",
  cache_dir = NULL
) {
  invalid <- is.na(text) | text == ""
  embeddings <- vector("list", length(text))

  if (!identical(cache, "disk")) {
    valid_idx <- which(!invalid)
    if (length(valid_idx) == 0L) {
      return(embeddings)
    }
    result <- foundry_embed(
      text = text[valid_idx],
      model = model,
      dimensions = dimensions
    )
    embeddings[valid_idx] <- result$embedding
    return(embeddings)
  }

  cache_dir <- foundry_cache_dir(cache_dir)
  if (
    !dir.exists(cache_dir) &&
      !dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
  ) {
    cli::cli_abort(
      "Could not create embedding cache directory: {.path {cache_dir}}."
    )
  }

  valid_idx <- which(!invalid)
  if (length(valid_idx) == 0L) {
    return(embeddings)
  }
  unique_text <- unique(text[valid_idx])
  unique_embeddings <- vector("list", length(unique_text))
  endpoint <- foundry_get_endpoint(required = FALSE) %||% ""
  keys <- vapply(
    unique_text,
    function(t) rlang::hash(list(t, model, endpoint, dimensions)),
    character(1)
  )
  paths <- file.path(cache_dir, paste0(keys, ".rds"))

  cached <- file.exists(paths)
  for (i in which(cached)) {
    unique_embeddings[i] <- list(readRDS(paths[[i]]))
  }

  missing_idx <- which(!cached)
  if (length(missing_idx) > 0) {
    fetched <- foundry_embed(
      text = unique_text[missing_idx],
      model = model,
      dimensions = dimensions
    )
    fetched_by_text <- stats::setNames(fetched$embedding, fetched$text)
    for (i in missing_idx) {
      emb <- fetched_by_text[[unique_text[[i]]]]
      unique_embeddings[i] <- list(emb)
      if (!is.null(emb) && length(emb) > 0) {
        saveRDS(emb, paths[[i]])
      }
    }
  }

  embeddings[valid_idx] <- unique_embeddings[match(text[valid_idx], unique_text)]
  embeddings
}


#' Clear the foundryR embedding cache
#'
#' By default delete cached embeddings written by [step_foundry_embed()].
#' For persistent annotation entries, explicitly pass a codebook or
#' `type = "annotations"`. Unrelated files are left alone.
#'
#' @param codebook Optional [foundry_codebook()] to clear by hash.
#' @param type Either `"embeddings"` (the default without a codebook)
#'   or `"annotations"`.
#'
#' @param cache_dir Character. Cache directory. Defaults to the session's
#'   temporary embedding cache. Supply the same explicit directory used by
#'   [step_foundry_embed()] to clear a persistent cache.
#'
#' @return Invisibly, the number of cache files removed.
#' @export
#'
#' @examples
#' local({
#'   cache_dir <- tempfile("foundryR-cache-")
#'   dir.create(cache_dir)
#'   on.exit(unlink(cache_dir, recursive = TRUE))
#'   saveRDS(c(1, 0, 0), file.path(cache_dir, "example.rds"))
#'   foundry_cache_clear(cache_dir)
#' })
foundry_cache_clear <- function(cache_dir = NULL, codebook = NULL,
                                type = if (is.null(codebook)) "embeddings" else "annotations") {
  type <- match.arg(type, c("embeddings", "annotations"))
  if (type == "annotations") {
    files <- annotation_cache_files(cache_dir, codebook)
    return(invisible(sum(file.remove(files))))
  }
  if (!is.null(codebook)) cli::cli_abort("Codebooks apply only to annotations.")
  cache_dir <- foundry_cache_dir(cache_dir)
  if (!dir.exists(cache_dir)) {
    return(invisible(0L))
  }
  files <- list.files(cache_dir, pattern = "\\.rds$", full.names = TRUE)
  removed <- sum(file.remove(files))
  cli::cli_inform(
    "Removed {removed} cached embedding{?s} from {.path {cache_dir}}."
  )
  invisible(removed)
}


#' Print method for step_foundry_embed
#'
#' @param x A `step_foundry_embed` object
#' @param width Maximum width for printing
#' @param ... Not used
#'
#' @return Invisibly returns `x`
#' @export
print.step_foundry_embed <- function(
  x,
  width = max(20, options()$width - 30),
  ...
) {
  title <- "Foundry embeddings for "

  if (recipes::is_trained(x)) {
    recipes::print_step(x$columns, x$terms, x$trained, title, width)
  } else {
    recipes::print_step(NULL, x$terms, x$trained, title, width)
  }

  invisible(x)
}


#' Tidy method for step_foundry_embed
#'
#' @param x A `step_foundry_embed` object
#' @param ... Not used
#'
#' @return A tibble with columns: `terms`, `model`, `dimensions`, `id`
#' @rdname step_foundry_embed
#' @importFrom generics tidy
#' @exportS3Method generics::tidy
tidy.step_foundry_embed <- function(x, ...) {
  dimensions <- x$dimensions %||% x$embedding_state$n_dims %||% NA_integer_
  if (recipes::is_trained(x)) {
    res <- tibble::tibble(
      terms = x$columns,
      model = x$model %||% NA_character_,
      dimensions = dimensions
    )
  } else {
    term_names <- recipes::sel2char(x$terms)
    res <- tibble::tibble(
      terms = term_names,
      model = x$model %||% NA_character_,
      dimensions = dimensions
    )
  }
  res$id <- x$id
  res
}


#' Required packages for step_foundry_embed
#'
#' @param x A `step_foundry_embed` object
#' @param ... Not used
#'
#' @return A character vector of required package names
#' @exportS3Method recipes::required_pkgs
required_pkgs.step_foundry_embed <- function(x, ...) {
  c("foundryR")
}
