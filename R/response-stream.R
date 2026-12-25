foundry_stream_response <- function(req, on_event) {
  resp <- httr2::req_perform_connection(req)
  on.exit(close(resp), add = TRUE)
  foundry_read_events(function() httr2::resp_stream_sse(resp), on_event)
}


foundry_read_events <- function(read_event, on_event) {
  repeat {
    event <- read_event()
    if (is.null(event) || identical(event$data, "[DONE]")) {
      cli::cli_abort("The stream ended before a final response arrived.")
    }
    item <- jsonlite::parse_json(event$data, simplifyVector = FALSE)
    type <- item$type %||% event$event
    if (!is.null(on_event)) on_event(item)
    if (identical(type, "error") || identical(type, "response.failed")) {
      message <- item$response$error$message %||% item$error$message %||%
        item$message %||% "Unknown service error."
      cli::cli_abort("Response stream failed: {message}")
    }
    if (identical(type, "response.completed") || identical(type, "response.incomplete")) {
      if (!is.list(item$response) || is.null(item$response)) {
        cli::cli_abort("The final stream event contained no response.")
      }
      return(item$response)
    }
  }
}


#' Compact a conversation for a subsequent Responses API call
#'
#' @description
#' `r lifecycle::badge("experimental")`
#'
#' Submit input items or a stored response ID to the resource's
#' `/openai/v1/responses/compact` endpoint. Support depends on the deployment.
#' Preserve the entire returned item list, including encrypted content.
#' Compaction is a separate inference request and can incur charges.
#'
#' @inheritParams foundry_response
#' @param ... Additional named compaction request fields.
#' @return One row with `response_id`, `created_at`, an `output` list-column,
#'   token counts, and `raw_response`. Append the next user message to
#'   `output[[1]]` and pass the result to [foundry_response()].
#' @references <https://learn.microsoft.com/azure/foundry/reference/rest/compactconversation>
#' @export
#' @examples
#' \dontrun{
#' # Requires a configured resource and a deployment supporting compaction.
#' compact <- foundry_response_compact(input = "We are comparing two courses.")
#' items <- c(compact$output[[1]], list(list(role = "user", content = "What is the topic?")))
#' foundry_response(items, store = FALSE, reasoning_effort = "minimal")
#' }
foundry_response_compact <- function(input = NULL,
                                     model = NULL,
                                     previous_response_id = NULL,
                                     instructions = NULL,
                                     api_key = NULL,
                                     token = NULL,
                                     endpoint = NULL,
                                     ...) {
  if (is.null(input) && is.null(previous_response_id)) {
    cli::cli_abort("Supply {.arg input} or {.arg previous_response_id}.")
  }
  body <- list(model = foundry_resolve_model(model))
  if (!is.null(input)) body$input <- foundry_validate_response_input(input)
  if (!is.null(previous_response_id)) {
    foundry_check_character_scalar(previous_response_id, "previous_response_id")
    body$previous_response_id <- previous_response_id
  }
  if (!is.null(instructions)) {
    foundry_check_character_scalar(instructions, "instructions")
    body$instructions <- instructions
  }
  dots <- list(...)
  if (length(dots) && (is.null(names(dots)) || any(!nzchar(names(dots))))) {
    cli::cli_abort("Additional body parameters in {.arg ...} must be named.")
  }
  req <- foundry_build_v1_request(
    "responses/compact", body = c(body, dots), api_key = api_key,
    token = token, endpoint = endpoint
  )
  result <- foundry_perform(req)
  if (is.null(result$output) || !is.list(result$output)) {
    cli::cli_abort("The service returned no compacted output items.")
  }
  tibble::tibble(
    response_id = result$id %||% NA_character_,
    created_at = foundry_response_created_at(result$created_at),
    output = list(result$output),
    input_tokens = result$usage$input_tokens %||% NA_integer_,
    output_tokens = result$usage$output_tokens %||% NA_integer_,
    total_tokens = result$usage$total_tokens %||% NA_integer_,
    raw_response = list(result)
  )
}
