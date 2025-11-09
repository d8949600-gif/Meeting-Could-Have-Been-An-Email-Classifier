;; title: multitasking-subterfuge-monitor
;; version: 1.0.0
;; summary: Tracks engagement metrics and identifies multitasking during meetings
;; description: This contract monitors participant behavior during meetings,
;;              calculates engagement scores, and detects distraction patterns.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-params (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-unauthorized (err u204))

;; Engagement scoring weights
(define-constant tab-switch-penalty u2)
(define-constant response-delay-penalty u3)
(define-constant interaction-bonus u5)

;; Baseline engagement score (100 = perfect engagement)
(define-constant max-engagement-score u100)
(define-constant high-engagement-threshold u75)
(define-constant medium-engagement-threshold u50)
(define-constant low-engagement-threshold u25)

;; Data Variables
(define-data-var session-counter uint u0)
(define-data-var total-sessions uint u0)
(define-data-var total-tab-switches uint u0)
(define-data-var total-interactions uint u0)
(define-data-var monitoring-active bool true)

;; Data Maps

;; Engagement session records
(define-map engagement-sessions
  { session-id: uint }
  {
    participant: principal,
    meeting-reference: uint,
    tab-switches: uint,
    response-delays: uint,
    interaction-count: uint,
    engagement-score: uint,
    duration: uint,
    timestamp: uint,
    is-flagged: bool
  }
)

;; Individual behavioral events
(define-map behavioral-events
  { session-id: uint, event-id: uint }
  {
    event-type: (string-ascii 64),
    timestamp: uint,
    severity: uint,
    description: (string-ascii 256)
  }
)

;; Participant engagement history
(define-map participant-history
  { participant: principal }
  {
    total-sessions: uint,
    average-engagement-score: uint,
    total-tab-switches: uint,
    total-interactions: uint,
    high-engagement-count: uint,
    low-engagement-count: uint
  }
)

;; Meeting engagement aggregates
(define-map meeting-engagement
  { meeting-reference: uint }
  {
    total-participants: uint,
    average-engagement: uint,
    high-distraction-count: uint,
    completed: bool
  }
)

;; Engagement level statistics
(define-map engagement-level-stats
  { level: (string-ascii 16) }
  {
    count: uint,
    avg-tab-switches: uint,
    avg-interactions: uint
  }
)

;; Private Functions

;; Calculate engagement score based on behavior metrics
(define-private (calculate-engagement-score (tab-switches uint) (response-delays uint) (interactions uint))
  (let
    (
      (tab-penalty (if (> tab-switches u50) u40 (if (> tab-switches u20) u25 (if (> tab-switches u10) u15 u5))))
      (delay-penalty (if (> response-delays u10) u30 (if (> response-delays u5) u20 u10)))
      (interaction-score (if (> interactions u20) u20 (if (> interactions u10) u15 (if (> interactions u5) u10 u5))))
      (base-score max-engagement-score)
      (penalties (+ tab-penalty delay-penalty))
    )
    (let
      ((score-after-penalty (if (> base-score penalties) (- base-score penalties) u0)))
      (if (> (+ score-after-penalty interaction-score) max-engagement-score)
        max-engagement-score
        (+ score-after-penalty interaction-score)
      )
    )
  )
)

;; Determine engagement level from score
(define-private (get-engagement-level (score uint))
  (if (>= score high-engagement-threshold)
    "high"
    (if (>= score medium-engagement-threshold)
      "medium"
      (if (>= score low-engagement-threshold)
        "low"
        "very-low"
      )
    )
  )
)

;; Check if session should be flagged for high distraction
(define-private (should-flag-session (engagement-score uint) (tab-switches uint))
  (or 
    (< engagement-score low-engagement-threshold)
    (> tab-switches u40)
  )
)

