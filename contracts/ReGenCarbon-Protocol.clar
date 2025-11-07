;; ------------------------------------------------------------
;; ReGenCarbon Protocol - Carbon Reward Engine
;; Author: Your Name
;; License: MIT
;; ------------------------------------------------------------

(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_VERIFIED (err u102))
(define-constant CONTRACT_OWNER tx-sender)

;; ------------------------------------------------------------
;; Data Variables & Maps
;; ------------------------------------------------------------

(define-data-var activity-counter uint u0)

(define-map green-activities
  uint
  {
    user: principal,
    description: (string-ascii 200),
  co2-offset: uint, ;; in kg of CO2 saved
    verified: bool
  }
)

(define-map verifiers principal bool)

(define-fungible-token regen-token)

;; ------------------------------------------------------------
;; Register Verifier
;; ------------------------------------------------------------
(define-public (register-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set verifiers verifier true)
    (ok "Verifier successfully added")
  )
)

;; ------------------------------------------------------------
;; Submit Green Activity
;; ------------------------------------------------------------
(define-public (submit-activity (description (string-ascii 200)) (co2-offset uint))
  (let ((id (+ (var-get activity-counter) u1)))
    (begin
      (map-set green-activities id
        {
          user: tx-sender,
          description: description,
          co2-offset: co2-offset,
          verified: false
        }
      )
      (var-set activity-counter id)
      (ok (tuple (activity-id id) (status "submitted")))
    )
  )
)

;; ------------------------------------------------------------
;; Verify and Reward
;; ------------------------------------------------------------
(define-public (verify-activity (activity-id uint))
  (begin
    ;; ensure caller is a registered verifier
    (asserts! (is-some (map-get? verifiers tx-sender)) ERR_UNAUTHORIZED)

    ;; fetch the activity as an optional and assert it exists
    (let ((activity (map-get? green-activities activity-id)))
      (begin
        (asserts! (is-some activity) ERR_NOT_FOUND)
        (let ((data (unwrap-panic activity)))
          (if (get verified data)
              ERR_ALREADY_VERIFIED
              (begin
                (asserts! (map-set green-activities activity-id
                  {
                    user: (get user data),
                    description: (get description data),
                    co2-offset: (get co2-offset data),
                    verified: true
                  }
                ) ERR_NOT_FOUND)
                (try! (ft-mint? regen-token (get co2-offset data) (get user data)))
                (ok (tuple (verified true) (rewarded (get co2-offset data))))
              )
          )
        )
      )
    )
  )
)

;; ------------------------------------------------------------
;; Token Transfer & Retirement
;; ------------------------------------------------------------
(define-public (transfer-token (amount uint) (recipient principal))
  (ft-transfer? regen-token amount tx-sender recipient)
)

(define-public (retire-token (amount uint))
  (ft-burn? regen-token amount tx-sender)
)

;; ------------------------------------------------------------
;; Read-Only Functions
;; ------------------------------------------------------------
(define-read-only (get-activity (activity-id uint))
  (map-get? green-activities activity-id)
)

(define-read-only (is-verifier (account principal))
  (default-to false (map-get? verifiers account))
)

(define-read-only (get-total-activities)
  (var-get activity-counter)
)
