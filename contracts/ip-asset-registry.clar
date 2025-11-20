;; title: ip-asset-registry
;; version: 1.0.0
;; summary: Registry for intellectual property assets across multiple creative domains
;; description: Manages registration, ownership, and metadata for music, art, 
;;              photography, and invention IP assets with verification and provenance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-input (err u204))
(define-constant err-transfer-failed (err u205))
(define-constant err-not-verified (err u206))

;; Asset types
(define-constant asset-type-music "MUSIC")
(define-constant asset-type-art "ART")
(define-constant asset-type-photography "PHOTO")
(define-constant asset-type-invention "INVENTION")

;; Data Variables
(define-data-var asset-counter uint u0)
(define-data-var verification-fee uint u1000000) ;; 1 STX in microSTX

;; Data Maps
;; IP Asset registry
(define-map ip-assets
  { asset-id: uint }
  {
    owner: principal,
    asset-type: (string-ascii 20),
    title: (string-utf8 100),
    description: (string-utf8 500),
    content-hash: (buff 32),
    registration-block: uint,
    is-verified: bool,
    is-active: bool,
    license-count: uint,
    total-royalties: uint
  }
)

;; Asset metadata (extended information)
(define-map asset-metadata
  { asset-id: uint }
  {
    creator-name: (string-utf8 100),
    creation-date: (string-ascii 20),
    jurisdiction: (string-ascii 50),
    copyright-number: (string-ascii 50),
    additional-info: (string-utf8 500)
  }
)

;; Asset provenance tracking
(define-map asset-provenance
  { asset-id: uint, sequence: uint }
  {
    previous-owner: principal,
    new-owner: principal,
    transfer-block: uint,
    transfer-note: (string-utf8 200)
  }
)

;; Ownership verification requests
(define-map verification-requests
  { asset-id: uint }
  {
    requester: principal,
    request-block: uint,
    evidence-hash: (buff 32),
    status: (string-ascii 20),
    verified-by: (optional principal)
  }
)

;; Asset co-creators/collaborators
(define-map asset-collaborators
  { asset-id: uint, collaborator: principal }
  {
    role: (string-ascii 50),
    contribution-percentage: uint,
    added-block: uint
  }
)

;; Owner asset count
(define-map owner-asset-count
  { owner: principal }
  { count: uint }
)

;; Public Functions

;; Register a new IP asset
(define-public (register-asset
    (asset-type (string-ascii 20))
    (title (string-utf8 100))
    (description (string-utf8 500))
    (content-hash (buff 32))
  )
  (let
    (
      (new-asset-id (+ (var-get asset-counter) u1))
    )
    ;; Validate asset type
    (asserts! (is-valid-asset-type asset-type) err-invalid-input)
    
    ;; Create asset record
    (map-set ip-assets
      { asset-id: new-asset-id }
      {
        owner: tx-sender,
        asset-type: asset-type,
        title: title,
        description: description,
        content-hash: content-hash,
        registration-block: stacks-block-height,
        is-verified: false,
        is-active: true,
        license-count: u0,
        total-royalties: u0
      }
    )
    
    ;; Update owner asset count
    (update-owner-count tx-sender u1)
    
    ;; Increment counter
    (var-set asset-counter new-asset-id)
    
    (ok new-asset-id)
  )
)

;; Add metadata to asset
(define-public (add-asset-metadata
    (asset-id uint)
    (creator-name (string-utf8 100))
    (creation-date (string-ascii 20))
    (jurisdiction (string-ascii 50))
    (copyright-number (string-ascii 50))
    (additional-info (string-utf8 500))
  )
  (let
    (
      (asset-data (unwrap! (map-get? ip-assets { asset-id: asset-id }) err-not-found))
    )
    ;; Only owner can add metadata
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    
    ;; Add metadata
    (map-set asset-metadata
      { asset-id: asset-id }
      {
        creator-name: creator-name,
        creation-date: creation-date,
        jurisdiction: jurisdiction,
        copyright-number: copyright-number,
        additional-info: additional-info
      }
    )
    
    (ok true)
  )
)

;; Transfer asset ownership
(define-public (transfer-asset (asset-id uint) (new-owner principal) (transfer-note (string-utf8 200)))
  (let
    (
      (asset-data (unwrap! (map-get? ip-assets { asset-id: asset-id }) err-not-found))
      (current-owner (get owner asset-data))
      (provenance-seq (+ (get license-count asset-data) u1))
    )
    ;; Only current owner can transfer
    (asserts! (is-eq tx-sender current-owner) err-unauthorized)
    (asserts! (get is-active asset-data) err-invalid-input)
    
    ;; Record provenance
    (map-set asset-provenance
      { asset-id: asset-id, sequence: provenance-seq }
      {
        previous-owner: current-owner,
        new-owner: new-owner,
        transfer-block: stacks-block-height,
        transfer-note: transfer-note
      }
    )
    
    ;; Update ownership
    (map-set ip-assets
      { asset-id: asset-id }
      (merge asset-data {
        owner: new-owner,
        is-verified: false ;; Reset verification on transfer
      })
    )
    
    ;; Update counts
    (update-owner-count current-owner u0)
    (update-owner-count new-owner u1)
    
    (ok true)
  )
)

