;;; satysfi-mode-tests.el --- Test definitions for satysfi-mode  -*- lexical-binding: t; -*-

;; Copyright (C) 2019  Naoya Yamashita

;; Author: Naoya Yamashita <conao3@gmail.com>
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

;; Test definitions for `satysfi-mode'.


;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'imenu)
(require 'satysfi-mode)

(ert-deftest satysfi-mode-face-without-color ()
  (dolist (face '(satysfi-row-command-face
                  satysfi-column-command-face
                  satysfi-var-in-string-face
                  satysfi-escaped-character
                  satysfi-literal-area))
    (should (eq (face-attribute face :foreground) 'unspecified))
    (should (eq (face-attribute face :background) 'unspecified))))

(ert-deftest satysfi-mode-font-lock ()
  (with-temp-buffer
    (insert "@require: satyrographos/experimental/libraries\n"
            "@import: ./helpers/local-style\n"
            "let-rec f = ``100% ` raw\\`` % a comment\n"
            "{in \\% progress \\Styles.emph{#Title.name;} \\\\escaped}\n"
            "'<+Styles.p{some text}>\n")
    (satysfi-mode)
    (font-lock-ensure)
    (goto-char (point-min))
    (dolist (example '(("@require" . satysfi-preprocessor-face)
                       ("libraries" . satysfi-header-require-face)
                       ("local-style" . satysfi-header-import-face)
                       ("let-rec" . font-lock-keyword-face)
                       ("100% ` raw\\``" . satysfi-literal-area)
                       ("a comment" . font-lock-comment-face)
                       ("in" . nil)
                       ("\\%" . satysfi-escaped-character)
                       ("progress" . nil)
                       ("\\Styles.emph" . satysfi-row-command-face)
                       ("#Title.name;" . satysfi-var-in-string-face)
                       ("escaped" . nil)
                       ("+Styles.p" . satysfi-column-command-face)))
      (search-forward (car example))
      (let ((position (- (point) (length (car example)))))
        (while (< position (point))
          (should (eq (get-text-property position 'face) (cdr example)))
          (cl-incf position))))))

