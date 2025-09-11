(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INVALID_PERIOD (err u400))
(define-constant BLOCKS_PER_WEEK u1008)
(define-constant BLOCKS_PER_MONTH u4320)

(define-data-var total-revenue uint u0)
(define-data-var active-streak-record uint u0)
(define-data-var churn-rate uint u0)

(define-map weekly-metrics uint {
    new-subscribers: uint,
    cancelled-subscriptions: uint,
    revenue-generated: uint,
    average-deposit: uint,
    renewal-success-rate: uint
})

(define-map monthly-metrics uint {
    total-active-subs: uint,
    total-revenue: uint,
    churn-count: uint,
    average-subscription-length: uint,
    top-deposit-amount: uint
})

(define-map subscription-tiers uint {
    tier-name: (string-ascii 20),
    min-amount: uint,
    max-amount: uint,
    subscriber-count: uint,
    total-tier-revenue: uint
})

(define-private (get-current-week)
    (/ stacks-block-height BLOCKS_PER_WEEK)
)

(define-private (get-current-month)
    (/ stacks-block-height BLOCKS_PER_MONTH)
)

(define-private (calculate-tier (amount uint))
    (if (<= amount u500000) u1
        (if (<= amount u1500000) u2
            (if (<= amount u5000000) u3 u4)))
)

(define-public (record-subscription-event (event-type (string-ascii 10)) (amount uint))
    (let (
        (current-week (get-current-week))
        (current-month (get-current-month))
        (tier-id (calculate-tier amount))
        (week-data (default-to {new-subscribers: u0, cancelled-subscriptions: u0, 
                              revenue-generated: u0, average-deposit: u0, renewal-success-rate: u100}
                              (map-get? weekly-metrics current-week)))
        (month-data (default-to {total-active-subs: u0, total-revenue: u0, churn-count: u0,
                               average-subscription-length: u30, top-deposit-amount: u0}
                               (map-get? monthly-metrics current-month)))
        (tier-data (default-to {tier-name: "basic", min-amount: u0, max-amount: u500000,
                              subscriber-count: u0, total-tier-revenue: u0}
                              (map-get? subscription-tiers tier-id)))
    )
        (if (is-eq event-type "new")
            (begin
                (map-set weekly-metrics current-week
                    (merge week-data {new-subscribers: (+ (get new-subscribers week-data) u1),
                                    revenue-generated: (+ (get revenue-generated week-data) amount)}))
                (map-set monthly-metrics current-month
                    (merge month-data {total-active-subs: (+ (get total-active-subs month-data) u1),
                                     total-revenue: (+ (get total-revenue month-data) amount)}))
                (map-set subscription-tiers tier-id
                    (merge tier-data {subscriber-count: (+ (get subscriber-count tier-data) u1),
                                    total-tier-revenue: (+ (get total-tier-revenue tier-data) amount)}))
                (var-set total-revenue (+ (var-get total-revenue) amount))
            )
            (if (is-eq event-type "cancelled")
                (map-set monthly-metrics current-month
                    (merge month-data {churn-count: (+ (get churn-count month-data) u1)}))
                true
            )
        )
        (ok true)
    )
)

(define-read-only (get-weekly-analytics (week-number uint))
    (map-get? weekly-metrics week-number)
)

(define-read-only (get-monthly-analytics (month-number uint))
    (map-get? monthly-metrics month-number)
)

(define-read-only (get-tier-analytics (tier-id uint))
    (map-get? subscription-tiers tier-id)
)

(define-read-only (get-current-period-stats)
    {
        current-week: (get-current-week),
        current-month: (get-current-month),
        total-lifetime-revenue: (var-get total-revenue),
        active-streak-record: (var-get active-streak-record),
        estimated-churn-rate: (var-get churn-rate)
    }
)

(define-read-only (get-revenue-breakdown)
    (let (
        (tier1 (default-to {tier-name: "basic", min-amount: u0, max-amount: u500000,
                          subscriber-count: u0, total-tier-revenue: u0}
                          (map-get? subscription-tiers u1)))
        (tier2 (default-to {tier-name: "standard", min-amount: u500001, max-amount: u1500000,
                          subscriber-count: u0, total-tier-revenue: u0}
                          (map-get? subscription-tiers u2)))
    )
        {
            basic-tier-revenue: (get total-tier-revenue tier1),
            standard-tier-revenue: (get total-tier-revenue tier2),
            basic-subscribers: (get subscriber-count tier1),
            standard-subscribers: (get subscriber-count tier2),
            total-revenue: (var-get total-revenue)
        }
    )
)
