(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INVALID_AMOUNT (err u400))
(define-constant ERR_INSUFFICIENT_BALANCE (err u402))
(define-constant ERR_NO_SUBSCRIPTION (err u404))
(define-constant ERR_ALREADY_SUBSCRIBED (err u409))
(define-constant BLOCKS_PER_DAY u144)
(define-constant MIN_SUBSCRIPTION_AMOUNT u1000000)

(define-data-var service-fee uint u100000)
(define-data-var total-subscribers uint u0)
(define-data-var contract-balance uint u0)

(define-map subscriptions principal {
    amount: uint,
    start-block: uint,
    end-block: uint,
    auto-renew: bool,
    deposit-balance: uint,
    is-active: bool
})

(define-map subscription-history principal {
    total-payments: uint,
    renewal-count: uint,
    last-payment-block: uint
})

(define-private (calculate-subscription-end (duration-days uint))
    (+ stacks-block-height (* duration-days BLOCKS_PER_DAY))
)

(define-private (is-subscription-expired (subscriber principal))
    (match (map-get? subscriptions subscriber)
        subscription (> stacks-block-height (get end-block subscription))
        true
    )
)

(define-private (has-sufficient-deposit (subscriber principal))
    (match (map-get? subscriptions subscriber)
        subscription (>= (get deposit-balance subscription) (var-get service-fee))
        false
    )
)

(define-public (set-service-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (>= new-fee u10000) ERR_INVALID_AMOUNT)
        (var-set service-fee new-fee)
        (ok new-fee)
    )
)

(define-public (create-subscription (duration-days uint) (deposit-amount uint))
    (let (
        (subscription-cost (var-get service-fee))
        (end-block (calculate-subscription-end duration-days))
        (existing-sub (map-get? subscriptions tx-sender))
    )
        (asserts! (is-none existing-sub) ERR_ALREADY_SUBSCRIBED)
        (asserts! (>= deposit-amount MIN_SUBSCRIPTION_AMOUNT) ERR_INVALID_AMOUNT)
        (asserts! (>= deposit-amount subscription-cost) ERR_INSUFFICIENT_BALANCE)
        
        (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
        
        (map-set subscriptions tx-sender {
            amount: subscription-cost,
            start-block: stacks-block-height,
            end-block: end-block,
            auto-renew: true,
            deposit-balance: deposit-amount,
            is-active: true
        })
        
        (map-set subscription-history tx-sender {
            total-payments: subscription-cost,
            renewal-count: u0,
            last-payment-block: stacks-block-height
        })
        
        (var-set total-subscribers (+ (var-get total-subscribers) u1))
        (var-set contract-balance (+ (var-get contract-balance) deposit-amount))
        (ok true)
    )
)

(define-public (add-deposit (additional-amount uint))
    (let (
        (current-sub (unwrap! (map-get? subscriptions tx-sender) ERR_NO_SUBSCRIPTION))
    )
        (asserts! (> additional-amount u0) ERR_INVALID_AMOUNT)
        
        (try! (stx-transfer? additional-amount tx-sender (as-contract tx-sender)))
        
        (map-set subscriptions tx-sender 
            (merge current-sub { 
                deposit-balance: (+ (get deposit-balance current-sub) additional-amount) 
            })
        )
        
        (var-set contract-balance (+ (var-get contract-balance) additional-amount))
        (ok (+ (get deposit-balance current-sub) additional-amount))
    )
)

(define-public (toggle-auto-renew)
    (let (
        (current-sub (unwrap! (map-get? subscriptions tx-sender) ERR_NO_SUBSCRIPTION))
    )
        (map-set subscriptions tx-sender 
            (merge current-sub { 
                auto-renew: (not (get auto-renew current-sub)) 
            })
        )
        (ok (not (get auto-renew current-sub)))
    )
)

(define-public (process-renewal (subscriber principal))
    (let (
        (subscription (unwrap! (map-get? subscriptions subscriber) ERR_NO_SUBSCRIPTION))
        (history (default-to { total-payments: u0, renewal-count: u0, last-payment-block: u0 } 
                    (map-get? subscription-history subscriber)))
        (service-cost (var-get service-fee))
    )
        (asserts! (get auto-renew subscription) ERR_UNAUTHORIZED)
        (asserts! (is-subscription-expired subscriber) ERR_UNAUTHORIZED)
        (asserts! (has-sufficient-deposit subscriber) ERR_INSUFFICIENT_BALANCE)
        
        (map-set subscriptions subscriber {
            amount: service-cost,
            start-block: stacks-block-height,
            end-block: (calculate-subscription-end u30),
            auto-renew: true,
            deposit-balance: (- (get deposit-balance subscription) service-cost),
            is-active: true
        })
        
        (map-set subscription-history subscriber {
            total-payments: (+ (get total-payments history) service-cost),
            renewal-count: (+ (get renewal-count history) u1),
            last-payment-block: stacks-block-height
        })
        
        (ok true)
    )
)

(define-public (cancel-subscription)
    (let (
        (subscription (unwrap! (map-get? subscriptions tx-sender) ERR_NO_SUBSCRIPTION))
        (refund-amount (get deposit-balance subscription))
    )
        (map-set subscriptions tx-sender 
            (merge subscription { 
                is-active: false,
                auto-renew: false,
                deposit-balance: u0
            })
        )
        
        (if (> refund-amount u0)
            (begin
                (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
                (var-set contract-balance (- (var-get contract-balance) refund-amount))
            )
            true
        )
        
        (var-set total-subscribers (- (var-get total-subscribers) u1))
        (ok refund-amount)
    )
)

(define-public (withdraw-funds (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= amount (var-get contract-balance)) ERR_INSUFFICIENT_BALANCE)
        
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set contract-balance (- (var-get contract-balance) amount))
        (ok amount)
    )
)

(define-read-only (get-subscription (subscriber principal))
    (map-get? subscriptions subscriber)
)

(define-read-only (get-subscription-history (subscriber principal))
    (map-get? subscription-history subscriber)
)

(define-read-only (is-subscription-active (subscriber principal))
    (match (map-get? subscriptions subscriber)
        subscription (and 
            (get is-active subscription)
            (<= stacks-block-height (get end-block subscription))
        )
        false
    )
)

(define-read-only (get-contract-stats)
    {
        total-subscribers: (var-get total-subscribers),
        contract-balance: (var-get contract-balance),
        service-fee: (var-get service-fee),
        current-block: stacks-block-height
    }
)
