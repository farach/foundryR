# foundryR 1.7.0

- External ipd regression records now require matching additive terms, coefficients and intervals. Use `foundry_regress()` for transformations, factors and interactions. Saved records receive additional consistency checks.
- `foundry_diagnose()` reports incomplete reviews, rare outcomes, independent sampling units and the effect of unequal weights, overall and by group.
- `foundry_regress(method = "difference")` estimates linear associations for a known population under simple random, stratified and one-stage cluster sampling. It returns a joint design covariance matrix.
- `foundry_gold_design(cluster = ...)` selects whole clusters. Difference estimates, contrasts, weighted validation and paired comparisons account for the sampling design. Provenance 1.4 and private study replay support these analyses.
- `foundry_nonresponse()` separates absent returns from missing labels and reports sensitivity ranges and optional adjustment within response cells. See the study design and group analysis guides for offline examples.

# foundryR 1.6.0

- `foundry_regress()` fits corrected linear regressions with ipd on recorded simple random reviews. Compare human-only, model-only and corrected coefficients. The private study retains covariates for replay. Provenance 1.3 includes a covariate fingerprint and confidence level.
- For external ipd regressions, pass predictors to `foundry_to_ipd(data = ...)` before fitting. Verified provenance now rejects unregistered or changed predictors and unweighted regressions on known stratified designs. Existing 1.1 and 1.2 records remain readable, subject to the design check.
- `foundry_estimate(method = "difference", group_by = ...)` estimates fixed population group means. `foundry_contrast()` uses the joint sampling covariance when comparing groups.
- `foundry_reliability()` and `foundry_compare()` accept `weighted = TRUE` to adjust validation rates and paired differences for unequal review probabilities. Missing reviews suppress affected intervals.
- `foundry_plan()` accepts stratum sizes from a population table, review prices, precision or budget targets, and residual variation scenarios. Pass a verified plan to `foundry_gold_design()` to draw the sample. See `vignette("group-analysis", package = "foundryR")`.

# foundryR 1.5.0

- `foundry_gold_design()` accepts named review counts by stratum. `foundry_review_weights()` recovers inclusion probabilities and weights from the private design. Recreate older stratified draws from the original frame and seed to record membership.
- `foundry_estimate(method = "difference")` uses the optional survey package to correct the mean of a fixed population under simple or stratified random sampling without replacement. PPI and PPI++ retain their original sampling assumptions. Provenance 1.2 records the new method and custom allocations. Validation also accepts version 1.1.
- `foundry_plan()` projects simple random review counts, precision, two-sided power and costs from pilot reviews. Binary sensitivity scenarios use assumed accuracy bounds.
- `foundry_reliability(group_by = ...)` reports coverage, agreement, class metrics and confusion counts by group. Its accuracy describes resolved reviews, including when sampling fractions differ.
- `foundry_study()` links reviews, adjudication and analyses. `foundry_validate_study()` replays the analysis offline. `foundry_export_study()` shares aggregate tables by default and writes private inputs only on request. See `vignette("study-design", package = "foundryR")`.

# foundryR 1.4.0

- The default annotation cache keeps up to 100 MiB of the newest records. Project caches are preserved. Use `foundry_cache_prune()` to preview or remove older entries, optionally for one codebook.
- `foundry_gold_export()` and `foundry_gold_import()` exchange blinded UTF-8 review sheets. Save the design with `saveRDS()`. Recreate earlier unhashed designs from the original population, seed and row order before linking them to new analyses.
- `foundry_adjudicate()` reports pairwise human agreement, lists unresolved judgments and applies explicit decisions. `foundry_compare()` compares completed runs on matching IDs and texts with paired bootstrap intervals and cost per 1,000 units.
- One rating now gives missing stability and agreement. Reliability reports unresolved predictions and missing and excluded reviews. `foundry_estimate()` rejects known stratified samples and reports incomplete ratings and sample diagnostics. Use `foundry_to_ipd()` to prepare data for a design-aware analysis.
- `.deployment` retains the requested alias. `.model` and `.model_version` now record only service-supplied identities. Missing identities, including old cache entries, stay missing.
- Annotation provenance 1.1 records data, sample and design fingerprints and checks sample linkage. `foundry_validate_provenance()` checks objects and files against the bundled schema with optional jsonvalidate.
- New `plot()` methods use optional ggplot2 for alpha, agreement distributions, confusion matrices, cost versus accuracy and intervals for means. The vignettes include an offline two-reviewer workflow and a simulation of interval coverage.

