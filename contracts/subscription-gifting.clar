(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_GIFT_NOT_FOUND (err u404))
(define-constant ERR_GIFT_EXPIRED (err u410))
(define-constant ERR_GIFT_CLAIMED (err u411))
(define-constant MIN_GIFT_AMOUNT u1000000)
(define-constant GIFT_EXPIRY_BLOCKS u43200)

(define-data-var gift-counter uint u0)
(define-data-var total-gifts-sent uint u0)
(define-data-var total-gifts-claimed uint u0)

(define-map gifts uint {
    sender: principal,
    recipient: (optional principal),
    amount: uint,
    duration-days: uint,
    created-block: uint,
    expiry-block: uint,
    claimed: bool,
    claimed-block: uint
})

(define-map gifter-stats principal {
    gifts-sent: uint,
    total-amount-gifted: uint,
    gifts-claimed-count: uint
})

(define-public (create-gift (recipient (optional principal)) (amount uint) (duration-days uint))
    (let (
        (gift-id (+ (var-get gift-counter) u1))
        (expiry (+ stacks-block-height GIFT_EXPIRY_BLOCKS))
        (sender-stats (default-to {gifts-sent: u0, total-amount-gifted: u0, gifts-claimed-count: u0}
                                  (map-get? gifter-stats tx-sender)))
    )
        (asserts! (>= amount MIN_GIFT_AMOUNT) ERR_INVALID_AMOUNT)
        (asserts! (> duration-days u0) ERR_INVALID_AMOUNT)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (map-set gifts gift-id {
            sender: tx-sender,
            recipient: recipient,
            amount: amount,
            duration-days: duration-days,
            created-block: stacks-block-height,
            expiry-block: expiry,
            claimed: false,
            claimed-block: u0
        })
        
        (map-set gifter-stats tx-sender {
            gifts-sent: (+ (get gifts-sent sender-stats) u1),
            total-amount-gifted: (+ (get total-amount-gifted sender-stats) amount),
            gifts-claimed-count: (get gifts-claimed-count sender-stats)
        })
        
        (var-set gift-counter gift-id)
        (var-set total-gifts-sent (+ (var-get total-gifts-sent) u1))
        (ok gift-id)
    )
)

(define-public (claim-gift (gift-id uint))
    (let (
        (gift (unwrap! (map-get? gifts gift-id) ERR_GIFT_NOT_FOUND))
        (sender (get sender gift))
        (sender-stats (unwrap! (map-get? gifter-stats sender) ERR_GIFT_NOT_FOUND))
    )
        (asserts! (not (get claimed gift)) ERR_GIFT_CLAIMED)
        (asserts! (<= stacks-block-height (get expiry-block gift)) ERR_GIFT_EXPIRED)
        (asserts! (or (is-none (get recipient gift))
                     (is-eq (some tx-sender) (get recipient gift))) ERR_UNAUTHORIZED)
        
        (try! (as-contract (stx-transfer? (get amount gift) tx-sender tx-sender)))
        
        (map-set gifts gift-id (merge gift {claimed: true, claimed-block: stacks-block-height}))
        (map-set gifter-stats sender (merge sender-stats {
            gifts-claimed-count: (+ (get gifts-claimed-count sender-stats) u1)
        }))
        
        (var-set total-gifts-claimed (+ (var-get total-gifts-claimed) u1))
        (ok (get amount gift))
    )
)

(define-read-only (get-gift (gift-id uint))
    (map-get? gifts gift-id)
)

(define-read-only (get-gifter-stats (gifter principal))
    (map-get? gifter-stats gifter)
)

(define-read-only (get-global-gift-stats)
    {
        total-gifts-sent: (var-get total-gifts-sent),
        total-gifts-claimed: (var-get total-gifts-claimed),
        unclaimed-gifts: (- (var-get total-gifts-sent) (var-get total-gifts-claimed)),
        next-gift-id: (+ (var-get gift-counter) u1)
    }
)
