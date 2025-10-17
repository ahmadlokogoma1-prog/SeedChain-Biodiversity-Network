;; food-sovereignty-tracker
;; Measures local food production capacity, tracks crop diversity, and manages decentralized growing network participation

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-INPUT (err u104))
(define-constant ERR-UNAUTHORIZED (err u105))

;; Data Variables
(define-data-var next-producer-id uint u1)
(define-data-var next-harvest-id uint u1)
(define-data-var next-network-id uint u1)
(define-data-var contract-active bool true)

;; Data Maps
;; Food producers registry
(define-map food-producers
  { producer-id: uint }
  {
    wallet-address: principal,
    producer-name: (string-ascii 100),
    location: (string-ascii 100),
    production-type: (string-ascii 50),
    farm-size: uint,
    organic-certified: bool,
    crops-grown: uint,
    total-harvests: uint,
    sustainability-score: uint,
    joined-at: uint,
    is-active: bool
  }
)

;; Producer lookup
(define-map producer-lookup
  { wallet-address: principal }
  { producer-id: uint }
)

;; Harvest records
(define-map harvest-records
  { harvest-id: uint }
  {
    producer: principal,
    crop-variety: (string-ascii 100),
    quantity-kg: uint,
    harvest-date: uint,
    quality-grade: (string-ascii 20),
    local-distribution: uint,
    export-amount: uint,
    preservation-method: (string-ascii 100),
    market-price: uint,
    notes: (string-ascii 300)
  }
)

;; Growing networks
(define-map growing-networks
  { network-id: uint }
  {
    network-name: (string-ascii 100),
    coordinator: principal,
    location-area: (string-ascii 150),
    member-count: uint,
    crops-focus: (string-ascii 200),
    sustainability-goals: (string-ascii 300),
    created-at: uint,
    is-active: bool
  }
)

;; Network memberships
(define-map network-members
  { network-id: uint, member: principal }
  {
    joined-date: uint,
    contribution-level: (string-ascii 30),
    crops-shared: uint,
    knowledge-contributions: uint,
    is-coordinator: bool
  }
)

;; Regional food capacity
(define-map regional-capacity
  { region: (string-ascii 100) }
  {
    total-producers: uint,
    total-production-kg: uint,
    crop-diversity-count: uint,
    local-consumption-met: uint,
    self-sufficiency-ratio: uint,
    last-updated: uint
  }
)

;; Crop diversity tracking
(define-map crop-diversity
  { region: (string-ascii 100), crop: (string-ascii 100) }
  {
    producer-count: uint,
    total-production: uint,
    seasonal-availability: (string-ascii 50),
    market-demand: uint,
    sustainability-score: uint
  }
)

;; Private Functions
(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-contract-active)
  (var-get contract-active)
)

(define-private (get-producer-id-by-principal (wallet principal))
  (map-get? producer-lookup { wallet-address: wallet })
)

(define-private (calculate-sustainability-score (organic bool) (crop-diversity-count uint) (local-distribution uint) (total-production uint))
  (let (
    (organic-bonus (if organic u30 u0))
    (diversity-score (* crop-diversity-count u10))
    (local-ratio (if (> total-production u0) (/ (* local-distribution u100) total-production) u0))
    (local-score (/ local-ratio u5))
  )
    (+ organic-bonus diversity-score local-score)
  )
)

(define-private (validate-producer-input (name (string-ascii 100)) (location (string-ascii 100)) (farm-size uint))
  (and 
    (> (len name) u0)
    (> (len location) u0)
    (> farm-size u0)
  )
)

;; Public Functions

;; Register as food producer
(define-public (register-producer
    (producer-name (string-ascii 100))
    (location (string-ascii 100))
    (production-type (string-ascii 50))
    (farm-size uint)
    (organic-certified bool)
  )
  (let (
    (producer-id (var-get next-producer-id))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (validate-producer-input producer-name location farm-size) ERR-INVALID-INPUT)
    (asserts! (is-none (get-producer-id-by-principal tx-sender)) ERR-ALREADY-EXISTS)
    
    (map-set food-producers
      { producer-id: producer-id }
      {
        wallet-address: tx-sender,
        producer-name: producer-name,
        location: location,
        production-type: production-type,
        farm-size: farm-size,
        organic-certified: organic-certified,
        crops-grown: u0,
        total-harvests: u0,
        sustainability-score: u0,
        joined-at: current-height,
        is-active: true
      }
    )
    
    (map-set producer-lookup
      { wallet-address: tx-sender }
      { producer-id: producer-id }
    )
    
    (var-set next-producer-id (+ producer-id u1))
    (ok producer-id)
  )
)

;; Record harvest
(define-public (record-harvest
    (crop-variety (string-ascii 100))
    (quantity-kg uint)
    (quality-grade (string-ascii 20))
    (local-distribution uint)
    (export-amount uint)
    (preservation-method (string-ascii 100))
    (market-price uint)
    (notes (string-ascii 300))
  )
  (let (
    (harvest-id (var-get next-harvest-id))
    (producer-data (unwrap! (get-producer-id-by-principal tx-sender) ERR-UNAUTHORIZED))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> quantity-kg u0) ERR-INVALID-INPUT)
    (asserts! (<= (+ local-distribution export-amount) quantity-kg) ERR-INVALID-INPUT)
    
    (map-set harvest-records
      { harvest-id: harvest-id }
      {
        producer: tx-sender,
        crop-variety: crop-variety,
        quantity-kg: quantity-kg,
        harvest-date: current-height,
        quality-grade: quality-grade,
        local-distribution: local-distribution,
        export-amount: export-amount,
        preservation-method: preservation-method,
        market-price: market-price,
        notes: notes
      }
    )
    
    ;; Update producer harvest count
    (match (map-get? food-producers { producer-id: (get producer-id producer-data) })
      producer-info
      (map-set food-producers
        { producer-id: (get producer-id producer-data) }
        (merge producer-info { total-harvests: (+ (get total-harvests producer-info) u1) })
      )
      false
    )
    
    (var-set next-harvest-id (+ harvest-id u1))
    (ok harvest-id)
  )
)

