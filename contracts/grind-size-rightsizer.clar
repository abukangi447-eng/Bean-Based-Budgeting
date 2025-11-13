;; grind-size-rightsizer.clar
;; Tunes instance shapes and autoscaling with utilization
;; Manages cloud compute resource optimization based on utilization metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))

;; Instance size categories
(define-constant size-small u1)
(define-constant size-medium u2)
(define-constant size-large u3)
(define-constant size-xlarge u4)

;; Utilization thresholds (percentage * 100 for precision)
(define-constant threshold-low u3000)    ;; 30%
(define-constant threshold-medium u6000)  ;; 60%
(define-constant threshold-high u8500)    ;; 85%

;; Data Variables
(define-data-var total-instances uint u0)
(define-data-var total-optimizations uint u0)
(define-data-var optimization-enabled bool true)

;; Data Maps

;; Instance information
(define-map instances
  { instance-id: (string-ascii 64) }
  {
    owner: principal,
    current-size: uint,
    cpu-cores: uint,
    memory-gb: uint,
    created-at: uint,
    last-updated: uint,
    active: bool
  }
)

;; Instance utilization metrics
(define-map instance-metrics
  { instance-id: (string-ascii 64), stacks-block-height: uint }
  {
    cpu-usage: uint,          ;; percentage * 100
    memory-usage: uint,       ;; percentage * 100
    network-io: uint,         ;; MB
    disk-io: uint,            ;; MB
    recorded-by: principal,
    timestamp: uint
  }
)

;; Current utilization (most recent)
(define-map current-utilization
  { instance-id: (string-ascii 64) }
  {
    cpu-usage: uint,
    memory-usage: uint,
    sample-count: uint,
    last-updated: uint
  }
)

;; Optimization recommendations
(define-map recommendations
  { instance-id: (string-ascii 64) }
  {
    recommended-size: uint,
    current-size: uint,
    potential-savings: uint,  ;; percentage * 100
    confidence: uint,         ;; percentage * 100
    generated-at: uint,
    applied: bool
  }
)

;; Autoscaling policies
(define-map scaling-policies
  { instance-id: (string-ascii 64) }
  {
    min-size: uint,
    max-size: uint,
    scale-up-threshold: uint,
    scale-down-threshold: uint,
    cooldown-period: uint,
    enabled: bool
  }
)

;; Optimization history
(define-map optimization-history
  { instance-id: (string-ascii 64), optimization-id: uint }
  {
    previous-size: uint,
    new-size: uint,
    reason: (string-ascii 128),
    savings: uint,
    timestamp: uint,
    executed-by: principal
  }
)

;; Private Functions

