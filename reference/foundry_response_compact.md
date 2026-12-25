# Compact a conversation for a subsequent Responses API call

**\[experimental\]**

Submit input items or a stored response ID to the resource's
`/openai/v1/responses/compact` endpoint. Support depends on the
deployment. Preserve the entire returned item list, including encrypted
content. Compaction is a separate inference request and can incur
charges.

## Usage

``` r
foundry_response_compact(
  input = NULL,
  model = NULL,
  previous_response_id = NULL,
  instructions = NULL,
  api_key = NULL,
  token = NULL,
  endpoint = NULL,
  ...
)
```

## Arguments

- input:

  Character scalar or list. The user input for the response. A character
  scalar is sent directly. A list can contain Responses API input items
  for advanced use cases.

- model:

  Character. The model deployment name. Defaults to the
  `AZURE_FOUNDRY_MODEL` environment variable.

- previous_response_id:

  Character. Optional response ID to continue a stored conversation.

- instructions:

  Character. Optional system/developer instructions.

- api_key:

  Character. Optional API key override.

- token:

  Character. Optional bearer token override for this call.

- endpoint:

  Character. Optional resource endpoint override.

- ...:

  Additional named compaction request fields.

## Value

One row with `response_id`, `created_at`, an `output` list-column, token
counts, and `raw_response`. Append the next user message to
`output[[1]]` and pass the result to
[`foundry_response()`](https://farach.github.io/foundryR/reference/foundry_response.md).

## References

<https://learn.microsoft.com/azure/foundry/reference/rest/compactconversation>

## Examples

``` r
if (FALSE) { # \dontrun{
# Requires a configured resource and a deployment supporting compaction.
compact <- foundry_response_compact(input = "We are comparing two courses.")
items <- c(compact$output[[1]], list(list(role = "user", content = "What is the topic?")))
foundry_response(items, store = FALSE, reasoning_effort = "minimal")
} # }
```
