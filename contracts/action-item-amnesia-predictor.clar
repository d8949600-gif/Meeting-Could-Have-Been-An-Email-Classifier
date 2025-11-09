;; title: action-item-amnesia-predictor
;; version: 1.0.0
;; summary: Calculates the probability that meeting action items will be forgotten
;; description: This contract tracks meetings, action items, and calculates amnesia probability
;;              based on meeting characteristics and historical completion rates.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-params (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))

;; Base amnesia probability (20%)
(define-constant base-amnesia-rate u20)

;; Weight factors for amnesia calculation
(define-constant duration-weight u3)
(define-constant participant-weight u2)
(define-constant action-item-weight u4)

;; Data Variables
(define-data-var meeting-counter uint u0)
(define-data-var total-meetings uint u0)
(define-data-var total-action-items uint u0)
(define-data-var completed-action-items uint u0)
(define-data-var system-active bool true)

;; Data Maps

;; Meeting records storage
(define-map meetings
  { meeting-id: uint }
  {
    organizer: principal,
    duration: uint,
    participant-count: uint,
    action-items-count: uint,
    amnesia-score: uint,
    completed-items: uint,
    timestamp: uint,
    is-evaluated: bool
  }
)

;; Individual action items
(define-map action-items
  { meeting-id: uint, item-id: uint }
  {
    description: (string-ascii 256),
    assignee: principal,
    is-completed: bool,
    days-to-complete: uint,
    priority: uint
  }
)

;; User statistics
(define-map user-stats
  { user: principal }
  {
    meetings-organized: uint,
    total-action-items: uint,
    completed-action-items: uint,
    average-amnesia-score: uint
  }
)

;; Historical completion rates by meeting type
(define-map meeting-type-stats
  { duration-range: uint, participant-range: uint }
  {
    total-count: uint,
    avg-completion-rate: uint,
    avg-amnesia-score: uint
  }
)

;; Private Functions

;; Calculate amnesia probability based on meeting characteristics
(define-private (calculate-amnesia-probability (duration uint) (participants uint) (action-item-count uint))
  (let
    (
      (duration-factor (if (> duration u60) u15 (if (> duration u30) u10 u5)))
      (participant-factor (if (> participants u10) u15 (if (> participants u5) u10 u5)))
      (action-factor (if (> action-item-count u5) u20 (if (> action-item-count u2) u10 u5)))
      (total-factor (+ duration-factor (+ participant-factor action-factor)))
    )
    (+ base-amnesia-rate total-factor)
  )
)

;; Get duration range for statistics bucketing
(define-private (get-duration-range (duration uint))
  (if (<= duration u30)
    u0
    (if (<= duration u60)
      u1
      u2
    )
  )
)

;; Get participant range for statistics bucketing
(define-private (get-participant-range (participants uint))
  (if (<= participants u5)
    u0
    (if (<= participants u10)
      u1
      u2
    )
  )
)

;; Update meeting type statistics
(define-private (update-meeting-stats (duration uint) (participants uint) (amnesia-score uint))
  (let
    (
      (dur-range (get-duration-range duration))
      (part-range (get-participant-range participants))
      (current-stats (default-to 
        { total-count: u0, avg-completion-rate: u0, avg-amnesia-score: u0 }
        (map-get? meeting-type-stats { duration-range: dur-range, participant-range: part-range })
      ))
      (new-count (+ (get total-count current-stats) u1))
      (new-avg-score (/ (+ (* (get avg-amnesia-score current-stats) (get total-count current-stats)) amnesia-score) new-count))
    )
    (map-set meeting-type-stats
      { duration-range: dur-range, participant-range: part-range }
      {
        total-count: new-count,
        avg-completion-rate: (get avg-completion-rate current-stats),
        avg-amnesia-score: new-avg-score
      }
    )
  )
)

;; Public Functions

;; Record a new meeting
(define-public (record-meeting (duration uint) (participant-count uint) (action-items-count uint))
  (let
    (
      (meeting-id (+ (var-get meeting-counter) u1))
      (amnesia-score (calculate-amnesia-probability duration participant-count action-items-count))
    )
    (asserts! (var-get system-active) (err u105))
    (asserts! (> duration u0) err-invalid-params)
    (asserts! (> participant-count u0) err-invalid-params)
    
    (map-set meetings
      { meeting-id: meeting-id }
      {
        organizer: tx-sender,
        duration: duration,
        participant-count: participant-count,
        action-items-count: action-items-count,
        amnesia-score: amnesia-score,
        completed-items: u0,
        timestamp: stacks-block-height,
        is-evaluated: false
      }
    )
    
    (var-set meeting-counter meeting-id)
    (var-set total-meetings (+ (var-get total-meetings) u1))
    (var-set total-action-items (+ (var-get total-action-items) action-items-count))
    
    (update-meeting-stats duration participant-count amnesia-score)
    (update-user-stats tx-sender action-items-count)
    
    (ok meeting-id)
  )
)

