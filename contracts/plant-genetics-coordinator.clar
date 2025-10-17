;; plant-genetics-coordinator
;; Preserve heirloom varieties, coordinate seed swaps, and monitor plant adaptation to local climate conditions

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-INPUT (err u104))
(define-constant ERR-UNAUTHORIZED (err u105))
(define-constant ERR-SWAP-CLOSED (err u108))
(define-constant ERR-INSUFFICIENT-SEEDS (err u109))
(define-constant ERR-ALREADY-PARTICIPATED (err u110))

;; Data Variables
(define-data-var next-variety-id uint u1)
(define-data-var next-swap-id uint u1)
(define-data-var next-adaptation-id uint u1)
(define-data-var contract-active bool true)

;; Data Maps
;; Heirloom varieties registry
(define-map heirloom-varieties
  { variety-id: uint }
  {
    name: (string-ascii 120),
    species: (string-ascii 80),
    origin-region: (string-ascii 100),
    guardian: principal,
    genetic-markers: (string-ascii 400),
    conservation-status: (string-ascii 50),
    years-preserved: uint,
    seed-count: uint,
    last-propagation: uint,
    viability-rate: uint,
    climate-zones: (string-ascii 200),
    traditional-uses: (string-ascii 300),
    is-endangered: bool,
    created-at: uint
  }
)

;; Seed swap requests
(define-map seed-swaps
  { swap-id: uint }
  {
    initiator: principal,
    offering-variety: uint,
    offering-quantity: uint,
    seeking-variety: (optional uint),
    seeking-description: (string-ascii 200),
    location-preference: (string-ascii 100),
    swap-deadline: uint,
    status: (string-ascii 20),
    created-at: uint
  }
)

;; Swap participants
(define-map swap-participants
  { swap-id: uint, participant: principal }
  {
    offered-variety: uint,
    offered-quantity: uint,
    proposal-message: (string-ascii 250),
    participation-date: uint,
    is-accepted: bool
  }
)

;; Climate adaptation tracking
(define-map climate-adaptations
  { adaptation-id: uint }
  {
    variety-id: uint,
    observer: principal,
    location: (string-ascii 100),
    climate-zone: (string-ascii 50),
    growing-season: uint,
    temperature-range: (string-ascii 50),
    rainfall-pattern: (string-ascii 100),
    soil-type: (string-ascii 80),
    adaptation-notes: (string-ascii 400),
    success-rating: uint,
    yield-comparison: int,
    observed-traits: (string-ascii 300),
    recorded-at: uint
  }
)

;; Genetic diversity tracking
(define-map genetic-diversity
  { variety-id: uint }
  {
    diversity-score: uint,
    trait-variations: uint,
    cross-breeding-potential: uint,
    genetic-stability: uint,
    mutation-rate: uint,
    last-assessment: uint,
    assessment-count: uint
  }
)

;; Conservation partnerships
(define-map conservation-partners
  { partner: principal }
  {
    organization-name: (string-ascii 150),
    specialization: (string-ascii 200),
    varieties-maintained: uint,
    partnership-since: uint,
    conservation-score: uint,
    is-certified: bool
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

;; Validate variety input
(define-private (validate-variety-input (name (string-ascii 120)) (species (string-ascii 80)) (seed-count uint))
  (and 
    (> (len name) u0)
    (> (len species) u0)
    (> seed-count u0)
  )
)

;; Calculate conservation priority score
(define-private (calculate-conservation-priority (years-preserved uint) (seed-count uint) (viability-rate uint) (is-endangered bool))
  (let (
    (age-score (* years-preserved u5))
    (scarcity-score (if (< seed-count u10) u50 
                      (if (< seed-count u50) u30 u10)))
    (viability-score (/ viability-rate u10))
    (endangered-bonus (if is-endangered u100 u0))
  )
    (+ age-score scarcity-score viability-score endangered-bonus)
  )
)

;; Check swap deadline
(define-private (is-swap-active (deadline uint))
  (< stacks-block-height deadline)
)

;; Public Functions

;; Register as conservation partner
(define-public (register-conservation-partner 
    (organization-name (string-ascii 150))
    (specialization (string-ascii 200))
  )
  (let (
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> (len organization-name) u0) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? conservation-partners { partner: tx-sender })) ERR-ALREADY-EXISTS)
    
    (map-set conservation-partners
      { partner: tx-sender }
      {
        organization-name: organization-name,
        specialization: specialization,
        varieties-maintained: u0,
        partnership-since: current-height,
        conservation-score: u0,
        is-certified: false
      }
    )
    
    (ok true)
  )
)

