;; biodiversity-stewardship-rewards
;; Token incentives for seed saving, variety preservation, garden mentoring, and indigenous plant knowledge sharing

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-INVALID-INPUT (err u104))
(define-constant ERR-UNAUTHORIZED (err u105))
(define-constant ERR-ALREADY-CLAIMED (err u111))
(define-constant ERR-REWARD-EXPIRED (err u112))

;; Token constants
(define-constant TOKEN-NAME "BiodiversityToken")
(define-constant TOKEN-SYMBOL "BIOD")
(define-constant TOKEN-DECIMALS u6)
(define-constant INITIAL-SUPPLY u1000000000000) ;; 1 million tokens with 6 decimals

;; Reward amounts
(define-constant SEED-SAVING-REWARD u1000000)      ;; 1 BIOD
(define-constant VARIETY-PRESERVATION-REWARD u5000000)  ;; 5 BIOD
(define-constant MENTORING-REWARD u2000000)        ;; 2 BIOD
(define-constant KNOWLEDGE-SHARING-REWARD u3000000) ;; 3 BIOD
(define-constant COMMUNITY-EVENT-REWARD u10000000) ;; 10 BIOD

;; Data Variables
(define-data-var token-supply uint INITIAL-SUPPLY)
(define-data-var next-activity-id uint u1)
(define-data-var next-reward-pool-id uint u1)
(define-data-var contract-active bool true)
(define-data-var reward-pool-balance uint u0)

;; Data Maps
;; Token balances
(define-map balances
  { holder: principal }
  { balance: uint }
)

;; Stewardship activities
(define-map stewardship-activities
  { activity-id: uint }
  {
    contributor: principal,
    activity-type: (string-ascii 50),
    description: (string-ascii 300),
    evidence: (string-ascii 200),
    reward-amount: uint,
    submission-date: uint,
    verification-status: (string-ascii 20),
    verified-by: (optional principal),
    verified-date: (optional uint),
    is-claimed: bool
  }
)

;; Contributor profiles
(define-map contributors
  { contributor: principal }
  {
    name: (string-ascii 100),
    specialization: (string-ascii 100),
    total-contributions: uint,
    total-rewards-earned: uint,
    reputation-score: uint,
    joined-date: uint,
    is-verified: bool
  }
)

;; Reward pools for different activities
(define-map reward-pools
  { pool-id: uint }
  {
    pool-name: (string-ascii 100),
    activity-types: (string-ascii 200),
    allocated-amount: uint,
    distributed-amount: uint,
    pool-expiry: uint,
    minimum-reputation: uint,
    is-active: bool
  }
)

;; Monthly challenge rewards
(define-map monthly-challenges
  { challenge-month: uint }
  {
    challenge-theme: (string-ascii 150),
    total-reward-pool: uint,
    participant-count: uint,
    submission-deadline: uint,
    voting-deadline: uint,
    is-active: bool
  }
)

;; Challenge submissions
(define-map challenge-submissions
  { challenge-month: uint, participant: principal }
  {
    submission-title: (string-ascii 100),
    submission-description: (string-ascii 400),
    evidence-links: (string-ascii 300),
    submission-date: uint,
    vote-count: uint,
    is-winner: bool
  }
)

;; Mentoring relationships
(define-map mentoring-relationships
  { mentor: principal, mentee: principal }
  {
    start-date: uint,
    skill-focus: (string-ascii 150),
    sessions-completed: uint,
    mentee-progress-score: uint,
    mentor-rating: uint,
    is-active: bool
  }
)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-contract-active)
  (var-get contract-active)
)

(define-private (get-balance (holder principal))
  (default-to u0 (get balance (map-get? balances { holder: holder })))
)

(define-private (set-balance (holder principal) (new-balance uint))
  (map-set balances { holder: holder } { balance: new-balance })
)

(define-private (calculate-reputation-score (contributions uint) (rewards uint) (verification-count uint))
  (let (
    (contribution-score (* contributions u10))
    (reward-score (/ rewards u1000000))
    (verification-bonus (* verification-count u5))
  )
    (+ contribution-score reward-score verification-bonus)
  )
)

(define-private (get-reward-amount (activity-type (string-ascii 50)))
  (if (is-eq activity-type "seed-saving")
    SEED-SAVING-REWARD
    (if (is-eq activity-type "variety-preservation")
      VARIETY-PRESERVATION-REWARD
      (if (is-eq activity-type "mentoring")
        MENTORING-REWARD
        (if (is-eq activity-type "knowledge-sharing")
          KNOWLEDGE-SHARING-REWARD
          (if (is-eq activity-type "community-event")
            COMMUNITY-EVENT-REWARD
            u0
          )
        )
      )
    )
  )
)

