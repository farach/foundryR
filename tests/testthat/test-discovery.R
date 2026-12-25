test_that("model creation and inference retirement are distinct UTC timestamps", {
  x <- foundry_parse_models(list(data = list(
    list(id = "a", created_at = 10L, status = "succeeded", lifecycle_status = "preview",
         deprecation = list(inference = 100L)),
    list(id = "b", created = 20L)
  )))
  expect_identical(x$id, c("a", "b"))
  expect_equal(as.numeric(x$created), c(10, 20))
  expect_equal(as.numeric(x$inference_retirement), c(100, NA))
  expect_identical(attr(x$inference_retirement, "tzone"), "UTC")
  expect_identical(x$lifecycle_status, c("preview", NA))
  empty <- foundry_parse_models(list(data = list()))
  expect_equal(nrow(empty), 0L)
  expect_identical(names(empty), names(x))
  expect_s3_class(empty$inference_retirement, "POSIXct")
})

test_that("project deployment lookup follows the project cursor and preserves metadata", {
  setup_mock_env()
  project <- "https://example.services.ai.azure.com/api/projects/demo"
  root <- paste0(project, "/deployments")
  urls <- character()
  row <- list(name = "coder", modelName = "example", modelVersion = "001",
              type = "ModelDeployment", modelPublisher = "OpenAI",
              sku = list(name = "GlobalStandard", capacity = 4L),
              capabilities = list(chatCompletion = "true"))
  local_mocked_bindings(foundry_perform = function(req) {
    urls <<- c(urls, req$url)
    expect_identical(req$method, "GET")
    if (length(urls) == 1L) {
      return(list(value = list(row), nextLink = paste0(root, "?cursor=second")))
    }
    if (length(urls) == 2L) return(list(value = list(list(name = "other"))))
    row
  })
  result <- foundry_deployments(model_name = "example", model_publisher = "OpenAI",
                                deployment_type = "ModelDeployment", project_endpoint = project)
  expect_match(urls[1], "api-version=v1")
  expect_match(urls[1], "modelName=example")
  expect_match(urls[1], "modelPublisher=OpenAI")
  expect_match(urls[1], "deploymentType=ModelDeployment")
  expect_identical(urls[2], paste0(root, "?cursor=second"))
  expect_identical(result$name, c("coder", "other"))
  expect_equal(result$capacity, c(4, NA))
  expect_identical(result$capabilities[[1]], row$capabilities)
  one <- foundry_deployments("coder", project_endpoint = project)
  expect_equal(one$raw_deployment[[1]], row)
  expect_identical(urls[3], paste0(root, "/coder?api-version=v1"))
  expect_error(foundry_deployments("coder", model_name = "example"), "filters")
  expect_error(foundry_deployments("../models"), "single deployment")
})

test_that("deployment lists are typed when empty and reject untrusted continuations", {
  setup_mock_env()
  project <- "https://example.services.ai.azure.com/api/projects/demo"
  page <- list(value = list())
  local_mocked_bindings(foundry_perform = function(req) page)
  empty <- foundry_deployments(project_endpoint = project)
  expect_identical(nrow(empty), 0L)
  expect_type(empty$sku, "character")
  expect_type(empty$capabilities, "list")
  for (link in c("https://elsewhere.example/deployments?cursor=abc",
                 paste0(project, "/other?cursor=abc"), "?api-version=v1")) {
    page$nextLink <- link
    expect_error(foundry_deployments(project_endpoint = project), "continuation")
  }
})
