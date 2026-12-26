# Stage 2 independent review

Reviewed commit `9fcc0b89d95e7169053979a5d5fabc51e5ddf43d` on Debian 13 with GNU Emacs 30.1. A temporary copy passed byte compilation and all 13 ERT tests with `make test`. The three audit findings split one per verdict. Including the two supplemental leads gives **2 survived, 2 disproved, 1 vetoed**.

## S1 survived | Imenu indexes prose

In a fresh mode buffer, calling the installed `imenu-create-index-function` on the following text returned Bindings entries for doc, hidden and visible at positions 5, 26 and 47.

```text
let doc = {Example (
let hidden = text
)}
let visible = 1
```

Deleting just the parentheses leaves doc and visible. README.org:37 excludes document text. The existing Imenu test covers plain braces only. At satysfi-mode.el:165-168 the innermost opener is a parenthesis, so the declaration scan at lines 299-323 accepts hidden. A command argument introduced by `\cmd(` also admits the binding. Preserve program arguments when distinguishing prose punctuation. The predicate also serves keyword highlighting and syntax propertization, and completion shares the scanner.

## S2 disproved | Test helper extraction

At satysfi-mode-tests.el:65-69 and 86-90 both searches advance in fixture order and inspect each character. Subtracting the matched ASCII example length and reading the match start select equivalent spans here. The first fixture checks mixed syntax and the second checks escape parity. Both include nil expectations that catch excess highlighting. A helper would still run both loops and adds no coverage or verified speedup. Keep both tests.

## S3 vetoed | Public faces

Repository search outside the audit found only the ten definitions at satysfi-mode.el:57-100,107-110. The mode uses standard comment and keyword faces at lines 213 and 280. Loading it registers all 19 SATySFi faces in `face-list`, including the ten listed in the API snapshot. Themes, Customize and user Lisp can address them by name. Preserve every face and all other snapshot interfaces. External consumers cannot be ruled out by repository search.

## 10WH survived | Inline completion on sparse declarations

The general scanner extracts a keyword for every declaration before testing membership. The inline path requests exactly let-inline and let-math. Restricting the initial search to those two keywords avoids work on unrelated bindings. Keep the unrestricted Imenu scan, block completion, context checks, source order and duplicate handling.

Repeated the byte-compiled 10wh.md benchmark with alternating AB and BA order, starting with an excluded AB warmup. Each batch ran five queries on 30,000 bindings and 30 inline commands. Every full result matched the original. Times below are seconds, reordered into original and filtered columns.

```text
original  filtered
0.050982  0.009022
0.050906  0.008851
0.048668  0.008799
0.048194  0.009270
0.051446  0.008776
0.050912  0.008727
0.058252  0.008927
0.054301  0.008820
0.054048  0.013619
0.051266  0.009595
```

Median paired speedup was 5.70x and minimum was 3.97x. This clears 1.5x for warm inline queries on this fixture only. It establishes no gain for live edits, block commands or small buffers.

## CI disproved | Conditional cancellation

The workflow runs make test once per matrix entry, with compilation already included. Only 31.1 runs lint. Cancelling superseded PR runs leaves push runs in place and can discard diagnostics. The local estimate of 1.12436 runner-seconds assumes all four test steps are avoided. Completed steps save zero. No hosted measurement establishes a repeatable win from cancellation, caching or timeout changes. Both action references match actions.lock.

No fixed sleeps or timeout or cancellation victims were found in the tests, build, hook or workflow. Preserve intentional child sleeps. No source, test, API or workflow edits are needed for this review.

WORKFLOW_ACTIONS_LOCK_NEEDED: no