(define-private (is-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (is-instance-owner (instance-id (string-ascii 64)))
  (match (map-get? instances { instance-id: instance-id })
    instance (is-eq tx-sender (get owner instance))
    false
  )
)

(define-private (calculate-avg-utilization (cpu uint) (memory uint))
  (/ (+ cpu memory) u2)
)

(define-private (determine-recommended-size (avg-util uint))
  (if (< avg-util threshold-low)
    size-small
    (if (< avg-util threshold-medium)
      size-medium
      (if (< avg-util threshold-high)
        size-large
        size-xlarge
      )
    )
  )
)

;; Public Functions

;; Register a new instance
(define-public (register-instance 
  (instance-id (string-ascii 64))
  (initial-size uint)
  (cpu-cores uint)
  (memory-gb uint))
  (begin
    (asserts! (is-none (map-get? instances { instance-id: instance-id })) err-already-exists)
    (asserts! (and (> cpu-cores u0) (> memory-gb u0)) err-invalid-input)
    (asserts! (and (>= initial-size size-small) (<= initial-size size-xlarge)) err-invalid-input)
    
    (map-set instances
      { instance-id: instance-id }
      {
        owner: tx-sender,
        current-size: initial-size,
        cpu-cores: cpu-cores,
        memory-gb: memory-gb,
        created-at: stacks-block-height,
        last-updated: stacks-block-height,
        active: true
      }
    )
    
    (var-set total-instances (+ (var-get total-instances) u1))
    (ok true)
  )
)

;; Record utilization metrics
(define-public (record-utilization
  (instance-id (string-ascii 64))
  (cpu-usage uint)
  (memory-usage uint)
  (network-io uint)
  (disk-io uint))
  (let
    (
      (instance (unwrap! (map-get? instances { instance-id: instance-id }) err-not-found))
      (current (default-to 
        { cpu-usage: u0, memory-usage: u0, sample-count: u0, last-updated: u0 }
        (map-get? current-utilization { instance-id: instance-id })
      ))
    )
    (asserts! (get active instance) err-invalid-input)
    (asserts! (and (<= cpu-usage u10000) (<= memory-usage u10000)) err-invalid-input)
    
    ;; Store detailed metrics
    (map-set instance-metrics
      { instance-id: instance-id, stacks-block-height: stacks-block-height }
      {
        cpu-usage: cpu-usage,
        memory-usage: memory-usage,
        network-io: network-io,
        disk-io: disk-io,
        recorded-by: tx-sender,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update current utilization with running average
    (let
      (
        (sample-count (+ (get sample-count current) u1))
        (new-cpu (/ (+ (* (get cpu-usage current) (get sample-count current)) cpu-usage) sample-count))
        (new-memory (/ (+ (* (get memory-usage current) (get sample-count current)) memory-usage) sample-count))
      )
      (map-set current-utilization
        { instance-id: instance-id }
        {
          cpu-usage: new-cpu,
          memory-usage: new-memory,
          sample-count: sample-count,
          last-updated: stacks-block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Generate optimization recommendation
(define-public (generate-recommendation (instance-id (string-ascii 64)))
  (let
    (
      (instance (unwrap! (map-get? instances { instance-id: instance-id }) err-not-found))
      (utilization (unwrap! (map-get? current-utilization { instance-id: instance-id }) err-not-found))
      (avg-util (calculate-avg-utilization (get cpu-usage utilization) (get memory-usage utilization)))
      (recommended-size (determine-recommended-size avg-util))
      (current-size (get current-size instance))
      (size-diff (if (> current-size recommended-size) (- current-size recommended-size) u0))
      (potential-savings (* size-diff u2500))  ;; 25% savings per size reduction
      (confidence (if (>= (get sample-count utilization) u10) u9000 u6000))
    )
    (asserts! (get active instance) err-invalid-input)
    (asserts! (>= (get sample-count utilization) u3) err-invalid-input)
    
    (map-set recommendations
      { instance-id: instance-id }
      {
        recommended-size: recommended-size,
        current-size: current-size,
        potential-savings: potential-savings,
        confidence: confidence,
        generated-at: stacks-block-height,
        applied: false
      }
    )
    
    (ok {
      recommended-size: recommended-size,
      current-size: current-size,
      potential-savings: potential-savings,
      confidence: confidence
    })
  )
)

;; Apply optimization recommendation
(define-public (apply-optimization 
  (instance-id (string-ascii 64))
  (reason (string-ascii 128)))
  (let
    (
      (instance (unwrap! (map-get? instances { instance-id: instance-id }) err-not-found))
      (recommendation (unwrap! (map-get? recommendations { instance-id: instance-id }) err-not-found))
    )
    (asserts! (is-instance-owner instance-id) err-unauthorized)
    (asserts! (not (get applied recommendation)) err-invalid-input)
    
    (let
      (
        (previous-size (get current-size instance))
        (new-size (get recommended-size recommendation))
        (opt-id (var-get total-optimizations))
      )
      ;; Update instance
      (map-set instances
        { instance-id: instance-id }
        (merge instance { 
          current-size: new-size, 
          last-updated: stacks-block-height 
        })
      )
      
      ;; Mark recommendation as applied
      (map-set recommendations
        { instance-id: instance-id }
        (merge recommendation { applied: true })
      )
      
      ;; Record in history
      (map-set optimization-history
        { instance-id: instance-id, optimization-id: opt-id }
        {
          previous-size: previous-size,
          new-size: new-size,
          reason: reason,
          savings: (get potential-savings recommendation),
          timestamp: stacks-block-height,
          executed-by: tx-sender
        }
      )
      
      (var-set total-optimizations (+ opt-id u1))
      (ok true)
    )
  )
)

;; Set autoscaling policy
(define-public (set-scaling-policy
  (instance-id (string-ascii 64))
  (min-size uint)
  (max-size uint)
  (scale-up-threshold uint)
  (scale-down-threshold uint)
  (cooldown-period uint))
  (begin
    (asserts! (is-instance-owner instance-id) err-unauthorized)
    (asserts! (< min-size max-size) err-invalid-input)
    (asserts! (> scale-up-threshold scale-down-threshold) err-invalid-input)
    
    (map-set scaling-policies
      { instance-id: instance-id }
      {
        min-size: min-size,
        max-size: max-size,
        scale-up-threshold: scale-up-threshold,
        scale-down-threshold: scale-down-threshold,
        cooldown-period: cooldown-period,
        enabled: true
      }
    )
    (ok true)
  )
)

;; Deactivate instance
(define-public (deactivate-instance (instance-id (string-ascii 64)))
  (let
    (
      (instance (unwrap! (map-get? instances { instance-id: instance-id }) err-not-found))
    )
    (asserts! (is-instance-owner instance-id) err-unauthorized)
    
    (map-set instances
      { instance-id: instance-id }
      (merge instance { active: false, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-instance (instance-id (string-ascii 64)))
  (ok (map-get? instances { instance-id: instance-id }))
)

(define-read-only (get-current-utilization (instance-id (string-ascii 64)))
  (ok (map-get? current-utilization { instance-id: instance-id }))
)

(define-read-only (get-recommendation (instance-id (string-ascii 64)))
  (ok (map-get? recommendations { instance-id: instance-id }))
)

(define-read-only (get-scaling-policy (instance-id (string-ascii 64)))
  (ok (map-get? scaling-policies { instance-id: instance-id }))
)

(define-read-only (get-optimization-history 
  (instance-id (string-ascii 64))
  (optimization-id uint))
  (ok (map-get? optimization-history 
    { instance-id: instance-id, optimization-id: optimization-id }))
)

(define-read-only (get-total-instances)
  (ok (var-get total-instances))
)

(define-read-only (get-total-optimizations)
  (ok (var-get total-optimizations))
)

(define-read-only (get-contract-owner)
  (ok contract-owner)
)