# foundryR 1.3.0

- `foundry_estimate()` estimates proportions and numeric means with PPI++ or fixed-weight PPI using the optional ipd package. It reports both uncorrected means, the adjusted estimate, uncertainty, prediction weight and sample counts.
- `foundry_to_ipd()` matches human labels to model predictions by ID and prepares a stacked table for regression. It keeps unstable votes flagged. Choose a category with `positive` or average the replicates with `collapse = "mean"`.
- `foundry_provenance()` can record corrected estimates or ipd regression results. The methods paragraph and JSON record include aggregate results without storing individual labels.
- The corrected inference vignette includes a reproducible offline study of 2,400 synthetic tasks with 250 reviews. Existing annotation and reliability functions continue to work without ipd.

# foundryR 1.2.0

- `foundry_annotate()` rates each text against a versioned codebook. Preview requests and estimated costs, enforce request limits, supply per-token prices and resume successful ratings from a local JSON cache. Inspect entries with `foundry_cache_status()`.
- Submit a measurement run with `mode = "batch"`, save the job and use `foundry_annotate_status()` and `foundry_annotate_collect()` in a later session. Both paths preserve failed ratings.
- `foundry_consensus()` retains split votes with stability flags. `foundry_reliability()` estimates nominal or ordinal Krippendorff's alpha with a bootstrap over units and compares modal labels with human judgments.
- `foundry_gold_design()` draws reproducible simple or proportional stratified samples. `foundry_gold_join()` validates human labels and aligns them by ID.
- `foundry_provenance()` accepts an annotation run as well as the original model and schema arguments. Use `methods_paragraph()` and `write_provenance()` to save aggregate methods, usage and reliability results.
- The new measurement vignette replays a synthetic job-task pilot offline.

# foundryR 1.1.1

- `foundry_extract_batch()` and `foundry_extract_batch_results()` verify the submitted records and schema before joining results, even after sorting. Set `id` to a unique record ID column in both calls or use all columns by default. Older positional batches require `legacy = TRUE` and the original rows in submission order.
- Batch request files reject duplicate and missing identifiers. Empty batches and batches containing only errors preserve the extraction column types.

# foundryR 1.1.0

- `foundry_deployments()` lists project deployments, filters by model, publisher or type, and retrieves one deployment by name. `foundry_models()` now includes status, lifecycle stage and the resource's reported inference retirement date.
- `foundry_response()` can stream events to an `on_event` callback while returning the final response and token counts as a tibble. `foundry_response_compact()` returns the conversation items to send on the next turn. Both `foundry_response()` and `foundry_extract()` accept `verbosity` alongside a structured output format.
- `foundry_extract()` routes `project_endpoint` to the project instead of passing it in the JSON body. Parallel extraction and embedding requests now resolve credentials once per call. Extraction avoids constructing citation and tool tables that it never returns.
- `foundry_embed()` and `foundry_embed_batch()` accept `token` and `encoding_format`. On supporting deployments, `"base64"` transfers binary float32 vectors. The output remains a list of numeric vectors. Batch results also decode base64 embeddings.
- `foundry_image()` and `foundry_image_edit()` accept custom GPT-Image-2 resolutions and GPT-Image-2.5 quality levels `"xhigh"` and `"max"`. Edits also accept `output_compression` and `input_fidelity` on supporting deployments. The client validates sizes before sending either request.
- Setup and authentication messages use Microsoft Foundry terminology. The audio documentation reflects the updated retirement date for Whisper 001.

