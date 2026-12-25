#' List or retrieve models available to a Foundry resource
#'
#' List the models that the Microsoft Foundry v1 data-plane API reports for
#' your resource, or retrieve metadata for one model. The list covers models
#' the resource can use, including models you have not deployed, so it is not a
#' list of your deployments. The `model` argument of [foundry_response()] and
#' other v1 helpers takes a deployment name, which you choose when you deploy a
#' model; use [foundry_deployments()] to see the names in a project.
#'
#' @param model Character. Optional model name to retrieve.
#' @param api_key Character. Optional API key override.
#' @param token Character. Optional bearer token override.
#' @param endpoint Character. Optional endpoint override.
#' @param api_version Character. Optional API version query value.
#'
#' @return A tibble with model metadata, the original `raw_model` list-column,
#'   service `status`, `lifecycle_status`, and `inference_retirement` in UTC.
#'   The latter is the resource's reported `deprecation.inference` value.
#'   Check the published Microsoft schedule too, as dates can differ.
#' @export
#'
#' @examples
#' \dontrun{
#' # Requires a configured Azure endpoint and credentials.
#' foundry_models()
#' foundry_models("gpt-5-nano")
#' }
foundry_models <- function(model = NULL,
                           api_key = NULL,
                           token = NULL,
                           endpoint = NULL,
                           api_version = NULL) {
  path <- "models"
  if (!is.null(model)) {
    foundry_check_character_scalar(model, "model")
    path <- paste0("models/", model)
  }

  req <- foundry_build_v1_request(
    path = path,
    method = "GET",
    api_key = api_key,
    token = token,
    endpoint = endpoint,
    api_version = api_version
  )

  result <- foundry_perform(req)
  foundry_parse_models(result)
}


foundry_parse_models <- function(result) {
  models <- result$data %||% list(result)
  created <- vapply(models, function(x) {
    as.numeric(x[["created"]] %||% x$created_at %||% NA_real_)
  }, numeric(1), USE.NAMES = FALSE)
  retirement <- vapply(models, function(x) {
    as.numeric(x$deprecation$inference %||% NA_real_)
  }, numeric(1), USE.NAMES = FALSE)

  tibble::tibble(
    id = foundry_catalog_field(models, "id"),
    object = foundry_catalog_field(models, "object"),
    created = as.POSIXct(created, origin = "1970-01-01", tz = "UTC"),
    owned_by = foundry_catalog_field(models, "owned_by"),
    raw_model = unname(models),
    status = foundry_catalog_field(models, "status"),
    lifecycle_status = foundry_catalog_field(models, "lifecycle_status"),
    inference_retirement = as.POSIXct(retirement, origin = "1970-01-01", tz = "UTC")
  )
}


foundry_catalog_field <- function(rows, field) {
  vapply(rows, function(x) x[[field]] %||% NA_character_, character(1), USE.NAMES = FALSE)
}


#' List or retrieve deployments in a Microsoft Foundry project
#'
#' Use the returned `name` as the deployment argument `model` in inference
#' calls. Several deployments can share the same base model and version.
#' [foundry_models()] lists the resource catalog, including undeployed models.
#'
#' @param name Character. Retrieve one deployment by its assigned name. Omit
#'   to list the project's deployments, following continuation links.
#' @param model_name,model_publisher,deployment_type Character. Optional
#'   server-side list filters for the base model, publisher, and deployment
#'   type (for example, `"ModelDeployment"`). Omit when retrieving by name.
#' @param project_endpoint Character. Project URL, defaulting to the configured
#'   project endpoint.
#' @param api_version Character. Project API version.
#' @inheritParams foundry_models
#' @return A tibble with deployment name, type, model name, version, publisher,
#'   SKU, capacity, capabilities and the original deployment object.
#' @references <https://learn.microsoft.com/azure/foundry/reference/rest/deployments-list>
#' @export
#' @examples
#' \dontrun{
#' # Requires a Microsoft Foundry project endpoint and credentials.
#' deployed <- foundry_deployments()
#' deployed[, c("name", "model_name", "model_version", "sku")]
#' foundry_deployments(model_name = "text-embedding-3-small")
#' }
foundry_deployments <- function(name = NULL,
                                model_name = NULL,
                                model_publisher = NULL,
                                deployment_type = NULL,
                                project_endpoint = NULL,
                                api_key = NULL,
                                token = NULL,
                                api_version = "v1") {
  filters <- list(modelName = model_name, modelPublisher = model_publisher,
                  deploymentType = deployment_type)
  filters <- Filter(Negate(is.null), filters)
  path <- "deployments"
  if (!is.null(name)) {
    foundry_check_character_scalar(name, "name")
    if (length(filters)) {
      cli::cli_abort("List filters cannot be combined with {.arg name}.")
    }
    if (name %in% c(".", "..") || grepl("[/\\\\]", name)) {
      cli::cli_abort("{.arg name} must be a single deployment name.")
    }
    path <- paste0(path, "/", curl::curl_escape(name))
  }
  for (key in names(filters)) foundry_check_character_scalar(filters[[key]], key)
  req <- foundry_build_project_request(
    path, method = "GET", endpoint = project_endpoint,
    api_key = api_key, token = token, api_version = api_version
  )
  if (length(filters)) req <- httr2::req_url_query(req, !!!filters)
  if (!is.null(name)) {
    return(foundry_deployment_table(list(foundry_perform(req))))
  }

  pages <- list()
  seen <- character()
  base <- sub("[?].*$", "", req$url)
  repeat {
    seen <- c(seen, req$url)
    page <- foundry_perform(req)
    if (!is.list(page$value) || is.null(page$value)) {
      cli::cli_abort("Expected a deployment list in the project's response.")
    }
    pages[[length(pages) + 1L]] <- page$value
    link <- page$nextLink
    if (is.null(link) || identical(link, "")) break
    foundry_check_character_scalar(link, "nextLink")
    # Never send the original project's credentials to an arbitrary nextLink.
    if (startsWith(link, "?")) link <- paste0(base, link)
    if (!startsWith(link, paste0(base, "?")) || link %in% seen) {
      cli::cli_abort("Unexpected or repeated deployment continuation URL.")
    }
    req <- httr2::req_url(req, link)
  }
  foundry_deployment_table(do.call(c, pages) %||% list())
}


foundry_deployment_table <- function(rows) {
  tibble::tibble(
    name = foundry_catalog_field(rows, "name"),
    type = foundry_catalog_field(rows, "type"),
    model_name = foundry_catalog_field(rows, "modelName"),
    model_version = foundry_catalog_field(rows, "modelVersion"),
    model_publisher = foundry_catalog_field(rows, "modelPublisher"),
    sku = foundry_catalog_field(lapply(rows, "[[", "sku"), "name"),
    capacity = vapply(rows, function(x) x$sku$capacity %||% NA_real_, numeric(1)),
    capabilities = lapply(rows, "[[", "capabilities"),
    raw_deployment = rows
  )
}
