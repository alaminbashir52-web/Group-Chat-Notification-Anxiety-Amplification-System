;; title: inside-joke-exclusion-detection-algorithm
;; version: 1.0.0
;; summary: Identifies social exclusion patterns in group dynamics and digital ghost scenarios
;; description: Monitors when users are left out of conversations or moved to different chats

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-INPUT (err u201))
(define-constant ERR-USER-NOT-FOUND (err u202))
(define-constant ERR-GROUP-NOT-FOUND (err u203))
(define-constant ERR-EXCLUSION-OVERFLOW (err u204))
(define-constant ERR-INVALID-PERIOD (err u205))

;; Social exclusion detection constants
(define-constant BASE-EXCLUSION-SCORE u15)
(define-constant SILENCE-PENALTY-MULTIPLIER u20)
(define-constant GHOST-DETECTION-THRESHOLD u75)
(define-constant MAX-EXCLUSION-SCORE u1000)
(define-constant MIN-OBSERVATION-PERIOD u1800) ;; 30 minutes in seconds
(define-constant MAX-OBSERVATION-PERIOD u604800) ;; 1 week in seconds
(define-constant RECENT-ACTIVITY-WINDOW u3600) ;; 1 hour in seconds

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Global exclusion tracking metrics
(define-data-var total-groups-monitored uint u0)
(define-data-var total-exclusion-events uint u0)
(define-data-var active-ghost-users uint u0)

;; User exclusion tracking data
(define-map user-exclusion-data
  { user: principal }
  {
    total-groups: uint,
    excluded-from: uint,
    ghost-coefficient: uint,
    last-interaction: uint,
    exclusion-events: uint,
    peak-exclusion-score: uint,
    social-health-score: uint
  }
)

;; Group dynamics tracking
(define-map group-dynamics
  { group-id: uint, user: principal }
  {
    messages-sent: uint,
    messages-received: uint,
    last-activity: uint,
    silence-duration: uint,
    exclusion-indicators: uint,
    ghost-status: bool
  }
)

;; Inside joke detection patterns
(define-map inside-joke-patterns
  { group-id: uint, pattern-id: uint }
  {
    joke-frequency: uint,
    excluded-users: uint,
    context-references: uint,
    exclusion-impact: uint,
    detection-timestamp: uint
  }
)

;; Social exclusion severity levels
(define-map exclusion-severity-levels
  { level: uint }
  {
    severity-name: (string-ascii 50),
    description: (string-ascii 200),
    recommended-action: (string-ascii 150)
  }
)

;; Initialize exclusion severity levels
(map-set exclusion-severity-levels { level: u1 }
  { severity-name: "Socially Connected", description: "Active participant in group conversations", recommended-action: "Maintain current engagement" })
(map-set exclusion-severity-levels { level: u2 }
  { severity-name: "Mild Disconnection", description: "Occasionally missing context or references", recommended-action: "Check in with group more frequently" })
(map-set exclusion-severity-levels { level: u3 }
  { severity-name: "Moderate Exclusion", description: "Regularly left out of inside jokes and context", recommended-action: "Actively engage and ask for clarification" })
(map-set exclusion-severity-levels { level: u4 }
  { severity-name: "Significant Isolation", description: "Major disconnect from group conversations", recommended-action: "Reach out to group members privately" })
(map-set exclusion-severity-levels { level: u5 }
  { severity-name: "Digital Ghost", description: "Completely out of sync with group dynamics", recommended-action: "Consider leaving or creating new connections" })

;; Register user for exclusion monitoring
(define-public (register-for-monitoring)
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (asserts! (is-none (map-get? user-exclusion-data { user: tx-sender })) ERR-NOT-AUTHORIZED)
    (map-set user-exclusion-data { user: tx-sender }
      {
        total-groups: u0,
        excluded-from: u0,
        ghost-coefficient: u0,
        last-interaction: current-time,
        exclusion-events: u0,
        peak-exclusion-score: u0,
        social-health-score: u100
      })
    (ok current-time)
  )
)

