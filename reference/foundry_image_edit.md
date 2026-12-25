# Edit an image with Microsoft Foundry

**\[experimental\]**

Use the v1 preview image edits endpoint to edit one or more input images
with a text prompt.

## Usage

``` r
foundry_image_edit(
  image,
  prompt,
  model = NULL,
  mask = NULL,
  n = 1L,
  size = "1024x1024",
  quality = NULL,
  output_format = NULL,
  background = NULL,
  api_key = NULL,
  token = NULL,
  api_version = "preview",
  output_compression = NULL,
  input_fidelity = NULL
)
```

## Arguments

- image:

  Character vector of local image paths.

- prompt:

  Character. Edit instruction.

- model:

  Character. Image model deployment name.

- mask:

  Character. Optional local mask image path.

- n:

  Integer. Number of images to generate.

- size:

  Character. Use `"auto"` or a size such as `"1024x1024"`. GPT-Image-2
  and GPT-Image-2.5 support custom sizes such as `"1536x864"`. Each edge
  must be a multiple of 16 up to 3,840 pixels. The longer edge can be at
  most three times the shorter. Total area must be between 655,360 and
  8,294,400 pixels, inclusive.

- quality:

  Character. Use `"auto"`, `"low"`, `"medium"`, or `"high"`.
  GPT-Image-2.5 also supports `"xhigh"` and `"max"`. Legacy deployments
  used `"standard"` and `"hd"`.

- output_format:

  Character. Optional output format, such as `"png"`, `"jpeg"`, or
  `"webp"`.

- background:

  Character. Optional background mode.

- api_key:

  Character. Optional API key override.

- token:

  Character. Optional bearer token override.

- api_version:

  Character. Optional API version. Defaults to `"preview"`.

- output_compression:

  Integer. Optional v1 compression level from 0 to 100 for `"jpeg"` or
  `"webp"` output.

- input_fidelity:

  Character. Optional `"high"` or `"low"` on supporting deployments such
  as GPT-Image-1.5. Omit for GPT-Image-2.

## Value

A tibble with edited image data and metadata.

## Examples

``` r
if (FALSE) { # \dontrun{
# Requires a configured Azure image endpoint and credentials,
# an image deployment, and your own local input.png image.
foundry_image_edit("input.png", "Make the sky more dramatic", model = "gpt-image-1")
} # }
```