;; Update participant statistics
(define-private (update-participant-stats (participant principal) (engagement-score uint) (tab-switches uint) (interactions uint))
  (let
    (
      (current-stats (default-to
        { total-sessions: u0, average-engagement-score: u0, total-tab-switches: u0, 
          total-interactions: u0, high-engagement-count: u0, low-engagement-count: u0 }
        (map-get? participant-history { participant: participant })
      ))
      (new-session-count (+ (get total-sessions current-stats) u1))
      (new-avg-score (/ (+ (* (get average-engagement-score current-stats) (get total-sessions current-stats)) engagement-score) new-session-count))
      (new-high-count (if (>= engagement-score high-engagement-threshold) 
        (+ (get high-engagement-count current-stats) u1) 
        (get high-engagement-count current-stats)))
      (new-low-count (if (< engagement-score low-engagement-threshold) 
        (+ (get low-engagement-count current-stats) u1) 
        (get low-engagement-count current-stats)))
    )
    (map-set participant-history
      { participant: participant }
      {
        total-sessions: new-session-count,
        average-engagement-score: new-avg-score,
        total-tab-switches: (+ (get total-tab-switches current-stats) tab-switches),
        total-interactions: (+ (get total-interactions current-stats) interactions),
        high-engagement-count: new-high-count,
        low-engagement-count: new-low-count
      }
    )
  )
)

;; Update meeting-level engagement data
(define-private (update-meeting-engagement (meeting-ref uint) (engagement-score uint) (is-flagged bool))
  (let
    (
      (current-data (default-to
        { total-participants: u0, average-engagement: u0, high-distraction-count: u0, completed: false }
        (map-get? meeting-engagement { meeting-reference: meeting-ref })
      ))
      (new-participant-count (+ (get total-participants current-data) u1))
      (new-avg-engagement (/ (+ (* (get average-engagement current-data) (get total-participants current-data)) engagement-score) new-participant-count))
      (new-distraction-count (if is-flagged 
        (+ (get high-distraction-count current-data) u1)
        (get high-distraction-count current-data)))
    )
    (map-set meeting-engagement
      { meeting-reference: meeting-ref }
      {
        total-participants: new-participant-count,
        average-engagement: new-avg-engagement,
        high-distraction-count: new-distraction-count,
        completed: (get completed current-data)
      }
    )
  )
)

;; Public Functions

;; Record engagement session
(define-public (record-engagement (meeting-reference uint) (tab-switches uint) (response-delays uint) (interactions uint) (duration uint))
  (let
    (
      (session-id (+ (var-get session-counter) u1))
      (engagement-score (calculate-engagement-score tab-switches response-delays interactions))
      (is-flagged (should-flag-session engagement-score tab-switches))
    )
    (asserts! (var-get monitoring-active) (err u205))
    (asserts! (> duration u0) err-invalid-params)
    
    (map-set engagement-sessions
      { session-id: session-id }
      {
        participant: tx-sender,
        meeting-reference: meeting-reference,
        tab-switches: tab-switches,
        response-delays: response-delays,
        interaction-count: interactions,
        engagement-score: engagement-score,
        duration: duration,
        timestamp: stacks-block-height,
        is-flagged: is-flagged
      }
    )
    
    (var-set session-counter session-id)
    (var-set total-sessions (+ (var-get total-sessions) u1))
    (var-set total-tab-switches (+ (var-get total-tab-switches) tab-switches))
    (var-set total-interactions (+ (var-get total-interactions) interactions))
    
    (update-participant-stats tx-sender engagement-score tab-switches interactions)
    (update-meeting-engagement meeting-reference engagement-score is-flagged)
    
    (ok { session-id: session-id, engagement-score: engagement-score, is-flagged: is-flagged })
  )
)

