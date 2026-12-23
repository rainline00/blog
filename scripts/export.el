;;; export.el --- Batch export Denote Org notes to Hugo Markdown via ox-hugo -*- lexical-binding: t; -*-

;;; Commentary:
;; Run via:
;;   emacs --batch -Q --load scripts/export.el --funcall blog/export-all

;;; Code:

(require 'org)
(require 'ox)
(require 'ox-hugo)
(require 'denote)

;; Keep batch execution clean inside Nix sandbox and CI
(setq make-backup-files nil
      auto-save-default nil
      create-lockfiles nil
      org-export-use-babel nil
      org-confirm-babel-evaluate nil
      ;; Avoid leaking OS account full name when #+author: is omitted
      user-full-name "Kanju")

;; Explicitly bind Denote Silo & Hugo base dir (Org export ignores .dir-locals.el)
(setq denote-directory (expand-file-name "org" default-directory)
      org-hugo-base-dir (expand-file-name default-directory)
      org-hugo-default-section-directory "posts")

(defun blog/org-file-keyword (file keyword)
  "Read the first #+KEYWORD: value from FILE, or return nil."
  (when (and file (file-readable-p file))
    (with-temp-buffer
      (insert-file-contents file nil 0 4096)
      (goto-char (point-min))
      (let ((case-fold-search t))
        (when (re-search-forward
               (format "^#\\+%s:[ \t]*\\(.*?\\)[ \t]*$" (regexp-quote keyword))
               nil t)
          (match-string 1))))))

(defun blog/org-file-draft-p (file)
  "Return non-nil if FILE has #+hugo_draft: true."
  (let ((val (blog/org-file-keyword file "hugo_draft")))
    (and val (string= (downcase (string-trim val)) "true"))))

(defun blog/denote-target-relref (file)
  "Compute Hugo relref path for Denote org FILE."
  (let* ((section (or (blog/org-file-keyword file "hugo_section")
                      org-hugo-default-section-directory))
         (export-name (or (blog/org-file-keyword file "export_file_name")
                          (file-name-base file)))
         (md-name (if (string-suffix-p ".md" export-name)
                      export-name
                    (concat export-name ".md"))))
    (if (or (string= section "/") (string= section ""))
        md-name
      (concat (string-remove-suffix "/" section) "/" md-name))))

(defun blog/denote-link-ol-export-advice (orig-fun link description format &rest rest)
  "Translate `denote:' links into Hugo `relref' links when exporting with ox-hugo.
If the target file is missing or marked as draft, degrade safely to plain text."
  (if (memq format '(hugo md))
      (let* ((file (denote-get-path-by-id link))
             (label (or description
                        (and file (denote-retrieve-title-value file 'org))
                        link)))
        (cond
         ((not file)
          (message "[blog/export] WARN: Unresolved denote:%s -> plain text (%s)" link label)
          label)
         ((blog/org-file-draft-p file)
          (message "[blog/export] INFO: Draft target denote:%s -> plain text (%s)" link label)
          label)
         (t
          (let ((relref (blog/denote-target-relref file)))
            (format "[%s]({{< relref \"%s\" >}})" label relref)))))
    (apply orig-fun link description format rest)))

(advice-add 'denote-link-ol-export :around #'blog/denote-link-ol-export-advice)

(defun blog/normalize-date-offset (_backend)
  "Rewrite #+DATE: timezone offsets like +0900 to +09:00 in the export buffer.
ox-hugo requires a colon in ISO-8601 offsets to preserve the time component."
  (save-excursion
    (goto-char (point-min))
    (let ((case-fold-search t))
      (while (re-search-forward
              "^\\(#\\+date:[ \t]+[0-9-]+T[0-9:]+[+-][0-9][0-9]\\)\\([0-9][0-9]\\)[ \t]*$"
              nil t)
        (replace-match "\\1:\\2" t)))))

(add-hook 'org-export-before-processing-functions #'blog/normalize-date-offset)

(defun blog/export-all ()
  "Export all Org files in `denote-directory' to Hugo Markdown."
  (interactive)
  (let* ((project-root (expand-file-name default-directory))
         (denote-directory (expand-file-name "org" project-root))
         (files (seq-filter
                 (lambda (f)
                   (not (string-prefix-p "." (file-name-nondirectory f))))
                 (directory-files-recursively denote-directory "\\.org\\'")))
         (exported 0))
    (dolist (f (sort files #'string<))
      (message "[blog/export] Exporting %s" (file-relative-name f project-root))
      (with-current-buffer (find-file-noselect f)
        (setq-local org-hugo-base-dir project-root)
        (let ((org-hugo-base-dir project-root))
          (org-hugo-export-wim-to-md))
        (kill-buffer (current-buffer)))
      (setq exported (1+ exported)))
    (message "[blog/export] Done. Exported %d file(s)." exported)))

(provide 'export)
;;; export.el ends here
