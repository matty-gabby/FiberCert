;; title: FiberCert
;; version: 1.0.0
;; summary: Supply chain protocol for tokenizing cotton batches with fair trade and sustainability proofs
;; description: A comprehensive smart contract that tokenizes cotton batches, tracks their journey
;;              through the supply chain, and provides on-chain verification of fair trade
;;              and sustainability certifications via verifiable data feeds.

;; =====================
;; TRAITS
;; =====================

;; =====================
;; CONSTANTS
;; =====================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-BATCH-NOT-FOUND (err u101))
(define-constant ERR-BATCH-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INVALID-CERTIFICATION (err u104))
(define-constant ERR-ALREADY-CERTIFIED (err u105))
(define-constant ERR-CERTIFICATION-EXPIRED (err u106))
(define-constant ERR-INVALID-TRANSFER (err u107))
(define-constant ERR-ORACLE-NOT-AUTHORIZED (err u108))
(define-constant ERR-INVALID-SCORE (err u109))
(define-constant ERR-BATCH-FINALIZED (err u110))

;; Batch status constants
(define-constant STATUS-CREATED u1)
(define-constant STATUS-HARVESTED u2)
(define-constant STATUS-PROCESSED u3)
(define-constant STATUS-IN-TRANSIT u4)
(define-constant STATUS-DELIVERED u5)
(define-constant STATUS-FINALIZED u6)

;; Certification types
(define-constant CERT-FAIR-TRADE u1)
(define-constant CERT-ORGANIC u2)
(define-constant CERT-SUSTAINABLE u3)
(define-constant CERT-CARBON-NEUTRAL u4)

;; Certification validity period (in blocks, ~30 days at 10 min blocks)
(define-constant CERTIFICATION-VALIDITY u4320)

;; =====================
;; DATA VARS
;; =====================

;; Contract administrator
(define-data-var contract-owner principal tx-sender)

;; Batch counter for unique IDs
(define-data-var batch-counter uint u0)

;; Total certified batches
(define-data-var total-certified-batches uint u0)

;; =====================
;; DATA MAPS
;; =====================

;; Cotton batch registry
(define-map cotton-batches
    { batch-id: uint }
    {
        owner: principal,
        origin-farm: (string-ascii 100),
        weight-kg: uint,
        harvest-block: uint,
        status: uint,
        sustainability-score: uint,
        fair-trade-verified: bool,
        is-finalized: bool,
        metadata-uri: (string-ascii 256)
    }
)

;; Batch certifications
(define-map batch-certifications
    { batch-id: uint, cert-type: uint }
    {
        certifier: principal,
        issued-block: uint,
        expiry-block: uint,
        is-valid: bool,
        evidence-hash: (buff 32)
    }
)

;; Supply chain events tracking
(define-map supply-chain-events
    { batch-id: uint, event-index: uint }
    {
        event-type: (string-ascii 50),
        actor: principal,
        block-height: uint,
        location: (string-ascii 100),
        notes: (string-ascii 256)
    }
)

;; Event counter per batch
(define-map batch-event-counter
    { batch-id: uint }
    { count: uint }
)

;; Authorized oracles for data verification
(define-map authorized-oracles
    { oracle: principal }
    { is-authorized: bool, name: (string-ascii 50) }
)

;; Authorized certifiers
(define-map authorized-certifiers
    { certifier: principal }
    { is-authorized: bool, cert-types: (list 10 uint) }
)

;; Batch ownership history
(define-map ownership-history
    { batch-id: uint, transfer-index: uint }
    {
        from: principal,
        to: principal,
        block-height: uint,
        price-ustx: uint
    }
)

;; Transfer counter per batch
(define-map batch-transfer-counter
    { batch-id: uint }
    { count: uint }
)

;; =====================
;; PRIVATE FUNCTIONS
;; =====================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if batch exists
(define-private (batch-exists (batch-id uint))
    (is-some (map-get? cotton-batches { batch-id: batch-id }))
)

;; Check if caller is batch owner
(define-private (is-batch-owner (batch-id uint))
    (match (map-get? cotton-batches { batch-id: batch-id })
        batch (is-eq tx-sender (get owner batch))
        false
    )
)

;; Check if oracle is authorized
(define-private (is-oracle-authorized (oracle principal))
    (match (map-get? authorized-oracles { oracle: oracle })
        oracle-data (get is-authorized oracle-data)
        false
    )
)