;; Add action item to a meeting
(define-public (add-action-item (meeting-id uint) (item-id uint) (description (string-ascii 256)) (assignee principal) (priority uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer meeting)) err-unauthorized)
    (asserts! (<= priority u5) err-invalid-params)
    
    (map-set action-items
      { meeting-id: meeting-id, item-id: item-id }
      {
        description: description,
        assignee: assignee,
        is-completed: false,
        days-to-complete: u0,
        priority: priority
      }
    )
    (ok true)
  )
)

;; Mark action item as completed
(define-public (complete-action-item (meeting-id uint) (item-id uint) (days-taken uint))
  (let
    (
      (action-item (unwrap! (map-get? action-items { meeting-id: meeting-id, item-id: item-id }) err-not-found))
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get assignee action-item)) err-unauthorized)
    (asserts! (not (get is-completed action-item)) (err u106))
    
    (map-set action-items
      { meeting-id: meeting-id, item-id: item-id }
      (merge action-item { is-completed: true, days-to-complete: days-taken })
    )
    
    (map-set meetings
      { meeting-id: meeting-id }
      (merge meeting { completed-items: (+ (get completed-items meeting) u1) })
    )
    
    (var-set completed-action-items (+ (var-get completed-action-items) u1))
    (ok true)
  )
)

;; Evaluate meeting outcome
(define-public (evaluate-meeting (meeting-id uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get organizer meeting)) err-unauthorized)
    (asserts! (not (get is-evaluated meeting)) (err u107))
    
    (map-set meetings
      { meeting-id: meeting-id }
      (merge meeting { is-evaluated: true })
    )
    (ok true)
  )
)

;; Update user statistics
(define-private (update-user-stats (user principal) (item-count uint))
  (let
    (
      (current-stats (default-to
        { meetings-organized: u0, total-action-items: u0, completed-action-items: u0, average-amnesia-score: u0 }
        (map-get? user-stats { user: user })
      ))
    )
    (map-set user-stats
      { user: user }
      {
        meetings-organized: (+ (get meetings-organized current-stats) u1),
        total-action-items: (+ (get total-action-items current-stats) item-count),
        completed-action-items: (get completed-action-items current-stats),
        average-amnesia-score: (get average-amnesia-score current-stats)
      }
    )
  )
)

;; Admin function to toggle system
(define-public (toggle-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set system-active (not (var-get system-active)))
    (ok (var-get system-active))
  )
)

;; Read-Only Functions

;; Get meeting details
(define-read-only (get-meeting (meeting-id uint))
  (ok (map-get? meetings { meeting-id: meeting-id }))
)

;; Get action item details
(define-read-only (get-action-item (meeting-id uint) (item-id uint))
  (ok (map-get? action-items { meeting-id: meeting-id, item-id: item-id }))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats { user: user }))
)

;; Get meeting type statistics
(define-read-only (get-meeting-type-stats (duration-range uint) (participant-range uint))
  (ok (map-get? meeting-type-stats { duration-range: duration-range, participant-range: participant-range }))
)

;; Get system statistics
(define-read-only (get-system-stats)
  (ok {
    total-meetings: (var-get total-meetings),
    total-action-items: (var-get total-action-items),
    completed-action-items: (var-get completed-action-items),
    system-active: (var-get system-active),
    completion-rate: (if (> (var-get total-action-items) u0)
      (/ (* (var-get completed-action-items) u100) (var-get total-action-items))
      u0
    )
  })
)

;; Calculate predicted amnesia for hypothetical meeting
(define-read-only (predict-amnesia (duration uint) (participants uint) (action-item-count uint))
  (ok (calculate-amnesia-probability duration participants action-item-count))
)

;; Get meeting completion rate
(define-read-only (get-meeting-completion-rate (meeting-id uint))
  (let
    (
      (meeting (unwrap! (map-get? meetings { meeting-id: meeting-id }) err-not-found))
      (total-items (get action-items-count meeting))
      (completed (get completed-items meeting))
    )
    (ok (if (> total-items u0)
      (/ (* completed u100) total-items)
      u0
    ))
  )
)

