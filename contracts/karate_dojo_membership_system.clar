;; title: karate_dojo_membership_system
;; version: 1.0.0
;; summary: Smart contract for Karate Dojo Membership System

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-TIER u400)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-EXPIRED u410)

(define-constant DOJO-OWNER tx-sender)
(define-constant TIER-BASIC u1)
(define-constant TIER-INTERMEDIATE u2)
(define-constant TIER-ADVANCED u3)

(define-data-var total-members uint u0)
(define-data-var dojo-balance uint u0)

(define-map members
  { member-id: principal }
  {
    name: (string-ascii 50),
    tier: uint,
    join-date: uint,
    expiry-date: uint,
    balance: uint,
    active: bool
  }
)

(define-map tier-fees
  { tier: uint }
  { monthly-fee: uint }
)

(define-public (initialize-tiers)
  (begin
    (map-set tier-fees { tier: TIER-BASIC } { monthly-fee: u5000000 })
    (map-set tier-fees { tier: TIER-INTERMEDIATE } { monthly-fee: u10000000 })
    (map-set tier-fees { tier: TIER-ADVANCED } { monthly-fee: u15000000 })
    (ok true)
  )
)

(define-public (register-member (name (string-ascii 50)) (tier uint))
  (begin
    (asserts! (and (>= tier TIER-BASIC) (<= tier TIER-ADVANCED)) (err ERR-INVALID-TIER))
    (asserts! (is-none (map-get? members { member-id: tx-sender })) (err ERR-ALREADY-EXISTS))
    (map-set members
      { member-id: tx-sender }
      {
        name: name,
        tier: tier,
        join-date: burn-block-height,
        expiry-date: (+ burn-block-height u144000),
        balance: u0,
        active: true
      }
    )
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

(define-public (pay-membership-fee (amount uint))
  (let ((member (map-get? members { member-id: tx-sender })))
    (asserts! (is-some member) (err ERR-NOT-FOUND))
    (let ((member-data (unwrap! member (err ERR-NOT-FOUND))))
      (begin
        (asserts! (get active member-data) (err ERR-EXPIRED))
        (map-set members
          { member-id: tx-sender }
          (merge member-data { balance: (+ (get balance member-data) amount) })
        )
        (var-set dojo-balance (+ (var-get dojo-balance) amount))
        (ok true)
      )
    )
  )
)

(define-public (upgrade-membership (new-tier uint))
  (let ((member (map-get? members { member-id: tx-sender })))
    (asserts! (is-some member) (err ERR-NOT-FOUND))
    (asserts! (and (>= new-tier TIER-BASIC) (<= new-tier TIER-ADVANCED)) (err ERR-INVALID-TIER))
    (let ((member-data (unwrap! member (err ERR-NOT-FOUND))))
      (begin
        (asserts! (< (get tier member-data) new-tier) (err ERR-UNAUTHORIZED))
        (map-set members
          { member-id: tx-sender }
          (merge member-data { tier: new-tier })
        )
        (ok true)
      )
    )
  )
)

(define-public (deactivate-membership)
  (let ((member (map-get? members { member-id: tx-sender })))
    (asserts! (is-some member) (err ERR-NOT-FOUND))
    (let ((member-data (unwrap! member (err ERR-NOT-FOUND))))
      (begin
        (map-set members
          { member-id: tx-sender }
          (merge member-data { active: false })
        )
        (ok true)
      )
    )
  )
)

(define-read-only (get-member-info (member-id principal))
  (ok (map-get? members { member-id: member-id }))
)

(define-read-only (get-tier-fee (tier uint))
  (ok (map-get? tier-fees { tier: tier }))
)

(define-read-only (get-dojo-stats)
  (ok { total-members: (var-get total-members), dojo-balance: (var-get dojo-balance) })
)
