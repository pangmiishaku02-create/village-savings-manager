;; Village Savings Group Manager Smart Contract
;; Manages community savings groups with contributions, loans, meetings, and payouts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-insufficient-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-loan-exists (err u105))
(define-constant err-no-loan (err u106))
(define-constant err-member-inactive (err u107))
(define-constant err-invalid-meeting (err u108))
(define-constant err-already-attended (err u109))
(define-constant err-cycle-not-complete (err u110))
(define-constant err-invalid-parameters (err u111))
(define-constant err-group-paused (err u112))

;; Minimum amounts and limits
(define-constant min-contribution u1000000) ;; 1 STX in microSTX
(define-constant min-members-for-loan u3)
(define-constant max-loan-multiplier u5)
(define-constant interest-rate u10) ;; 10% interest

;; Data Variables
(define-data-var group-name (string-ascii 50) "Village Savings Group")
(define-data-var member-count uint u0)
(define-data-var total-pool uint u0)
(define-data-var meeting-count uint u0)
(define-data-var current-cycle uint u1)
(define-data-var cycle-minimum-contribution uint u5000000) ;; 5 STX minimum per cycle
(define-data-var group-paused bool false)
(define-data-var total-loans-issued uint u0)
(define-data-var total-loans-repaid uint u0)

;; Data Maps

;; Member information
(define-map members
  principal
  {
    active: bool,
    total-contributed: uint,
    current-cycle-contribution: uint,
    loan-balance: uint,
    join-block: uint,
    last-contribution-block: uint,
    meeting-attendance: uint,
    total-payouts-received: uint
  }
)

;; Meeting records
(define-map meetings
  uint ;; meeting-id
  {
    meeting-date: uint,
    attendee-count: uint,
    total-collected: uint,
    notes: (string-ascii 256),
    organizer: principal
  }
)

;; Meeting attendance tracking
(define-map meeting-attendance
  { meeting-id: uint, member: principal }
  { attended: bool, contribution-amount: uint }
)

;; Loan records
(define-map loans
  principal
  {
    principal-amount: uint,
    interest-amount: uint,
    total-owed: uint,
    amount-repaid: uint,
    issue-block: uint,
    due-block: uint,
    status: (string-ascii 20)
  }
)

;; Contribution history
(define-map contribution-history
  { member: principal, cycle: uint }
  { amount: uint, timestamp: uint, contribution-number: uint }
)

;; Payout records
(define-map payout-records
  { member: principal, cycle: uint }
  { amount: uint, payout-block: uint, percentage: uint }
)

;; Cycle summary
(define-map cycle-summary
  uint ;; cycle-id
  {
    total-contributions: uint,
    total-members: uint,
    start-block: uint,
    end-block: uint,
    completed: bool
  }
)

;; Read-only functions

(define-read-only (get-group-info)
  {
    name: (var-get group-name),
    members: (var-get member-count),
    pool: (var-get total-pool),
    cycle: (var-get current-cycle),
    paused: (var-get group-paused),
    meetings: (var-get meeting-count),
    loans-issued: (var-get total-loans-issued),
    loans-repaid: (var-get total-loans-repaid)
  }
)

(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

(define-read-only (is-member (account principal))
  (is-some (map-get? members account))
)

(define-read-only (is-active-member (account principal))
  (match (map-get? members account)
    member-data (get active member-data)
    false
  )
)

(define-read-only (get-member-balance (member principal))
  (match (map-get? members member)
    member-data (ok (get total-contributed member-data))
    err-not-member
  )
)

(define-read-only (get-loan-info (borrower principal))
  (map-get? loans borrower)
)

(define-read-only (get-meeting-info (meeting-id uint))
  (map-get? meetings meeting-id)
)

(define-read-only (get-meeting-attendance-status (meeting-id uint) (member principal))
  (map-get? meeting-attendance { meeting-id: meeting-id, member: member })
)

(define-read-only (get-contribution-record (member principal) (cycle uint))
  (map-get? contribution-history { member: member, cycle: cycle })
)

(define-read-only (get-payout-record (member principal) (cycle uint))
  (map-get? payout-records { member: member, cycle: cycle })
)

(define-read-only (get-cycle-info (cycle uint))
  (map-get? cycle-summary cycle)
)

(define-read-only (calculate-member-share (member principal))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-member))
      (member-contribution (get current-cycle-contribution member-data))
      (pool (var-get total-pool))
    )
    (if (> pool u0)
      (ok (/ (* member-contribution u10000) pool))
      (ok u0)
    )
  )
)