- `foundry_document_pages()` and `foundry_document_cells()` import completed Azure AI Document Intelligence REST results locally. These experimental adapters keep document identifiers, page or cell locations, model metadata, and available service confidence. Rows start as unreviewed. They do not submit or poll analysis jobs. See `vignette("documents")`.
- `foundry_embed()` and `foundry_embed_batch()` match response indices once per batch and construct the output tibble once, instead of repeatedly scanning the response and binding one-row tibbles. Row order, errors, and row-level response metadata are preserved.
- `foundry_similarity(top_k = ...)` selects pairs before allocating the output text columns, reducing local allocations. It still computes the full similarity matrix. Reproducible offline benchmarks and the limits of comparisons with C are described in `vignette("performance")`.
- `step_foundry_embed(cache = "disk")` hashes, reads, and writes each distinct
  text only once per column per bake, then restores the original row order.
  Failed embeddings keep their row positions and are retried on later bakes.

# foundryR 1.0.0

foundryR's lifecycle stage is now stable instead of experimental. After this release, breaking changes to exported functions will go through a deprecation cycle. Functions marked experimental in their documentation, and operations that use preview APIs, can still change without one; see `vignette("api-support")`.

## Breaking changes

These changes can alter the output of code written for 0.1.0. Most fix behavior that was wrong or that the service rejected.

- `foundry_transcribe()` now uses standard Speech fast transcription by default, with no enhanced mode and no model. The old default, enhanced mode with `mai-transcribe-1.5`, is rejected in many regions, including East US 2. Pass `model = "mai-transcribe-2"` or the new `enhanced = TRUE` to use MAI-Transcribe or LLM Speech where they are available.
- `foundry_translate_audio()` no longer defaults to a MAI-Transcribe model for Speech translation, because MAI-Transcribe does not translate. Speech translation still needs LLM Speech enhanced mode.
- OpenAI-route audio calls (`foundry_transcribe()` and `foundry_translate_audio()` with `service = "openai"`, and `foundry_speak()`) now require an explicit `model` deployment name instead of falling back to `AZURE_FOUNDRY_MODEL`, which usually names a chat deployment.
- `foundry_file_upload()` no longer sends a 30-day expiry by default (`expires_after_seconds = NULL`). The service rejects an expiry for `purpose = "assistants"`, which is the default purpose, so default uploads failed. Pass `expires_after_seconds` to set an expiry on batch files.
- `foundry_moderate()` now labels severities on Microsoft's scale: 0-1 safe, 2-3 low, 4-5 medium, 6-7 high. The old labels were wrong on the eight-level scale; severity 1, for example, was labeled "low".
- `foundry_moderate()` and `foundry_shield()` keep the full input text instead of truncating it, and gain an `.input_idx` column for joining results back to your data. `foundry_shield()` names documents by their original position, so skipping an empty document no longer renumbers the rest. `foundry_moderate()` gains a `blocklist_hit` column.
- `foundry_moderate()`, `foundry_shield()`, and `foundry_groundedness()` return `NA` when the service omits a safety field, instead of reporting the input as safe or clean.
- `foundry_extract()` returns your columns first, then the extracted fields, then the dot-prefixed metadata. Field types now follow the schema: a JSON `null` becomes a typed `NA`, and array and object fields are always list-columns. It stops before sending any request when a schema field has the same name as one of your columns.
- `foundry_extract()` and `foundry_embed_batch()` show progress bars only in interactive sessions. Set `options(foundryR.progress = TRUE)` to see them in scripts.
- `foundry_embed_batch()` stores only each row's own metadata in `raw_response`. It used to copy the whole batch response, every embedding included, into every row: 22 MB instead of 2.5 MB in memory for 200 texts.
- `foundry_usage()` no longer counts cached input tokens twice. The input token count the service reports includes cached tokens, so the cost is now `(input - cached) * input + cached * cached_input + output * output`, and cached tokens are billed at the `input` rate when no `cached_input` rate is given.
- `foundry_agreement()` no longer switches to irr when it is installed. It always uses its own two-coder Krippendorff's alpha, so results no longer depend on which packages are installed. Kappa and alpha are `NA`, with a warning, when only one category occurs. Macro precision, recall, and F1 use one label set and drop classes whose value is undefined, with a warning, as yardstick does. It also warns when the two label sets differ and reports how many incomplete pairs it dropped.
- `foundry_consistency()` compares records after sorting their keys, at full numeric precision. Key order no longer counts as a disagreement, and values are no longer rounded to four decimals before comparison.
- `foundry_provenance()` records a 64-character SHA-256 schema hash, the same one `foundry_codebook()` uses, and a UTC timestamp. Hashes recorded by 0.1.0 will not match.
- `step_foundry_embed()` resolves the embedding model at `prep()` and keeps it, so changing `AZURE_FOUNDRY_EMBED_MODEL` later no longer changes the model `bake()` uses. The disk cache key now includes the model and the endpoint.

