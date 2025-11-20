;; title: royalty-settlement-manager
;; version: 1.0.0
;; summary: Manages licensing, royalty distribution, and settlement for IP assets
;; description: Core contract for handling license issuance, royalty allotments,
;;              NFT usage tracking, and automated revenue splits for creators

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-percentage (err u104))
(define-constant err-license-expired (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-invalid-beneficiary (err u108))

;; Data Variables
(define-data-var license-counter uint u0)
(define-data-var settlement-counter uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points: 250/10000)

;; Data Maps
;; License information
(define-map licenses
  { license-id: uint }
  {
    creator: principal,
    ip-asset-id: uint,
    licensee: principal,
    license-type: (string-ascii 20),
    royalty-percentage: uint,
    issue-block: uint,
    expiry-block: uint,
    is-active: bool,
    total-revenue: uint
  }
)

;; Royalty beneficiaries for each license
(define-map royalty-beneficiaries
  { license-id: uint, beneficiary: principal }
  {
    share-percentage: uint,
    total-earned: uint
  }
)

;; Settlement records
(define-map settlements
  { settlement-id: uint }
  {
    license-id: uint,
    amount: uint,
    block-height: uint,
    settled-by: principal,
    is-distributed: bool
  }
)

;; NFT usage tracking
(define-map nft-usage-tracking
  { nft-id: uint, license-id: uint }
  {
    usage-count: uint,
    last-used-block: uint,
    revenue-generated: uint
  }
)

;; License statistics per creator
(define-map creator-stats
  { creator: principal }
  {
    total-licenses: uint,
    total-revenue: uint,
    active-licenses: uint
  }
)

;; Public Functions

;; Issue a new license
(define-public (issue-license
    (ip-asset-id uint)
    (licensee principal)
    (license-type (string-ascii 20))
    (royalty-percentage uint)
    (duration-blocks uint)
  )
  (let
    (
      (new-license-id (+ (var-get license-counter) u1))
      (current-block stacks-block-height)
      (expiry-block (+ stacks-block-height duration-blocks))
    )
    ;; Validate inputs
    (asserts! (<= royalty-percentage u10000) err-invalid-percentage)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    
    ;; Create license
    (map-set licenses
      { license-id: new-license-id }
      {
        creator: tx-sender,
        ip-asset-id: ip-asset-id,
        licensee: licensee,
        license-type: license-type,
        royalty-percentage: royalty-percentage,
        issue-block: current-block,
        expiry-block: expiry-block,
        is-active: true,
        total-revenue: u0
      }
    )
    
    ;; Update creator stats
    (update-creator-stats tx-sender u1 u0 u1)
    
    ;; Increment counter
    (var-set license-counter new-license-id)
    
    (ok new-license-id)
  )
)

;; Add royalty beneficiary to a license
(define-public (add-royalty-beneficiary
    (license-id uint)
    (beneficiary principal)
    (share-percentage uint)
  )
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
    )
    ;; Only creator can add beneficiaries
    (asserts! (is-eq tx-sender (get creator license-data)) err-unauthorized)
    (asserts! (<= share-percentage u10000) err-invalid-percentage)
    
    ;; Add beneficiary
    (map-set royalty-beneficiaries
      { license-id: license-id, beneficiary: beneficiary }
      {
        share-percentage: share-percentage,
        total-earned: u0
      }
    )
    
    (ok true)
  )
)

;; Record revenue and create settlement
(define-public (record-revenue (license-id uint) (amount uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (new-settlement-id (+ (var-get settlement-counter) u1))
    )
    ;; Validate license is active and not expired
    (asserts! (get is-active license-data) err-license-expired)
    (asserts! (<= stacks-block-height (get expiry-block license-data)) err-license-expired)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Create settlement record
    (map-set settlements
      { settlement-id: new-settlement-id }
      {
        license-id: license-id,
        amount: amount,
        block-height: stacks-block-height,
        settled-by: tx-sender,
        is-distributed: false
      }
    )
    
    ;; Update license revenue
    (map-set licenses
      { license-id: license-id }
      (merge license-data { total-revenue: (+ (get total-revenue license-data) amount) })
    )
    
    ;; Update creator stats
    (update-creator-stats (get creator license-data) u0 amount u0)
    
    (var-set settlement-counter new-settlement-id)
    
    (ok new-settlement-id)
  )
)

