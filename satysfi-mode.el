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
;; buffer, and \[compile] in a .saty buffer to run SATySFi.


;;; Code:

(require 'compile)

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

(defun satysfi--program-context-p (state)
  "Return non-nil if parser STATE is in SATySFi program code."
  (let ((opener (nth 1 state)))
    (not (or (nth 8 state) (and opener (memq (char-after opener) '(?{ ?<)))))))

(defun satysfi--syntax-propertize (start end)
  "Mark SATySFi literal and block delimiters between START and END."
  (goto-char start)
  (while (let ((case-fold-search nil))
           (re-search-forward
            (rx (or (+ "`") "\\" "'<" ">"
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
         ((eq (char-after begin) ?>)
          (when (and (nth 1 state) (eq (char-after (nth 1 state)) ?<))
            (put-text-property begin finish 'syntax-table (string-to-syntax ")<"))))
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

(defun satysfi--match-inline-command (limit)
  "Find the next unescaped inline command before LIMIT."
  (let ((regexp (concat (regexp-quote "\\") satysfi--command-name))
        found)
    (while (and (not found) (re-search-forward regexp limit t))
      (unless (nth 5 (save-excursion (save-match-data (syntax-ppss (match-beginning 0)))))
        (setq found t)))
    found))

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
    (,(concat "\\+" satysfi--command-name) . 'satysfi-column-command-face)
    (,(concat "#" satysfi--command-name ";") . 'satysfi-var-in-string-face)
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

(defun satysfi-completion-at-point ()
  "Complete inline and block commands declared in the current buffer."
  (let* ((end (point))
         (start (save-excursion
                  (skip-chars-backward "A-Za-z0-9.@-")
                  (when (memq (char-before) '(?\\ ?+))
                    (1- (point))))))
    (when (and start
               (let ((state (save-excursion (syntax-ppss start))))
                 (not (or (nth 8 state) (nth 5 state)))))
      (let ((prefix (char-after start))
            candidates)
        (save-excursion
          (save-restriction
            (widen)
            (goto-char (point-min))
            (let ((case-fold-search nil)
                  (declaration (concat "^[ \t]*let-"
                                       (if (eq prefix ?+) "block" "\\(?:inline\\|math\\)")
                                       "\\_>"))
                  (command (concat (regexp-quote (char-to-string prefix)) satysfi--command-name)))
              (while (re-search-forward declaration nil t)
                (when (satysfi--program-context-p
                       (save-excursion (save-match-data (syntax-ppss (match-beginning 0)))))
                  (save-excursion
                    (forward-comment (buffer-size))
                    (when (looking-at command)
                      (push (match-string-no-properties 0) candidates))))))))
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
      (concat (shell-quote-argument satysfi-program) " "
              (shell-quote-argument
               (concat "./" (file-name-nondirectory buffer-file-name))))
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
