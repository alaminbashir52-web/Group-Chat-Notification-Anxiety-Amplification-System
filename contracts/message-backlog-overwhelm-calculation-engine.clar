;; title: message-backlog-overwhelm-calculation-engine
;; version: 1.0.0
;; summary: Measures the psychological weight of unread messages accumulated during offline periods
;; description: Calculates anxiety coefficients based on message backlog patterns and offline duration

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-INPUT (err u101))
(define-constant ERR-USER-NOT-FOUND (err u102))
(define-constant ERR-CALCULATION-OVERFLOW (err u103))
(define-constant ERR-NEGATIVE-VALUE (err u104))

;; Mathematical constants for anxiety calculation
(define-constant BASE-STRESS-MULTIPLIER u10)
(define-constant FOMO-AMPLIFICATION-FACTOR u25)
(define-constant TIME-PRESSURE-COEFFICIENT u5)
(define-constant MAX-ANXIETY-THRESHOLD u1000)
(define-constant MIN-MESSAGE-COUNT u1)
(define-constant MAX-MESSAGE-COUNT u10000)
(define-constant SECONDS-PER-HOUR u3600)

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Global system metrics
(define-data-var total-users uint u0)
(define-data-var total-calculations uint u0)
(define-data-var average-anxiety-level uint u0)

;; User anxiety tracking data structure
(define-map user-anxiety-data
  { user: principal }
  {
    total-messages: uint,
    offline-start-time: uint,
    offline-duration: uint,
    current-anxiety-level: uint,
    peak-anxiety-level: uint,
    calculation-count: uint,
    last-update: uint
  }
)

;; Message backlog tracking for specific time periods
(define-map message-backlog-history
  { user: principal, timestamp: uint }
  {
    message-count: uint,
    group-count: uint,
    missed-notifications: uint,
    stress-multiplier: uint
  }
)

;; Anxiety level categories mapping
(define-map anxiety-categories
  { level: uint }
  {
    category-name: (string-ascii 50),
    description: (string-ascii 200),
    recommended-action: (string-ascii 150)
  }
)

;; Initialize anxiety categories
(map-set anxiety-categories { level: u1 } 
  { category-name: "Zen State", description: "Minimal digital anxiety, healthy message management", recommended-action: "Continue current practices" })
(map-set anxiety-categories { level: u2 } 
  { category-name: "Mild Concern", description: "Low-level awareness of unread messages", recommended-action: "Check messages when convenient" })
(map-set anxiety-categories { level: u3 } 
  { category-name: "Moderate Stress", description: "Noticeable anxiety about missed conversations", recommended-action: "Set specific check-in times" })
(map-set anxiety-categories { level: u4 } 
  { category-name: "High Anxiety", description: "Significant stress from message backlog", recommended-action: "Implement digital boundaries" })
(map-set anxiety-categories { level: u5 } 
  { category-name: "Overwhelm Crisis", description: "Severe anxiety requiring immediate attention", recommended-action: "Take digital detox break" })

;; Register a new user in the anxiety tracking system
(define-public (register-user)
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (new-user-count (+ (var-get total-users) u1))
    )
    (asserts! (is-none (map-get? user-anxiety-data { user: tx-sender })) ERR-NOT-AUTHORIZED)
    (map-set user-anxiety-data { user: tx-sender }
      {
        total-messages: u0,
        offline-start-time: current-time,
        offline-duration: u0,
        current-anxiety-level: u0,
        peak-anxiety-level: u0,
        calculation-count: u0,
        last-update: current-time
      })
    (var-set total-users new-user-count)
    (ok new-user-count)
  )
)

;; Calculate anxiety level based on message backlog and offline duration
(define-public (calculate-anxiety-level (message-count uint) (offline-hours uint) (group-count uint))
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (user-data (unwrap! (map-get? user-anxiety-data { user: tx-sender }) ERR-USER-NOT-FOUND))
      (base-anxiety (calculate-base-anxiety message-count offline-hours))
      (group-multiplier (calculate-group-multiplier group-count))
      (time-pressure (calculate-time-pressure offline-hours))
      (total-anxiety (+ base-anxiety (+ group-multiplier time-pressure)))
      (capped-anxiety (if (> total-anxiety MAX-ANXIETY-THRESHOLD) MAX-ANXIETY-THRESHOLD total-anxiety))
      (new-calculation-count (+ (get calculation-count user-data) u1))
      (new-peak (if (> capped-anxiety (get peak-anxiety-level user-data)) capped-anxiety (get peak-anxiety-level user-data)))
    )
    ;; Input validation
    (asserts! (and (>= message-count MIN-MESSAGE-COUNT) (<= message-count MAX-MESSAGE-COUNT)) ERR-INVALID-INPUT)
    (asserts! (<= offline-hours u168) ERR-INVALID-INPUT) ;; Max 1 week offline
    (asserts! (<= group-count u100) ERR-INVALID-INPUT) ;; Max 100 groups
    
    ;; Update user data
    (map-set user-anxiety-data { user: tx-sender }
      {
        total-messages: (+ (get total-messages user-data) message-count),
        offline-start-time: (get offline-start-time user-data),
        offline-duration: (* offline-hours SECONDS-PER-HOUR),
        current-anxiety-level: capped-anxiety,
        peak-anxiety-level: new-peak,
        calculation-count: new-calculation-count,
        last-update: current-time
      })
    
    ;; Update message backlog history
    (map-set message-backlog-history { user: tx-sender, timestamp: current-time }
      {
        message-count: message-count,
        group-count: group-count,
        missed-notifications: (calculate-missed-notifications message-count group-count),
        stress-multiplier: (+ group-multiplier time-pressure)
      })
    
    ;; Update global metrics
    (var-set total-calculations (+ (var-get total-calculations) u1))
    (var-set average-anxiety-level (calculate-global-average-anxiety))
    
    (ok {
      anxiety-level: capped-anxiety,
      category: (get-anxiety-category capped-anxiety),
      message-count: message-count,
      offline-hours: offline-hours,
      group-count: group-count,
      calculation-id: new-calculation-count
    })
  )
)

