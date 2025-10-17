;; seed-library-registry
;; Track seed varieties, growing conditions, harvest yields, and genetic diversity with member borrowing and contribution records

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-QUANTITY (err u103))
(define-constant ERR-INVALID-INPUT (err u104))
(define-constant ERR-UNAUTHORIZED (err u105))
(define-constant ERR-ALREADY-BORROWED (err u106))
(define-constant ERR-NOT-BORROWED (err u107))

;; Data Variables
(define-data-var next-seed-id uint u1)
(define-data-var next-member-id uint u1)
(define-data-var next-loan-id uint u1)
(define-data-var contract-active bool true)

;; Data Maps
;; Seed varieties registry
(define-map seed-varieties
  { seed-id: uint }
  {
    name: (string-ascii 100),
    variety-type: (string-ascii 50),
    contributor: principal,
    quantity-available: uint,
    total-quantity: uint,
    year-collected: uint,
    growing-conditions: (string-ascii 200),
    harvest-yield: uint,
    quality-rating: uint,
    genetic-traits: (string-ascii 300),
    is-heirloom: bool,
    created-at: uint
  }
)

;; Member registry
(define-map members
  { member-id: uint }
  {
    wallet-address: principal,
    name: (string-ascii 100),
    location: (string-ascii 100),
    member-since: uint,
    seeds-contributed: uint,
    seeds-borrowed: uint,
    reputation-score: uint,
    is-active: bool
  }
)

;; Member lookup by principal
(define-map member-lookup
  { wallet-address: principal }
  { member-id: uint }
)

;; Seed loans tracking
(define-map seed-loans
  { loan-id: uint }
  {
    borrower: principal,
    seed-id: uint,
    quantity-borrowed: uint,
    loan-date: uint,
    expected-return-date: uint,
    actual-return-date: (optional uint),
    quantity-returned: uint,
    return-quality: uint,
    is-returned: bool
  }
)

;; Active loans by member
(define-map member-active-loans
  { member: principal, seed-id: uint }
  { loan-id: uint, quantity: uint }
)

;; Seed quality ratings
(define-map quality-assessments
  { seed-id: uint, assessor: principal }
  {
    rating: uint,
    comments: (string-ascii 200),
    assessment-date: uint
  }
)

;; Private Functions
;; Check if caller is contract owner
(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if contract is active
(define-private (is-contract-active)
  (var-get contract-active)
)

;; Get member ID by principal
(define-private (get-member-id-by-principal (wallet principal))
  (map-get? member-lookup { wallet-address: wallet })
)

;; Calculate reputation score based on contributions and returns
(define-private (calculate-reputation (contributions uint) (successful-returns uint) (total-borrows uint))
  (let (
    (contribution-score (* contributions u10))
    (return-rate (if (> total-borrows u0) 
                    (/ (* successful-returns u100) total-borrows) 
                    u100))
    (return-score (/ (* return-rate u5) u100))
  )
    (+ contribution-score return-score)
  )
)

;; Validate seed input parameters
(define-private (validate-seed-input (name (string-ascii 100)) (variety-type (string-ascii 50)) (quantity uint) (year uint))
  (and 
    (> (len name) u0)
    (> (len variety-type) u0)
    (> quantity u0)
    (> year u1900)
    (<= year u2100)
  )
)

;; Public Functions

;; Register a new member
(define-public (register-member (name (string-ascii 100)) (location (string-ascii 100)))
  (let (
    (member-id (var-get next-member-id))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (get-member-id-by-principal tx-sender)) ERR-ALREADY-EXISTS)
    
    (map-set members 
      { member-id: member-id }
      {
        wallet-address: tx-sender,
        name: name,
        location: location,
        member-since: current-height,
        seeds-contributed: u0,
        seeds-borrowed: u0,
        reputation-score: u0,
        is-active: true
      }
    )
    
    (map-set member-lookup
      { wallet-address: tx-sender }
      { member-id: member-id }
    )
    
    (var-set next-member-id (+ member-id u1))
    (ok member-id)
  )
)

;; Register a new seed variety
(define-public (register-seed 
    (name (string-ascii 100))
    (variety-type (string-ascii 50))
    (quantity uint)
    (year-collected uint)
    (growing-conditions (string-ascii 200))
    (harvest-yield uint)
    (genetic-traits (string-ascii 300))
    (is-heirloom bool)
  )
  (let (
    (seed-id (var-get next-seed-id))
    (member-data (get-member-id-by-principal tx-sender))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (validate-seed-input name variety-type quantity year-collected) ERR-INVALID-INPUT)
    (asserts! (is-some member-data) ERR-UNAUTHORIZED)
    
    (map-set seed-varieties
      { seed-id: seed-id }
      {
        name: name,
        variety-type: variety-type,
        contributor: tx-sender,
        quantity-available: quantity,
        total-quantity: quantity,
        year-collected: year-collected,
        growing-conditions: growing-conditions,
        harvest-yield: harvest-yield,
        quality-rating: u0,
        genetic-traits: genetic-traits,
        is-heirloom: is-heirloom,
        created-at: current-height
      }
    )
    
    ;; Update member contribution count
    (let (
      (member-info (unwrap-panic member-data))
      (member-details (unwrap-panic (map-get? members { member-id: (get member-id member-info) })))
    )
      (map-set members
        { member-id: (get member-id member-info) }
        (merge member-details { seeds-contributed: (+ (get seeds-contributed member-details) u1) })
      )
    )
    
    (var-set next-seed-id (+ seed-id u1))
    (ok seed-id)
  )
)

