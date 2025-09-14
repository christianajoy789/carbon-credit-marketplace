;; Verification Oracle Contract
;; Integrates with external data sources and IoT devices to verify environmental 
;; project performance and automatically trigger carbon credit issuance.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u910))
(define-constant ERR-NOT-FOUND (err u911))
(define-constant ERR-INVALID-DATA (err u912))

;; Data Variables
(define-data-var next-verification-id uint u1)

;; Data Maps
(define-map data-sources principal {
    source-type: (string-ascii 30),
    description: (string-ascii 100),
    active: bool,
    verified-measurements: uint
})

(define-map verifications uint {
    project-id: uint,
    data-source: principal,
    measurement: uint,
    timestamp: uint,
    verification-type: (string-ascii 30),
    verified: bool
})

;; Public Functions
(define-public (register-data-source 
    (source-type (string-ascii 30))
    (description (string-ascii 100))
)
    (begin
        (map-set data-sources tx-sender {
            source-type: source-type,
            description: description,
            active: true,
            verified-measurements: u0
        })
        (ok true)
    )
)

(define-public (submit-verification 
    (project-id uint)
    (measurement uint)
    (verification-type (string-ascii 30))
)
    (begin
        (let ((verification-id (var-get next-verification-id)))
            (map-set verifications verification-id {
                project-id: project-id,
                data-source: tx-sender,
                measurement: measurement,
                timestamp: block-height,
                verification-type: verification-type,
                verified: false
            })
            
            (var-set next-verification-id (+ verification-id u1))
            (ok verification-id)
        )
    )
)

(define-public (validate-measurement (verification-id uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (let ((verification (unwrap! (map-get? verifications verification-id) ERR-NOT-FOUND)))
            (map-set verifications verification-id (merge verification {verified: true}))
            (ok true)
        )
    )
)

;; Read-Only Functions
(define-read-only (get-verification (verification-id uint))
    (map-get? verifications verification-id)
)

(define-read-only (get-data-source (source principal))
    (map-get? data-sources source)
)