;; Log behavioral event
(define-public (log-behavioral-event (session-id uint) (event-id uint) (event-type (string-ascii 64)) (severity uint) (description (string-ascii 256)))
  (let
    (
      (session (unwrap! (map-get? engagement-sessions { session-id: session-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get participant session)) err-unauthorized)
    (asserts! (<= severity u5) err-invalid-params)
    
    (map-set behavioral-events
      { session-id: session-id, event-id: event-id }
      {
        event-type: event-type,
        timestamp: stacks-block-height,
        severity: severity,
        description: description
      }
    )
    (ok true)
  )
)

;; Flag session for review
(define-public (flag-session (session-id uint))
  (let
    (
      (session (unwrap! (map-get? engagement-sessions { session-id: session-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get participant session)) err-unauthorized)
    
    (map-set engagement-sessions
      { session-id: session-id }
      (merge session { is-flagged: true })
    )
    (ok true)
  )
)

;; Complete meeting tracking
(define-public (complete-meeting-tracking (meeting-reference uint))
  (let
    (
      (meeting-data (unwrap! (map-get? meeting-engagement { meeting-reference: meeting-reference }) err-not-found))
    )
    (map-set meeting-engagement
      { meeting-reference: meeting-reference }
      (merge meeting-data { completed: true })
    )
    (ok true)
  )
)

;; Admin function to toggle monitoring
(define-public (toggle-monitoring)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set monitoring-active (not (var-get monitoring-active)))
    (ok (var-get monitoring-active))
  )
)

;; Read-Only Functions

;; Get engagement session details
(define-read-only (get-engagement-session (session-id uint))
  (ok (map-get? engagement-sessions { session-id: session-id }))
)

;; Get behavioral event
(define-read-only (get-behavioral-event (session-id uint) (event-id uint))
  (ok (map-get? behavioral-events { session-id: session-id, event-id: event-id }))
)

;; Get participant history
(define-read-only (get-participant-history (participant principal))
  (ok (map-get? participant-history { participant: participant }))
)

;; Get meeting engagement data
(define-read-only (get-meeting-engagement (meeting-reference uint))
  (ok (map-get? meeting-engagement { meeting-reference: meeting-reference }))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-sessions: (var-get total-sessions),
    total-tab-switches: (var-get total-tab-switches),
    total-interactions: (var-get total-interactions),
    monitoring-active: (var-get monitoring-active),
    avg-tab-switches-per-session: (if (> (var-get total-sessions) u0)
      (/ (var-get total-tab-switches) (var-get total-sessions))
      u0
    ),
    avg-interactions-per-session: (if (> (var-get total-sessions) u0)
      (/ (var-get total-interactions) (var-get total-sessions))
      u0
    )
  })
)

;; Calculate predicted engagement score
(define-read-only (predict-engagement (tab-switches uint) (response-delays uint) (interactions uint))
  (ok (calculate-engagement-score tab-switches response-delays interactions))
)

;; Get engagement level for a score
(define-read-only (get-engagement-level-string (score uint))
  (ok (get-engagement-level score))
)

;; Check if metrics would trigger a flag
(define-read-only (would-flag (tab-switches uint) (response-delays uint) (interactions uint))
  (let
    ((score (calculate-engagement-score tab-switches response-delays interactions)))
    (ok (should-flag-session score tab-switches))
  )
)

;; Get participant engagement summary
(define-read-only (get-participant-summary (participant principal))
  (let
    (
      (history (unwrap! (map-get? participant-history { participant: participant }) err-not-found))
    )
    (ok {
      total-sessions: (get total-sessions history),
      average-engagement-score: (get average-engagement-score history),
      engagement-rate: (if (> (get total-sessions history) u0)
        (/ (* (get high-engagement-count history) u100) (get total-sessions history))
        u0
      ),
      distraction-rate: (if (> (get total-sessions history) u0)
        (/ (* (get low-engagement-count history) u100) (get total-sessions history))
        u0
      )
    })
  )
)

;; Get meeting distraction percentage
(define-read-only (get-meeting-distraction-rate (meeting-reference uint))
  (let
    (
      (meeting-data (unwrap! (map-get? meeting-engagement { meeting-reference: meeting-reference }) err-not-found))
    )
    (ok (if (> (get total-participants meeting-data) u0)
      (/ (* (get high-distraction-count meeting-data) u100) (get total-participants meeting-data))
      u0
    ))
  )
)

