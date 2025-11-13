;; receipt-roaster.clar
;; Toasts daily cost deltas and sends rich aroma alerts
;; Manages cloud cost tracking, monitoring, and alerting

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-threshold-exceeded (err u205))

;; Alert severity levels
(define-constant severity-info u1)
(define-constant severity-warning u2)
(define-constant severity-critical u3)

;; Cost categories
(define-constant category-compute u1)
(define-constant category-storage u2)
(define-constant category-network u3)
(define-constant category-database u4)
(define-constant category-other u5)

;; Data Variables
(define-data-var total-services uint u0)
(define-data-var total-alerts uint u0)
(define-data-var global-alert-enabled bool true)
(define-data-var global-threshold uint u100000000) ;; Default 1M microcents

;; Data Maps

;; Service registration
(define-map services
  { service-id: (string-ascii 64) }
  {
    service-name: (string-ascii 128),
    owner: principal,
    category: uint,
    created-at: uint,
    active: bool
  }
)

;; Daily cost records
(define-map daily-costs
  { service-id: (string-ascii 64), day: uint }
  {
    amount: uint,              ;; in microcents (1/1000000 of a dollar)
    transaction-count: uint,
    recorded-by: principal,
    recorded-at: uint
  }
)

;; Cost deltas (day-over-day changes)
(define-map cost-deltas
  { service-id: (string-ascii 64), day: uint }
  {
    previous-amount: uint,
    current-amount: uint,
    delta: int,               ;; can be negative
    delta-percentage: int,    ;; percentage * 100, can be negative
    calculated-at: uint
  }
)

;; Alert configurations per service
(define-map alert-configs
  { service-id: (string-ascii 64) }
  {
    threshold-amount: uint,
    threshold-percentage: uint,  ;; percentage * 100
    enabled: bool,
    notification-principal: principal,
    cooldown-blocks: uint,
    last-alert-block: uint
  }
)

;; Alert history
(define-map alerts
  { alert-id: uint }
  {
    service-id: (string-ascii 64),
    severity: uint,
    message: (string-ascii 256),
    amount: uint,
    delta: int,
    triggered-at: uint,
    acknowledged: bool
  }
)

;; Monthly summaries
(define-map monthly-summaries
  { service-id: (string-ascii 64), month: uint }
  {
    total-cost: uint,
    average-daily: uint,
    peak-daily: uint,
    days-recorded: uint,
    alert-count: uint
  }
)

;; Budget tracking
(define-map budgets
  { service-id: (string-ascii 64), month: uint }
  {
    budget-amount: uint,
    spent-amount: uint,
    remaining: uint,
    budget-status: uint,  ;; 1=under, 2=warning, 3=exceeded
    set-by: principal,
    set-at: uint
  }
)

;; Private Functions

(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-service-owner (service-id (string-ascii 64)))
  (match (map-get? services { service-id: service-id })
    service (is-eq tx-sender (get owner service))
    false
  )
)

(define-private (calculate-delta-percentage (previous uint) (current uint))
  (if (is-eq previous u0)
    0
    (let
      (
        (diff (if (>= current previous) 
                (to-int (- current previous))
                (* -1 (to-int (- previous current)))))
        (prev-int (to-int previous))
      )
      (/ (* diff 10000) prev-int)
    )
  )
)

(define-private (determine-severity (delta-pct int) (threshold-pct uint))
  (let
    (
      (abs-delta (if (< delta-pct 0) (* -1 delta-pct) delta-pct))
      (threshold-int (to-int threshold-pct))
    )
    (if (>= abs-delta (* threshold-int 2))
      severity-critical
      (if (>= abs-delta threshold-int)
        severity-warning
        severity-info
      )
    )
  )
)

(define-private (calculate-budget-status (spent uint) (budget uint))
  (let
    (
      (usage-pct (* (/ spent budget) u100))
    )
    (if (> spent budget)
      u3  ;; exceeded
      (if (> usage-pct u90)
        u2  ;; warning
        u1  ;; under budget
      )
    )
  )
)

;; Public Functions

