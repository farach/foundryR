# Package index

## Measurement and corrected inference

Validate LLM annotation against human labels, measure
repeated-extraction consistency, estimate corrected means and record the
analysis.

- [`foundry_estimate()`](https://farach.github.io/foundryR/reference/foundry_estimate.md)
  : Estimate a corrected proportion or mean from model ratings and human
  review
- [`foundry_to_ipd()`](https://farach.github.io/foundryR/reference/foundry_to_ipd.md)
  : Prepare reviewed and unreviewed units for prediction-powered
  inference
- [`foundry_annotate()`](https://farach.github.io/foundryR/reference/foundry_annotate.md)
  : Annotate text with a versioned codebook
- [`foundry_annotate_status()`](https://farach.github.io/foundryR/reference/foundry_annotate_status.md)
  [`foundry_annotate_collect()`](https://farach.github.io/foundryR/reference/foundry_annotate_status.md)
  : Check or collect an annotation batch
- [`foundry_cache_status()`](https://farach.github.io/foundryR/reference/foundry_cache_status.md)
  : Inspect the annotation cache
- [`foundry_cache_prune()`](https://farach.github.io/foundryR/reference/foundry_cache_prune.md)
  : Preview or prune cached annotations
- [`foundry_consensus()`](https://farach.github.io/foundryR/reference/foundry_consensus.md)
  : Collapse replicate labels to one row per unit
- [`foundry_gold_design()`](https://farach.github.io/foundryR/reference/foundry_gold_design.md)
  : Draw a blinded human review sample
- [`foundry_gold_export()`](https://farach.github.io/foundryR/reference/foundry_gold_export.md)
  [`foundry_gold_import()`](https://farach.github.io/foundryR/reference/foundry_gold_export.md)
  : Exchange blinded labels with human reviewers
- [`foundry_gold_join()`](https://farach.github.io/foundryR/reference/foundry_gold_join.md)
  : Validate and attach human labels by ID
- [`foundry_adjudicate()`](https://farach.github.io/foundryR/reference/foundry_adjudicate.md)
  : Check reviewer agreement and resolve disputed labels
- [`foundry_compare()`](https://farach.github.io/foundryR/reference/foundry_compare.md)
  : Compare completed annotation runs on the same units
- [`foundry_validate_provenance()`](https://farach.github.io/foundryR/reference/foundry_validate_provenance.md)
  : Validate an annotation record against its versioned JSON schema
- [`plot(`*`<foundry_reliability>`*`)`](https://farach.github.io/foundryR/reference/measurement_plots.md)
  [`plot(`*`<foundry_comparison>`*`)`](https://farach.github.io/foundryR/reference/measurement_plots.md)
  [`plot(`*`<foundry_estimate>`*`)`](https://farach.github.io/foundryR/reference/measurement_plots.md)
  : Plot agreement, cost and corrected estimates
- [`foundry_reliability()`](https://farach.github.io/foundryR/reference/foundry_reliability.md)
  : Measure repeatability and compare consensus with human labels
- [`report()`](https://farach.github.io/foundryR/reference/report.md) :
  Render reliability results as text
- [`methods_paragraph()`](https://farach.github.io/foundryR/reference/methods_paragraph.md)
  : Describe an annotation run in reproducible text
- [`write_provenance()`](https://farach.github.io/foundryR/reference/write_provenance.md)
  : Save an annotation record and a methods paragraph
- [`foundry_agreement()`](https://farach.github.io/foundryR/reference/foundry_agreement.md)
  : Compute agreement metrics for LLM annotation
- [`foundry_consistency()`](https://farach.github.io/foundryR/reference/foundry_consistency.md)
  : Measure repeated-extraction consistency
- [`foundry_codebook()`](https://farach.github.io/foundryR/reference/foundry_codebook.md)
  : Create a measurement codebook
- [`codebook_diff()`](https://farach.github.io/foundryR/reference/codebook_diff.md)
  [`format(`*`<foundry_codebook_diff>`*`)`](https://farach.github.io/foundryR/reference/codebook_diff.md)
  [`print(`*`<foundry_codebook_diff>`*`)`](https://farach.github.io/foundryR/reference/codebook_diff.md)
  : Compare two codebooks
- [`foundry_provenance()`](https://farach.github.io/foundryR/reference/foundry_provenance.md)
  : Capture model and schema provenance

## Setup and configuration

Configure resource-level and project-level credentials and verify your
setup. Microsoft Entra token audiences are endpoint-family-specific.

- [`foundry_check_setup()`](https://farach.github.io/foundryR/reference/foundry_check_setup.md)
  : Check foundryR Setup
- [`foundry_set_key()`](https://farach.github.io/foundryR/reference/foundry_set_key.md)
  : Set Microsoft Foundry API Key
- [`foundry_set_token()`](https://farach.github.io/foundryR/reference/foundry_set_token.md)
  : Set Microsoft Foundry Bearer Token
- [`foundry_set_token_provider()`](https://farach.github.io/foundryR/reference/foundry_set_token_provider.md)
  : Set a Microsoft Entra ID token provider
- [`foundry_token_azure_cli()`](https://farach.github.io/foundryR/reference/foundry_token_azure_cli.md)
  : Create an Azure CLI token provider
- [`foundry_token_azure_identity()`](https://farach.github.io/foundryR/reference/foundry_token_azure_identity.md)
  : Create a Microsoft Entra ID token provider using AzureAuth
- [`foundry_set_endpoint()`](https://farach.github.io/foundryR/reference/foundry_set_endpoint.md)
  : Set Microsoft Foundry Endpoint
- [`foundry_get_endpoint()`](https://farach.github.io/foundryR/reference/foundry_get_endpoint.md)
  : Get Microsoft Foundry Endpoint
- [`foundry_set_project_endpoint()`](https://farach.github.io/foundryR/reference/foundry_set_project_endpoint.md)
  : Set Microsoft Foundry project endpoint
- [`foundry_get_project_endpoint()`](https://farach.github.io/foundryR/reference/foundry_get_project_endpoint.md)
  : Get Microsoft Foundry project endpoint
- [`foundry_set_route()`](https://farach.github.io/foundryR/reference/foundry_set_route.md)
  : Choose the endpoint for APIs that run on a resource or a project
- [`foundry_set_speech_endpoint()`](https://farach.github.io/foundryR/reference/foundry_set_speech_endpoint.md)
  : Set Microsoft Foundry Speech endpoint
- [`foundry_set_speech_key()`](https://farach.github.io/foundryR/reference/foundry_set_speech_key.md)
  : Set Microsoft Foundry Speech API key

## Content Safety

Azure AI Content Safety features for responsible AI pipelines. Moderate
content, detect hallucinations, and protect against prompt injection.

- [`foundry_moderate()`](https://farach.github.io/foundryR/reference/foundry_moderate.md)
  : Moderate Text Content
- [`foundry_moderate_image()`](https://farach.github.io/foundryR/reference/foundry_moderate_image.md)
  : Moderate image content
- [`foundry_moderate_multimodal()`](https://farach.github.io/foundryR/reference/foundry_moderate_multimodal.md)
  **\[experimental\]** : Moderate an image together with its text
- [`foundry_protected_material()`](https://farach.github.io/foundryR/reference/foundry_protected_material.md)
  : Detect protected material in text
- [`foundry_protected_code()`](https://farach.github.io/foundryR/reference/foundry_protected_code.md)
  **\[experimental\]** : Detect protected material in code
- [`foundry_blocklists()`](https://farach.github.io/foundryR/reference/foundry_blocklists.md)
  [`foundry_blocklist_create()`](https://farach.github.io/foundryR/reference/foundry_blocklists.md)
  [`foundry_blocklist_get()`](https://farach.github.io/foundryR/reference/foundry_blocklists.md)
  [`foundry_blocklist_delete()`](https://farach.github.io/foundryR/reference/foundry_blocklists.md)
  [`foundry_blocklist_items()`](https://farach.github.io/foundryR/reference/foundry_blocklists.md)
  [`foundry_blocklist_add_items()`](https://farach.github.io/foundryR/reference/foundry_blocklists.md)
  [`foundry_blocklist_remove_items()`](https://farach.github.io/foundryR/reference/foundry_blocklists.md)
  : Manage Content Safety text blocklists
- [`foundry_groundedness()`](https://farach.github.io/foundryR/reference/foundry_groundedness.md)
  : Detect Groundedness of LLM Responses
- [`foundry_llm_resource()`](https://farach.github.io/foundryR/reference/foundry_llm_resource.md)
  **\[deprecated\]** : Describe a bring-your-own Azure OpenAI resource
  for groundedness
- [`foundry_shield()`](https://farach.github.io/foundryR/reference/foundry_shield.md)
  : Shield Prompt from Injection Attacks
- [`foundry_task_adherence()`](https://farach.github.io/foundryR/reference/foundry_task_adherence.md)
  **\[experimental\]** : Check an agent transcript for task adherence
- [`foundry_agent_tool()`](https://farach.github.io/foundryR/reference/foundry_agent_tool.md)
  : Describe an agent tool for task adherence
- [`foundry_agent_tool_call()`](https://farach.github.io/foundryR/reference/foundry_agent_tool_call.md)
  : Describe an agent tool call for task adherence
- [`foundry_agent_message()`](https://farach.github.io/foundryR/reference/foundry_agent_message.md)
  : Describe an agent message for task adherence
- [`foundry_set_content_safety_key()`](https://farach.github.io/foundryR/reference/foundry_set_content_safety_key.md)
  : Set Azure Content Safety API Key
- [`foundry_set_content_safety_endpoint()`](https://farach.github.io/foundryR/reference/foundry_set_content_safety_endpoint.md)
  : Set Azure Content Safety Endpoint

## Responses API and extraction

Use Microsoft Foundry’s newer v1 Responses API for stateful turns,
user-defined tools, schema-constrained extraction, and web-grounded
answers.

- [`foundry_response()`](https://farach.github.io/foundryR/reference/foundry_response.md)
  : Create a response with the Azure OpenAI Responses API
- [`foundry_agent()`](https://farach.github.io/foundryR/reference/foundry_agent.md)
  : Run a bounded Responses API tool-calling loop
- [`foundry_tool()`](https://farach.github.io/foundryR/reference/foundry_tool.md)
  : Define an R function as a Responses API tool
- [`foundry_response_compact()`](https://farach.github.io/foundryR/reference/foundry_response_compact.md)
  **\[experimental\]** : Compact a conversation for a subsequent
  Responses API call
- [`foundry_response_retrieve()`](https://farach.github.io/foundryR/reference/foundry_response_retrieve.md)
  : Retrieve a stored Responses API response
- [`foundry_response_delete()`](https://farach.github.io/foundryR/reference/foundry_response_delete.md)
  : Delete a stored Responses API response
- [`foundry_response_cancel()`](https://farach.github.io/foundryR/reference/foundry_response_cancel.md)
  : Cancel a background Responses API response
- [`foundry_response_input_items()`](https://farach.github.io/foundryR/reference/foundry_response_input_items.md)
  : List input items for a Responses API response
- [`foundry_extract()`](https://farach.github.io/foundryR/reference/foundry_extract.md)
  : Extract structured data from text using JSON Schema
- [`foundry_web_search()`](https://farach.github.io/foundryR/reference/foundry_web_search.md)
  : Search the web with the Responses API
- [`foundry_schema()`](https://farach.github.io/foundryR/reference/foundry_schema.md)
  : Build a strict JSON Schema object
- [`schema_string()`](https://farach.github.io/foundryR/reference/schema_constructors.md)
  [`schema_enum()`](https://farach.github.io/foundryR/reference/schema_constructors.md)
  [`schema_number()`](https://farach.github.io/foundryR/reference/schema_constructors.md)
  [`schema_integer()`](https://farach.github.io/foundryR/reference/schema_constructors.md)
  [`schema_boolean()`](https://farach.github.io/foundryR/reference/schema_constructors.md)
  [`schema_array()`](https://farach.github.io/foundryR/reference/schema_constructors.md)
  [`schema_object()`](https://farach.github.io/foundryR/reference/schema_constructors.md)
  : Schema constructors for structured outputs
- [`as_foundry_schema()`](https://farach.github.io/foundryR/reference/as_foundry_schema.md)
  : Convert an object to a foundryR JSON Schema

## Document result import

Import completed Document Intelligence REST results locally, preserving
document identity, page spans, table-cell locations, and service
confidence.

- [`foundry_document_pages()`](https://farach.github.io/foundryR/reference/foundry_document_pages.md)
  [`foundry_document_cells()`](https://farach.github.io/foundryR/reference/foundry_document_pages.md)
  **\[experimental\]** : Turn Document Intelligence Results into
  Analysis Rows

## Agents

Create, list, and manage named, versioned prompt agents in Foundry Agent
Service, then run a stored agent by name with the `agent` argument of
[`foundry_response()`](https://farach.github.io/foundryR/reference/foundry_response.md).

- [`foundry_agent_create()`](https://farach.github.io/foundryR/reference/foundry_agent_create.md)
  : Create a Foundry agent
- [`foundry_agents()`](https://farach.github.io/foundryR/reference/foundry_agents.md)
  : List Foundry agents
- [`foundry_agent_get()`](https://farach.github.io/foundryR/reference/foundry_agent_get.md)
  : Retrieve a Foundry agent
- [`foundry_agent_delete()`](https://farach.github.io/foundryR/reference/foundry_agent_delete.md)
  : Delete a Foundry agent
- [`foundry_agent_versions()`](https://farach.github.io/foundryR/reference/foundry_agent_versions.md)
  : List versions of a Foundry agent
- [`foundry_agent_reference()`](https://farach.github.io/foundryR/reference/foundry_agent_reference.md)
  : Reference a Foundry agent from the Responses API

## Conversations and vector stores

Manage server-side Responses API conversations and Azure-hosted vector
stores for shared retrieval workflows.

- [`foundry_conversation_create()`](https://farach.github.io/foundryR/reference/foundry_conversations.md)
  [`foundry_conversations()`](https://farach.github.io/foundryR/reference/foundry_conversations.md)
  [`foundry_conversation_get()`](https://farach.github.io/foundryR/reference/foundry_conversations.md)
  [`foundry_conversation_update()`](https://farach.github.io/foundryR/reference/foundry_conversations.md)
  [`foundry_conversation_delete()`](https://farach.github.io/foundryR/reference/foundry_conversations.md)
  [`foundry_conversation_items()`](https://farach.github.io/foundryR/reference/foundry_conversations.md)
  [`foundry_conversation_items_add()`](https://farach.github.io/foundryR/reference/foundry_conversations.md)
  : Manage Responses API conversations
- [`foundry_vector_store_create()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_stores()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_store_get()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_store_modify()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_store_delete()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_store_files()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_store_file_add()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_store_file_remove()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_store_file_batch()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  [`foundry_vector_search()`](https://farach.github.io/foundryR/reference/foundry_vector_stores.md)
  : Manage Azure OpenAI vector stores
- [`foundry_tool_file_search()`](https://farach.github.io/foundryR/reference/foundry_tool_file_search.md)
  : Create a file-search tool definition

## Text embeddings

Generate vector embeddings for semantic search, clustering, and machine
learning. Includes batch processing and similarity computation.

- [`foundry_embed()`](https://farach.github.io/foundryR/reference/foundry_embed.md)
  : Generate Text Embeddings
- [`foundry_embed_batch()`](https://farach.github.io/foundryR/reference/foundry_embed_batch.md)
  : Generate Text Embeddings in Parallel Batches
- [`foundry_similarity()`](https://farach.github.io/foundryR/reference/foundry_similarity.md)
  : Compute Cosine Similarity Between Embeddings

## Files and Batch API

Upload files, prepare JSONL request files, and manage asynchronous batch
jobs for large-scale annotation, extraction, and classification.

- [`foundry_file_upload()`](https://farach.github.io/foundryR/reference/foundry_file_upload.md)
  : Upload a file to Microsoft Foundry
- [`foundry_files()`](https://farach.github.io/foundryR/reference/foundry_files.md)
  : List uploaded Microsoft Foundry files
- [`foundry_file_get()`](https://farach.github.io/foundryR/reference/foundry_file_get.md)
  : Retrieve a Microsoft Foundry file
- [`foundry_file_delete()`](https://farach.github.io/foundryR/reference/foundry_file_delete.md)
  : Delete a Microsoft Foundry file
- [`foundry_file_download()`](https://farach.github.io/foundryR/reference/foundry_file_download.md)
  : Download Microsoft Foundry file content
- [`foundry_batch_requests()`](https://farach.github.io/foundryR/reference/foundry_batch_requests.md)
  : Write JSONL requests for the Batch API
- [`foundry_batch_create()`](https://farach.github.io/foundryR/reference/foundry_batch_create.md)
  : Create a Microsoft Foundry batch
- [`foundry_batches()`](https://farach.github.io/foundryR/reference/foundry_batches.md)
  : List Microsoft Foundry batches
- [`foundry_batch_get()`](https://farach.github.io/foundryR/reference/foundry_batch_get.md)
  : Retrieve a Microsoft Foundry batch
- [`foundry_batch_cancel()`](https://farach.github.io/foundryR/reference/foundry_batch_cancel.md)
  : Cancel a Microsoft Foundry batch
- [`foundry_batch_wait()`](https://farach.github.io/foundryR/reference/foundry_batch_wait.md)
  : Wait for a Microsoft Foundry batch to finish
- [`foundry_batch_results()`](https://farach.github.io/foundryR/reference/foundry_batch_results.md)
  : Parse completed Microsoft Foundry batch results
- [`foundry_extract_batch()`](https://farach.github.io/foundryR/reference/foundry_extract_batch.md)
  : Extract structured data with the Batch API
- [`foundry_extract_batch_results()`](https://farach.github.io/foundryR/reference/foundry_extract_batch_results.md)
  : Collect completed structured extraction batch results
- [`foundry_usage()`](https://farach.github.io/foundryR/reference/foundry_usage.md)
  : Summarise token usage for foundryR results

## Evaluations

Run Microsoft Foundry cloud evaluations from data frames. Grade existing
columns or have a model deployment or agent generate responses first,
then get grader results joined to your rows. Lower-level functions build
graders (string check, text similarity, model-graded labels and scores,
and Azure built-in evaluators), data sources, evaluations, and runs.

- [`foundry_evaluate()`](https://farach.github.io/foundryR/reference/foundry_evaluate.md)
  **\[experimental\]** : Evaluate a data frame with Microsoft Foundry
  cloud evaluation
- [`foundry_eval_run_wait()`](https://farach.github.io/foundryR/reference/foundry_eval_run_wait.md)
  **\[experimental\]** : Wait for an evaluation run to finish
- [`foundry_eval_run_results()`](https://farach.github.io/foundryR/reference/foundry_eval_run_results.md)
  **\[experimental\]** : Collect evaluation results joined to the
  evaluated rows
- [`foundry_grader_string_check()`](https://farach.github.io/foundryR/reference/foundry_grader_string_check.md)
  : String-check grader
- [`foundry_grader_text_similarity()`](https://farach.github.io/foundryR/reference/foundry_grader_text_similarity.md)
  : Text-similarity grader
- [`foundry_grader_label_model()`](https://farach.github.io/foundryR/reference/foundry_grader_label_model.md)
  : Label-model grader
- [`foundry_grader_score_model()`](https://farach.github.io/foundryR/reference/foundry_grader_score_model.md)
  : Score-model grader
- [`foundry_grader_azure_ai()`](https://farach.github.io/foundryR/reference/foundry_grader_azure_ai.md)
  : Microsoft Foundry built-in evaluator grader
- [`foundry_eval_item()`](https://farach.github.io/foundryR/reference/foundry_eval_item.md)
  : Build an evaluation item for model-based graders
- [`foundry_eval_data_config()`](https://farach.github.io/foundryR/reference/foundry_eval_data_config.md)
  : Define an evaluation data-source configuration
- [`foundry_eval_run_data()`](https://farach.github.io/foundryR/reference/foundry_eval_run_data.md)
  : Define an evaluation run data source
- [`foundry_eval_create()`](https://farach.github.io/foundryR/reference/foundry_eval_create.md)
  : Create an evaluation
- [`foundry_evals()`](https://farach.github.io/foundryR/reference/foundry_evals.md)
  : List evaluations
- [`foundry_eval_get()`](https://farach.github.io/foundryR/reference/foundry_eval_get.md)
  : Retrieve an evaluation
- [`foundry_eval_delete()`](https://farach.github.io/foundryR/reference/foundry_eval_delete.md)
  : Delete an evaluation
- [`foundry_eval_run_create()`](https://farach.github.io/foundryR/reference/foundry_eval_run_create.md)
  : Create an evaluation run
- [`foundry_eval_runs()`](https://farach.github.io/foundryR/reference/foundry_eval_runs.md)
  : List evaluation runs
- [`foundry_eval_run_get()`](https://farach.github.io/foundryR/reference/foundry_eval_run_get.md)
  : Retrieve an evaluation run
- [`foundry_eval_run_cancel()`](https://farach.github.io/foundryR/reference/foundry_eval_run_cancel.md)
  : Cancel an evaluation run
- [`foundry_eval_run_output_items()`](https://farach.github.io/foundryR/reference/foundry_eval_run_output_items.md)
  : List evaluation run output items

## tidymodels integration

Add Foundry text embeddings to tidymodels recipes.

- [`step_foundry_embed()`](https://farach.github.io/foundryR/reference/step_foundry_embed.md)
  [`tidy(`*`<step_foundry_embed>`*`)`](https://farach.github.io/foundryR/reference/step_foundry_embed.md)
  : Foundry Embedding Recipe Step
- [`bake(`*`<step_foundry_embed>`*`)`](https://farach.github.io/foundryR/reference/bake.step_foundry_embed.md)
  : Apply the Foundry embedding step to new data
- [`prep(`*`<step_foundry_embed>`*`)`](https://farach.github.io/foundryR/reference/prep.step_foundry_embed.md)
  : Prepare the Foundry embedding step
- [`print(`*`<step_foundry_embed>`*`)`](https://farach.github.io/foundryR/reference/print.step_foundry_embed.md)
  : Print method for step_foundry_embed
- [`required_pkgs(`*`<step_foundry_embed>`*`)`](https://farach.github.io/foundryR/reference/required_pkgs.step_foundry_embed.md)
  : Required packages for step_foundry_embed
- [`foundry_cache_clear()`](https://farach.github.io/foundryR/reference/foundry_cache_clear.md)
  : Clear the foundryR embedding cache

## Chat completions

Send chat-completion requests to Azure OpenAI deployments in Microsoft
Foundry.

- [`foundry_chat()`](https://farach.github.io/foundryR/reference/foundry_chat.md)
  : Chat with a Microsoft Foundry model

## Audio and speech

Transcribe and translate research audio, including MAI-Transcribe models
through LLM Speech, and synthesize text-to-speech audio files.

- [`foundry_transcribe()`](https://farach.github.io/foundryR/reference/foundry_transcribe.md)
  : Transcribe an audio file with Microsoft Foundry
- [`foundry_translate_audio()`](https://farach.github.io/foundryR/reference/foundry_translate_audio.md)
  : Translate an audio file with Microsoft Foundry
- [`foundry_speak()`](https://farach.github.io/foundryR/reference/foundry_speak.md)
  **\[experimental\]** : Generate speech audio from text

## Experimental media

Generate and edit images with GPT-image models through the v1 image
APIs.

- [`foundry_image()`](https://farach.github.io/foundryR/reference/foundry_image.md)
  : Generate Images with Microsoft Foundry
- [`foundry_image_edit()`](https://farach.github.io/foundryR/reference/foundry_image_edit.md)
  **\[experimental\]** : Edit an image with Microsoft Foundry
- [`foundry_save_image()`](https://farach.github.io/foundryR/reference/foundry_save_image.md)
  : Save Generated Image to File
- [`foundry_set_image_endpoint()`](https://farach.github.io/foundryR/reference/foundry_set_image_endpoint.md)
  : Set Image Generation Endpoint
- [`foundry_set_image_key()`](https://farach.github.io/foundryR/reference/foundry_set_image_key.md)
  : Set Image Generation API Key

## Model discovery

Look up model availability and retirement dates on the resource, then
find deployment names and versions in your project.

- [`foundry_models()`](https://farach.github.io/foundryR/reference/foundry_models.md)
  : List or retrieve models available to a Foundry resource
- [`foundry_deployments()`](https://farach.github.io/foundryR/reference/foundry_deployments.md)
  : List or retrieve deployments in a Microsoft Foundry project