;; Check if certifier is authorized for cert type
(define-private (is-certifier-authorized (certifier principal) (cert-type uint))
    (match (map-get? authorized-certifiers { certifier: certifier })
        certifier-data (and
            (get is-authorized certifier-data)
            (is-some (index-of? (get cert-types certifier-data) cert-type))
        )
        false
    )
)

;; Validate sustainability score (0-100)
(define-private (is-valid-score (score uint))
    (<= score u100)
)

;; Internal function to log supply chain events
(define-private (log-event-internal
    (batch-id uint)
    (event-type (string-ascii 50))
    (location (string-ascii 100))
    (notes (string-ascii 256)))
    (let
        (
            (event-count (default-to { count: u0 } (map-get? batch-event-counter { batch-id: batch-id })))
        )
        ;; Record event
        (map-set supply-chain-events
            { batch-id: batch-id, event-index: (get count event-count) }
            {
                event-type: event-type,
                actor: tx-sender,
                block-height: stacks-block-height,
                location: location,
                notes: notes
            }
        )
        ;; Update event counter
        (map-set batch-event-counter
            { batch-id: batch-id }
            { count: (+ (get count event-count) u1) }
        )
        true
    )
)

;; =====================
;; PUBLIC FUNCTIONS
;; =====================

;; Log supply chain event (public for external logging)
(define-public (log-supply-chain-event
    (batch-id uint)
    (event-type (string-ascii 50))
    (location (string-ascii 100))
    (notes (string-ascii 256)))
    (begin
        (asserts! (batch-exists batch-id) ERR-BATCH-NOT-FOUND)
        (ok (log-event-internal batch-id event-type location notes))
    )
)

;; Register a new cotton batch
(define-public (register-batch
    (origin-farm (string-ascii 100))
    (weight-kg uint)
    (metadata-uri (string-ascii 256)))
    (let
        (
            (new-batch-id (+ (var-get batch-counter) u1))
        )
        ;; Create the batch
        (map-set cotton-batches
            { batch-id: new-batch-id }
            {
                owner: tx-sender,
                origin-farm: origin-farm,
                weight-kg: weight-kg,
                harvest-block: stacks-block-height,
                status: STATUS-CREATED,
                sustainability-score: u0,
                fair-trade-verified: false,
                is-finalized: false,
                metadata-uri: metadata-uri
            }
        )
        ;; Initialize event counter
        (map-set batch-event-counter { batch-id: new-batch-id } { count: u0 })
        ;; Initialize transfer counter
        (map-set batch-transfer-counter { batch-id: new-batch-id } { count: u0 })
        ;; Update global counter
        (var-set batch-counter new-batch-id)
        ;; Log creation event
        (log-event-internal new-batch-id "BATCH_CREATED" origin-farm "Initial batch registration")
        (ok new-batch-id)
    )
)