## New features

- `foundry_evaluate()` runs a Microsoft Foundry cloud evaluation from a data frame. It creates the evaluation and run, waits for the run, and returns one row per input row and grader with the input columns kept. It grades existing columns, or has Foundry generate responses with a model deployment or agent first (`target`), and `eval_id` adds a run to an existing evaluation so runs can be compared. Rows are matched to results through a reserved `foundryr_row_id` field (`"row-1"`, `"row-2"`, ...) that the service echoes back, never by position. This function and the two below are experimental.
- `foundry_eval_run_wait()` polls an evaluation run until it finishes, and `foundry_eval_run_results()` joins a completed run's grader results to the evaluated data frame.
- `foundry_eval_run_data()` builds target runs for model deployments and agents (`target`, `input_messages`) and stored-response runs (`response_ids`). `foundry_eval_data_config()` gains `type = "azure_ai_source"` with a `scenario` argument.
- Evaluation functions gain a `project_endpoint` argument. They use the resource endpoint, as in 0.1.0, unless you pass `project_endpoint`, call `foundry_set_route("project")`, or the evaluation uses a feature that exists only on a project endpoint: built-in evaluators, a model or agent target, or stored responses. Those calls use the configured project endpoint and print a message saying so. Target and stored-response runs get a default name, which the service requires.
- Evaluation run tibbles now include `per_testing_criteria_results`, target latency (`target_latency_p50_ms`, `target_latency_p95_ms`, `target_latency_samples`), and estimated target cost (`target_cost`, `target_cost_currency`, `target_cost_completeness`). Output-item tibbles include the echoed `datasource_item` and the generated `sample_output_text` and `sample_output_items`.
- `foundry_set_route()` chooses the default endpoint for the APIs that run on both a resource and a project endpoint: responses, files, vector stores, and evaluations. The default remains the resource endpoint.
- Conversations now work. The `foundry_conversation_*()` functions use the project endpoint, the only place conversations exist; in 0.1.0 they called the resource endpoint and always failed with HTTP 404. They gain `token` and `project_endpoint` arguments.
- File and vector store functions gain `project_endpoint`, and vector store functions gain `token`, so the files and stores that a server-side agent searches can be created where the agent looks for them.
- `foundry_response()` and `foundry_extract()` gain a `token` argument.
- `foundry_extract_batch_results()` collects a finished extraction batch later, joins the results to the original rows through their `row-N` IDs, and flattens the fields the way `foundry_extract()` does. It warns about input rows that have no result. `foundry_extract_batch(wait = TRUE)` now uses it.
- `foundry_moderate()` gains a `blocklist_hit` column, and `foundry_transcribe()` gains an `enhanced` argument.
- `foundry_check_setup()` reports project-endpoint authentication and the session route, and shows only the last four characters of an API key.
- The articles are rewritten around research tasks, and each shows output recorded from live Microsoft Foundry resources. New articles cover evaluations (`vignette("evaluations")`) and the analysis of evaluation results (`vignette("evaluation-analysis")`). The comparison with ellmer now lives in the README and `vignette("responses-api")`. The O*NET article is rewritten as a worked example of matching free-text job descriptions to O*NET-SOC occupations, with its output recorded live.