;; Register heirloom variety
(define-public (register-heirloom-variety
    (name (string-ascii 120))
    (species (string-ascii 80))
    (origin-region (string-ascii 100))
    (genetic-markers (string-ascii 400))
    (conservation-status (string-ascii 50))
    (years-preserved uint)
    (seed-count uint)
    (viability-rate uint)
    (climate-zones (string-ascii 200))
    (traditional-uses (string-ascii 300))
    (is-endangered bool)
  )
  (let (
    (variety-id (var-get next-variety-id))
    (current-height stacks-block-height)
    (partner-data (map-get? conservation-partners { partner: tx-sender }))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (validate-variety-input name species seed-count) ERR-INVALID-INPUT)
    (asserts! (<= viability-rate u100) ERR-INVALID-INPUT)
    
    (map-set heirloom-varieties
      { variety-id: variety-id }
      {
        name: name,
        species: species,
        origin-region: origin-region,
        guardian: tx-sender,
        genetic-markers: genetic-markers,
        conservation-status: conservation-status,
        years-preserved: years-preserved,
        seed-count: seed-count,
        last-propagation: current-height,
        viability-rate: viability-rate,
        climate-zones: climate-zones,
        traditional-uses: traditional-uses,
        is-endangered: is-endangered,
        created-at: current-height
      }
    )
    
    ;; Initialize genetic diversity tracking
    (map-set genetic-diversity
      { variety-id: variety-id }
      {
        diversity-score: u50,
        trait-variations: u1,
        cross-breeding-potential: u0,
        genetic-stability: u75,
        mutation-rate: u5,
        last-assessment: current-height,
        assessment-count: u0
      }
    )
    
    ;; Update partner variety count if registered
    (match partner-data
      partner-info
      (map-set conservation-partners
        { partner: tx-sender }
        (merge partner-info { varieties-maintained: (+ (get varieties-maintained partner-info) u1) })
      )
      true
    )
    
    (var-set next-variety-id (+ variety-id u1))
    (ok variety-id)
  )
)

;; Create seed swap request
(define-public (create-seed-swap
    (offering-variety uint)
    (offering-quantity uint)
    (seeking-description (string-ascii 200))
    (location-preference (string-ascii 100))
    (swap-duration-days uint)
  )
  (let (
    (swap-id (var-get next-swap-id))
    (current-height stacks-block-height)
    (deadline (+ current-height swap-duration-days))
    (variety-data (unwrap! (map-get? heirloom-varieties { variety-id: offering-variety }) ERR-NOT-FOUND))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> offering-quantity u0) ERR-INVALID-INPUT)
    (asserts! (>= (get seed-count variety-data) offering-quantity) ERR-INSUFFICIENT-SEEDS)
    (asserts! (is-eq (get guardian variety-data) tx-sender) ERR-UNAUTHORIZED)
    
    (map-set seed-swaps
      { swap-id: swap-id }
      {
        initiator: tx-sender,
        offering-variety: offering-variety,
        offering-quantity: offering-quantity,
        seeking-variety: none,
        seeking-description: seeking-description,
        location-preference: location-preference,
        swap-deadline: deadline,
        status: "open",
        created-at: current-height
      }
    )
    
    (var-set next-swap-id (+ swap-id u1))
    (ok swap-id)
  )
)

;; Participate in seed swap
(define-public (participate-in-swap
    (swap-id uint)
    (offered-variety uint)
    (offered-quantity uint)
    (proposal-message (string-ascii 250))
  )
  (let (
    (swap-data (unwrap! (map-get? seed-swaps { swap-id: swap-id }) ERR-NOT-FOUND))
    (variety-data (unwrap! (map-get? heirloom-varieties { variety-id: offered-variety }) ERR-NOT-FOUND))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (is-swap-active (get swap-deadline swap-data)) ERR-SWAP-CLOSED)
    (asserts! (is-eq (get status swap-data) "open") ERR-SWAP-CLOSED)
    (asserts! (not (is-eq (get initiator swap-data) tx-sender)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get guardian variety-data) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (>= (get seed-count variety-data) offered-quantity) ERR-INSUFFICIENT-SEEDS)
    (asserts! (is-none (map-get? swap-participants { swap-id: swap-id, participant: tx-sender })) ERR-ALREADY-PARTICIPATED)
    
    (map-set swap-participants
      { swap-id: swap-id, participant: tx-sender }
      {
        offered-variety: offered-variety,
        offered-quantity: offered-quantity,
        proposal-message: proposal-message,
        participation-date: current-height,
        is-accepted: false
      }
    )
    
    (ok true)
  )
)

