# Microsoft Foundry API review for foundryR 1.1.0

Reviewed December 25, 2026 against `cc954d4`, the previous tip of `main`.

## Choosing a deployment

The resource catalog returned 524 entries. The project returned nine deployments, including multiple deployments of the same base model. A catalog entry alone cannot establish that a deployment exists or that it accepts interactive requests.

- [List deployments](https://learn.microsoft.com/azure/foundry/reference/rest/deployments-list) and [get a deployment](https://learn.microsoft.com/azure/foundry/reference/rest/deployments-get) are project operations. `foundry_deployments()` sends the project API version and supports the three list filters. Use the returned name for inference. Keep the version and SKU with a research record.
- `foundry_models()` reads both creation timestamp spellings and exposes status, lifecycle and `deprecation.inference`. The latter comes from the resource and can lag a published change.

### Retirement checks

The [Microsoft schedule](https://learn.microsoft.com/azure/foundry/openai/concepts/model-retirement-schedule) and the configured resource's version-specific model records agreed on the following dates, except for GPT-Image-2.

| Model version | Published date | Resource date | Maintenance decision |
|---|---|---|---|
| GPT-5 nano, 2025-08-07 | 2027-02-09 | 2027-02-09 | Keep the existing reminder ID for [issue 20](https://github.com/farach/foundryR/issues/20). |
| GPT-5 mini, 2025-08-07 | 2027-07-13 | 2027-07-13 | Track the evaluation judge separately. |
| Whisper 001 | 2027-02-26 | 2027-02-26 | Correct the stale December date in help and articles. |
| GPT-Image-2, 2026-04-21 | 2027-03-01 | 2027-10-21 | Schedule the reminder against March 1 and recheck before migration. |
| text-embedding-3-small, 1 | 2028-02-09 | 2028-02-09 | Retain the reminder. |

The local Azure CLI could not decrypt its cached login. The resource checks used the configured data-plane credentials. These are separate from regional management-plane verification. No deployments were provisioned or renamed. The recorded examples retain their actual model names. Re-record affected examples when successor deployments are available.

## Changes to request and response handling

| Area | Decision and evidence |
|---|---|
| [Responses](https://learn.microsoft.com/azure/foundry/openai/how-to/responses) and [request fields](https://learn.microsoft.com/azure/foundry/reference/rest/create-response) | Expose decoded streaming events and parse the service's terminal response through the usual tibble parser. Preserve structured format when adding verbosity. Reject unfinished streams. Explicitly route project extraction. |
| [Compaction](https://learn.microsoft.com/azure/foundry/reference/rest/compactconversation) | Preserve the complete item sequence for the next turn. A live compacted turn completed with minimal reasoning effort after the original follow-up failed to complete within the configured output budget. |
| [Embeddings](https://learn.microsoft.com/rest/api/microsoft-foundry/azureopenai/embeddings) | Keep the existing default and allow explicit float or base64. Decode the binary format to numbers. Live requests verified ordering and numeric agreement within 0.00001 across multiple batches. |
| [Image generation](https://learn.microsoft.com/azure/foundry/openai/how-to/dall-e) and [edits](https://learn.microsoft.com/azure/foundry/reference/rest/images-create-image-edit-multipart-images-create-image-edit-json) | Validate dimensions before sending. Support GPT-Image-2.5 quality settings and optional edit fields. Deployment names are arbitrary, so the service decides model compatibility. Retain the legacy DALL-E arguments without new warnings in this minor release. |
| [Azure OpenAI v1](https://learn.microsoft.com/azure/foundry/openai/api-version-lifecycle) | Preserve resource and project token audiences. API-key success does not verify Entra token audiences. No default audience change for [issue 13](https://github.com/farach/foundryR/issues/13). |
| [Speech](https://learn.microsoft.com/azure/ai-services/speech-service/mai-transcribe) | MAI-Transcribe-2.5 uses the enhanced-mode model selector that the client already passes through. Check regional availability before opting in. Standard fast transcription remains the default. |
| [Agent Service](https://learn.microsoft.com/azure/foundry/agents/how-to/migrate), [Batch](https://learn.microsoft.com/azure/foundry/reference/rest/batches-create-batch), [Content Safety](https://learn.microsoft.com/azure/ai-services/content-safety/whats-new) | Retain the existing project agent and resource batch routes, and keep preview safety operations opt-in. The [support matrix](../vignettes/api-support.Rmd) records the boundaries and remaining omissions. |

## Performance and verification

Run `Rscript --vanilla maintainer/benchmark-1.1.R` in a checkout with the baseline revision available. Each workload checks the old and new results before measuring five alternating pairs. Windows R 4.6.1 medians follow.

| Workload | Baseline | 1.1.0 |
|---|---:|---:|
| Parse 500 models | 728.2 ms | 8.4 ms |
| Prepare 1,000 extraction requests | 940.1 ms | 7.3 ms |
| Extract 200 rows with simulated responses | 2,123.7 ms | 636.8 ms |
| Decode 100 vectors of length 1,536 | 414.9 ms, JSON floats | 123.7 ms, base64 |

These measurements exclude network and inference time. The last row compares different encodings of the same exactly representable values. The speedup depends on the payload and processor.

For live verification, first install 1.1.0 and configure a project, a GPT-5 nano text deployment, a text-embedding-3-small deployment and an image deployment. The opt-in script sends synthetic data and incurs inference charges. Set `FOUNDRYR_TEST_1_1=yes` and select only the checks you need.

```sh
Rscript tests/manual/test_1_1_contracts.R discovery stream extract embeddings compact image
```

All six paths ran successfully with the configured resources. The image check verified the dimensions of a generated PNG and the JPEG signature of an edit. GPT-Image-2.5 high-quality settings, input fidelity, continuation links and failure cases were exercised offline. No live file uploads, agent creation, evaluation jobs, or cloud batch submissions were part of this check.

## Local release checks

Windows 11 with R 4.6.1 passed `R CMD check --as-cran --run-donttest --timings --no-manual` on the audited 1.1.0 source archive with no errors, warnings or notes. The separate offline run passed 1,667 assertions and skipped ten credentialed tests. All ten subsequently passed against the installed package and live endpoints, including Azure AI Content Safety and tidymodels recipes. The example isolation check covered 109 topics, and the source build produced 14 HTML vignettes.