;; Analyze exclusion patterns in a specific group
(define-public (analyze-group-exclusion (group-id uint) (silence-hours uint) (missed-references uint) (total-messages uint))
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (user-data (unwrap! (map-get? user-exclusion-data { user: tx-sender }) ERR-USER-NOT-FOUND))
      (exclusion-score (calculate-exclusion-score silence-hours missed-references total-messages))
      (ghost-status (>= exclusion-score GHOST-DETECTION-THRESHOLD))
      (severity-level (get-exclusion-severity-level exclusion-score))
      (new-exclusion-events (if ghost-status (+ (get exclusion-events user-data) u1) (get exclusion-events user-data)))
      (new-peak (if (> exclusion-score (get peak-exclusion-score user-data)) exclusion-score (get peak-exclusion-score user-data)))
      (social-health (calculate-social-health-score exclusion-score))
    )
    ;; Input validation
    (asserts! (<= silence-hours u168) ERR-INVALID-INPUT) ;; Max 1 week silence
    (asserts! (<= missed-references u1000) ERR-INVALID-INPUT) ;; Reasonable reference limit
    (asserts! (and (> total-messages u0) (<= total-messages u10000)) ERR-INVALID-INPUT)
    
    ;; Update user exclusion data
    (map-set user-exclusion-data { user: tx-sender }
      {
        total-groups: (+ (get total-groups user-data) u1),
        excluded-from: (if ghost-status (+ (get excluded-from user-data) u1) (get excluded-from user-data)),
        ghost-coefficient: (calculate-ghost-coefficient exclusion-score (get exclusion-events user-data)),
        last-interaction: current-time,
        exclusion-events: new-exclusion-events,
        peak-exclusion-score: new-peak,
        social-health-score: social-health
      })
    
    ;; Update group dynamics tracking
    (map-set group-dynamics { group-id: group-id, user: tx-sender }
      {
        messages-sent: (estimate-messages-sent total-messages exclusion-score),
        messages-received: total-messages,
        last-activity: current-time,
        silence-duration: (* silence-hours u3600),
        exclusion-indicators: missed-references,
        ghost-status: ghost-status
      })
    
    ;; Update global metrics
    (if ghost-status (var-set active-ghost-users (+ (var-get active-ghost-users) u1)) true)
    (var-set total-exclusion-events (+ (var-get total-exclusion-events) u1))
    
    (ok {
      exclusion-score: exclusion-score,
      severity-level: severity-level,
      ghost-status: ghost-status,
      social-health: social-health,
      group-id: group-id,
      analysis-timestamp: current-time
    })
  )
)

;; Detect inside joke patterns in group communication
(define-public (detect-inside-joke-pattern (group-id uint) (joke-frequency uint) (context-references uint))
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (pattern-id (generate-pattern-id group-id current-time))
      (exclusion-impact (calculate-joke-exclusion-impact joke-frequency context-references))
      (affected-users (estimate-excluded-users joke-frequency context-references))
    )
    ;; Input validation
    (asserts! (and (> joke-frequency u0) (<= joke-frequency u100)) ERR-INVALID-INPUT)
    (asserts! (<= context-references u500) ERR-INVALID-INPUT)
    
    ;; Record inside joke pattern
    (map-set inside-joke-patterns { group-id: group-id, pattern-id: pattern-id }
      {
        joke-frequency: joke-frequency,
        excluded-users: affected-users,
        context-references: context-references,
        exclusion-impact: exclusion-impact,
        detection-timestamp: current-time
      })
    
    (ok {
      pattern-id: pattern-id,
      exclusion-impact: exclusion-impact,
      affected-users: affected-users,
      group-id: group-id,
      detection-time: current-time
    })
  )
)

;; Check if user is experiencing digital ghost syndrome
(define-public (check-ghost-status (observation-period-hours uint))
  (let
    (
      (user-data (unwrap! (map-get? user-exclusion-data { user: tx-sender }) ERR-USER-NOT-FOUND))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (time-since-interaction (- current-time (get last-interaction user-data)))
      (observation-period-seconds (* observation-period-hours u3600))
      (is-ghost (and (>= (get ghost-coefficient user-data) GHOST-DETECTION-THRESHOLD)
                    (>= time-since-interaction observation-period-seconds)))
    )
    ;; Input validation
    (asserts! (and (>= observation-period-seconds MIN-OBSERVATION-PERIOD)
                   (<= observation-period-seconds MAX-OBSERVATION-PERIOD)) ERR-INVALID-PERIOD)
    
    (ok {
      is-ghost: is-ghost,
      ghost-coefficient: (get ghost-coefficient user-data),
      time-since-interaction: time-since-interaction,
      exclusion-events: (get exclusion-events user-data),
      social-health: (get social-health-score user-data)
    })
  )
)