;; Request verification for an asset
(define-public (request-verification (asset-id uint) (evidence-hash (buff 32)))
  (let
    (
      (asset-data (unwrap! (map-get? ip-assets { asset-id: asset-id }) err-not-found))
    )
    ;; Only owner can request verification
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    
    ;; Create verification request
    (map-set verification-requests
      { asset-id: asset-id }
      {
        requester: tx-sender,
        request-block: stacks-block-height,
        evidence-hash: evidence-hash,
        status: "PENDING",
        verified-by: none
      }
    )
    
    (ok true)
  )
)

;; Add collaborator to asset
(define-public (add-collaborator
    (asset-id uint)
    (collaborator principal)
    (role (string-ascii 50))
    (contribution-percentage uint)
  )
  (let
    (
      (asset-data (unwrap! (map-get? ip-assets { asset-id: asset-id }) err-not-found))
    )
    ;; Only owner can add collaborators
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    (asserts! (<= contribution-percentage u10000) err-invalid-input)
    
    ;; Add collaborator
    (map-set asset-collaborators
      { asset-id: asset-id, collaborator: collaborator }
      {
        role: role,
        contribution-percentage: contribution-percentage,
        added-block: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Update asset license count (called externally by license manager)
(define-public (increment-license-count (asset-id uint))
  (let
    (
      (asset-data (unwrap! (map-get? ip-assets { asset-id: asset-id }) err-not-found))
    )
    ;; Update license count
    (map-set ip-assets
      { asset-id: asset-id }
      (merge asset-data { license-count: (+ (get license-count asset-data) u1) })
    )
    
    (ok true)
  )
)

;; Update asset royalty total
(define-public (add-royalty-amount (asset-id uint) (amount uint))
  (let
    (
      (asset-data (unwrap! (map-get? ip-assets { asset-id: asset-id }) err-not-found))
    )
    ;; Update royalty total
    (map-set ip-assets
      { asset-id: asset-id }
      (merge asset-data { total-royalties: (+ (get total-royalties asset-data) amount) })
    )
    
    (ok true)
  )
)

;; Deactivate asset
(define-public (deactivate-asset (asset-id uint))
  (let
    (
      (asset-data (unwrap! (map-get? ip-assets { asset-id: asset-id }) err-not-found))
    )
    ;; Only owner can deactivate
    (asserts! (is-eq tx-sender (get owner asset-data)) err-unauthorized)
    
    ;; Deactivate
    (map-set ip-assets
      { asset-id: asset-id }
      (merge asset-data { is-active: false })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get asset details
(define-read-only (get-asset (asset-id uint))
  (map-get? ip-assets { asset-id: asset-id })
)

;; Get asset metadata
(define-read-only (get-asset-metadata (asset-id uint))
  (map-get? asset-metadata { asset-id: asset-id })
)

;; Get asset provenance
(define-read-only (get-asset-provenance (asset-id uint) (sequence uint))
  (map-get? asset-provenance { asset-id: asset-id, sequence: sequence })
)

;; Get verification request
(define-read-only (get-verification-request (asset-id uint))
  (map-get? verification-requests { asset-id: asset-id })
)

;; Get collaborator info
(define-read-only (get-collaborator (asset-id uint) (collaborator principal))
  (map-get? asset-collaborators { asset-id: asset-id, collaborator: collaborator })
)

;; Get owner asset count
(define-read-only (get-owner-count (owner principal))
  (default-to { count: u0 } (map-get? owner-asset-count { owner: owner }))
)

;; Get current asset counter
(define-read-only (get-asset-counter)
  (ok (var-get asset-counter))
)

;; Check if asset exists and is active
(define-read-only (is-asset-active (asset-id uint))
  (match (map-get? ip-assets { asset-id: asset-id })
    asset-data (get is-active asset-data)
    false
  )
)

;; Check if asset is verified
(define-read-only (is-asset-verified (asset-id uint))
  (match (map-get? ip-assets { asset-id: asset-id })
    asset-data (get is-verified asset-data)
    false
  )
)

;; Verify content hash matches
(define-read-only (verify-content-hash (asset-id uint) (hash-to-check (buff 32)))
  (match (map-get? ip-assets { asset-id: asset-id })
    asset-data (is-eq (get content-hash asset-data) hash-to-check)
    false
  )
)

;; Private Functions

;; Validate asset type
(define-private (is-valid-asset-type (asset-type (string-ascii 20)))
  (or
    (is-eq asset-type asset-type-music)
    (is-eq asset-type asset-type-art)
    (is-eq asset-type asset-type-photography)
    (is-eq asset-type asset-type-invention)
  )
)

;; Update owner asset count
(define-private (update-owner-count (owner principal) (delta uint))
  (let
    (
      (current-count (get count (default-to { count: u0 } (map-get? owner-asset-count { owner: owner }))))
    )
    (map-set owner-asset-count
      { owner: owner }
      { count: (+ current-count delta) }
    )
    true
  )
)

