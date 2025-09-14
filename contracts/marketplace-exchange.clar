;; Marketplace Exchange Contract
;; Facilitates buying, selling, and retiring of carbon credits with automated matching
;; of buyers and sellers, transparent pricing, and corporate integration.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u920))
(define-constant ERR-NOT-FOUND (err u921))
(define-constant ERR-INSUFFICIENT-FUNDS (err u922))
(define-constant TRADING-FEE u100) ;; 1%

;; Data Variables
(define-data-var next-listing-id uint u1)
(define-data-var platform-treasury principal tx-sender)

;; Data Maps
(define-map listings uint {
    seller: principal,
    credit-id: uint,
    amount: uint,
    price-per-ton: uint,
    active: bool,
    created-at: uint
})

(define-map trades uint {
    listing-id: uint,
    buyer: principal,
    seller: principal,
    amount: uint,
    total-price: uint,
    timestamp: uint
})

(define-map retirement-records uint {
    credit-id: uint,
    retired-by: principal,
    amount: uint,
    reason: (string-utf8 200),
    timestamp: uint
})

;; Public Functions
(define-public (list-credits 
    (credit-id uint)
    (amount uint)
    (price-per-ton uint)
)
    (begin
        (let ((listing-id (var-get next-listing-id)))
            (map-set listings listing-id {
                seller: tx-sender,
                credit-id: credit-id,
                amount: amount,
                price-per-ton: price-per-ton,
                active: true,
                created-at: block-height
            })
            
            (var-set next-listing-id (+ listing-id u1))
            (ok listing-id)
        )
    )
)

(define-public (buy-credits (listing-id uint))
    (begin
        (let (
            (listing (unwrap! (map-get? listings listing-id) ERR-NOT-FOUND))
            (total-cost (* (get amount listing) (get price-per-ton listing)))
            (fee (/ (* total-cost TRADING-FEE) u10000))
        )
            (asserts! (get active listing) ERR-NOT-FOUND)
            
            ;; Transfer payment
            (try! (stx-transfer? total-cost tx-sender (get seller listing)))
            (try! (stx-transfer? fee tx-sender (var-get platform-treasury)))
            
            ;; Mark listing as inactive
            (map-set listings listing-id (merge listing {active: false}))
            
            ;; Record trade
            (map-set trades listing-id {
                listing-id: listing-id,
                buyer: tx-sender,
                seller: (get seller listing),
                amount: (get amount listing),
                total-price: total-cost,
                timestamp: block-height
            })
            
            (ok true)
        )
    )
)

(define-public (retire-for-offset 
    (credit-id uint)
    (amount uint)
    (reason (string-utf8 200))
)
    (begin
        (let ((retirement-id (var-get next-listing-id)))
            (map-set retirement-records retirement-id {
                credit-id: credit-id,
                retired-by: tx-sender,
                amount: amount,
                reason: reason,
                timestamp: block-height
            })
            
            (ok retirement-id)
        )
    )
)

;; Read-Only Functions
(define-read-only (get-listing (listing-id uint))
    (map-get? listings listing-id)
)

(define-read-only (get-retirement-record (retirement-id uint))
    (map-get? retirement-records retirement-id)
)