;; Set offline start time for a user
(define-public (start-offline-period)
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (user-data (unwrap! (map-get? user-anxiety-data { user: tx-sender }) ERR-USER-NOT-FOUND))
    )
    (map-set user-anxiety-data { user: tx-sender }
      (merge user-data { offline-start-time: current-time, last-update: current-time }))
    (ok current-time)
  )
)

;; Calculate base anxiety level from message count and offline duration
(define-private (calculate-base-anxiety (messages uint) (hours uint))
  (let
    (
      (message-factor (* messages BASE-STRESS-MULTIPLIER))
      (time-factor (* hours TIME-PRESSURE-COEFFICIENT))
    )
    (+ message-factor time-factor)
  )
)

;; Calculate group-based anxiety multiplier
(define-private (calculate-group-multiplier (group-count uint))
  (if (> group-count u0)
    (* group-count FOMO-AMPLIFICATION-FACTOR)
    u0)
)

;; Calculate time pressure anxiety component
(define-private (calculate-time-pressure (hours uint))
  (if (>= hours u24) 
    (* hours u3)  ;; High pressure after 1 day
    (if (>= hours u8) 
      (* hours u2)  ;; Moderate pressure after 8 hours
      (if (>= hours u3) 
        hours       ;; Low pressure after 3 hours
        u0)))       ;; No pressure under 3 hours
)

;; Calculate missed notifications estimate
(define-private (calculate-missed-notifications (messages uint) (groups uint))
  (* messages (+ groups u1))
)

;; Calculate global average anxiety level
(define-private (calculate-global-average-anxiety)
  (let
    ((current-calculations (var-get total-calculations)))
    (if (> current-calculations u0)
      (/ (* (var-get average-anxiety-level) (- current-calculations u1)) current-calculations)
      u0)
  )
)

;; Get anxiety category based on level
(define-private (get-anxiety-category (anxiety-level uint))
  (if (<= anxiety-level u50) 
    u1  ;; Zen State
    (if (<= anxiety-level u150) 
      u2  ;; Mild Concern
      (if (<= anxiety-level u400) 
        u3  ;; Moderate Stress
        (if (<= anxiety-level u700) 
          u4  ;; High Anxiety
          u5))))  ;; Overwhelm Crisis
)

;; Read-only function: Get user anxiety data
(define-read-only (get-user-anxiety-data (user principal))
  (map-get? user-anxiety-data { user: user })
)

;; Read-only function: Get user's message backlog history for a specific timestamp
(define-read-only (get-message-backlog-history (user principal) (timestamp uint))
  (map-get? message-backlog-history { user: user, timestamp: timestamp })
)

;; Read-only function: Get anxiety category information
(define-read-only (get-anxiety-category-info (level uint))
  (map-get? anxiety-categories { level: level })
)

;; Read-only function: Get global system statistics
(define-read-only (get-system-stats)
  (ok {
    total-users: (var-get total-users),
    total-calculations: (var-get total-calculations),
    average-anxiety-level: (var-get average-anxiety-level)
  })
)

;; Read-only function: Calculate estimated anxiety without storing data
(define-read-only (estimate-anxiety-level (message-count uint) (offline-hours uint) (group-count uint))
  (let
    (
      (base-anxiety (calculate-base-anxiety message-count offline-hours))
      (group-multiplier (calculate-group-multiplier group-count))
      (time-pressure (calculate-time-pressure offline-hours))
      (total-anxiety (+ base-anxiety (+ group-multiplier time-pressure)))
      (capped-anxiety (if (> total-anxiety MAX-ANXIETY-THRESHOLD) MAX-ANXIETY-THRESHOLD total-anxiety))
    )
    (ok {
      estimated-anxiety: capped-anxiety,
      category: (get-anxiety-category capped-anxiety),
      base-component: base-anxiety,
      group-component: group-multiplier,
      time-component: time-pressure
    })
  )
)

;; Admin function: Update contract owner
(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok new-owner)
  )
)

;; Read-only function: Get contract owner
(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

