(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_SELF_REFERRAL (err u403))
(define-constant ERR_INSUFFICIENT_BALANCE (err u402))
(define-constant COMMISSION_RATE u10)
(define-constant MIN_WITHDRAWAL u100000)

(define-data-var total-referrals uint u0)
(define-data-var total-commissions-paid uint u0)
(define-data-var commission-pool uint u0)

(define-map referral-stats principal {
    total-referrals: uint,
    commission-earned: uint,
    commission-withdrawn: uint,
    available-balance: uint,
    last-referral-block: uint
})

(define-map referral-leaderboard uint principal)

(define-private (calculate-commission (amount uint))
    (/ (* amount COMMISSION_RATE) u100)
)

(define-public (record-referral (referrer principal) (subscription-amount uint))
    (let (
        (referrer-stats (default-to {total-referrals: u0, commission-earned: u0, 
                                     commission-withdrawn: u0, available-balance: u0, 
                                     last-referral-block: u0}
                                    (map-get? referral-stats referrer)))
        (commission (calculate-commission subscription-amount))
        (new-referral-count (+ (get total-referrals referrer-stats) u1))
        (new-commission-total (+ (get commission-earned referrer-stats) commission))
        (new-balance (+ (get available-balance referrer-stats) commission))
    )
        (asserts! (not (is-eq referrer tx-sender)) ERR_SELF_REFERRAL)
        (asserts! (> subscription-amount u0) ERR_INVALID_AMOUNT)
        
        (map-set referral-stats referrer {
            total-referrals: new-referral-count,
            commission-earned: new-commission-total,
            commission-withdrawn: (get commission-withdrawn referrer-stats),
            available-balance: new-balance,
            last-referral-block: stacks-block-height
        })
        
        (map-set referral-leaderboard new-referral-count referrer)
        (var-set total-referrals (+ (var-get total-referrals) u1))
        (var-set commission-pool (+ (var-get commission-pool) commission))
        (ok commission)
    )
)

(define-public (withdraw-commission (amount uint))
    (let (
        (stats (unwrap! (map-get? referral-stats tx-sender) ERR_UNAUTHORIZED))
        (available (get available-balance stats))
    )
        (asserts! (>= amount MIN_WITHDRAWAL) ERR_INVALID_AMOUNT)
        (asserts! (<= amount available) ERR_INSUFFICIENT_BALANCE)
        
        (map-set referral-stats tx-sender 
            (merge stats {
                available-balance: (- available amount),
                commission-withdrawn: (+ (get commission-withdrawn stats) amount)
            })
        )
        
        (var-set commission-pool (- (var-get commission-pool) amount))
        (var-set total-commissions-paid (+ (var-get total-commissions-paid) amount))
        (ok amount)
    )
)

(define-read-only (get-referral-stats (referrer principal))
    (map-get? referral-stats referrer)
)

(define-read-only (get-leaderboard-entry (rank uint))
    (map-get? referral-leaderboard rank)
)

(define-read-only (get-global-stats)
    {
        total-referrals: (var-get total-referrals),
        total-commissions-paid: (var-get total-commissions-paid),
        commission-pool: (var-get commission-pool),
        commission-rate: COMMISSION_RATE,
        min-withdrawal: MIN_WITHDRAWAL
    }
)