## Deprecated and defunct

- The video functions `foundry_video_job_create()`, `foundry_video_jobs()`, `foundry_video_job_get()`, `foundry_video_job_delete()`, `foundry_video_get()`, and `foundry_video_download()` are defunct and raise an error. Azure OpenAI retires its last Sora model (`sora-2`, version 2025-12-08) on 2026-10-15 and has announced no replacement.
- `type_boolean()`, `type_enum()`, `type_number()`, and `type_string()` are deprecated in favor of `schema_boolean()`, `schema_enum()`, `schema_number()`, and `schema_string()`, because they mask ellmer's functions of the same names. To reuse ellmer types, pass them to `as_foundry_schema()`.
- The bring-your-own-LLM options of `foundry_groundedness()` (`reasoning`, `correction`, and `llm_resource`) and `foundry_llm_resource()` are deprecated. They require an Azure OpenAI GPT-4o deployment, and the core groundedness check does not need them.

## Bug fixes

- API errors now keep the service's own message. The old handler replaced any message containing "key" with "Invalid API key" and labeled any 404 "Deployment not found". The hint now depends on the HTTP status and on the endpoint called; for example, a 404 on the resource endpoint mentions that objects created on a project endpoint are not visible there. Empty error bodies and string-valued `error` fields no longer break error handling.
- `foundry_blocklist_delete()` and `foundry_blocklist_remove_items()` no longer fail after a successful call; the service answers 204 with no body.
- `foundry_blocklist_create()` without a description sends `{}`, not `[]`, which the service rejected. Conversation and vector store updates with no fields send `{}` as well.
- `foundry_moderate()` keeps blocklist matches when a blocklist hit halts analysis and labels those rows "blocked". It used to drop them.
- `foundry_groundedness(correction = TRUE)` sends `correction`, the field the service reads; Microsoft Learn documents `mitigating`, which the live service ignores. `ungrounded_pct` is always numeric.
- `foundry_protected_code()` checks the service's length requirement, more than 110 characters per snippet, before sending a request.
- `foundry_batch_results()` leaves plain-text output as text instead of reporting a JSON parse error, and reads downloaded output as UTF-8. `foundry_batch_requests()` writes numbers at full precision and missing values as `null`, and separates lines with `\n` on every platform; on Windows it used to write `\r\n`.
- `foundry_embed()` and `foundry_embed_batch()` treat empty strings like missing input: the row gets an error and nothing is sent.
- `foundry_usage()` accepts rates as a named list.
- `foundry_transcribe()` places `transcribe_style` under `enhancedMode.modelOptions`, as Microsoft Learn documents, reports enhanced-mode region failures with guidance, and fills `duration_ms` from Whisper `verbose_json` responses.
- `foundry_vector_search()` returns the text of each content part rather than the parts' type labels.
- `foundry_eval_delete()` warns when the service does not confirm the deletion. A project endpoint has been observed to answer `deleted = false` and keep the evaluation.
- Evaluation calls to a project endpoint need a Microsoft Entra ID token. With only an API key they now stop before the request with an explanation, instead of the service's HTTP 403. The other project APIs (responses, agents, conversations, files, and vector stores) accept the resource's API key, as in 0.1.0.
- `foundry_eval_run_results()` reports each grader under the name you gave it; the resource endpoint appends an ID to grader names, which is now removed from `.grader`. For `label_model` and `score_model` graders, `.label` and `.reason` (and `label` and `reason` in `foundry_eval_run_output_items()`) now hold the judge's chosen label and the conclusions of its reasoning, which were empty.
- `foundry_translate_audio()` gives region guidance when the Speech resource cannot translate, including the "specified model is not supported" answer seen in regions without LLM Speech translation.
- `foundry_eval_run_output_items()` follows the service's pagination and returns every output item. It previously returned only the first page, which silently truncated larger runs. `limit` still caps the number of output items returned.
- `codebook_diff()` shows key-level changes inside a changed field, such as `enum: +workload`, instead of cutting values off at 77 characters.
- `foundry_models()` is documented correctly: it lists the models available to your resource, not your deployments.
- `foundry_extract()` and `foundry_extract_batch_results()` mark a row as an error when the response carries no structured data, and `.error_msg` names the reason, such as a refusal, a content-filter stop, a token-limit stop, or JSON that did not parse. These rows used to have empty fields and `.error = FALSE`, so they looked like valid missing answers.
- `foundry_image()` fills `output_format` for gpt-image models, which report the format once for the whole response instead of once per image.
- `foundry_evaluate(eval_id = ...)` reads the item schema of an evaluation stored on a project endpoint, which reports it in a different place from the resource endpoint. It used to warn that it could not read the schema and skip the check that the evaluation can carry your columns.
- `foundry_transcribe()` fills `language` for Speech fast transcription from the locales the service reports on each phrase. It was always `NA`.
- `foundry_set_token_provider()` warns when an Azure CLI provider requests tokens for the wrong kind of endpoint. Project endpoints need `https://ai.azure.com` tokens and resource endpoints need Cognitive Services tokens. Setup and error messages now suggest `foundry_token_azure_cli("https://ai.azure.com")` for project endpoints.
- The 0.1.0 entry below said `foundry_agreement()` reports Fleiss' kappa. It reports Cohen's kappa and Krippendorff's alpha; the entry has been corrected.
- foundryR now requires httr2 1.1.1 or later, the version whose features it uses. irr is no longer a suggested package.

