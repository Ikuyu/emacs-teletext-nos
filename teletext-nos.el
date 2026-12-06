 
;;; teletext-nos.el --- NOS Teletext provider -*- lexical-binding: t; -*-

;; Package-Requires: ((emacs "24.4") (teletext "0.1"))
;; Version: 0.3.0
;; URL: https://github.com/Ikuyu/emacs-teletext-nos
;; Keywords: comm help hypermedia
;;
;; Author: Edwin H. Jonkvorst <hetlevenkronen@gmail.com>
;; Copyright (C) 2023-2026 Edwin H. Jonkvorst.
;; Assisted-by: ChatGPT:GPT-6
;; License: MIT

;;; Commentary:
;;
;; NOS provider for the `teletext' package.
;; Uses the NOS Bitstream Vera Sans Mono font for 2x3 mosaics.

;;; Code:

(require 'url)
(require 'cl-lib)
(require 'subr-x)
(require 'teletext)

(defgroup teletext-nos nil
  "NOS Teletext provider."
  :group 'teletext)

(defconst teletext-nos--font-family
  "Bitstream Vera Sans Mono"
  "Font used for all NOS Teletext characters.")

(defvar teletext-nos--cache (make-hash-table :test #'equal)
  "Cache of recently retrieved NOS Teletext pages.")

(defconst teletext-nos--cache-seconds 60
  "Number of seconds to keep a page in the cache.")

(defconst teletext-nos--colors
  ["black" "red" "green" "yellow" "blue" "magenta" "cyan" "white"]
  "Teletext colour names, indexed by the NOS control code.")

(defun teletext-nos--setup-font ()
  "Set the NOS font for all Teletext faces and mosaic characters."
  (let ((font (font-spec :family teletext-nos--font-family)))
    (unless (find-font font)
      (display-warning
       'teletext-nos
       (format "Font not found: %s" teletext-nos--font-family))
      (error "NOS Teletext font is unavailable: %s"
             teletext-nos--font-family))
    ;; Make the NOS font available for all private-use mosaic characters.
    (set-fontset-font t '(#xF020 . #xF07F) font nil 'prepend)
    ;; Apply the font to every Teletext face.
    (dolist (face (face-list))
      (when (string-prefix-p "teletext--face-" (symbol-name face))
        (set-face-attribute face nil :family teletext-nos--font-family)))))

(defun teletext-nos--make-mosaic-table ()
  "Return a table mapping NOS mosaic codes to the NOS font's PUA glyphs."
  (let ((table (make-vector 128 ?\s)))
    ;; NOS codes 0x21-0x3F -> PUA U+F021-U+F03F.
    (dotimes (i 31)
      (aset table (+ #x21 i) (+ #xF021 i)))

    ;; NOS codes 0x60-0x7F -> PUA U+F060-U+F07F.
    (dotimes (i 32)
      (aset table (+ #x60 i) (+ #xF060 i)))

    ;; Ordinary printable characters and arrows.
    (aset table #x40 ?@)
    (dotimes (i 26)
      (aset table (+ #x41 i) (+ ?A i)))
    (aset table #x5b #x2190)
    (aset table #x5c #x00bd)
    (aset table #x5d #x2192)
    (aset table #x5e #x2191)
    (aset table #x5f ?_)
    table))

(defconst teletext-nos--mosaic-table
  (teletext-nos--make-mosaic-table)
  "Mapping from NOS mosaic character codes to the NOS font's PUA glyphs.")

(defun teletext-nos--page-url (page subpage)
  "Return the raw NOS endpoint URL for PAGE and SUBPAGE."
  (format "https://teletekst-data.nos.nl/page/%d-%d" page subpage))

(defun teletext-nos--download-page (page subpage)
  "Download raw NOS PAGE/SUBPAGE and return its parsed metadata.
The result is a plist containing :body, :nav, and :cnav."
  (let ((url (teletext-nos--page-url page subpage)))
    (with-temp-buffer
      (let ((url-show-status nil)
            (url-request-method "GET"))
        (condition-case err
            (progn
              (url-insert-file-contents url)
              (goto-char (point-min))
              (let ((nav nil)
                    (cnav nil)
                    body)
                (while (re-search-forward
                        "^pn=\\([pn][s_]\\)\\([0-9]+-[0-9]+\\)[ \r]*$"
                        nil t)
                  (push (cons (intern (match-string 1))
                              (match-string 2))
                        nav))
                (goto-char (point-min))
                (while (re-search-forward
                        "^ftl=\\([0-9]+-[0-9]+\\)[ \r]*$"
                        nil t)
                  (push (match-string 1) cnav))
                (goto-char (point-min))
                (unless (search-forward "<pre>" nil t)
                  (error "NOS response contains no <pre> body"))
                (let ((start (point)))
                  (unless (search-forward "</pre>" nil t)
                    (error "NOS response contains no closing </pre>"))
                  (setq body
                        (buffer-substring-no-properties
                         start (match-beginning 0))))
                (unless (= (length body) 1000)
                  (error "Unexpected NOS body length: %d (expected 1000)"
                         (length body)))
                (list :body body
                      :nav (nreverse nav)
                      :cnav (nreverse cnav))))
          (error
           (message "NOS Teletext download failed: %s"
                    (error-message-string err))
           nil))))))

(defun teletext-nos--get-page (page subpage force)
  "Return cached or downloaded PAGE/SUBPAGE data.
When FORCE is non-nil, bypass the cache."
  (let* ((key (cons page subpage))
         (entry (and (not force)
                     (gethash key teletext-nos--cache)))
         (age (and entry
                   (float-time
                    (time-subtract (current-time) (car entry))))))
    (when (and age (> age teletext-nos--cache-seconds))
      (remhash key teletext-nos--cache)
      (setq entry nil))
    (or (cdr entry)
        (let ((data (teletext-nos--download-page page subpage)))
          (when data
            (puthash key (cons (current-time) data)
                     teletext-nos--cache))
          data))))

(defun teletext-nos--subpage-count (body)
  "Guess the total number of subpages displayed in BODY.
Return 1 if no page counter can be found."
  (if (string-match "\\([0-9]\\)/\\([0-9]\\)" body)
      (max 1 (string-to-number (match-string 2 body)))
    1))

(defun teletext-nos--insert-body (body)
  "Insert the 1000-character raw Teletext BODY with colours and mosaics.
Each control character occupies one screen cell."
  (let ((foreground "white")
        (background "black")
        (mosaic nil)
        (run-start (point))
        (run-foreground "white")
        (run-background "black"))
    (cl-labels
        ((flush-run ()
           (when (< run-start (point))
             (teletext-put-color run-background run-foreground
                                 run-start (point)))
           (setq run-start (point)
                 run-foreground foreground
                 run-background background))
         (emit-cell (character)
           (insert (char-to-string character))))
      (dotimes (index (length body))
        (when (and (> index 0) (= (% index 40) 0))
          (flush-run)
          (insert "\n")
          (setq foreground "white"
                background "black"
                mosaic nil
                run-start (point)
                run-foreground foreground
                run-background background))
        (let ((code (aref body index)))
          (if (< code 32)
              (progn
                (flush-run)
                (cond
                 ;; Alpha colours: 0x00-0x07.
                 ((<= code 7)
                  (setq foreground (aref teletext-nos--colors code)
                        mosaic nil))
                 ;; Mosaic colours: 0x10-0x17.
                 ((and (>= code 16) (<= code 23))
                  (setq foreground
                        (aref teletext-nos--colors (- code 16))
                        mosaic t))
                 ;; Black new background.
                 ((= code 28)
                  (setq background "black"))
                 ;; New background takes current foreground.
                 ((= code 29)
                  (setq background foreground)))
                ;; The control character occupies one blank cell.
                (setq run-foreground foreground
                      run-background background)
                (emit-cell ?\s))
            (emit-cell
             (cond
              ((and mosaic (< code (length teletext-nos--mosaic-table)))
               (aref teletext-nos--mosaic-table code))
              ((= code #x7f) #xF07F)
              (t code))))))
      (flush-run)
      (insert "\n"))))

(defun teletext-nos--page (network page subpage force)
  "Insert NOS PAGE/SUBPAGE into the current Teletext buffer.
NETWORK must be the string \"NOS\"."
  (cl-assert (equal network "NOS"))
  (let ((data (teletext-nos--get-page page subpage force)))
    (unless data
      (user-error "Unable to retrieve NOS Teletext page %d-%d"
                  page subpage))
    (setq-local line-spacing nil)
    (teletext-nos--setup-font)
    (teletext-nos--insert-body (plist-get data :body))
    (let* ((nav (plist-get data :nav))
           (previous-page (cdr (assoc 'p_ nav)))
           (next-page (cdr (assoc 'n_ nav)))
           (previous-subpage (cdr (assoc 'ps nav)))
           (next-subpage (cdr (assoc 'ns nav)))
           (subpages (teletext-nos--subpage-count
                      (plist-get data :body))))
      (when (or previous-subpage next-subpage)
        (setq subpages (max 2 subpages)))
      (list
       (cons 'page page)
       (cons 'subpage subpage)
       (cons 'subpages subpages)
       (cons 'prev-page (and previous-page
                             (string-to-number previous-page)))
       (cons 'next-page (and next-page
                             (string-to-number next-page)))
       (cons 'network-heading "NOS TELETEKST")
       (cons 'network-page-text "Pagina:")
       (cons 'network-time-format "{dd}.{mm}. {HH}:{MM}")))))

(defun teletext-nos--networks ()
  "Return the list of networks provided by this package."
  '("NOS"))

;;;###autoload
(defun teletext-nos-provide ()
  "Register NOS as a network with the `teletext' package."
  (interactive)
  (teletext-provide
   'teletext-nos
   :networks #'teletext-nos--networks
   :page #'teletext-nos--page))

;;;###autoload
(teletext-nos-provide)

(provide 'teletext-nos)

;;; teletext-nos.el ends here
