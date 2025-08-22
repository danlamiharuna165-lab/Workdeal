(define-non-fungible-token workdeal-contract uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-milestone (err u103))
(define-constant err-milestone-complete (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-contract-complete (err u106))
(define-constant err-dispute-active (err u107))
(define-constant err-invalid-status (err u108))

(define-data-var last-contract-id uint u0)

(define-map contracts
  uint
  {
    client: principal,
    freelancer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    total-amount: uint,
    created-at: uint,
    status: (string-ascii 20),
    dispute-active: bool
  }
)

(define-map milestones
  { contract-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    amount: uint,
    deadline: uint,
    status: (string-ascii 20),
    completed-at: (optional uint)
  }
)

(define-map milestone-counts uint uint)

(define-map contract-balances uint uint)

(define-map disputes
  uint
  {
    reason: (string-ascii 300),
    created-at: uint,
    resolved: bool,
    resolution: (optional (string-ascii 200))
  }
)

(define-read-only (get-contract (contract-id uint))
  (map-get? contracts contract-id)
)

(define-read-only (get-milestone (contract-id uint) (milestone-id uint))
  (map-get? milestones { contract-id: contract-id, milestone-id: milestone-id })
)

(define-read-only (get-milestone-count (contract-id uint))
  (default-to u0 (map-get? milestone-counts contract-id))
)

(define-read-only (get-contract-balance (contract-id uint))
  (default-to u0 (map-get? contract-balances contract-id))
)

(define-read-only (get-dispute (contract-id uint))
  (map-get? disputes contract-id)
)

(define-read-only (get-last-contract-id)
  (var-get last-contract-id)
)

(define-public (create-contract 
    (freelancer principal)
    (title (string-ascii 100))
    (description (string-ascii 500))
    (total-amount uint))
  (let
    (
      (contract-id (+ (var-get last-contract-id) u1))
      (current-block stacks-block-height)
    )
    (asserts! (> total-amount u0) err-insufficient-funds)
    (try! (stx-transfer? total-amount tx-sender (as-contract tx-sender)))
    
    (map-set contracts contract-id {
      client: tx-sender,
      freelancer: freelancer,
      title: title,
      description: description,
      total-amount: total-amount,
      created-at: current-block,
      status: "active",
      dispute-active: false
    })
    
    (map-set contract-balances contract-id total-amount)
    (map-set milestone-counts contract-id u0)
    (try! (nft-mint? workdeal-contract contract-id freelancer))
    (var-set last-contract-id contract-id)
    (ok contract-id)
  )
)

(define-public (add-milestone 
    (contract-id uint)
    (description (string-ascii 200))
    (amount uint)
    (deadline uint))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (milestone-count (get-milestone-count contract-id))
      (new-milestone-id (+ milestone-count u1))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq (get client contract-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status contract-data) "active") err-invalid-status)
    (asserts! (> deadline current-block) err-invalid-milestone)
    (asserts! (> amount u0) err-invalid-milestone)
    
    (map-set milestones 
      { contract-id: contract-id, milestone-id: new-milestone-id }
      {
        description: description,
        amount: amount,
        deadline: deadline,
        status: "pending",
        completed-at: none
      }
    )
    
    (map-set milestone-counts contract-id new-milestone-id)
    (ok new-milestone-id)
  )
)

(define-public (complete-milestone (contract-id uint) (milestone-id uint))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (milestone-data (unwrap! (map-get? milestones { contract-id: contract-id, milestone-id: milestone-id }) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq (get freelancer contract-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status milestone-data) "pending") err-milestone-complete)
    (asserts! (is-eq (get status contract-data) "active") err-invalid-status)
    (asserts! (not (get dispute-active contract-data)) err-dispute-active)
    
    (map-set milestones
      { contract-id: contract-id, milestone-id: milestone-id }
      (merge milestone-data {
        status: "completed",
        completed-at: (some current-block)
      })
    )
    
    (ok true)
  )
)

