# provenance preserves methods and denominators without raw records

    Code
      print(rel)
    Output
      Annotation reliability (nominal, 0 bootstrap draws)
      For help, 3 of 3 units had paired ratings and 1 fell short of stability criteria. Unanimity was 66.7%. Nominal alpha was 0.600. We compared 3 of 3 reviews with modal labels. Accuracy was 0.667 and kappa was 0.400.
    Code
      cat(sub("foundryR [0-9.]+", "foundryR VERSION", methods_paragraph(p)), "\n",
      sep = "")
    Output
      We used foundryR VERSION and deployment demo to annotate 3 units with codebook tasks v1.0.0. We planned 3 ratings per unit in realtime mode (temperature model default). 0 ratings failed or were missing. The human review set comprised 3 units (simple random design). For help, 3 of 3 units had paired ratings and 1 fell short of stability criteria. Unanimity was 66.7%. Nominal alpha was 0.600. We compared 3 of 3 reviews with modal labels. Accuracy was 0.667 and kappa was 0.400.
    Code
      json$created <- json$session <- NULL
      json$parameters$started <- json$parameters$finished <- NULL
      json$gold$design_sha256 <- json$gold$sample_sha256 <- json$data$sha256 <- "HASH"
      json$model$endpoint_sha256 <- json$codebook$sha256 <- "HASH"
      cat(jsonlite::toJSON(json, auto_unbox = TRUE, pretty = TRUE, null = "null"),
      "\n", sep = "")
    Output
      {
        "provenance_version": "1.1",
        "codebook": {
          "name": "tasks",
          "version": "1.0.0",
          "sha256": "HASH",
          "n_examples": 0,
          "schema": {
            "type": "object",
            "properties": {
              "help": {
                "type": "boolean"
              }
            },
            "required": [
              "help"
            ],
            "additionalProperties": false
          }
        },
        "model": {
          "id": null,
          "version": null,
          "observed": [
            {
              ".model": null,
              ".model_version": null
            }
          ],
          "deployment": "demo",
          "endpoint_sha256": "HASH",
          "api": "resource"
        },
        "parameters": {
          "temperature": null,
          "reps": 3,
          "seed": null,
          "mode": "realtime",
          "max_output_tokens": 1024,
          "reasoning": null,
          "top_p": null
        },
        "data": {
          "n_units": 3,
          "id_col": "unit",
          "text_col": "text",
          "unit_hash_algo": "sha256",
          "sha256": "HASH"
        },
        "gold": {
          "n": 3,
          "design": "simple random",
          "strata": null,
          "design_sha256": "HASH",
          "sample_sha256": "HASH",
          "seed": 42,
          "counts": [
            {
              "stratum": "all",
              "population": 3,
              "selected": 3
            }
          ]
        },
        "usage": {
          "requests": 9,
          "cached": 0,
          "reused": 0,
          "failures": 0,
          "complete": false,
          "prompt_tokens": null,
          "completion_tokens": null,
          "rates": null,
          "est_cost_usd": null
        },
        "reliability": {
          "level": "nominal",
          "boot": 0,
          "conf": 0.95,
          "seed": null,
          "threshold": 0.8,
          "summary": [
            {
              "field": "help",
              "units": 3,
              "paired": 3,
              "alpha": 0.6,
              "lower": null,
              "upper": null,
              "valid_draws": 0,
              "pct_unanimous": 66.6667,
              "unstable": 1,
              "unresolved": 0,
              "reviewed": 3,
              "missing_reviews": 0,
              "excluded": 0,
              "compared": 3,
              "accuracy": 0.6667,
              "kappa": 0.4
            }
          ],
          "per_class": [
            {
              "field": "help",
              "label": "FALSE",
              "support": 2,
              "precision": 1,
              "recall": 0.5,
              "sensitivity": 0.5,
              "specificity": 1
            },
            {
              "field": "help",
              "label": "TRUE",
              "support": 1,
              "precision": 0.5,
              "recall": 1,
              "sensitivity": 1,
              "specificity": 0.5
            }
          ],
          "text": "For help, 3 of 3 units had paired ratings and 1 fell short of stability criteria. Unanimity was 66.7%. Nominal alpha was 0.600. We compared 3 of 3 reviews with modal labels. Accuracy was 0.667 and kappa was 0.400."
        },
        "estimate": null
      }