;; Borrow seeds from the library
(define-public (borrow-seeds (seed-id uint) (quantity uint) (expected-return-days uint))
  (let (
    (seed-data (unwrap! (map-get? seed-varieties { seed-id: seed-id }) ERR-NOT-FOUND))
    (loan-id (var-get next-loan-id))
    (member-data (unwrap! (get-member-id-by-principal tx-sender) ERR-UNAUTHORIZED))
    (current-height stacks-block-height)
    (return-height (+ current-height expected-return-days))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> quantity u0) ERR-INVALID-INPUT)
    (asserts! (>= (get quantity-available seed-data) quantity) ERR-INSUFFICIENT-QUANTITY)
    (asserts! (is-none (map-get? member-active-loans { member: tx-sender, seed-id: seed-id })) ERR-ALREADY-BORROWED)
    
    ;; Create loan record
    (map-set seed-loans
      { loan-id: loan-id }
      {
        borrower: tx-sender,
        seed-id: seed-id,
        quantity-borrowed: quantity,
        loan-date: current-height,
        expected-return-date: return-height,
        actual-return-date: none,
        quantity-returned: u0,
        return-quality: u0,
        is-returned: false
      }
    )
    
    ;; Track active loan
    (map-set member-active-loans
      { member: tx-sender, seed-id: seed-id }
      { loan-id: loan-id, quantity: quantity }
    )
    
    ;; Update seed quantity
    (map-set seed-varieties
      { seed-id: seed-id }
      (merge seed-data { quantity-available: (- (get quantity-available seed-data) quantity) })
    )
    
    ;; Update member borrow count
    (match (map-get? members { member-id: (get member-id member-data) })
      member-details
      (map-set members
        { member-id: (get member-id member-data) }
        (merge member-details { seeds-borrowed: (+ (get seeds-borrowed member-details) u1) })
      )
      false
    )
    
    (var-set next-loan-id (+ loan-id u1))
    (ok loan-id)
  )
)

;; Return borrowed seeds
(define-public (return-seeds (loan-id uint) (quantity-returned uint) (quality-rating uint))
  (let (
    (loan-data (unwrap! (map-get? seed-loans { loan-id: loan-id }) ERR-NOT-FOUND))
    (seed-data (unwrap! (map-get? seed-varieties { seed-id: (get seed-id loan-data) }) ERR-NOT-FOUND))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (is-eq (get borrower loan-data) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (not (get is-returned loan-data)) ERR-ALREADY-EXISTS)
    (asserts! (> quantity-returned u0) ERR-INVALID-INPUT)
    (asserts! (<= quality-rating u10) ERR-INVALID-INPUT)
    
    ;; Update loan record
    (map-set seed-loans
      { loan-id: loan-id }
      (merge loan-data {
        actual-return-date: (some current-height),
        quantity-returned: quantity-returned,
        return-quality: quality-rating,
        is-returned: true
      })
    )
    
    ;; Update seed availability
    (map-set seed-varieties
      { seed-id: (get seed-id loan-data) }
      (merge seed-data { quantity-available: (+ (get quantity-available seed-data) quantity-returned) })
    )
    
    ;; Remove active loan tracking
    (map-delete member-active-loans { member: tx-sender, seed-id: (get seed-id loan-data) })
    
    (ok true)
  )
)

;; Submit quality assessment for a seed variety
(define-public (submit-quality-assessment (seed-id uint) (rating uint) (comments (string-ascii 200)))
  (let (
    (seed-data (unwrap! (map-get? seed-varieties { seed-id: seed-id }) ERR-NOT-FOUND))
    (member-data (unwrap! (get-member-id-by-principal tx-sender) ERR-UNAUTHORIZED))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (<= rating u10) ERR-INVALID-INPUT)
    
    (map-set quality-assessments
      { seed-id: seed-id, assessor: tx-sender }
      {
        rating: rating,
        comments: comments,
        assessment-date: current-height
      }
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-seed-info (seed-id uint))
  (map-get? seed-varieties { seed-id: seed-id })
)

(define-read-only (get-member-info (member-id uint))
  (map-get? members { member-id: member-id })
)

(define-read-only (get-loan-info (loan-id uint))
  (map-get? seed-loans { loan-id: loan-id })
)

(define-read-only (get-member-active-loan (member principal) (seed-id uint))
  (map-get? member-active-loans { member: member, seed-id: seed-id })
)

(define-read-only (get-quality-assessment (seed-id uint) (assessor principal))
  (map-get? quality-assessments { seed-id: seed-id, assessor: assessor })
)

(define-read-only (get-next-seed-id)
  (var-get next-seed-id)
)

(define-read-only (get-next-member-id)
  (var-get next-member-id)
)

;; Admin functions
(define-public (set-contract-status (active bool))
  (begin
    (asserts! (is-owner) ERR-OWNER-ONLY)
    (var-set contract-active active)
    (ok true)
  )
)