# foundryR 0.1.0

Initial CRAN release of foundryR, a tidy interface to Microsoft Foundry (formerly Azure AI Foundry).

## New features

- Added Agent Service support for named, versioned prompt agents with `foundry_agent_create()`, `foundry_agents()`, `foundry_agent_get()`, `foundry_agent_delete()`, and `foundry_agent_versions()`, plus a new `agent` argument on `foundry_response()` (backed by `foundry_agent_reference()`) that runs a stored agent by name through the project-scoped Responses endpoint.
- Added Content Safety image moderation, protected-material detection, and text blocklist helpers with `foundry_moderate_image()`, `foundry_protected_material()`, `foundry_blocklists()`, and related blocklist item functions.
- Added cloud evaluation workflows with grader constructors (`foundry_grader_string_check()`, `foundry_grader_text_similarity()`, `foundry_grader_label_model()`, `foundry_grader_score_model()`, and `foundry_grader_azure_ai()` for `builtin.*` evaluators), evaluation and run lifecycle functions (`foundry_eval_create()`, `foundry_evals()`, `foundry_eval_get()`, `foundry_eval_delete()`, `foundry_eval_run_create()`, `foundry_eval_runs()`, `foundry_eval_run_get()`, `foundry_eval_run_cancel()`), and `foundry_eval_run_output_items()`, which returns per-row grader scores as a tibble.
- Added preview Content Safety operations: `foundry_protected_code()` for protected-material-in-code detection, `foundry_moderate_multimodal()` for image-with-text moderation, and `foundry_task_adherence()` (with `foundry_agent_tool()`, `foundry_agent_tool_call()`, and `foundry_agent_message()` builders) for agent task-adherence checks.
- Added Responses API conversation and vector store helpers, including `foundry_conversation_create()`, `foundry_conversations()`, `foundry_vector_store_create()`, `foundry_vector_search()`, and `foundry_tool_file_search()`.
- Added `foundry_codebook()` and `codebook_diff()` for versioned measurement-layer codebooks with deterministic SHA-256 hashes, schema helper wrappers, print output, and codebook diffs.
- Added schema constructors with `foundry_schema()`, `schema_string()`, `schema_enum()`, `schema_number()`, `schema_integer()`, `schema_boolean()`, `schema_array()`, `schema_object()`, and `as_foundry_schema()` for strict structured-output schemas.
- Added validation helpers `foundry_agreement()`, `foundry_consistency()`, and `foundry_provenance()` for publication-oriented annotation checks and reproducibility metadata.
- Added v1 Batch API workflows with `foundry_batch_create()`, `foundry_batches()`, `foundry_batch_get()`, `foundry_batch_cancel()`, and `foundry_batch_requests()` for large-scale prompt, annotation, extraction, and classification jobs.
- Added v1 Files API support with `foundry_file_upload()`, `foundry_files()`, `foundry_file_get()`, `foundry_file_delete()`, and `foundry_file_download()` for Batch, eval, fine-tuning, and file-search workflows.
- Added `foundry_agent()` and `foundry_tool()` for a bounded Responses API function-calling loop with user-defined R tools.
- Added `foundry_batch_results()`, `foundry_batch_wait()`, `foundry_extract_batch()`, and `foundry_usage()` to complete the batch annotation loop from JSONL requests through parsed tibble results and user-supplied cost summaries.
- Added `foundry_image_edit()` for v1 preview image editing with local image and optional mask uploads.
- Added `foundry_response_cancel()` and `foundry_response_input_items()` for background Responses API workflows and response introspection.
- Added `foundry_set_project_endpoint()`, `foundry_get_project_endpoint()`, `foundry_set_token_provider()`, and `foundry_token_azure_cli()` for project-scoped APIs and refreshable Microsoft Entra authentication.
- Added `foundry_token_azure_identity()`, a refreshable Microsoft Entra ID token provider backed by AzureAuth that supports service principals, managed identity, and interactive or device-code flows.
- Added `foundry_set_speech_endpoint()`, `foundry_set_speech_key()`, `foundry_transcribe()`, and `foundry_translate_audio()` for LLM Speech and MAI-Transcribe workflows.
- Added `foundry_set_token()` for Microsoft Entra ID bearer-token authentication across Foundry requests.
- Added `foundry_speak()` for v1 preview text-to-speech output saved to local audio files.
- Added `foundry_cache_clear()` to remove embeddings cached on disk by `step_foundry_embed(cache = "disk")`.
- Added `foundry_video_job_create()`, `foundry_video_jobs()`, `foundry_video_job_get()`, `foundry_video_job_delete()`, `foundry_video_get()`, and `foundry_video_download()` for preview video job management and content downloads.