;; Create growing network
(define-public (create-growing-network
    (network-name (string-ascii 100))
    (location-area (string-ascii 150))
    (crops-focus (string-ascii 200))
    (sustainability-goals (string-ascii 300))
  )
  (let (
    (network-id (var-get next-network-id))
    (producer-data (unwrap! (get-producer-id-by-principal tx-sender) ERR-UNAUTHORIZED))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (> (len network-name) u0) ERR-INVALID-INPUT)
    
    (map-set growing-networks
      { network-id: network-id }
      {
        network-name: network-name,
        coordinator: tx-sender,
        location-area: location-area,
        member-count: u1,
        crops-focus: crops-focus,
        sustainability-goals: sustainability-goals,
        created-at: current-height,
        is-active: true
      }
    )
    
    ;; Add coordinator as first member
    (map-set network-members
      { network-id: network-id, member: tx-sender }
      {
        joined-date: current-height,
        contribution-level: "coordinator",
        crops-shared: u0,
        knowledge-contributions: u0,
        is-coordinator: true
      }
    )
    
    (var-set next-network-id (+ network-id u1))
    (ok network-id)
  )
)

;; Join growing network
(define-public (join-growing-network (network-id uint) (contribution-level (string-ascii 30)))
  (let (
    (network-data (unwrap! (map-get? growing-networks { network-id: network-id }) ERR-NOT-FOUND))
    (producer-data (unwrap! (get-producer-id-by-principal tx-sender) ERR-UNAUTHORIZED))
    (current-height stacks-block-height)
  )
    (asserts! (is-contract-active) (err u999))
    (asserts! (get is-active network-data) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? network-members { network-id: network-id, member: tx-sender })) ERR-ALREADY-EXISTS)
    
    (map-set network-members
      { network-id: network-id, member: tx-sender }
      {
        joined-date: current-height,
        contribution-level: contribution-level,
        crops-shared: u0,
        knowledge-contributions: u0,
        is-coordinator: false
      }
    )
    
    ;; Update network member count
    (map-set growing-networks
      { network-id: network-id }
      (merge network-data { member-count: (+ (get member-count network-data) u1) })
    )
    
    (ok true)
  )
)

;; Update regional capacity
(define-public (update-regional-capacity
    (region (string-ascii 100))
    (total-producers uint)
    (total-production-kg uint)
    (crop-diversity-count uint)
    (local-consumption-met uint)
  )
  (let (
    (current-height stacks-block-height)
    (self-sufficiency (if (> local-consumption-met u0) 
                        (/ (* total-production-kg u100) local-consumption-met) 
                        u0))
  )
    (asserts! (is-owner) ERR-OWNER-ONLY)
    (asserts! (> (len region) u0) ERR-INVALID-INPUT)
    
    (map-set regional-capacity
      { region: region }
      {
        total-producers: total-producers,
        total-production-kg: total-production-kg,
        crop-diversity-count: crop-diversity-count,
        local-consumption-met: local-consumption-met,
        self-sufficiency-ratio: self-sufficiency,
        last-updated: current-height
      }
    )
    
    (ok true)
  )
)

;; Track crop diversity
(define-public (track-crop-diversity
    (region (string-ascii 100))
    (crop (string-ascii 100))
    (producer-count uint)
    (total-production uint)
    (seasonal-availability (string-ascii 50))
    (market-demand uint)
  )
  (let (
    (sustainability-score (calculate-sustainability-score false producer-count total-production total-production))
  )
    (asserts! (is-owner) ERR-OWNER-ONLY)
    (asserts! (> (len region) u0) ERR-INVALID-INPUT)
    (asserts! (> (len crop) u0) ERR-INVALID-INPUT)
    
    (map-set crop-diversity
      { region: region, crop: crop }
      {
        producer-count: producer-count,
        total-production: total-production,
        seasonal-availability: seasonal-availability,
        market-demand: market-demand,
        sustainability-score: sustainability-score
      }
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-producer-info (producer-id uint))
  (map-get? food-producers { producer-id: producer-id })
)

(define-read-only (get-producer-by-address (address principal))
  (match (get-producer-id-by-principal address)
    producer-data
    (map-get? food-producers { producer-id: (get producer-id producer-data) })
    none
  )
)

(define-read-only (get-harvest-record (harvest-id uint))
  (map-get? harvest-records { harvest-id: harvest-id })
)

(define-read-only (get-growing-network (network-id uint))
  (map-get? growing-networks { network-id: network-id })
)

(define-read-only (get-network-membership (network-id uint) (member principal))
  (map-get? network-members { network-id: network-id, member: member })
)

(define-read-only (get-regional-capacity (region (string-ascii 100)))
  (map-get? regional-capacity { region: region })
)

(define-read-only (get-crop-diversity-info (region (string-ascii 100)) (crop (string-ascii 100)))
  (map-get? crop-diversity { region: region, crop: crop })
)

;; Admin functions
(define-public (set-contract-status (active bool))
  (begin
    (asserts! (is-owner) ERR-OWNER-ONLY)
    (var-set contract-active active)
    (ok true)
  )
)

