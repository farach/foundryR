test_that("custom resolutions and extended quality work with arbitrary names", {
  setup_mock_env()
  withr::local_envvar(AZURE_FOUNDRY_IMAGE_ENDPOINT = "")
  captured <- NULL
  local_mocked_bindings(foundry_perform = function(req) {
    captured <<- req$body$data
    mock_image_response_b64()
  })
  for (size in c("1536x864", "864x1536", "1024x640", "3840x2160", "1536x512",
                 "auto", "256x256", "512x512", "1024x1792")) {
    foundry_image("test", model = "studio", size = size, quality = "xhigh")
    expect_identical(captured$size, size)
    expect_identical(captured$quality, "xhigh")
  }
  for (size in c("1535x864", "1536x863", "1024x624", "3840x2176", "3856x1600",
                 "1536x496", "3840x1008", "0x0", "1536X864", "1536x864px", NA_character_)) {
    expect_error(foundry_image("test", model = "studio", size = size), "size")
  }
  expect_error(foundry_image("test", model = "studio", n = 1.1), "integer")
  expect_error(foundry_image("test", model = "studio", output_compression = 101), "compression")
  image <- withr::local_tempfile(fileext = ".png")
  writeBin(charToRaw("placeholder"), image)
  foundry_image_edit(image, "test", model = "studio", size = "1280x720",
                     quality = "max", output_format = "jpeg", output_compression = 60)
  expect_equal(captured$output_compression, "60")
  expect_equal(captured$quality, "max")
  expect_equal(captured$size, "1280x720")
  expect_null(captured$input_fidelity)
  foundry_image_edit(image, "test", model = "photo", input_fidelity = "high")
  expect_equal(captured$input_fidelity, "high")
  expect_error(foundry_image_edit(image, "test", model = "studio", size = "1280x721"), "size")
  expect_error(foundry_image_edit(image, "test", model = "studio", input_fidelity = "max"),
               "input_fidelity")
})

test_that("base64 and JSON vector results share the same numeric representation", {
  setup_mock_env()
  values <- c(-0.5, 0.25, 1)
  encoded <- jsonlite::base64_enc(writeBin(values, raw(), size = 4L, endian = "little"))
  response <- mock_httr2_response(list(data = list(
    list(index = 1, embedding = "AAAA"),
    list(index = 2, embedding = as.list(values)),
    list(index = 0, embedding = encoded)
  )))
  captured <- NULL
  local_mocked_bindings(foundry_req_perform_many = function(reqs, ...) {
    captured <<- reqs
    list(response)
  })
  x <- foundry_embed(c("one", "two", "three"), encoding_format = "base64", token = "test")
  expect_identical(captured[[1]]$body$data$encoding_format, "base64")
  expect_identical(request_header(captured[[1]], "Authorization"), "Bearer test")
  expect_identical(x$embedding, list(values, NULL, values))
  expect_identical(x$.error, c(FALSE, TRUE, FALSE))
  expect_identical(x$n_dims, c(3L, NA_integer_, 3L))
  expect_null(x$raw_response[[1]]$data[[1]]$embedding)
  x <- foundry_embed(letters[1:3], api = "deployment", encoding_format = "float")
  expect_null(captured[[1]]$body$data$model)
  expect_identical(captured[[1]]$body$data$encoding_format, "float")
  expect_error(foundry_embed("text", encoding_format = "bytes"), "encoding_format")
  out <- foundry_parse_batch_body(list(data = list(list(embedding = encoded))), "/v1/embeddings")
  expect_identical(out$embedding[[1]], values)
  for (bad in list("", "!!!!", "qQ==", NA_character_, list(), c(Inf, NaN))) {
    expect_null(foundry_decode_embedding(bad))
  }
})