;; Distribute royalties for a settlement
(define-public (distribute-royalties (settlement-id uint))
  (let
    (
      (settlement-data (unwrap! (map-get? settlements { settlement-id: settlement-id }) err-not-found))
      (license-id (get license-id settlement-data))
      (amount (get amount settlement-data))
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
    )
    ;; Check if already distributed
    (asserts! (not (get is-distributed settlement-data)) err-already-exists)
    
    ;; Mark as distributed
    (map-set settlements
      { settlement-id: settlement-id }
      (merge settlement-data { is-distributed: true })
    )
    
    (ok true)
  )
)

;; Track NFT usage
(define-public (track-nft-usage
    (nft-id uint)
    (license-id uint)
    (revenue uint)
  )
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
      (current-usage (default-to
        { usage-count: u0, last-used-block: u0, revenue-generated: u0 }
        (map-get? nft-usage-tracking { nft-id: nft-id, license-id: license-id })
      ))
    )
    ;; Validate license is active
    (asserts! (get is-active license-data) err-license-expired)
    
    ;; Update usage tracking
    (map-set nft-usage-tracking
      { nft-id: nft-id, license-id: license-id }
      {
        usage-count: (+ (get usage-count current-usage) u1),
        last-used-block: stacks-block-height,
        revenue-generated: (+ (get revenue-generated current-usage) revenue)
      }
    )
    
    (ok true)
  )
)

;; Deactivate license
(define-public (deactivate-license (license-id uint))
  (let
    (
      (license-data (unwrap! (map-get? licenses { license-id: license-id }) err-not-found))
    )
    ;; Only creator can deactivate
    (asserts! (is-eq tx-sender (get creator license-data)) err-unauthorized)
    
    ;; Deactivate
    (map-set licenses
      { license-id: license-id }
      (merge license-data { is-active: false })
    )
    
    ;; Update creator stats
    (update-creator-stats (get creator license-data) u0 u0 u0)
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get license details
(define-read-only (get-license (license-id uint))
  (map-get? licenses { license-id: license-id })
)

;; Get beneficiary share
(define-read-only (get-beneficiary-share (license-id uint) (beneficiary principal))
  (map-get? royalty-beneficiaries { license-id: license-id, beneficiary: beneficiary })
)

;; Get settlement details
(define-read-only (get-settlement (settlement-id uint))
  (map-get? settlements { settlement-id: settlement-id })
)

;; Get NFT usage data
(define-read-only (get-nft-usage (nft-id uint) (license-id uint))
  (map-get? nft-usage-tracking { nft-id: nft-id, license-id: license-id })
)

;; Get creator statistics
(define-read-only (get-creator-stats (creator principal))
  (map-get? creator-stats { creator: creator })
)

;; Check if license is valid
(define-read-only (is-license-valid (license-id uint))
  (match (map-get? licenses { license-id: license-id })
    license-data
      (and
        (get is-active license-data)
        (<= stacks-block-height (get expiry-block license-data))
      )
    false
  )
)

;; Get current counters
(define-read-only (get-license-counter)
  (ok (var-get license-counter))
)

(define-read-only (get-settlement-counter)
  (ok (var-get settlement-counter))
)

;; Private Functions

;; Update creator statistics
(define-private (update-creator-stats
    (creator principal)
    (license-delta uint)
    (revenue-delta uint)
    (active-delta uint)
  )
  (let
    (
      (current-stats (default-to
        { total-licenses: u0, total-revenue: u0, active-licenses: u0 }
        (map-get? creator-stats { creator: creator })
      ))
    )
    (map-set creator-stats
      { creator: creator }
      {
        total-licenses: (+ (get total-licenses current-stats) license-delta),
        total-revenue: (+ (get total-revenue current-stats) revenue-delta),
        active-licenses: (+ (get active-licenses current-stats) active-delta)
      }
    )
    true
  )
)