;; Accept swap proposal
(define-public (accept-swap-proposal (swap-id uint) (participant principal))
  (let (
    (swap-data (unwrap! (map-get? seed-swaps { swap-id: swap-id }) ERR-NOT-FOUND))
    (participation-data (unwrap! (map-get? swap-participants { swap-id: swap-id, participant: participant }) ERR-NOT-FOUND))
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (is-eq (get initiator swap-data) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status swap-data) "open") ERR-SWAP-CLOSED)
    
    ;; Update swap status
    (map-set seed-swaps
      { swap-id: swap-id }
      (merge swap-data { status: "completed" })
    )
    
    ;; Mark participation as accepted
    (map-set swap-participants
      { swap-id: swap-id, participant: participant }
      (merge participation-data { is-accepted: true })
    )
    
    (ok true)
  )
)

;; Record climate adaptation observation
(define-public (record-climate-adaptation
    (variety-id uint)
    (location (string-ascii 100))
    (climate-zone (string-ascii 50))
    (growing-season uint)
    (temperature-range (string-ascii 50))
    (rainfall-pattern (string-ascii 100))
    (soil-type (string-ascii 80))
    (adaptation-notes (string-ascii 400))
    (success-rating uint)
    (yield-comparison int)
    (observed-traits (string-ascii 300))
  )
  (let (
    (adaptation-id (var-get next-adaptation-id))
    (variety-data (unwrap! (map-get? heirloom-varieties { variety-id: variety-id }) ERR-NOT-FOUND))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (<= success-rating u10) ERR-INVALID-INPUT)
    
    (map-set climate-adaptations
      { adaptation-id: adaptation-id }
      {
        variety-id: variety-id,
        observer: tx-sender,
        location: location,
        climate-zone: climate-zone,
        growing-season: growing-season,
        temperature-range: temperature-range,
        rainfall-pattern: rainfall-pattern,
        soil-type: soil-type,
        adaptation-notes: adaptation-notes,
        success-rating: success-rating,
        yield-comparison: yield-comparison,
        observed-traits: observed-traits,
        recorded-at: current-height
      }
    )
    
    (var-set next-adaptation-id (+ adaptation-id u1))
    (ok adaptation-id)
  )
)

;; Update genetic diversity assessment
(define-public (update-genetic-diversity
    (variety-id uint)
    (diversity-score uint)
    (trait-variations uint)
    (cross-breeding-potential uint)
    (genetic-stability uint)
    (mutation-rate uint)
  )
  (let (
    (variety-data (unwrap! (map-get? heirloom-varieties { variety-id: variety-id }) ERR-NOT-FOUND))
    (current-diversity (unwrap! (map-get? genetic-diversity { variety-id: variety-id }) ERR-NOT-FOUND))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (is-eq (get guardian variety-data) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (<= diversity-score u100) ERR-INVALID-INPUT)
    (asserts! (<= genetic-stability u100) ERR-INVALID-INPUT)
    (asserts! (<= cross-breeding-potential u100) ERR-INVALID-INPUT)
    
    (map-set genetic-diversity
      { variety-id: variety-id }
      {
        diversity-score: diversity-score,
        trait-variations: trait-variations,
        cross-breeding-potential: cross-breeding-potential,
        genetic-stability: genetic-stability,
        mutation-rate: mutation-rate,
        last-assessment: current-height,
        assessment-count: (+ (get assessment-count current-diversity) u1)
      }
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-heirloom-variety (variety-id uint))
  (map-get? heirloom-varieties { variety-id: variety-id })
)

(define-read-only (get-seed-swap (swap-id uint))
  (map-get? seed-swaps { swap-id: swap-id })
)

(define-read-only (get-swap-participation (swap-id uint) (participant principal))
  (map-get? swap-participants { swap-id: swap-id, participant: participant })
)

(define-read-only (get-climate-adaptation (adaptation-id uint))
  (map-get? climate-adaptations { adaptation-id: adaptation-id })
)

(define-read-only (get-genetic-diversity (variety-id uint))
  (map-get? genetic-diversity { variety-id: variety-id })
)

(define-read-only (get-conservation-partner (partner principal))
  (map-get? conservation-partners { partner: partner })
)

(define-read-only (get-conservation-priority-score (variety-id uint))
  (match (map-get? heirloom-varieties { variety-id: variety-id })
    variety-data
    (ok (calculate-conservation-priority 
           (get years-preserved variety-data)
           (get seed-count variety-data)
           (get viability-rate variety-data)
           (get is-endangered variety-data)))
    ERR-NOT-FOUND
  )
)

;; Admin functions
(define-public (certify-conservation-partner (partner principal))
  (let (
    (partner-data (unwrap! (map-get? conservation-partners { partner: partner }) ERR-NOT-FOUND))
  )
    (asserts! (is-owner) ERR-OWNER-ONLY)
    
    (map-set conservation-partners
      { partner: partner }
      (merge partner-data { is-certified: true })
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