(define-public (approve-milestone (contract-id uint) (milestone-id uint))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (milestone-data (unwrap! (map-get? milestones { contract-id: contract-id, milestone-id: milestone-id }) err-not-found))
      (milestone-amount (get amount milestone-data))
      (current-balance (get-contract-balance contract-id))
    )
    (asserts! (is-eq (get client contract-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status milestone-data) "completed") err-invalid-status)
    (asserts! (>= current-balance milestone-amount) err-insufficient-funds)
    (asserts! (not (get dispute-active contract-data)) err-dispute-active)
    
    (try! (as-contract (stx-transfer? milestone-amount tx-sender (get freelancer contract-data))))
    
    (map-set milestones
      { contract-id: contract-id, milestone-id: milestone-id }
      (merge milestone-data { status: "approved" })
    )
    
    (map-set contract-balances contract-id (- current-balance milestone-amount))
    (ok true)
  )
)

(define-public (reject-milestone (contract-id uint) (milestone-id uint))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (milestone-data (unwrap! (map-get? milestones { contract-id: contract-id, milestone-id: milestone-id }) err-not-found))
    )
    (asserts! (is-eq (get client contract-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status milestone-data) "completed") err-invalid-status)
    (asserts! (not (get dispute-active contract-data)) err-dispute-active)
    
    (map-set milestones
      { contract-id: contract-id, milestone-id: milestone-id }
      (merge milestone-data { 
        status: "pending",
        completed-at: none
      })
    )
    
    (ok true)
  )
)

(define-public (complete-contract (contract-id uint))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (remaining-balance (get-contract-balance contract-id))
    )
    (asserts! (is-eq (get client contract-data) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status contract-data) "active") err-invalid-status)
    (asserts! (not (get dispute-active contract-data)) err-dispute-active)
    
    (if (> remaining-balance u0)
      (try! (as-contract (stx-transfer? remaining-balance tx-sender (get client contract-data))))
      true
    )
    
    (map-set contracts contract-id 
      (merge contract-data { status: "completed" })
    )
    
    (map-set contract-balances contract-id u0)
    (ok true)
  )
)

(define-public (raise-dispute (contract-id uint) (reason (string-ascii 300)))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (current-block stacks-block-height)
    )
    (asserts! (or 
      (is-eq (get client contract-data) tx-sender)
      (is-eq (get freelancer contract-data) tx-sender)
    ) err-unauthorized)
    (asserts! (is-eq (get status contract-data) "active") err-invalid-status)
    (asserts! (not (get dispute-active contract-data)) err-dispute-active)
    
    (map-set contracts contract-id 
      (merge contract-data { dispute-active: true })
    )
    
    (map-set disputes contract-id {
      reason: reason,
      created-at: current-block,
      resolved: false,
      resolution: none
    })
    
    (ok true)
  )
)

(define-public (resolve-dispute 
    (contract-id uint) 
    (resolution (string-ascii 200))
    (client-refund-percent uint))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (dispute-data (unwrap! (map-get? disputes contract-id) err-not-found))
      (remaining-balance (get-contract-balance contract-id))
      (client-refund (/ (* remaining-balance client-refund-percent) u100))
      (freelancer-payment (- remaining-balance client-refund))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get dispute-active contract-data) err-invalid-status)
    (asserts! (not (get resolved dispute-data)) err-invalid-status)
    (asserts! (<= client-refund-percent u100) err-invalid-status)
    
    (if (> client-refund u0)
      (try! (as-contract (stx-transfer? client-refund tx-sender (get client contract-data))))
      true
    )
    
    (if (> freelancer-payment u0)
      (try! (as-contract (stx-transfer? freelancer-payment tx-sender (get freelancer contract-data))))
      true
    )
    
    (map-set contracts contract-id 
      (merge contract-data { 
        dispute-active: false,
        status: "resolved"
      })
    )
    
    (map-set disputes contract-id 
      (merge dispute-data {
        resolved: true,
        resolution: (some resolution)
      })
    )
    
    (map-set contract-balances contract-id u0)
    (ok true)
  )
)

(define-public (withdraw-excess-funds (contract-id uint))
  (let
    (
      (contract-data (unwrap! (map-get? contracts contract-id) err-not-found))
      (current-balance (get-contract-balance contract-id))
      (milestone-count (get-milestone-count contract-id))
    )
    (asserts! (is-eq (get client contract-data) tx-sender) err-unauthorized)
    (asserts! (or 
      (is-eq (get status contract-data) "completed")
      (is-eq (get status contract-data) "resolved")
    ) err-invalid-status)
    (asserts! (> current-balance u0) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? current-balance tx-sender (get client contract-data))))
    (map-set contract-balances contract-id u0)
    (ok current-balance)
  )
)
