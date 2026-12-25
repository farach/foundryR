# List or retrieve deployments in a Microsoft Foundry project

Use the returned `name` as the deployment argument `model` in inference
calls. Several deployments can share the same base model and version.
[`foundry_models()`](https://farach.github.io/foundryR/reference/foundry_models.md)
lists the resource catalog, including undeployed models.

## Usage

``` r
foundry_deployments(
  name = NULL,
  model_name = NULL,
  model_publisher = NULL,
  deployment_type = NULL,
  project_endpoint = NULL,
  api_key = NULL,
  token = NULL,
  api_version = "v1"
)
```

## Arguments

- name:

  Character. Retrieve one deployment by its assigned name. Omit to list
  the project's deployments, following continuation links.

- model_name, model_publisher, deployment_type:

  Character. Optional server-side list filters for the base model,
  publisher, and deployment type (for example, `"ModelDeployment"`).
  Omit when retrieving by name.

- project_endpoint:

  Character. Project URL, defaulting to the configured project endpoint.

- api_key:

  Character. Optional API key override.

- token:

  Character. Optional bearer token override.

- api_version:

  Character. Project API version.

## Value

A tibble with deployment name, type, model name, version, publisher,
SKU, capacity, capabilities and the original deployment object.

## References

<https://learn.microsoft.com/azure/foundry/reference/rest/deployments-list>

## Examples

``` r
if (FALSE) { # \dontrun{
# Requires a Microsoft Foundry project endpoint and credentials.
deployed <- foundry_deployments()
deployed[, c("name", "model_name", "model_version", "sku")]
foundry_deployments(model_name = "text-embedding-3-small")
} # }
```