;; Update batch status
(define-public (update-batch-status (batch-id uint) (new-status uint) (location (string-ascii 100)) (notes (string-ascii 256)))
    (let
        (
            (batch (unwrap! (map-get? cotton-batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
        )
        ;; Verify caller is batch owner
        (asserts! (is-eq tx-sender (get owner batch)) ERR-NOT-AUTHORIZED)
        ;; Verify batch not finalized
        (asserts! (not (get is-finalized batch)) ERR-BATCH-FINALIZED)
        ;; Verify valid status transition
        (asserts! (and (>= new-status STATUS-CREATED) (<= new-status STATUS-FINALIZED)) ERR-INVALID-STATUS)
        ;; Update batch
        (map-set cotton-batches
            { batch-id: batch-id }
            (merge batch { status: new-status, is-finalized: (is-eq new-status STATUS-FINALIZED) })
        )
        ;; Log event
        (log-event-internal batch-id "STATUS_UPDATED" location notes)
        (ok true)
    )
)

;; Transfer batch ownership
(define-public (transfer-batch (batch-id uint) (new-owner principal) (price-ustx uint))
    (let
        (
            (batch (unwrap! (map-get? cotton-batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
            (transfer-count (default-to { count: u0 } (map-get? batch-transfer-counter { batch-id: batch-id })))
        )
        ;; Verify caller is batch owner
        (asserts! (is-eq tx-sender (get owner batch)) ERR-NOT-AUTHORIZED)
        ;; Verify batch not finalized
        (asserts! (not (get is-finalized batch)) ERR-BATCH-FINALIZED)
        ;; Verify not transferring to self
        (asserts! (not (is-eq tx-sender new-owner)) ERR-INVALID-TRANSFER)
        ;; Record ownership history
        (map-set ownership-history
            { batch-id: batch-id, transfer-index: (get count transfer-count) }
            {
                from: tx-sender,
                to: new-owner,
                block-height: stacks-block-height,
                price-ustx: price-ustx
            }
        )
        ;; Update transfer counter
        (map-set batch-transfer-counter
            { batch-id: batch-id }
            { count: (+ (get count transfer-count) u1) }
        )
        ;; Update batch owner
        (map-set cotton-batches
            { batch-id: batch-id }
            (merge batch { owner: new-owner })
        )
        ;; Log event
        (log-event-internal batch-id "OWNERSHIP_TRANSFERRED" "" "Batch ownership transferred")
        (ok true)
    )
)

;; Issue certification for a batch
(define-public (issue-certification
    (batch-id uint)
    (cert-type uint)
    (evidence-hash (buff 32)))
    (let
        (
            (batch (unwrap! (map-get? cotton-batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
        )
        ;; Verify caller is authorized certifier for this cert type
        (asserts! (is-certifier-authorized tx-sender cert-type) ERR-NOT-AUTHORIZED)
        ;; Verify valid cert type
        (asserts! (and (>= cert-type CERT-FAIR-TRADE) (<= cert-type CERT-CARBON-NEUTRAL)) ERR-INVALID-CERTIFICATION)
        ;; Verify batch not finalized
        (asserts! (not (get is-finalized batch)) ERR-BATCH-FINALIZED)
        ;; Check if certification already exists and is valid
        (asserts! (is-none (map-get? batch-certifications { batch-id: batch-id, cert-type: cert-type })) ERR-ALREADY-CERTIFIED)
        ;; Issue certification
        (map-set batch-certifications
            { batch-id: batch-id, cert-type: cert-type }
            {
                certifier: tx-sender,
                issued-block: stacks-block-height,
                expiry-block: (+ stacks-block-height CERTIFICATION-VALIDITY),
                is-valid: true,
                evidence-hash: evidence-hash
            }
        )
        ;; Update fair trade status if applicable
        (if (is-eq cert-type CERT-FAIR-TRADE)
            (begin
                (map-set cotton-batches
                    { batch-id: batch-id }
                    (merge batch { fair-trade-verified: true })
                )
                (var-set total-certified-batches (+ (var-get total-certified-batches) u1))
            )
            true
        )
        ;; Log event
        (log-event-internal batch-id "CERTIFICATION_ISSUED" "" "New certification issued")
        (ok true)
    )
)

;; Revoke certification
(define-public (revoke-certification (batch-id uint) (cert-type uint))
    (let
        (
            (cert (unwrap! (map-get? batch-certifications { batch-id: batch-id, cert-type: cert-type }) ERR-INVALID-CERTIFICATION))
        )
        ;; Verify caller is the original certifier or contract owner
        (asserts! (or (is-eq tx-sender (get certifier cert)) (is-contract-owner)) ERR-NOT-AUTHORIZED)
        ;; Update certification
        (map-set batch-certifications
            { batch-id: batch-id, cert-type: cert-type }
            (merge cert { is-valid: false })
        )
        ;; Log event
        (log-event-internal batch-id "CERTIFICATION_REVOKED" "" "Certification revoked")
        (ok true)
    )
)

;; Oracle: Submit sustainability score
(define-public (submit-sustainability-score (batch-id uint) (score uint))
    (let
        (
            (batch (unwrap! (map-get? cotton-batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
        )
        ;; Verify caller is authorized oracle
        (asserts! (is-oracle-authorized tx-sender) ERR-ORACLE-NOT-AUTHORIZED)
        ;; Verify valid score
        (asserts! (is-valid-score score) ERR-INVALID-SCORE)
        ;; Verify batch not finalized
        (asserts! (not (get is-finalized batch)) ERR-BATCH-FINALIZED)
        ;; Update sustainability score
        (map-set cotton-batches
            { batch-id: batch-id }
            (merge batch { sustainability-score: score })
        )
        ;; Log event
        (log-event-internal batch-id "SUSTAINABILITY_SCORE_UPDATED" "" "Oracle submitted sustainability score")
        (ok true)
    )
)

;; =====================
;; ADMIN FUNCTIONS
;; =====================

;; Authorize oracle
(define-public (authorize-oracle (oracle principal) (name (string-ascii 50)))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set authorized-oracles
            { oracle: oracle }
            { is-authorized: true, name: name }
        )
        (ok true)
    )
)

;; Revoke oracle authorization
(define-public (revoke-oracle (oracle principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (match (map-get? authorized-oracles { oracle: oracle })
            oracle-data (begin
                (map-set authorized-oracles
                    { oracle: oracle }
                    (merge oracle-data { is-authorized: false })
                )
                (ok true)
            )
            ERR-ORACLE-NOT-AUTHORIZED
        )
    )
)

;; Authorize certifier
(define-public (authorize-certifier (certifier principal) (cert-types (list 10 uint)))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (map-set authorized-certifiers
            { certifier: certifier }
            { is-authorized: true, cert-types: cert-types }
        )
        (ok true)
    )
)

;; Revoke certifier authorization
(define-public (revoke-certifier (certifier principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (match (map-get? authorized-certifiers { certifier: certifier })
            certifier-data (begin
                (map-set authorized-certifiers
                    { certifier: certifier }
                    (merge certifier-data { is-authorized: false })
                )
                (ok true)
            )
            ERR-NOT-AUTHORIZED
        )
    )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; =====================
;; READ-ONLY FUNCTIONS
;; =====================

;; Get batch details
(define-read-only (get-batch (batch-id uint))
    (map-get? cotton-batches { batch-id: batch-id })
)

;; Get batch certification
(define-read-only (get-certification (batch-id uint) (cert-type uint))
    (map-get? batch-certifications { batch-id: batch-id, cert-type: cert-type })
)

;; Check if certification is valid and not expired
(define-read-only (is-certification-valid (batch-id uint) (cert-type uint))
    (match (map-get? batch-certifications { batch-id: batch-id, cert-type: cert-type })
        cert (and
            (get is-valid cert)
            (< stacks-block-height (get expiry-block cert))
        )
        false
    )
)

;; Get supply chain event
(define-read-only (get-supply-chain-event (batch-id uint) (event-index uint))
    (map-get? supply-chain-events { batch-id: batch-id, event-index: event-index })
)

;; Get batch event count
(define-read-only (get-batch-event-count (batch-id uint))
    (default-to { count: u0 } (map-get? batch-event-counter { batch-id: batch-id }))
)

;; Get ownership transfer record
(define-read-only (get-ownership-transfer (batch-id uint) (transfer-index uint))
    (map-get? ownership-history { batch-id: batch-id, transfer-index: transfer-index })
)

;; Get batch transfer count
(define-read-only (get-batch-transfer-count (batch-id uint))
    (default-to { count: u0 } (map-get? batch-transfer-counter { batch-id: batch-id }))
)

;; Get oracle info
(define-read-only (get-oracle-info (oracle principal))
    (map-get? authorized-oracles { oracle: oracle })
)

;; Get certifier info
(define-read-only (get-certifier-info (certifier principal))
    (map-get? authorized-certifiers { certifier: certifier })
)

;; Get total batches registered
(define-read-only (get-total-batches)
    (var-get batch-counter)
)

;; Get total certified batches
(define-read-only (get-total-certified-batches)
    (var-get total-certified-batches)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Check if batch has all major certifications
(define-read-only (has-full-certification (batch-id uint))
    (and
        (is-certification-valid batch-id CERT-FAIR-TRADE)
        (is-certification-valid batch-id CERT-ORGANIC)
        (is-certification-valid batch-id CERT-SUSTAINABLE)
    )
)

;; Get batch sustainability status
(define-read-only (get-sustainability-status (batch-id uint))
    (match (map-get? cotton-batches { batch-id: batch-id })
        batch {
            score: (get sustainability-score batch),
            fair-trade: (get fair-trade-verified batch),
            is-sustainable: (>= (get sustainability-score batch) u70)
        }
        { score: u0, fair-trade: false, is-sustainable: false }
    )
)