## Improvements

- Configuration setters with `store = TRUE` now persist under `tools::R_user_dir("foundryR", "config")` instead of modifying `.Renviron`.
- `foundry_moderate()`, `foundry_moderate_image()`, and `foundry_protected_material()` now accept resource-scoped Microsoft Entra token providers in addition to Content Safety API keys.
- `foundry_response()` and its retrieve, cancel, delete, and input-item helpers now accept an explicit `project_endpoint`, keeping agent-backed response lifecycles on one project endpoint.
- `foundry_token_azure_cli()`, `foundry_token_azure_identity()`, `foundry_set_token()`, and `foundry_set_token_provider()` now separate resource and project authentication, default resource tokens to the documented Cognitive Services audience, and use the AI audience only for project operations.
- Parallel HTTP helpers now default to at most two active requests, and the web-search compliance warning uses package-local state rather than changing global R options.
- `step_foundry_embed()` now checks for recipes before generating its default step identifier, and generics is declared for its exported `tidy()` method.
- `foundry_groundedness()` now supports the Content Safety correction feature via `correction = TRUE` with a bring-your-own Azure OpenAI deployment described by the new `foundry_llm_resource()`, returning a `correction_text` column, and surfaces per-segment `ungrounded_reasons` when `reasoning = TRUE`.
- `codebook_diff()` returns a printable character-vector object, so assigning the result produces no console output; `format()` returns the plain diff lines.
- `as_foundry_schema()` now converts `ellmer::type_object()` specifications to strict JSON Schema, so ellmer users can reuse existing type definitions in `foundry_extract()` and `foundry_response()`.
- `foundry_agreement()` now reports Krippendorff's alpha alongside Cohen's kappa, using irr when installed and a base-R nominal fallback otherwise.
- `foundry_chat()` now accepts `reasoning_effort` and returns `reasoning_tokens` and `cached_input_tokens` when chat-completions responses report those fields.
- `foundry_chat()` now defaults to the `/openai/v1/chat/completions` endpoint while keeping `api = "deployment"` as a legacy escape hatch.
- `foundry_embed()` now uses the `/openai/v1/embeddings` array endpoint by default, returns row-level `.error` and `.error_msg` fields, and keeps `api = "deployment"` as a legacy escape hatch.
- `foundry_extract()` now accepts data frames with `text_col`, preserves original columns, runs requests in parallel, and returns parse or HTTP failures as `.error` rows instead of aborting the whole job.
- `foundry_image()` now uses the v1 preview image generation endpoint by default, supports newer image options such as `output_format`, `output_compression`, `background`, and `moderation`, and keeps the legacy deployment endpoint available with `api = "deployment"`.
- `foundry_moderate()` now supports Content Safety blocklists and keeps raw response payloads in list-columns.
- `foundry_models()` now calls the v1 model and deployment metadata endpoints instead of sending a dummy chat request.
- `foundry_response()` now accepts background, conversation, prompt-cache, parallel-tool-call, max-tool-call, safety-identifier, and reasoning-summary controls from the v1 Responses API.
- `foundry_response()` accepts `foundry_tool()` objects in `tools`, strips local R function references from request bodies, and returns `cached_input_tokens` when the Responses API reports cached input tokens.
- `foundry_similarity()` now computes all pairwise cosine similarities with a single vectorized matrix product, supports `top_k`, and can return a similarity matrix with `as_matrix = TRUE`.
- `step_foundry_embed()` supports `cache = "disk"`, which stores embeddings in the R session's temporary directory unless you supply `cache_dir` for a persistent cache, and builds all embedding columns in one pass.
- `foundry_transcribe()`, `foundry_translate_audio()`, and `foundry_speak()` now accept `api = "deployment"` to reach OpenAI audio models through the `/openai/deployments/{model}/...` path, so a `whisper` transcription or translation deployment works alongside the default v1 data-plane path.

