# Stage 1 audit

Base `70a2deae91a08a11568cf96d5efc4ba63961310a`. Full review covers satysfi-mode.el:1-412, satysfi-mode-tests.el:1-287, Makefile, git-hooks/pre-commit, .github/workflows/test.yml, .github/workflows/actions.lock.
All three findings require independent review. No removal is authorized by this audit.

## S1  Imenu indexes parenthesized prose

`satysfi-mode.el:165-168,299-323`

In a temporary satysfi-mode buffer containing `let doc = {Example (\nlet hidden = text\n)}\nlet visible = 1\n` (expand the newlines), `(satysfi--imenu-index)` returns doc, hidden and visible under Bindings. The documented document-text exclusion requires only doc and visible. The innermost opener is `(`, which hides the surrounding `{` from the context check. A fix must preserve actual program arguments inside text.

## S2  Two font-lock tests repeat the same span check

`satysfi-mode-tests.el:65-69,86-90`

Both loops search for each example in order and assert the face on every character. One derives the start by subtracting the string length, the other uses match-beginning. A shared assertion could preserve both fixtures, the nil-face checks and the per-character coverage.

## S3  Ten faces have no internal consumers

`satysfi-mode.el:57-100,107-110`

Each satysfi-{comment,comment-delimiter,string,doc,keyword,builtin,function-name,variable-name,type,warning}-face occurs only in its defface across both Lisp files. Lines 213 and 280 use standard comment and keyword faces. These names remain public theme interfaces. External use is unknown.

## Negative checks

All 13 ERT tests assert observable results. The second indentation passes check idempotence.
The three command matchers adapt distinct patterns to Font Lock's single-limit callback.
No redundant wrappers, implementation restatements, unreachable branches or fixed sleeps found.
The ten measured runs have no unexpected outcomes. See `baseline.json` for timings.
