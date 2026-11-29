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

(require 'cort)
(require 'satysfi-mode)

(cort-deftest satysfi-mode/face-without-color
  (cort-generate :equal
    (mapcar
     (lambda (face)
       `((list (face-attribute ',face :foreground)
               (face-attribute ',face :background))
         '(unspecified unspecified)))
     '(satysfi-row-command-face
       satysfi-column-command-face
       satysfi-var-in-string-face
       satysfi-escaped-character
       satysfi-literal-area))))

;; (provide 'satysfi-mode-tests)

;; Local Variables:
;; indent-tabs-mode: nil
;; End:

;;; satysfi-mode-tests.el ends here
