;; CarbonCreditExchange - Carbon credit verification and trading
(define-data-var emissions-verifier principal tx-sender)
(define-data-var total-credits-issued uint u0)
(define-data-var credit-valuation uint u45)
(define-data-var last-verification-round uint u0)

(define-map participant-credits principal uint)
(define-map offset-projects principal (string-utf8 64))
(define-map certified-projects (string-utf8 64) bool)

;; Error codes
(define-constant err-unauthorized-verifier (err u9300))
(define-constant err-verifier-already-registered (err u9301))
(define-constant err-invalid-credit-amount (err u9302))
(define-constant err-no-offset-value (err u9303))
(define-constant err-no-participant-credits (err u9304))
(define-constant err-invalid-project-name (err u9305))
(define-constant err-project-not-certified (err u9306))

;; Verify emissions verifier
(define-private (is-emissions-verifier (caller principal))
  (begin
    (asserts! (is-eq caller (var-get emissions-verifier)) err-unauthorized-verifier)
    (ok true)))

;; Initialize carbon credit platform
(define-public (launch-carbon-platform (verifier principal))
  (begin
    (asserts! (is-none (map-get? participant-credits verifier)) err-verifier-already-registered)
    (var-set emissions-verifier verifier)
    (ok "CarbonCreditExchange platform launched")))

;; Certify offset project
(define-public (certify-offset-project (project-name (string-utf8 64)))
  (begin
    (try! (is-emissions-verifier tx-sender))
    (asserts! (> (len project-name) u0) err-invalid-project-name)
    (map-set certified-projects project-name true)
    (ok "Offset project certified")))

;; Issue carbon credits for verified offset
(define-public (issue-carbon-credits (credit-amount uint) (project-name (string-utf8 64)))
  (begin
    (asserts! (> credit-amount u0) err-invalid-credit-amount)
    (asserts! (default-to false (map-get? certified-projects project-name)) err-project-not-certified)
    
    (let ((current-credits (default-to u0 (map-get? participant-credits tx-sender))))
      (map-set participant-credits tx-sender (+ current-credits credit-amount))
      (map-set offset-projects tx-sender project-name)
      (var-set total-credits-issued (+ (var-get total-credits-issued) credit-amount))
      (ok (+ current-credits credit-amount)))))

;; Execute verification round
(define-public (execute-verification-round)
  (begin
    (try! (is-emissions-verifier tx-sender))
    (let ((round-count (+ (var-get last-verification-round) u1))
          (total-issued (var-get total-credits-issued)))
      (asserts! (> total-issued (var-get last-verification-round)) err-no-offset-value)
      
      (let ((valuation-pool (* (var-get credit-valuation) total-issued)))
        (var-set last-verification-round round-count)
        (ok valuation-pool)))))

;; Redeem carbon credits
(define-public (redeem-carbon-credits)
  (begin
    (let ((credit-balance (default-to u0 (map-get? participant-credits tx-sender))))
      (asserts! (> credit-balance u0) err-no-participant-credits)
      
      (let ((total-issued (var-get total-credits-issued))
            (base-valuation (* (var-get credit-valuation) credit-balance))
            (credit-ratio (/ (* credit-balance u100000) total-issued)))
        
        (let ((final-redemption-value (/ (* credit-ratio base-valuation) u100000)))
          (map-delete participant-credits tx-sender)
          (map-delete offset-projects tx-sender)
          (var-set total-credits-issued (- (var-get total-credits-issued) credit-balance))
          (ok (+ credit-balance final-redemption-value)))))))

;; Read-only functions
(define-read-only (get-participant-credits (participant principal))
  (default-to u0 (map-get? participant-credits participant)))

(define-read-only (get-offset-project (participant principal))
  (map-get? offset-projects participant))

(define-read-only (get-total-credits-issued)
  (var-get total-credits-issued))

(define-read-only (is-project-certified (project-name (string-utf8 64)))
  (default-to false (map-get? certified-projects project-name)))