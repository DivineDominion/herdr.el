;;; attach.el --- Throwaway hc 0.1.23 comparison -*- lexical-binding:t -*-
;; Can a Ghostel PTY running hc attach preserve history, responsiveness,
;; grid ownership and exit information as well as a framed writer?
;; just prototype-attach step  (fresh batch Emacs only)
(require 'ghostel)
(require 'bindat)
(require 'json)
(ghostel--load-module t)

(defun wf-pack (number &optional size)
  (apply #'unibyte-string
         (cl-loop for i below (or size 4)
                  collect (logand 255 (ash number (* -8 i))))))

(defun wf-frame (channel kind data)
  (concat (wf-pack channel) (unibyte-string kind) (wf-pack (length data)) data))

(defun wf-wait (ready)
  (let ((end (+ (float-time) 4)))
    (while (not (funcall ready))
      (when (> (float-time) end)
        (error "Timeout in %s: %S" (buffer-name)
               (buffer-substring-no-properties (max 1 (- (point-max) 250)) (point-max))))
      (accept-process-output ghostel--process 0.01))))

(defvar-local wf-channel nil)
(defvar-local wf-close nil)
(defvar-local wf-wire "")
(defvar-local wf-hello nil)
(defvar-local wf-auto nil)
(defvar wf-key nil)
(defvar wf-control nil)

;; Only explicit test keys are human input. All other Ghostel writes
;; in this isolated experiment come from the emulator.
(advice-add 'process-send-string :around
            (lambda (send proc bytes)
              (if-let* ((channel (and (not wf-control) (process-get proc 'wf-channel))))
                  (funcall send proc (wf-frame channel (if (or wf-key (not wf-auto)) 0 6) bytes))
                (funcall send proc bytes))))

(defvar-local wf-rendered nil)
(defun wf-paint (data)
  (ghostel--write-vt ghostel--term data)
  (ghostel--redraw-now (current-buffer) t)
  (setq wf-rendered (float-time)))

(defun wf-read (proc data)
  (with-current-buffer (process-buffer proc)
    (setq wf-wire (concat wf-wire data))
    (unless wf-hello
      (when-let* ((end (string-match "\n" wf-wire)))
        (setq wf-hello (json-parse-string (substring wf-wire 0 end) :object-type 'alist)
              wf-wire (substring wf-wire (1+ end)))))
    (while (and wf-hello (>= (length wf-wire) 9)
                (>= (length wf-wire) (+ 9 (bindat-get-field
                                           (bindat-unpack '((n u32r)) wf-wire 5) 'n))))
      (let* ((header (bindat-unpack '((ch u32r) (kind u8) (n u32r)) wf-wire))
             (end (+ 9 (alist-get 'n header)))
             (payload (substring wf-wire 9 end)))
        (setq wf-wire (substring wf-wire end))
        (cond
         ((zerop (alist-get 'ch header))
          (let* ((response (json-parse-string payload :object-type 'alist))
                 (result (alist-get 'result response)))
            (unless result (error "%s" payload))
            (setq wf-channel (alist-get 'channel result)
                  wf-auto (and (seq-contains-p (alist-get 'features (alist-get 'result wf-hello))
                                               "automatic_input")
                               (eq t (alist-get 'automatic_input result))))
            (process-put proc 'wf-channel wf-channel)))
         ((eq 2 (alist-get 'kind header)) (setq wf-close payload))
         ((zerop (alist-get 'kind header))
          (wf-paint payload)
          (let ((wf-control t)) (process-send-string proc (wf-frame wf-channel 1 (wf-pack (length payload)))))))))))

(defun wf-has (text)
  (save-excursion (goto-char (point-min)) (search-forward text nil t)))

(defun wf-open (address pty cols rows)
  (let ((buf (generate-new-buffer (if pty "PTY" "Framed"))))
    (with-current-buffer buf
      (set-window-buffer (if (= cols 80) (selected-window) (next-window)) buf)
      (ghostel-mode)
      (ghostel--init-buffer buf rows cols)
      (setq ghostel--process
            (make-process
             :name (buffer-name) :buffer buf :noquery t :coding 'binary
             :connection-type (if pty 'pty 'pipe)
             :command (if pty (list "hc" "attach" address "--history" "120")
                        '("hc" "connect"))
             :sentinel #'ignore
             :filter (if pty (lambda (_ bytes) (with-current-buffer buf (wf-paint bytes)))
                       #'wf-read)))
      (if pty
          (set-process-window-size ghostel--process rows cols)
        (process-send-string ghostel--process
                             "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"hello\",\"params\":{\"framed\":true}}\n")
        (wf-wait (lambda () wf-hello))
        (process-send-string
         ghostel--process
         (wf-frame 0 0 (encode-coding-string
                        (json-serialize
                         (list :jsonrpc "2.0" :id 2 :method "terminal.attach"
                               :params (list :terminal address :cols cols :rows rows :history 120)))
                        'utf-8))))
      (wf-wait (lambda () (wf-has "READY"))))
    buf))

(defun wf-type (key)
  (let ((wf-key t)) (ghostel--send-string (char-to-string key))))

(defun wf-echo (key)
  (let ((marker (format "key-%02x grid-" key)))
    (wf-type key)
    (wf-wait (lambda () (wf-has marker)))
    (save-excursion
      (goto-char (point-min)) (search-forward marker)
      (buffer-substring-no-properties (point) (line-end-position)))))

(defun wf-show (fmt &rest args)
  (princ (concat (buffer-name) "  " (apply #'format fmt args) "\n"))
  (when (equal (getenv "WF_MODE") "step") (read-string "Enter to continue ")))

(defun wf-run (pty)
  (let* ((address (alist-get 'address (json-parse-string
                                       (shell-command-to-string "hc run --bg 'python3 -u spike/echo.py'")
                                       :object-type 'alist)))
         (timer nil))
    (unless address (error "No scratch terminal"))
    (unless (zerop (call-process "hc" nil nil nil "wait" address "--output" "READY")) (error "Child failed"))
    (setq timer (float-time))
    (with-current-buffer (wf-open address pty 80 24)
      (wf-show "ready %.1f ms, pre-attach history %d/120"
               (* 1000 (- (float-time) timer))
               (count-matches "history-[0-9]+" (point-min) (point-max)))
      (let ((times (sort (cl-loop for k from ?A to ?Z
                                  for start = (float-time)
                                  do (wf-echo k)
                                  collect (* 1000 (- wf-rendered start))) #'<)))
        (wf-show "send to rendered echo (26 keys) median %.2f ms, p95 %.2f ms"
                 (/ (+ (nth 12 times) (nth 13 times)) 2) (nth 24 times)))
      (let ((other (wf-open address nil 100 30)))
        (wf-show "second types %s" (with-current-buffer other (wf-echo ?a)))
        (wf-show "first types %s" (wf-echo ?b))
        (ghostel--set-size-with-cell-dims ghostel--term 26 90)
        (if pty (set-process-window-size ghostel--process 26 90)
          (let ((wf-control t))
            (process-send-string ghostel--process
                                 (wf-frame wf-channel 3 (concat (wf-pack 90 2) (wf-pack 26 2))))))
        (sleep-for 0.3)
        (wf-show "first after resize %s" (wf-echo ?c))
        (wf-show "second reclaims %s" (with-current-buffer other (wf-echo ?d)))
        (wf-type ?!)
        (wf-wait (lambda () (if pty (not (process-live-p ghostel--process)) wf-close)))
        (wf-show "exit 17, BYE %s, earliest history %s, ending %s"
                 (if (wf-has "BYE") "visible" "missing")
                 (if (wf-has "history-000") "visible" "missing")
                 (or wf-close (format "process %d, %S" (process-exit-status ghostel--process)
                                      (string-trim (buffer-substring-no-properties
                                                    (max 1 (- (point-max) 100)) (point-max))))))
        (when pty
          (let ((record (json-parse-string
                         (shell-command-to-string (concat "hc get " address))
                         :object-type 'alist)))
            (wf-show "hc get after exit: %s, code %s"
                     (alist-get 'reason record) (alist-get 'exit_code record))))
        (delete-process ghostel--process)
        (delete-process (get-buffer-process other))))))

(split-window-below)
(wf-run t)
(wf-run nil)