;; Register a new service
(define-public (register-service
  (service-id (string-ascii 64))
  (service-name (string-ascii 128))
  (category uint))
  (begin
    (asserts! (is-none (map-get? services { service-id: service-id })) err-already-exists)
    (asserts! (and (>= category category-compute) (<= category category-other)) err-invalid-input)
    
    (map-set services
      { service-id: service-id }
      {
        service-name: service-name,
        owner: tx-sender,
        category: category,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    (var-set total-services (+ (var-get total-services) u1))
    (ok true)
  )
)

;; Record daily cost
(define-public (record-daily-cost
  (service-id (string-ascii 64))
  (day uint)
  (amount uint)
  (transaction-count uint))
  (let
    (
      (service (unwrap! (map-get? services { service-id: service-id }) err-not-found))
      (previous-day (if (> day u0) (- day u1) u0))
      (previous-cost (map-get? daily-costs { service-id: service-id, day: previous-day }))
    )
    (asserts! (get active service) err-invalid-input)
    (asserts! (> amount u0) err-invalid-input)
    
    ;; Record the cost
    (map-set daily-costs
      { service-id: service-id, day: day }
      {
        amount: amount,
        transaction-count: transaction-count,
        recorded-by: tx-sender,
        recorded-at: stacks-block-height
      }
    )
    
    ;; Calculate and store delta if previous day exists
    (match previous-cost
      prev-record
        (let
          (
            (prev-amount (get amount prev-record))
            (delta-amount (if (>= amount prev-amount)
                           (to-int (- amount prev-amount))
                           (* -1 (to-int (- prev-amount amount)))))
            (delta-pct (calculate-delta-percentage prev-amount amount))
          )
          (map-set cost-deltas
            { service-id: service-id, day: day }
            {
              previous-amount: prev-amount,
              current-amount: amount,
              delta: delta-amount,
              delta-percentage: delta-pct,
              calculated-at: stacks-block-height
            }
          )
          
          ;; Check if alert should be triggered
          (match (map-get? alert-configs { service-id: service-id })
            config
              (if (and (get enabled config) 
                       (>= stacks-block-height (+ (get last-alert-block config) (get cooldown-blocks config))))
                (if (>= (to-uint (if (< delta-pct 0) (* -1 delta-pct) delta-pct)) 
                        (get threshold-percentage config))
                  (let
                    (
                      (alert-id (var-get total-alerts))
                      (severity (determine-severity delta-pct (get threshold-percentage config)))
                    )
                    (map-set alerts
                      { alert-id: alert-id }
                      {
                        service-id: service-id,
                        severity: severity,
                        message: "Cost delta threshold exceeded",
                        amount: amount,
                        delta: delta-amount,
                        triggered-at: stacks-block-height,
                        acknowledged: false
                      }
                    )
                    (map-set alert-configs
                      { service-id: service-id }
                      (merge config { last-alert-block: stacks-block-height })
                    )
                    (var-set total-alerts (+ alert-id u1))
                    true
                  )
                  false
                )
                false
              )
            false
          )
        )
      true
    )
    
    (ok true)
  )
)

;; Set alert configuration
(define-public (set-alert-config
  (service-id (string-ascii 64))
  (threshold-amount uint)
  (threshold-percentage uint)
  (cooldown-blocks uint))
  (begin
    (asserts! (is-service-owner service-id) err-unauthorized)
    (asserts! (> threshold-percentage u0) err-invalid-input)
    
    (map-set alert-configs
      { service-id: service-id }
      {
        threshold-amount: threshold-amount,
        threshold-percentage: threshold-percentage,
        enabled: true,
        notification-principal: tx-sender,
        cooldown-blocks: cooldown-blocks,
        last-alert-block: u0
      }
    )
    (ok true)
  )
)

;; Set monthly budget
(define-public (set-budget
  (service-id (string-ascii 64))
  (month uint)
  (budget-amount uint))
  (begin
    (asserts! (is-service-owner service-id) err-unauthorized)
    (asserts! (> budget-amount u0) err-invalid-input)
    
    (map-set budgets
      { service-id: service-id, month: month }
      {
        budget-amount: budget-amount,
        spent-amount: u0,
        remaining: budget-amount,
        budget-status: u1,
        set-by: tx-sender,
        set-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Update budget with spending
(define-public (update-budget-spent
  (service-id (string-ascii 64))
  (month uint)
  (additional-spent uint))
  (let
    (
      (budget (unwrap! (map-get? budgets { service-id: service-id, month: month }) err-not-found))
    )
    (asserts! (is-service-owner service-id) err-unauthorized)
    
    (let
      (
        (new-spent (+ (get spent-amount budget) additional-spent))
        (new-remaining (if (>= (get budget-amount budget) new-spent)
                          (- (get budget-amount budget) new-spent)
                          u0))
        (new-status (calculate-budget-status new-spent (get budget-amount budget)))
      )
      (map-set budgets
        { service-id: service-id, month: month }
        (merge budget {
          spent-amount: new-spent,
          remaining: new-remaining,
          budget-status: new-status
        })
      )
      
      ;; Trigger alert if budget exceeded
      (if (is-eq new-status u3)
        (let
          (
            (alert-id (var-get total-alerts))
          )
          (map-set alerts
            { alert-id: alert-id }
            {
              service-id: service-id,
              severity: severity-critical,
              message: "Monthly budget exceeded",
              amount: new-spent,
              delta: (to-int additional-spent),
              triggered-at: stacks-block-height,
              acknowledged: false
            }
          )
          (var-set total-alerts (+ alert-id u1))
          (ok true)
        )
        (ok true)
      )
    )
  )
)

;; Acknowledge alert
(define-public (acknowledge-alert (alert-id uint))
  (let
    (
      (alert (unwrap! (map-get? alerts { alert-id: alert-id }) err-not-found))
    )
    (asserts! (is-service-owner (get service-id alert)) err-unauthorized)
    
    (map-set alerts
      { alert-id: alert-id }
      (merge alert { acknowledged: true })
    )
    (ok true)
  )
)

;; Generate monthly summary
(define-public (generate-monthly-summary
  (service-id (string-ascii 64))
  (month uint)
  (days-in-month uint))
  (begin
    (asserts! (is-service-owner service-id) err-unauthorized)
    
    ;; This is a simplified version - in production would iterate through all days
    (map-set monthly-summaries
      { service-id: service-id, month: month }
      {
        total-cost: u0,
        average-daily: u0,
        peak-daily: u0,
        days-recorded: days-in-month,
        alert-count: u0
      }
    )
    (ok true)
  )
)

;; Deactivate service
(define-public (deactivate-service (service-id (string-ascii 64)))
  (let
    (
      (service (unwrap! (map-get? services { service-id: service-id }) err-not-found))
    )
    (asserts! (is-service-owner service-id) err-unauthorized)
    
    (map-set services
      { service-id: service-id }
      (merge service { active: false })
    )
    (ok true)
  )
)

;; Read-only Functions

(define-read-only (get-service (service-id (string-ascii 64)))
  (ok (map-get? services { service-id: service-id }))
)

(define-read-only (get-daily-cost (service-id (string-ascii 64)) (day uint))
  (ok (map-get? daily-costs { service-id: service-id, day: day }))
)

(define-read-only (get-cost-delta (service-id (string-ascii 64)) (day uint))
  (ok (map-get? cost-deltas { service-id: service-id, day: day }))
)

(define-read-only (get-alert-config (service-id (string-ascii 64)))
  (ok (map-get? alert-configs { service-id: service-id }))
)

(define-read-only (get-alert (alert-id uint))
  (ok (map-get? alerts { alert-id: alert-id }))
)

(define-read-only (get-budget (service-id (string-ascii 64)) (month uint))
  (ok (map-get? budgets { service-id: service-id, month: month }))
)

(define-read-only (get-monthly-summary (service-id (string-ascii 64)) (month uint))
  (ok (map-get? monthly-summaries { service-id: service-id, month: month }))
)

(define-read-only (get-total-services)
  (ok (var-get total-services))
)

(define-read-only (get-total-alerts)
  (ok (var-get total-alerts))
)

(define-read-only (get-global-threshold)
  (ok (var-get global-threshold))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)