;; Calculate exclusion score based on silence and missed references
(define-private (calculate-exclusion-score (silence-hours uint) (missed-references uint) (total-messages uint))
  (let
    (
      (silence-penalty (* silence-hours SILENCE-PENALTY-MULTIPLIER))
      (reference-penalty (* missed-references BASE-EXCLUSION-SCORE))
      (participation-ratio (if (> total-messages u0) (/ (* missed-references u100) total-messages) u100))
      (participation-penalty (* participation-ratio u2))
      (total-score (+ silence-penalty (+ reference-penalty participation-penalty)))
    )
    (if (> total-score MAX-EXCLUSION-SCORE) MAX-EXCLUSION-SCORE total-score)
  )
)

;; Calculate ghost coefficient based on exclusion patterns
(define-private (calculate-ghost-coefficient (current-score uint) (historical-events uint))
  (let
    (
      (base-coefficient current-score)
      (calculated-multiplier (* historical-events u10))
      (history-multiplier (if (> calculated-multiplier u200) u200 calculated-multiplier))
      (total-coefficient (+ base-coefficient history-multiplier))
    )
    (if (> total-coefficient MAX-EXCLUSION-SCORE) MAX-EXCLUSION-SCORE total-coefficient)
  )
)

;; Calculate social health score (inverse of exclusion)
(define-private (calculate-social-health-score (exclusion-score uint))
  (if (>= exclusion-score u100)
    u0
    (- u100 exclusion-score))
)

;; Get exclusion severity level based on score
(define-private (get-exclusion-severity-level (exclusion-score uint))
  (if (<= exclusion-score u20) 
    u1  ;; Socially Connected
    (if (<= exclusion-score u40) 
      u2  ;; Mild Disconnection
      (if (<= exclusion-score u60) 
        u3  ;; Moderate Exclusion
        (if (<= exclusion-score u80) 
          u4  ;; Significant Isolation
          u5))))  ;; Digital Ghost
)

;; Calculate impact of inside jokes on exclusion
(define-private (calculate-joke-exclusion-impact (frequency uint) (references uint))
  (* (+ frequency references) BASE-EXCLUSION-SCORE)
)

;; Estimate number of users excluded by inside jokes
(define-private (estimate-excluded-users (frequency uint) (references uint))
  (/ (+ frequency references) u5)
)

;; Estimate user's message contribution based on exclusion score
(define-private (estimate-messages-sent (total-messages uint) (exclusion-score uint))
  (let
    (
      (participation-factor (if (> exclusion-score u50) u20 u80))
    )
    (/ (* total-messages participation-factor) u100)
  )
)

;; Generate unique pattern ID for inside jokes
(define-private (generate-pattern-id (group-id uint) (timestamp uint))
  (+ (* group-id u1000000) (mod timestamp u1000000))
)

;; Read-only function: Get user exclusion data
(define-read-only (get-user-exclusion-data (user principal))
  (map-get? user-exclusion-data { user: user })
)

;; Read-only function: Get group dynamics for specific user
(define-read-only (get-group-dynamics (group-id uint) (user principal))
  (map-get? group-dynamics { group-id: group-id, user: user })
)

;; Read-only function: Get inside joke pattern information
(define-read-only (get-inside-joke-pattern (group-id uint) (pattern-id uint))
  (map-get? inside-joke-patterns { group-id: group-id, pattern-id: pattern-id })
)

;; Read-only function: Get exclusion severity level information
(define-read-only (get-exclusion-severity-info (level uint))
  (map-get? exclusion-severity-levels { level: level })
)

;; Read-only function: Get global exclusion statistics
(define-read-only (get-exclusion-stats)
  (ok {
    total-groups-monitored: (var-get total-groups-monitored),
    total-exclusion-events: (var-get total-exclusion-events),
    active-ghost-users: (var-get active-ghost-users)
  })
)

;; Read-only function: Estimate exclusion risk without storing data
(define-read-only (estimate-exclusion-risk (silence-hours uint) (missed-references uint) (total-messages uint))
  (let
    (
      (exclusion-score (calculate-exclusion-score silence-hours missed-references total-messages))
      (ghost-risk (>= exclusion-score GHOST-DETECTION-THRESHOLD))
      (severity-level (get-exclusion-severity-level exclusion-score))
      (social-health (calculate-social-health-score exclusion-score))
    )
    (ok {
      estimated-exclusion-score: exclusion-score,
      ghost-risk: ghost-risk,
      severity-level: severity-level,
      social-health-estimate: social-health,
      ghost-threshold: GHOST-DETECTION-THRESHOLD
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

