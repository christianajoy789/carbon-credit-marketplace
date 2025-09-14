;; Carbon Credit Registry Contract
;; Issues, tracks, and manages carbon credits with immutable records of their origin, 
;; verification status, and ownership throughout their lifecycle until retirement.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u900))
(define-constant ERR-NOT-FOUND (err u901))
(define-constant ERR-INSUFFICIENT-CREDITS (err u902))
(define-constant ERR-INVALID-AMOUNT (err u903))

;; Data Variables  
(define-data-var next-project-id uint u1)
(define-data-var next-credit-id uint u1)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map projects uint {
    name: (string-ascii 100),
    description: (string-utf8 500),
    project-type: (string-ascii 30),
    developer: principal,
    verified: bool,
    total-credits-issued: uint,
    created-at: uint
})

(define-map carbon-credits uint {
    project-id: uint,
    amount: uint, ;; tons of CO2 in grams
    owner: principal,
    vintage: uint,
    verification-standard: (string-ascii 50),
    status: (string-ascii 20), ;; "active", "retired", "transferred"
    issued-at: uint,
    retired-at: (optional uint)
})

(define-map credit-ownership {
    credit-id: uint,
    owner: principal
} uint)

;; Public Functions
(define-public (register-project 
    (name (string-ascii 100))
    (description (string-utf8 500))  
    (project-type (string-ascii 30))
)
    (begin
        (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
        
        (let ((project-id (var-get next-project-id)))
            (map-set projects project-id {
                name: name,
                description: description,
                project-type: project-type,
                developer: tx-sender,
                verified: false,
                total-credits-issued: u0,
                created-at: block-height
            })
            
            (var-set next-project-id (+ project-id u1))
            (ok project-id)
        )
    )
)

(define-public (issue-credits 
    (project-id uint)
    (amount uint)
    (verification-standard (string-ascii 50))
)
    (begin
        (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
        
        (let (
            (project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND))
            (credit-id (var-get next-credit-id))
        )
            (asserts! (get verified project) ERR-UNAUTHORIZED)
            (asserts! (is-eq tx-sender (get developer project)) ERR-UNAUTHORIZED)
            
            (map-set carbon-credits credit-id {
                project-id: project-id,
                amount: amount,
                owner: tx-sender,
                vintage: block-height,
                verification-standard: verification-standard,
                status: "active",
                issued-at: block-height,
                retired-at: none
            })
            
            (map-set credit-ownership {credit-id: credit-id, owner: tx-sender} amount)
            
            (var-set next-credit-id (+ credit-id u1))
            (ok credit-id)
        )
    )
)

(define-public (transfer-credits (credit-id uint) (recipient principal))
    (begin
        (let ((credit (unwrap! (map-get? carbon-credits credit-id) ERR-NOT-FOUND)))
            (asserts! (is-eq tx-sender (get owner credit)) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status credit) "active") ERR-UNAUTHORIZED)
            
            (map-set carbon-credits credit-id (merge credit {owner: recipient}))
            (ok true)
        )
    )
)

(define-public (retire-credits (credit-id uint) (reason (string-utf8 200)))
    (begin
        (let ((credit (unwrap! (map-get? carbon-credits credit-id) ERR-NOT-FOUND)))
            (asserts! (is-eq tx-sender (get owner credit)) ERR-UNAUTHORIZED)
            (asserts! (is-eq (get status credit) "active") ERR-UNAUTHORIZED)
            
            (map-set carbon-credits credit-id (merge credit {
                status: "retired",
                retired-at: (some block-height)
            }))
            
            (ok true)
        )
    )
)

;; Read-Only Functions
(define-read-only (get-project (project-id uint))
    (map-get? projects project-id)
)

(define-read-only (get-credit (credit-id uint))
    (map-get? carbon-credits credit-id)
)

(define-read-only (verify-project (project-id uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (let ((project (unwrap! (map-get? projects project-id) ERR-NOT-FOUND)))
            (map-set projects project-id (merge project {verified: true}))
            (ok true)
        )
    )
)