;; Public Functions

;; Register as contributor
(define-public (register-contributor 
    (name (string-ascii 100))
    (specialization (string-ascii 100))
  )
  (let (
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? contributors { contributor: tx-sender })) ERR-ALREADY-EXISTS)
    
    (map-set contributors
      { contributor: tx-sender }
      {
        name: name,
        specialization: specialization,
        total-contributions: u0,
        total-rewards-earned: u0,
        reputation-score: u0,
        joined-date: current-height,
        is-verified: false
      }
    )
    
    ;; Give welcome bonus
    (set-balance tx-sender (+ (get-balance tx-sender) u5000000))
    (var-set token-supply (+ (var-get token-supply) u5000000))
    
    (ok true)
  )
)

;; Submit stewardship activity
(define-public (submit-activity
    (activity-type (string-ascii 50))
    (description (string-ascii 300))
    (evidence (string-ascii 200))
  )
  (let (
    (activity-id (var-get next-activity-id))
    (reward-amount (get-reward-amount activity-type))
    (current-height stacks-block-height)
    (contributor-data (map-get? contributors { contributor: tx-sender }))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> reward-amount u0) ERR-INVALID-INPUT)
    (asserts! (is-some contributor-data) ERR-UNAUTHORIZED)
    
    (map-set stewardship-activities
      { activity-id: activity-id }
      {
        contributor: tx-sender,
        activity-type: activity-type,
        description: description,
        evidence: evidence,
        reward-amount: reward-amount,
        submission-date: current-height,
        verification-status: "pending",
        verified-by: none,
        verified-date: none,
        is-claimed: false
      }
    )
    
    ;; Update contributor stats
    (match contributor-data
      contributor-info
      (map-set contributors
        { contributor: tx-sender }
        (merge contributor-info { total-contributions: (+ (get total-contributions contributor-info) u1) })
      )
      false
    )
    
    (var-set next-activity-id (+ activity-id u1))
    (ok activity-id)
  )
)

;; Verify stewardship activity (admin/verifier only)
(define-public (verify-activity (activity-id uint) (approved bool))
  (let (
    (activity-data (unwrap! (map-get? stewardship-activities { activity-id: activity-id }) ERR-NOT-FOUND))
    (current-height stacks-block-height)
  )
    (asserts! (is-owner) ERR-OWNER-ONLY)  ;; For now only owner can verify
    (asserts! (is-eq (get verification-status activity-data) "pending") ERR-ALREADY-EXISTS)
    
    (map-set stewardship-activities
      { activity-id: activity-id }
      (merge activity-data {
        verification-status: (if approved "approved" "rejected"),
        verified-by: (some tx-sender),
        verified-date: (some current-height)
      })
    )
    
    (ok approved)
  )
)

;; Claim reward for verified activity
(define-public (claim-reward (activity-id uint))
  (let (
    (activity-data (unwrap! (map-get? stewardship-activities { activity-id: activity-id }) ERR-NOT-FOUND))
    (contributor-data (unwrap! (map-get? contributors { contributor: (get contributor activity-data) }) ERR-NOT-FOUND))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (is-eq (get contributor activity-data) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get verification-status activity-data) "approved") ERR-UNAUTHORIZED)
    (asserts! (not (get is-claimed activity-data)) ERR-ALREADY-CLAIMED)
    
    ;; Transfer reward tokens
    (let (
      (reward-amount (get reward-amount activity-data))
      (current-balance (get-balance tx-sender))
    )
      (set-balance tx-sender (+ current-balance reward-amount))
      
      ;; Mark as claimed
      (map-set stewardship-activities
        { activity-id: activity-id }
        (merge activity-data { is-claimed: true })
      )
      
      ;; Update contributor rewards
      (map-set contributors
        { contributor: tx-sender }
        (merge contributor-data { 
          total-rewards-earned: (+ (get total-rewards-earned contributor-data) reward-amount),
          reputation-score: (calculate-reputation-score 
                             (get total-contributions contributor-data)
                             (+ (get total-rewards-earned contributor-data) reward-amount)
                             u1)
        })
      )
      
      (ok reward-amount)
    )
  )
)

