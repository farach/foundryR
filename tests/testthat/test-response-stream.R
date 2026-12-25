test_that("stream callbacks receive decoded events and return the ordinary response tibble", {
  setup_mock_env()
  events <- list(
    list(type = "response.output_text.delta", delta = "A"),
    list(type = "response.completed", response = mock_response_api_response('{"a":1}'))
  )
  seen <- list()
  local_mocked_bindings(foundry_stream_response = function(req, on_event) {
    expect_true(req$body$data$stream)
    expect_equal(req$body$data$text$verbosity, "low")
    expect_equal(req$body$data$text$format$type, "json_object")
    pos <- 0L
    foundry_read_events(function() {
      pos <<- pos + 1L
      list(data = jsonlite::toJSON(events[[pos]], auto_unbox = TRUE))
    }, on_event)
  })
  result <- foundry_response(
    "JSON please", verbosity = "low", text_format = list(type = "json_object"),
    on_event = function(x) seen[[length(seen) + 1L]] <<- x
  )
  expect_equal(result$structured[[1]]$a, 1L)
  expect_identical(seen[[1]]$delta, "A")
  expect_identical(seen[[2]]$type, "response.completed")
  expect_identical(result$total_tokens, 30L)
  expect_error(foundry_response("x", verbosity = "long"), "verbosity")
  expect_error(foundry_response("x", on_event = 1), "function")
})

test_that("incomplete, failed and truncated streams have distinct outcomes", {
  read <- function(data) foundry_read_events(function() list(data = data), NULL)
  expect_error(read("[DONE]"), "before a final response")
  expect_error(foundry_read_events(function() NULL, NULL), "before a final response")
  expect_error(read('{"type":"error","message":"overloaded"}'), "overloaded")
  expect_error(read('{"type":"response.failed","response":{"error":{"message":"busy"}}}'), "busy")
  expect_error(read('{"type":"response.completed"}'), "no response")
  incomplete <- read('{"type":"response.incomplete","response":{"status":"incomplete"}}')
  expect_identical(incomplete$status, "incomplete")
  expect_identical(foundry_parse_response(list(output_text = "ok"))$output_text, "ok")
})

test_that("compaction preserves opaque output items and sends the correct resource path", {
  setup_mock_env()
  items <- list(list(type = "compaction", encrypted_content = "opaque"))
  local_mocked_bindings(foundry_perform = function(req) {
    expect_match(req$url, "/openai/v1/responses/compact$")
    expect_equal(req$body$data$previous_response_id, "resp_1")
    expect_equal(req$body$data$instructions, "Keep the labels")
    expect_null(req$body$data$input)
    expect_equal(req$body$data$prompt_cache_key, "key")
    list(id = "cmp", output = items, usage = list(total_tokens = 10L))
  })
  result <- foundry_response_compact(
    previous_response_id = "resp_1", instructions = "Keep the labels",
    prompt_cache_key = "key"
  )
  expect_identical(result$output[[1]], items)
  expect_equal(result$total_tokens, 10L)
  expect_error(foundry_response_compact(), "Supply")
})

test_that("parallel requests retain their own input and share only per-call configuration", {
  setup_mock_env()
  project <- "https://example.services.ai.azure.com/api/projects/demo"
  schema <- foundry_schema(label = schema_string())
  captured <- list()
  local_mocked_bindings(foundry_req_perform_many = function(reqs, ...) {
    captured <<- reqs
    lapply(reqs, function(req) mock_httr2_response(list(
      status = "completed", output_text = '{"label":"A"}'
    )))
  })
  out <- foundry_extract(
    c("a", NA, "b"), schema, project_endpoint = project, token = "token",
    verbosity = "medium", reasoning = list(effort = "low")
  )
  expect_identical(out$label, c("A", NA_character_, "A"))
  expect_equal(vapply(captured, function(x) x$body$data$input, ""), c("a", "b"))
  for (req in captured) {
    expect_equal(req$url, paste0(project, "/openai/v1/responses"))
    expect_identical(request_header(req, "Authorization"), "Bearer token")
    expect_false("project_endpoint" %in% names(req$body$data))
    expect_identical(req$body$data$text$verbosity, "medium")
    expect_identical(req$body$data$text$format$type, "json_schema")
    expect_identical(req$body$data$reasoning$effort, "low")
    expect_false(req$body$data$store)
  }
  expect_error(foundry_extract("a", schema, stream = TRUE), "streaming")
  expect_error(foundry_extract("a", schema, project_endpoint = project, endpoint = "resource"),
               "only one")
  plain <- httr2::request("https://example.com")
  requests <- foundry_input_requests(plain, list(model = "test"), list("first", "next"))
  expect_identical(requests[[1]]$body$data, list(model = "test", input = "first"))
  expect_identical(requests[[2]]$body$data$input, "next")
})