;; Public functions

(define-public (register-member)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (not (var-get group-paused)) err-group-paused)
    (asserts! (is-none (map-get? members caller)) err-already-member)
    
    (map-set members caller {
      active: true,
      total-contributed: u0,
      current-cycle-contribution: u0,
      loan-balance: u0,
      join-block: stacks-block-height,
      last-contribution-block: u0,
      meeting-attendance: u0,
      total-payouts-received: u0
    })
    
    (var-set member-count (+ (var-get member-count) u1))
    (ok true)
  )
)

(define-public (make-contribution (amount uint))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (cycle (var-get current-cycle))
    )
    (asserts! (not (var-get group-paused)) err-group-paused)
    (asserts! (get active member-data) err-member-inactive)
    (asserts! (>= amount min-contribution) err-insufficient-amount)
    
    ;; Update member data
    (map-set members caller
      (merge member-data {
        total-contributed: (+ (get total-contributed member-data) amount),
        current-cycle-contribution: (+ (get current-cycle-contribution member-data) amount),
        last-contribution-block: stacks-block-height
      })
    )
    
    ;; Record contribution history
    (map-set contribution-history
      { member: caller, cycle: cycle }
      {
        amount: amount,
        timestamp: stacks-block-height,
        contribution-number: (+ (get current-cycle-contribution member-data) u1)
      }
    )
    
    ;; Update total pool
    (var-set total-pool (+ (var-get total-pool) amount))
    
    (ok true)
  )
)

(define-public (schedule-meeting (notes (string-ascii 256)))
  (let
    (
      (meeting-id (+ (var-get meeting-count) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get group-paused)) err-group-paused)
    
    (map-set meetings meeting-id {
      meeting-date: stacks-block-height,
      attendee-count: u0,
      total-collected: u0,
      notes: notes,
      organizer: tx-sender
    })
    
    (var-set meeting-count meeting-id)
    (ok meeting-id)
  )
)

(define-public (record-attendance (meeting-id uint) (contribution-amount uint))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (meeting-data (unwrap! (map-get? meetings meeting-id) err-invalid-meeting))
    )
    (asserts! (not (var-get group-paused)) err-group-paused)
    (asserts! (get active member-data) err-member-inactive)
    (asserts! (is-none (map-get? meeting-attendance { meeting-id: meeting-id, member: caller })) err-already-attended)
    
    ;; Record attendance
    (map-set meeting-attendance
      { meeting-id: meeting-id, member: caller }
      { attended: true, contribution-amount: contribution-amount }
    )
    
    ;; Update meeting data
    (map-set meetings meeting-id
      (merge meeting-data {
        attendee-count: (+ (get attendee-count meeting-data) u1),
        total-collected: (+ (get total-collected meeting-data) contribution-amount)
      })
    )
    
    ;; Update member attendance count
    (map-set members caller
      (merge member-data {
        meeting-attendance: (+ (get meeting-attendance member-data) u1)
      })
    )
    
    (ok true)
  )
)

(define-public (request-loan (amount uint))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (member-contribution (get total-contributed member-data))
      (max-loan (* member-contribution max-loan-multiplier))
      (interest (/ (* amount interest-rate) u100))
      (total-owed (+ amount interest))
    )
    (asserts! (not (var-get group-paused)) err-group-paused)
    (asserts! (get active member-data) err-member-inactive)
    (asserts! (is-none (map-get? loans caller)) err-loan-exists)
    (asserts! (>= (var-get member-count) min-members-for-loan) err-invalid-parameters)
    (asserts! (<= amount max-loan) err-insufficient-amount)
    (asserts! (<= amount (var-get total-pool)) err-insufficient-balance)
    
    ;; Create loan record
    (map-set loans caller {
      principal-amount: amount,
      interest-amount: interest,
      total-owed: total-owed,
      amount-repaid: u0,
      issue-block: stacks-block-height,
      due-block: (+ stacks-block-height u1440), ;; ~10 days (assuming 10 min blocks)
      status: "active"
    })
    
    ;; Update member loan balance
    (map-set members caller
      (merge member-data {
        loan-balance: total-owed
      })
    )
    
    ;; Update pool and loan counters
    (var-set total-pool (- (var-get total-pool) amount))
    (var-set total-loans-issued (+ (var-get total-loans-issued) u1))
    
    (ok true)
  )
)