;; Start mentoring relationship
(define-public (start-mentoring (mentee principal) (skill-focus (string-ascii 150)))
  (let (
    (current-height stacks-block-height)
    (mentor-data (unwrap! (map-get? contributors { contributor: tx-sender }) ERR-UNAUTHORIZED))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (not (is-eq tx-sender mentee)) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? mentoring-relationships { mentor: tx-sender, mentee: mentee })) ERR-ALREADY-EXISTS)
    (asserts! (>= (get reputation-score mentor-data) u50) ERR-UNAUTHORIZED)
    
    (map-set mentoring-relationships
      { mentor: tx-sender, mentee: mentee }
      {
        start-date: current-height,
        skill-focus: skill-focus,
        sessions-completed: u0,
        mentee-progress-score: u0,
        mentor-rating: u0,
        is-active: true
      }
    )
    
    (ok true)
  )
)

;; Complete mentoring session
(define-public (complete-mentoring-session (mentee principal) (progress-score uint))
  (let (
    (relationship-data (unwrap! (map-get? mentoring-relationships { mentor: tx-sender, mentee: mentee }) ERR-NOT-FOUND))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (get is-active relationship-data) ERR-UNAUTHORIZED)
    (asserts! (<= progress-score u10) ERR-INVALID-INPUT)
    
    (map-set mentoring-relationships
      { mentor: tx-sender, mentee: mentee }
      (merge relationship-data {
        sessions-completed: (+ (get sessions-completed relationship-data) u1),
        mentee-progress-score: progress-score
      })
    )
    
    ;; Award mentoring reward
    (let (
      (reward-amount MENTORING-REWARD)
      (current-balance (get-balance tx-sender))
    )
      (set-balance tx-sender (+ current-balance reward-amount))
    )
    
    (ok true)
  )
)

;; Create reward pool
(define-public (create-reward-pool
    (pool-name (string-ascii 100))
    (activity-types (string-ascii 200))
    (allocated-amount uint)
    (pool-duration uint)
    (minimum-reputation uint)
  )
  (let (
    (pool-id (var-get next-reward-pool-id))
    (current-height stacks-block-height)
    (pool-expiry (+ current-height pool-duration))
  )
    (asserts! (is-owner) ERR-OWNER-ONLY)
    (asserts! (> allocated-amount u0) ERR-INVALID-INPUT)
    
    (map-set reward-pools
      { pool-id: pool-id }
      {
        pool-name: pool-name,
        activity-types: activity-types,
        allocated-amount: allocated-amount,
        distributed-amount: u0,
        pool-expiry: pool-expiry,
        minimum-reputation: minimum-reputation,
        is-active: true
      }
    )
    
    (var-set next-reward-pool-id (+ pool-id u1))
    (var-set reward-pool-balance (+ (var-get reward-pool-balance) allocated-amount))
    (ok pool-id)
  )
)

;; Transfer tokens between users
(define-public (transfer (amount uint) (recipient principal))
  (let (
    (sender-balance (get-balance tx-sender))
    (recipient-balance (get-balance recipient))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (>= sender-balance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    (asserts! (not (is-eq tx-sender recipient)) ERR-INVALID-INPUT)
    
    (set-balance tx-sender (- sender-balance amount))
    (set-balance recipient (+ recipient-balance amount))
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-balance-of (holder principal))
  (get-balance holder)
)

(define-read-only (get-total-supply)
  (var-get token-supply)
)

(define-read-only (get-contributor-info (contributor principal))
  (map-get? contributors { contributor: contributor })
)

(define-read-only (get-activity-info (activity-id uint))
  (map-get? stewardship-activities { activity-id: activity-id })
)

(define-read-only (get-mentoring-relationship (mentor principal) (mentee principal))
  (map-get? mentoring-relationships { mentor: mentor, mentee: mentee })
)

(define-read-only (get-reward-pool (pool-id uint))
  (map-get? reward-pools { pool-id: pool-id })
)

(define-read-only (get-token-name)
  TOKEN-NAME
)

(define-read-only (get-token-symbol)
  TOKEN-SYMBOL
)

(define-read-only (get-token-decimals)
  TOKEN-DECIMALS
)

;; Admin functions
(define-public (mint-tokens (recipient principal) (amount uint))
  (begin
    (asserts! (is-owner) ERR-OWNER-ONLY)
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    
    (set-balance recipient (+ (get-balance recipient) amount))
    (var-set token-supply (+ (var-get token-supply) amount))
    
    (ok amount)
  )
)

(define-public (verify-contributor (contributor principal))
  (let (
    (contributor-data (unwrap! (map-get? contributors { contributor: contributor }) ERR-NOT-FOUND))
  )
    (asserts! (is-owner) ERR-OWNER-ONLY)
    
    (map-set contributors
      { contributor: contributor }
      (merge contributor-data { is-verified: true })
    )
    
    (ok true)
  )
)

(define-public (set-contract-status (active bool))
  (begin
    (asserts! (is-owner) ERR-OWNER-ONLY)
    (var-set contract-active active)
    (ok true)
  )
)

