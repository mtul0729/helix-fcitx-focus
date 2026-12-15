(require "helix/editor.scm")
(require "helix/misc.scm")
(#%require-dylib "libhelix_fcitx_focus"
  (only-in fcitx-save
           fcitx-save-external
           fcitx-close
           fcitx-save-and-close
           fcitx-restore
           fcitx-restore-external))

;; Restore the input method state that was active before Helix gained focus.
;; Disable this if you prefer Helix's forced-English state to remain active
;; after switching away.
(define restore-external-on-focus-lost? #t)

;; Contexts that accept text use one remembered input-method state. Command
;; prompts accept text too, but their state is deliberately temporary.
(define (text-context? context)
  (or (string=? context "insert")
      (string=? context "search")
      (string=? context "picker")
      (string=? context "text")))

(define (command-context? context)
  (string=? context "command"))

(define (restore-for-current-context)
  (if (text-context? (editor-input-context))
      (fcitx-restore)
      (fcitx-close)))

;; Text contexts share their remembered state, so moving between them must not
;; close the input method. Leaving a text context closes it before normal-mode
;; keys can arrive.
(register-hook 'input-context-changed
  (lambda (old-context new-context)
    (when (and (command-context? old-context)
               (not (command-context? new-context)))
      (fcitx-close))
    (when (and (text-context? old-context)
               (not (text-context? new-context)))
      (fcitx-save-and-close))
    (when (and (text-context? new-context)
               (not (text-context? old-context)))
      (fcitx-restore))))

;; Terminal focus supplements the mode hook because switching windows does not
;; necessarily change Helix's mode.
(register-hook 'terminal-focus-gained
  (lambda ()
    (fcitx-save-external)
    (restore-for-current-context)))

(register-hook 'terminal-focus-lost
  (lambda ()
    ;; If focus leaves while still in insert mode, remember the active input
    ;; method but do not close it. The next focus-gained event can restore it.
    (when (text-context? (editor-input-context))
      (fcitx-save))
    (when restore-external-on-focus-lost?
      (fcitx-restore-external))))