## Documentation and package metadata

- Documentation now positions foundryR around Azure AI Content Safety, Responses API workflows, strict extraction, embeddings, batch jobs, and research annotation workflows, with chat completions kept as a maintained convenience layer.
- The README, vignettes, and website articles now show real Microsoft Foundry output. Each documentation page runs once against live resources with `data-raw/record-doc-outputs.R`, which captures every API response as a sanitized httptest2 fixture; all later builds (R CMD check, pkgdown, CRAN, CI) replay those fixtures and render the real tibbles, images, and audio with no credentials and no network calls. When fixtures are absent the API chunks simply do not evaluate, so nothing is fabricated. Replay restores the session's environment variables and options when it finishes.
- Added an onet2r integration as a website-only pkgdown article that pulls real occupation data from O\*NET, embeds it with `foundry_embed()`, ranks occupations by semantic similarity, and summarizes the top match with `foundry_chat()`; the redactor now strips the O\*NET `X-API-Key` header so its fixtures carry no secrets.
- Examples that need no credentials run during package checks; examples that call Azure services state their prerequisites, and examples that write files use temporary paths.
- Media helpers are grouped as experimental media while the core research surface is documented separately.
- Media documentation now uses one image and video generation vignette instead of separate overlapping image and media articles.
- New vignettes compare foundryR with ellmer and show an end-to-end annotation workflow.
- License metadata now uses a single MIT license file so GitHub reports one license.
