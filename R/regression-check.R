# Only inspect the language object. Never run expressions from a sidecar.
external_terms <- function(form, terms) {
  if (is.character(form)) {
    parsed <- tryCatch(parse(text = form, keep.source = FALSE), error = function(e) NULL)
    form <- if (length(parsed) == 1L) parsed[[1]]
  }
  additive <- function(x) {
    if (is.symbol(x)) return(TRUE)
    is.call(x) && length(x) == 3L && identical(x[[1]], quote(`+`)) &&
      additive(x[[2]]) && additive(x[[3]])
  }
  if (!is.call(form) || length(form) != 3L || !identical(form[[1]], quote(`~`)) ||
        !identical(form[[2]], quote(Y - f)) || !additive(form[[3]]) ||
        !identical(terms, c("(Intercept)", all.vars(form[[3]])))) {
    cli::cli_abort(c("External formula and fitted terms must be additive and match.",
                     "i" = "Use {.fn foundry_regress} for complex formulas."))
  }
}


check_coefficients <- function(b, se, lo, hi, terms, conf = NULL, df = Inf) {
  n <- length(b)
  if (!n || any(lengths(list(se, lo, hi, terms)) != n) ||
        anyNA(terms) || any(!nzchar(terms)) || anyDuplicated(terms) ||
        any(!is.finite(c(b, se, lo, hi))) || any(se < 0) ||
        any(lo > b | b > hi) || any((se == 0) != (hi == lo)) ||
        !isTRUE(all.equal(b, (lo + hi) / 2, tolerance = 1e-8, check.attributes = FALSE)) ||
        (!is.null(conf) && !isTRUE(all.equal(hi - lo, 2 * review_critical(conf, df) * se,
                                             tolerance = 1e-8, check.attributes = FALSE)))) {
    cli::cli_abort("Inconsistent coefficient, interval or standard error.")
  }
  if (is.null(conf) && any(se > 0)) {
    scale <- ((hi - lo) / se)[se > 0]
    if (any(!is.finite(scale)) || diff(range(scale)) > 1e-7 * max(scale)) {
      cli::cli_abort("Inconsistent coefficient interval widths and standard errors.")
    }
  }
}


check_external_fit <- function(fit) {
  b <- fit@coefficients
  external_terms(fit@formula, names(b))
  if (!identical(as.numeric(b), as.numeric(fit@fit$est)) ||
        !identical(as.numeric(fit@se), as.numeric(fit@fit$se))) {
    cli::cli_abort("External coefficient or standard error differs from the fitted results.")
  }
  check_coefficients(b, fit@se, fit@ci[, 1], fit@ci[, 2], names(b))
}