(define-public (repay-loan (amount uint))
  (let
    (
      (caller tx-sender)
      (loan-data (unwrap! (map-get? loans caller) err-no-loan))
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (remaining-balance (- (get total-owed loan-data) (get amount-repaid loan-data)))
      (new-repaid (+ (get amount-repaid loan-data) amount))
    )
    (asserts! (not (var-get group-paused)) err-group-paused)
    (asserts! (<= amount remaining-balance) err-invalid-parameters)
    
    ;; Update loan record
    (if (>= new-repaid (get total-owed loan-data))
      (begin
        (map-set loans caller
          (merge loan-data {
            amount-repaid: (get total-owed loan-data),
            status: "repaid"
          })
        )
        (var-set total-loans-repaid (+ (var-get total-loans-repaid) u1))
      )
      (map-set loans caller
        (merge loan-data {
          amount-repaid: new-repaid
        })
      )
    )
    
    ;; Update member loan balance
    (map-set members caller
      (merge member-data {
        loan-balance: (if (>= new-repaid (get total-owed loan-data)) u0 (- (get total-owed loan-data) new-repaid))
      })
    )
    
    ;; Add to pool
    (var-set total-pool (+ (var-get total-pool) amount))
    
    (ok true)
  )
)

(define-public (process-payout (member principal) (amount uint))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-member))
      (cycle (var-get current-cycle))
      (share (unwrap! (calculate-member-share member) err-invalid-parameters))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get group-paused)) err-group-paused)
    (asserts! (get active member-data) err-member-inactive)
    (asserts! (<= amount (var-get total-pool)) err-insufficient-balance)
    
    ;; Record payout
    (map-set payout-records
      { member: member, cycle: cycle }
      {
        amount: amount,
        payout-block: stacks-block-height,
        percentage: share
      }
    )
    
    ;; Update member data
    (map-set members member
      (merge member-data {
        total-payouts-received: (+ (get total-payouts-received member-data) amount)
      })
    )
    
    ;; Update pool
    (var-set total-pool (- (var-get total-pool) amount))
    
    (ok true)
  )
)

(define-public (complete-cycle)
  (let
    (
      (cycle (var-get current-cycle))
      (pool (var-get total-pool))
      (total-members (var-get member-count))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get group-paused)) err-group-paused)
    
    ;; Record cycle summary
    (map-set cycle-summary cycle {
      total-contributions: pool,
      total-members: total-members,
      start-block: u0, ;; Could track from first contribution
      end-block: stacks-block-height,
      completed: true
    })
    
    ;; Start new cycle
    (var-set current-cycle (+ cycle u1))
    
    (ok true)
  )
)

(define-public (deactivate-member (member principal))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-member))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set members member
      (merge member-data { active: false })
    )
    
    (ok true)
  )
)

(define-public (reactivate-member (member principal))
  (let
    (
      (member-data (unwrap! (map-get? members member) err-not-member))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set members member
      (merge member-data { active: true })
    )
    
    (ok true)
  )
)

(define-public (update-group-name (new-name (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set group-name new-name)
    (ok true)
  )
)

(define-public (update-cycle-minimum (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= new-minimum min-contribution) err-invalid-parameters)
    (var-set cycle-minimum-contribution new-minimum)
    (ok true)
  )
)

(define-public (pause-group)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set group-paused true)
    (ok true)
  )
)

(define-public (resume-group)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set group-paused false)
    (ok true)
  )
)

;; title: savings-group
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