(ert-deftest satysfi-mode-command-faces-respect-escapes ()
  (with-temp-buffer
    (insert "'<\\+escaped \\\\+paragraph{\\#hidden; #visible; \\%literal}> % +ignored\n")
    (satysfi-mode)
    (font-lock-ensure)
    (goto-char (point-min))
    (dolist (example '(("\\+" . satysfi-escaped-character)
                       ("escaped" . nil)
                       ("\\\\" . satysfi-escaped-character)
                       ("+paragraph" . satysfi-column-command-face)
                       ("\\#" . satysfi-escaped-character)
                       ("hidden;" . nil)
                       ("#visible;" . satysfi-var-in-string-face)
                       ("\\%" . satysfi-escaped-character)
                       ("+ignored" . font-lock-comment-face)))
      (search-forward (car example))
      (let ((position (match-beginning 0)))
        (while (< position (point))
          (should (eq (get-text-property position 'face) (cdr example)))
          (cl-incf position))))))

(ert-deftest satysfi-mode-refontifies-after-editing-literal-fence ()
  (with-temp-buffer
    (insert "let raw = ``literal\n% still literal\n``\nlet next = true\n")
    (satysfi-mode)
    (font-lock-ensure)
    (goto-char (point-min))
    (search-forward "``")
    (delete-char -1)
    (font-lock-ensure)
    (search-forward "next")
    (should (nth 3 (syntax-ppss (point))))
    (goto-char (point-min))
    (search-forward "`")
    (insert "`")
    (font-lock-ensure)
    (search-forward "next")
    (should-not (nth 3 (syntax-ppss (point))))))

(ert-deftest satysfi-mode-indent-groups ()
  (with-temp-buffer
    (insert "document (|\n"
            "title = `Sample\n  literal line`;\n"
            "meta = [\n{Sample \\} text};\n];\n"
            "|) '<\n"
            "+p{\nBody text.\n}\n"
            "% > is a comment\n"
            ">\n"
            "let visible = 1 > 0\n")
    (satysfi-mode)
    (dotimes (_ 2)
      (indent-region (point-min) (point-max))
      (should (equal (buffer-string)
                     (concat "document (|\n"
                             "  title = `Sample\n  literal line`;\n"
                             "  meta = [\n    {Sample \\} text};\n  ];\n"
                             "|) '<\n"
                             "  +p{\n    Body text.\n  }\n"
                             "  % > is a comment\n"
                             ">\n"
                             "let visible = 1 > 0\n"))))))

(ert-deftest satysfi-mode-indent-nested-vertical-arguments ()
  (with-temp-buffer
    (insert "let doc = '<\n"
            "+section{Title}<\n+p{Body}\n>\n+p{After}\n>\n"
            "let smaller = 1 < 2\nlet next = 0\n")
    (satysfi-mode)
    (dotimes (_ 2)
      (indent-region (point-min) (point-max))
      (should (equal (buffer-string)
                     (concat "let doc = '<\n"
                             "  +section{Title}<\n    +p{Body}\n  >\n  +p{After}\n>\n"
                             "let smaller = 1 < 2\nlet next = 0\n"))))))

(ert-deftest satysfi-mode-completes-local-commands ()
  (with-temp-buffer
    (insert "let-inline\n  \\heading text = {#text;}\n"
            "let-block % block command\n  +paragraph text = '<>\n"
            "let raw = `sample\nlet-inline \\hidden\n`\n"
            "% let-inline \\hidden\n"
            "{\\hea}\n'<+par>\n% \\hea\n")
    (satysfi-mode)
    (goto-char (point-min))
    (search-forward "\\hea}")
    (backward-char)
    (should (equal (nth 2 (satysfi-completion-at-point)) '("\\heading")))
    (should (completion-at-point))
    (should (looking-back (regexp-quote "\\heading") (line-beginning-position)))
    (search-forward "+par>")
    (backward-char)
    (should (equal (nth 2 (satysfi-completion-at-point)) '("+paragraph")))
    (search-forward "\\hea")
    (should-not (satysfi-completion-at-point))))

(ert-deftest satysfi-mode-completion-respects-narrowed-context ()
  (with-temp-buffer
    (insert "let-inline \\heading text = {#text;}\n"
            "let raw = `sample\n\\hea\n`\n"
            "{\\hea}\n")
    (satysfi-mode)
    (goto-char (point-min))
    (forward-line 2)
    (save-restriction
      (narrow-to-region (line-beginning-position) (line-end-position))
      (goto-char (point-max))
      (should-not (satysfi-completion-at-point)))
    (forward-line 2)
    (save-restriction
      (narrow-to-region (line-beginning-position) (line-end-position))
      (goto-char (1- (point-max)))
      (should (completion-at-point))
      (should (equal (buffer-string) "{\\heading}")))))

(ert-deftest satysfi-mode-imenu-navigates-named-declarations ()
  (with-temp-buffer
    (insert "module Layout = struct\n"
            "let-rec width x = x\n"
            "let-block % Comment before the command name\n  +note = '<>\n"
            "let-math \\operator = {text}\n"
            "type style = Plain\n"
            "% module Comment = struct\n"
            "let raw = `example\nmodule Literal = struct\n`\n"
            "let text = {\nlet hidden = not code\n}\n"
            "let (x, y) = pair\n"
            "end\n")
    (satysfi-mode)
    (let* ((index (imenu--make-index-alist t))
           (bindings (cdr (assoc "Bindings" index)))
           (commands (cdr (assoc "Commands" index)))
           (modules (cdr (assoc "Modules" index)))
           (types (cdr (assoc "Types" index))))
      (should (equal (mapcar #'car bindings) '("width" "raw" "text")))
      (should (equal (mapcar #'car commands) '("+note" "\\operator")))
      (should (equal (mapcar #'car modules) '("Layout")))
      (should (equal (mapcar #'car types) '("style")))
      (save-window-excursion
        (switch-to-buffer (current-buffer))
        (goto-char (point-max))
        (imenu (assoc "+note" commands))
        (should (looking-at-p (regexp-quote "+note")))))))

;; Return the names of the bindings indexed by Imenu in TEXT.
(defun satysfi-mode-tests--bindings (text)
  (with-temp-buffer
    (insert text)
    (satysfi-mode)
    (mapcar #'car (cdr (assoc "Bindings" (funcall imenu-create-index-function))))))

(ert-deftest satysfi-mode-imenu-skips-punctuated-text ()
  (dolist (prose '("{Example (%s)}"
                   "{See [%s]}"
                   "{Outer ((%s))}"
                   "{\\emph{word} (%s)}"
                   "{\\break; (%s)}"
                   "{\\\\break (%s)}"
                   "{a +b (%s)}"
                   "{\\cmd(f {text (%s)})}"
                   "'<+p{Example (%s)}>"))
    (should (equal (satysfi-mode-tests--bindings
                    (concat "let doc = "
                            (format prose "\nlet hidden = text\n")
                            "\nlet visible = 1\n"))
                   '("doc" "visible")))))

(ert-deftest satysfi-mode-imenu-keeps-command-arguments ()
  (dolist (code '("(%s)"
                  "[%s]"
                  "{\\cmd(%s);}"
                  "{\\Mod.cmd [%s];}"
                  "{(see \\cmd(%s);)}"
                  "{\\cmd % note (\n (%s);}"
                  "{\\cmd?:(1)(f [2])(%s){text}}"
                  "{\\cmd?*(%s);}"
                  "{\\cmd((%s));}"
                  "${\\cmd!(%s)}"
                  "'<+cmd(%s);>"
                  "'<+cmd(|x = 1|)(%s)<+p{text}>>"))
    (should (equal (satysfi-mode-tests--bindings
                    (concat "let doc = "
                            (format (replace-regexp-in-string "% note" "%% note" code t t)
                                    "\nlet local = 1 in local\n")
                            "\nlet visible = 1\n"))
                   '("doc" "local" "visible")))))

(ert-deftest satysfi-mode-keywords-in-punctuated-text ()
  (with-temp-buffer
    (insert "let doc = {prose (if [then] end) \\cmd(fun x -> x);}\n")
    (satysfi-mode)
    (font-lock-ensure)
    (goto-char (point-min))
    (dolist (example '(("if" . nil) ("then" . nil) ("end" . nil)
                       ("fun" . font-lock-keyword-face)))
      (search-forward (car example))
      (should (eq (get-text-property (match-beginning 0) 'face) (cdr example))))))

(ert-deftest satysfi-mode-file-association-and-reentry ()
  (let ((satysfi-program "/opt/SATySFi Tools/satysfi"))
    (dolist (extension '("saty" "satyh" "satyg"))
      (with-temp-buffer
        (setq default-directory "/tmp/"
              buffer-file-name (concat "/tmp/-a draft." extension))
        (set-auto-mode)
        (should (eq major-mode 'satysfi-mode))
        (let ((hooks completion-at-point-functions)
              (command compile-command)
              (syntax (syntax-table)))
          (satysfi-mode)
          (should (equal completion-at-point-functions hooks))
          (should (eq (syntax-table) syntax))
          (should (equal compile-command command))
          (should (memq #'satysfi-completion-at-point hooks))
          (if (equal extension "saty")
              (should (equal (eval command)
                             (concat (shell-quote-argument satysfi-program) " "
                                     (shell-quote-argument "./-a draft.saty"))))
            (should (equal (eval command) (eval (default-value 'compile-command))))))))))

(ert-deftest satysfi-mode-compile-follows-visited-file ()
  (with-temp-buffer
    (setq default-directory "/tmp/"
          buffer-file-name "/tmp/satysfi-draft.saty")
    (satysfi-mode)
    (set-visited-file-name "/tmp/satysfi final.saty" t)
    (should (equal (eval compile-command)
                   (concat (shell-quote-argument satysfi-program) " "
                           (shell-quote-argument "./satysfi final.saty"))))
    (set-visited-file-name "/tmp/satysfi-final.satyh" t)
    (should (equal (eval compile-command) (eval (default-value 'compile-command))))
    (set-visited-file-name "/tmp/satysfi-reopened.saty" t)
    (should (equal (eval compile-command)
                   (concat (shell-quote-argument satysfi-program) " "
                           (shell-quote-argument "./satysfi-reopened.saty"))))))

(ert-deftest satysfi-mode-compile-honors-working-directory ()
  (with-temp-buffer
    (setq default-directory "/tmp/project/"
          buffer-file-name "/tmp/project/docs/-draft $1.saty")
    (satysfi-mode)
    (should (equal (eval compile-command)
                   (concat (shell-quote-argument satysfi-program) " "
                           (shell-quote-argument "./docs/-draft $1.saty"))))))

(ert-deftest satysfi-mode-indent-module-blocks ()
  (with-temp-buffer
    (insert "module Outer : sig\nval value : int\nend = struct\n"
            "module Inner = struct\n"
            "let sample = {end}\n% end\nlet literal = `end`\n"
            "type 'struct marker = End of 'struct\n"
            "let-block +end = '<>\n"
            "end\nlet value = 42\nend\nlet outside = 0\n")
    (satysfi-mode)
    (dotimes (_ 2)
      (indent-region (point-min) (point-max))
      (should (equal (buffer-string)
                     (concat "module Outer : sig\n  val value : int\nend = struct\n"
                             "  module Inner = struct\n"
                             "    let sample = {end}\n    % end\n    let literal = `end`\n"
                             "    type 'struct marker = End of 'struct\n"
                             "    let-block +end = '<>\n"
                             "  end\n  let value = 42\nend\nlet outside = 0\n"))))
    (font-lock-ensure)
    (goto-char (point-min))
    (search-forward "sig")
    (should (eq (get-text-property (- (point) 3) 'face) 'font-lock-keyword-face))))

;; Local Variables:
;; indent-tabs-mode: nil
;; End:

;;; satysfi-mode-tests.el ends here
