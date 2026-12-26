;;; satysfi-mode.el --- Major mode for SATySFi  -*- lexical-binding: t; -*-

;; Copyright (C) 2020  Naoya Yamashita

;; Author: Naoya Yamashita <conao3@gmail.com>
;; Version: 0.0.1
;; Keywords: convenience
;; Package-Requires: ((emacs "26.1"))
;; URL: https://github.com/conao3/satysfi-mode.el

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;; Commentary:

;; Edit .saty, .satyh, and .satyg files with highlighting and indentation.
;; Use \[completion-at-point] to complete commands defined in the current
;; buffer, \[imenu] to jump to declarations, and \[compile] in a .saty
;; buffer to run SATySFi.


;;; Code:

(require 'compile)
(require 'imenu)

(defgroup satysfi nil
  "Major mode for editing SATySFi files."
  :group 'convenience
  :link '(url-link :tag "GitHub" "https://github.com/conao3/satysfi-mode.el"))

(defface satysfi-preprocessor-face
  '((t :inherit font-lock-preprocessor-face))
  "Font Lock mode face used to highlight preprocessor directives."
  :group 'satysfi)

(defface satysfi-header-require-face
  '((t :inherit font-lock-string-face))
  "Face for the package name in an @require directive."
  :group 'satysfi)

(defface satysfi-header-import-face
  '((t :inherit font-lock-string-face))
  "Face for the path in an @import directive."
  :group 'satysfi)

(defface satysfi-comment-face
  '((t :inherit font-lock-comment-face))
  "Face name to use for comments."
  :group 'satysfi)

(defface satysfi-comment-delimiter-face
  '((t :inherit font-lock-comment-delimiter-face))
  "Face name to use for comment delimiters."
  :group 'satysfi)

(defface satysfi-string-face
  '((t :inherit font-lock-string-face))
  "Face name to use for strings."
  :group 'satysfi)

(defface satysfi-doc-face
  '((t :inherit font-lock-doc-face))
  "Face name to use for documentation."
  :group 'satysfi)

(defface satysfi-keyword-face
  '((t :inherit font-lock-keyword-face))
  "Face name to use for keywords."
  :group 'satysfi)

(defface satysfi-builtin-face
  '((t :inherit font-lock-builtin-face))
  "Face name to use for builtins."
  :group 'satysfi)

(defface satysfi-function-name-face
  '((t :inherit font-lock-function-name-face))
  "Face name to use for function names."
  :group 'satysfi)

(defface satysfi-variable-name-face
  '((t :inherit font-lock-variable-name-face))
  "Face name to use for variable names."
  :group 'satysfi)

(defface satysfi-type-face
  '((t :inherit font-lock-type-face))
  "Face name to use for type and class names."
  :group 'satysfi)

(defface satysfi-constant-face
  '((t :inherit font-lock-constant-face))
  "Face name to use for constant and label names."
  :group 'satysfi)

(defface satysfi-warning-face
  '((t :inherit font-lock-warning-face))
  "Face name to use for things that should stand out."
  :group 'satysfi)

(defface satysfi-row-command-face
  '((t :inherit font-lock-function-name-face))
  "Face for SATySFi inline commands."
  :group 'satysfi)

(defface satysfi-column-command-face
  '((t :inherit font-lock-variable-name-face))
  "Face for SATySFi block commands."
  :group 'satysfi)

(defface satysfi-var-in-string-face
  '((t :inherit font-lock-variable-name-face))
  "Face for variable references in SATySFi text."
  :group 'satysfi)

(defface satysfi-escaped-character
  '((t :inherit font-lock-regexp-grouping-backslash))
  "Face for an escaped character in SATySFi text."
  :group 'satysfi)

(defface satysfi-literal-area
  '((t :inherit font-lock-string-face))
  "Face for a SATySFi literal."
  :group 'satysfi)



(defcustom satysfi-program "satysfi"
  "Executable used by \\[compile] in SATySFi document buffers."
  :type 'string
  :group 'satysfi)

(defcustom satysfi-indent-offset 2
  "Number of spaces to indent inside a SATySFi group."
  :type 'natnum
  :group 'satysfi)

(defvar satysfi-mode-syntax-table
  (let ((table (make-syntax-table)))
    (modify-syntax-entry ?- "_" table)
    (modify-syntax-entry ?\" "." table)
    (modify-syntax-entry ?' "." table)
    (modify-syntax-entry ?% "<" table)
    (modify-syntax-entry ?\r ">" table)
    (modify-syntax-entry ?\n ">" table)
    table)
  "Syntax table for `satysfi-mode'.")

(defconst satysfi--command-name
  (rx (* (in "A-Z") (* (in "A-Za-z0-9-")) ".")
      (in "A-Za-z") (* (in "A-Za-z0-9-")) (? "@"))
  "Regexp for a command name, optionally qualified by a module.")

(defun satysfi--command-argument-p (opener text)
  "Return non-nil if OPENER delimits a program argument of a command.
TEXT is the position of the delimiter that opens the enclosing text."
  (save-excursion
    (goto-char opener)
    (let ((marker (if (eq (char-after text) ?<) ?+ ?\\)))
      (while (progn
               (forward-comment (- (buffer-size)))
               (skip-chars-backward "?:*!")
               (forward-comment (- (buffer-size)))
               ;; Skip any preceding program argument of the same command.
               (and (memq (char-before) '(?\) ?\]))
                    (let ((start (ignore-errors (scan-lists (point) -1 0))))
                      (and start (> start text) (goto-char start))))))
      (and (< (skip-chars-backward "A-Za-z0-9.@-") 0)
           (eq (char-before) marker)
           (satysfi--unescaped-p (1- (point)))))))

(defun satysfi--program-context-p (state)
  "Return non-nil if parser STATE is in SATySFi program code."
  (unless (nth 8 state)
    (let (text)
      ;; TEXT is the innermost text opener not left through a program argument.
      (dolist (opener (nth 9 state))
        (cond
         ((memq (char-after opener) '(?{ ?<))
          (setq text opener))
         ((and text (satysfi--command-argument-p opener text))
          (setq text nil))))
      (not text))))

(defun satysfi--syntax-propertize (start end)
  "Mark SATySFi literal and block delimiters between START and END."
  (goto-char start)
  (while (let ((case-fold-search nil))
           (re-search-forward
            (rx (or (+ "`") "\\" "'<" (in "<>")
                    (group symbol-start (or "struct" "sig" "end") symbol-end)))
            end t))
    (let* ((begin (match-beginning 0))
           (finish (point))
           (state (save-excursion (save-match-data (syntax-ppss begin))))
           (string-start (nth 8 state)))
      (unless (or (nth 4 state) (nth 5 state))
        (cond
         ((eq (char-after begin) ?`)
          (cond
           ((not (nth 3 state))
            (put-text-property begin (1+ begin) 'syntax-table (string-to-syntax "|")))
           ((= (- finish begin)
               (save-excursion
                 (goto-char string-start)
                 (skip-chars-forward "`")))
            (put-text-property (1- finish) finish 'syntax-table (string-to-syntax "|")))))
         ((nth 3 state)
          (when (eq (char-after begin) ?\\)
            (put-text-property begin finish 'syntax-table (string-to-syntax "."))))
         ((eq (char-after begin) ?')
          (put-text-property (1+ begin) finish 'syntax-table (string-to-syntax "(>")))
         ((and (memq (char-after begin) '(?< ?>))
               (nth 1 state) (eq (char-after (nth 1 state)) ?<))
          ;; Vertical command arguments open without a leading apostrophe.
          (put-text-property begin finish 'syntax-table
                             (string-to-syntax (if (eq (char-after begin) ?<) "(>" ")<"))))
         ((and (match-beginning 1)
               (satysfi--program-context-p state)
               (not (memq (char-before begin) '(?+ ?# ?. ?'))))
          (if (eq (char-after begin) ?s)
              (put-text-property begin (1+ begin) 'syntax-table (string-to-syntax "(e"))
            (when (and (nth 1 state) (eq (char-after (nth 1 state)) ?s))
              (put-text-property begin (1+ begin) 'syntax-table (string-to-syntax ")s"))))))))))

(defun satysfi--syntactic-face (state)
  "Return the face for the literal or comment described by STATE."
  (if (nth 3 state) 'satysfi-literal-area 'font-lock-comment-face))

(defun satysfi--unescaped-p (position)
  "Return non-nil if POSITION is unescaped and outside comments and literals."
  (let ((state (save-excursion (save-match-data (syntax-ppss position)))))
    (not (or (nth 8 state) (nth 5 state)))))

(defun satysfi--match-unescaped (regexp limit)
  "Search for an unescaped match of REGEXP before LIMIT."
  (let (found)
    (while (and (not found) (re-search-forward regexp limit t))
      (setq found (satysfi--unescaped-p (match-beginning 0))))
    found))

(defun satysfi--match-inline-command (limit)
  "Find the next unescaped inline command before LIMIT."
  (satysfi--match-unescaped (concat (regexp-quote "\\") satysfi--command-name)
                           limit))

(defun satysfi--match-block-command (limit)
  "Find the next unescaped block command before LIMIT."
  (satysfi--match-unescaped (concat "[+]" satysfi--command-name) limit))

(defun satysfi--match-text-variable (limit)
  "Find the next unescaped text variable before LIMIT."
  (satysfi--match-unescaped (concat "#" satysfi--command-name ";") limit))

(defun satysfi--header-regexp (directive)
  "Return the Font Lock regexp for a header DIRECTIVE."
  (concat "^[ \t]*\\(" directive "\\):[ \t]*\\([^ \t\r\n]+\\)"))

(defconst satysfi--keywords
  (regexp-opt
   '("let" "let-rec" "let-mutable" "let-inline" "let-block" "let-math" "in" "and"
     "match" "with" "when" "as" "if" "then" "else" "fun"
     "type" "constraint" "val" "direct" "of"
     "module" "struct" "sig" "end"
     "before" "while" "do"
     "controls" "cycle"
     "command" "inline-cmd" "block-cmd" "math-cmd"
     "not" "mod" "true" "false")
   'symbols))

(defun satysfi--match-keyword (limit)
  "Find the next program keyword before LIMIT."
  (let (found)
    (while (and (not found)
                (let ((parse-sexp-lookup-properties nil))
                  (re-search-forward satysfi--keywords limit t)))
      (when (satysfi--program-context-p
             (save-excursion (save-match-data (syntax-ppss (match-beginning 0)))))
        (setq found t)))
    found))

(defvar satysfi-mode-font-lock-keywords
  `((satysfi--match-inline-command . 'satysfi-row-command-face)
    (satysfi--match-block-command . 'satysfi-column-command-face)
    (satysfi--match-text-variable . 'satysfi-var-in-string-face)
    (,(satysfi--header-regexp "@require")
     (1 'satysfi-preprocessor-face)
     (2 'satysfi-header-require-face))
    (,(satysfi--header-regexp "@import")
     (1 'satysfi-preprocessor-face)
     (2 'satysfi-header-import-face))
    (,(satysfi--header-regexp "@stage")
     (1 'satysfi-preprocessor-face)
     (2 'satysfi-constant-face))
    (satysfi--match-keyword . font-lock-keyword-face)
    (,(rx "\\" (in " -@" "[-`" "{-~")) . 'satysfi-escaped-character))
  "Font Lock keywords for `satysfi-mode'.")

(defconst satysfi--declaration-kinds
  '(("module" . "Modules")
    ("type" . "Types")
    ("let" . "Bindings")
    ("let-rec" . "Bindings")
    ("let-mutable" . "Bindings")
    ("let-inline" . "Commands")
    ("let-block" . "Commands")
    ("let-math" . "Commands"))
  "Alist mapping declaration keywords to Imenu categories.")

(defconst satysfi--declaration-regexp
  (concat "^[ \t]*" (regexp-opt (mapcar #'car satysfi--declaration-kinds) 'symbols))
  "Regexp matching a declaration keyword at the start of a line.")

(defconst satysfi--inline-declaration-regexp
  (concat "^[ \t]*" (regexp-opt '("let-inline" "let-math") 'symbols))
  "Regexp matching an inline or math command declaration keyword.")

(defun satysfi--map-declarations (function &optional kinds regexp)
  "Call FUNCTION with the kind, name, and position of each declaration.
Scan the entire buffer in source order.  If KINDS is non-nil, scan only
declarations whose keyword is in KINDS.  REGEXP replaces the default
declaration regexp and must match every keyword in KINDS."
  (save-excursion
    (save-restriction
      (widen)
      (goto-char (point-min))
      (let ((case-fold-search nil))
        (while (re-search-forward (or regexp satysfi--declaration-regexp) nil t)
          (let ((kind (match-string-no-properties 1))
                (start (match-beginning 1)))
            (when (and (or (not kinds) (member kind kinds))
                       (satysfi--program-context-p
                        (save-excursion (syntax-ppss start))))
              (save-excursion
                (forward-comment (buffer-size))
                (when (looking-at
                       (cond ((equal kind "let-block")
                              (concat "[+]" satysfi--command-name))
                             ((member kind '("let-inline" "let-math"))
                              (concat (regexp-quote "\\") satysfi--command-name))
                             (t (rx (in "A-Za-z_") (* (in "A-Za-z0-9_-"))
                                    symbol-end))))
                  (funcall function kind (match-string-no-properties 0) (point)))))))))))

(defun satysfi--imenu-index ()
  "Return the grouped names and positions of SATySFi declarations."
  (let ((groups (mapcar #'list '("Modules" "Types" "Bindings" "Commands"))))
    (satysfi--map-declarations
     (lambda (kind name position)
       (push (cons name (if imenu-use-markers (copy-marker position) position))
             (cdr (assoc (cdr (assoc kind satysfi--declaration-kinds)) groups)))))
    (delq nil (mapcar (lambda (group)
                       (when (cdr group)
                         (cons (car group) (nreverse (cdr group)))))
                     groups))))

(defun satysfi-completion-at-point ()
  "Complete inline, math, and block commands in the current buffer."
  (let* ((end (point))
         (start (save-excursion
                  (skip-chars-backward "A-Za-z0-9.@-")
                  (when (memq (char-before) '(?\\ ?+))
                    (1- (point))))))
    (when (and start (save-restriction
                       (widen)
                       (satysfi--unescaped-p start)))
      (let ((block (eq (char-after start) ?+))
            candidates)
        (satysfi--map-declarations
         (lambda (_kind name _position) (push name candidates))
         (if block '("let-block") '("let-inline" "let-math"))
         (unless block satysfi--inline-declaration-regexp))
        (when candidates
          (list start end (delete-dups (nreverse candidates)) :exclusive 'no))))))

(defun satysfi-indent-line ()
  "Indent the current line according to its enclosing SATySFi group."
  (interactive)
  (let ((column (save-excursion
                  (back-to-indentation)
                  (let* ((state (syntax-ppss))
                         (opener (nth 1 state)))
                    (cond
                     ((nth 3 state) nil)
                     ((not opener) 0)
                     (t
                      (let ((closing (or (and (not (eobp))
                                              (eq (syntax-class (syntax-after (point))) 5))
                                         (looking-at-p "|)"))))
                        (goto-char opener)
                        (+ (current-indentation)
                           (if closing 0 satysfi-indent-offset)))))))))
    (when column
      (let ((offset (- (current-column) (current-indentation))))
        (indent-line-to column)
        (when (> offset 0)
          (move-to-column (+ column offset)))))))

(defun satysfi--compile-command ()
  "Return the default compilation command for the current buffer."
  (if (and buffer-file-name (string-match-p "\\.saty\\'" buffer-file-name))
      (let ((name (file-relative-name buffer-file-name default-directory)))
        (concat (shell-quote-argument satysfi-program) " "
                (shell-quote-argument
                 (if (file-name-absolute-p name) name (concat "./" name)))))
    (eval (default-value 'compile-command))))

(define-derived-mode satysfi-mode prog-mode "SATySFi"
  "Major mode for editing SATySFi files."
  (setq-local syntax-propertize-function #'satysfi--syntax-propertize)
  (add-hook 'syntax-propertize-extend-region-functions #'syntax-propertize-wholelines nil t)
  (setq-local font-lock-defaults '(satysfi-mode-font-lock-keywords))
  (setq-local font-lock-syntactic-face-function #'satysfi--syntactic-face)
  (setq-local comment-start "% ")
  (setq-local comment-start-skip "%+ *")
  (setq-local electric-indent-chars '(?\n ?} ?\] ?\) ?>))
  (setq-local indent-tabs-mode nil)
  (setq-local indent-line-function #'satysfi-indent-line)
  (setq-local imenu-create-index-function #'satysfi--imenu-index)
  (add-hook 'completion-at-point-functions #'satysfi-completion-at-point nil t)
  (setq-local compile-command '(satysfi--compile-command)))

;;;###autoload
(add-to-list 'auto-mode-alist '("\\.saty[hg]?\\'" . satysfi-mode))
;;;###autoload
(add-to-list 'interpreter-mode-alist '("saty\\(h\\|sfi\\)?" . satysfi-mode))

(provide 'satysfi-mode)

;; Local Variables:
;; indent-tabs-mode: nil
;; End:

;;; satysfi-mode.el ends here
