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

(ert-deftest satysfi-mode-completes-local-commands ()
  (with-temp-buffer
    (insert "let-inline \\heading text = {#text;}\n"
            "let-block +paragraph text = '<>\n"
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

(ert-deftest satysfi-mode-file-association-and-reentry ()
  (let ((satysfi-program "/opt/SATySFi Tools/satysfi"))
    (dolist (extension '("saty" "satyh" "satyg"))
      (with-temp-buffer
        (setq buffer-file-name (concat "/tmp/-a draft." extension))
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
              (should (equal command
                             (concat (shell-quote-argument satysfi-program) " "
                                     (shell-quote-argument "./-a draft.saty"))))
            (should-not (local-variable-p 'compile-command))))))))

;; Local Variables:
;; indent-tabs-mode: nil
;; End:

;;; satysfi-mode-tests.el ends here
