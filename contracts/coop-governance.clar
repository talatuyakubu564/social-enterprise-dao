;; Social Enterprise DAO - Cooperative Governance Contract
;; Enables democratic governance, transparent funding, and impact tracking for cooperatives

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-not-authorized (err u100))
(define-constant err-already-member (err u101))
(define-constant err-not-member (err u102))
(define-constant err-invalid-stake (err u103))
(define-constant err-proposal-not-found (err u104))
(define-constant err-voting-ended (err u105))
(define-constant err-voting-active (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-insufficient-funds (err u108))
(define-constant err-proposal-not-passed (err u109))
(define-constant err-proposal-executed (err u110))
(define-constant err-invalid-amount (err u111))
(define-constant err-paused (err u112))
(define-constant err-invalid-proposal-type (err u113))
(define-constant err-quorum-not-met (err u114))

;; Minimum stake required to join (in microstacks)
(define-constant min-stake u1000000)

;; Proposal types
(define-constant proposal-type-funding u1)
(define-constant proposal-type-governance u2)
(define-constant proposal-type-impact u3)

;; Data Variables
(define-data-var treasury-balance uint u0)
(define-data-var total-members uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var impact-record-counter uint u0)
(define-data-var voting-period uint u144) ;; blocks (~1 day)
(define-data-var quorum-percentage uint u30) ;; 30% of members must vote
(define-data-var approval-threshold uint u60) ;; 60% approval needed
(define-data-var contract-paused bool false)

;; Data Maps
(define-map members
  principal
  {
    stake: uint,
    joined-at: uint,
    is-active: bool,
    is-admin: bool,
    total-votes-cast: uint,
    proposals-created: uint
  }
)

(define-map proposals
  uint
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposal-type: uint,
    amount-requested: uint,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint,
    start-block: uint,
    end-block: uint,
    executed: bool,
    passed: bool
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  { vote: bool, weight: uint }
)

(define-map impact-records
  uint
  {
    proposal-id: uint,
    recorder: principal,
    impact-description: (string-ascii 500),
    beneficiaries: uint,
    outcome-value: uint,
    recorded-at: uint
  }
)

(define-map member-contributions
  principal
  { total-contributed: uint, last-contribution: uint }
)

;; Private Functions

(define-private (is-member (account principal))
  (match (map-get? members account)
    member (get is-active member)
    false
  )
)

(define-private (is-admin (account principal))
  (match (map-get? members account)
    member (and (get is-active member) (get is-admin member))
    false
  )
)

(define-private (get-member-stake (account principal))
  (match (map-get? members account)
    member (get stake member)
    u0
  )
)

(define-private (calculate-quorum (total-voters uint))
  (let
    (
      (required-voters (/ (* (var-get total-members) (var-get quorum-percentage)) u100))
    )
    (>= total-voters required-voters)
  )
)

(define-private (calculate-approval (votes-for uint) (votes-against uint))
  (let
    (
      (total-votes (+ votes-for votes-against))
      (approval-rate (if (> total-votes u0)
        (/ (* votes-for u100) total-votes)
        u0
      ))
    )
    (>= approval-rate (var-get approval-threshold))
  )
)

;; Read-Only Functions

(define-read-only (get-member (account principal))
  (map-get? members account)
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-impact-record (record-id uint))
  (map-get? impact-records record-id)
)

(define-read-only (get-treasury-balance)
  (ok (var-get treasury-balance))
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-proposal-count)
  (ok (var-get proposal-counter))
)

(define-read-only (get-voting-period)
  (ok (var-get voting-period))
)

(define-read-only (get-quorum-percentage)
  (ok (var-get quorum-percentage))
)

(define-read-only (get-approval-threshold)
  (ok (var-get approval-threshold))
)

(define-read-only (is-proposal-active (proposal-id uint) (current-block uint))
  (match (map-get? proposals proposal-id)
    proposal
      (ok (and
        (>= current-block (get start-block proposal))
        (<= current-block (get end-block proposal))
        (not (get executed proposal))
      ))
    err-proposal-not-found
  )
)

(define-read-only (is-proposal-passed (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (let
        (
          (quorum-met (calculate-quorum (get total-voters proposal)))
          (approval-met (calculate-approval (get votes-for proposal) (get votes-against proposal)))
        )
        (ok (and quorum-met approval-met))
      )
    err-proposal-not-found
  )
)

(define-read-only (get-member-contribution (account principal))
  (map-get? member-contributions account)
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Public Functions

(define-public (register-member (initial-stake uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (not (is-member caller)) err-already-member)
    (asserts! (>= initial-stake min-stake) err-invalid-stake)
    
    (map-set members caller {
      stake: initial-stake,
      joined-at: stacks-block-height,
      is-active: true,
      is-admin: false,
      total-votes-cast: u0,
      proposals-created: u0
    })
    
    (var-set total-members (+ (var-get total-members) u1))
    (ok true)
  )
)

(define-public (create-proposal
  (title (string-ascii 100))
  (description (string-ascii 500))
  (proposal-type uint)
  (amount-requested uint)
)
  (let
    (
      (caller tx-sender)
      (proposal-id (+ (var-get proposal-counter) u1))
      (member-data (unwrap! (map-get? members caller) err-not-member))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-active member-data) err-not-member)
    (asserts! (<= proposal-type proposal-type-impact) err-invalid-proposal-type)
    
    (map-set proposals proposal-id {
      proposer: caller,
      title: title,
      description: description,
      proposal-type: proposal-type,
      amount-requested: amount-requested,
      votes-for: u0,
      votes-against: u0,
      total-voters: u0,
      start-block: stacks-block-height,
      end-block: (+ stacks-block-height (var-get voting-period)),
      executed: false,
      passed: false
    })
    
    (map-set members caller
      (merge member-data { proposals-created: (+ (get proposals-created member-data) u1) })
    )
    
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (cast-vote (proposal-id uint) (vote-for bool))
  (let
    (
      (caller tx-sender)
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (voter-stake (get stake member-data))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-active member-data) err-not-member)
    (asserts! (>= stacks-block-height (get start-block proposal)) err-voting-active)
    (asserts! (<= stacks-block-height (get end-block proposal)) err-voting-ended)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) err-already-voted)
    
    (map-set votes
      { proposal-id: proposal-id, voter: caller }
      { vote: vote-for, weight: voter-stake }
    )
    
    (map-set proposals proposal-id
      (merge proposal {
        votes-for: (if vote-for (+ (get votes-for proposal) voter-stake) (get votes-for proposal)),
        votes-against: (if vote-for (get votes-against proposal) (+ (get votes-against proposal) voter-stake)),
        total-voters: (+ (get total-voters proposal) u1)
      })
    )
    
    (map-set members caller
      (merge member-data { total-votes-cast: (+ (get total-votes-cast member-data) u1) })
    )
    
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (quorum-met (calculate-quorum (get total-voters proposal)))
      (approval-met (calculate-approval (get votes-for proposal) (get votes-against proposal)))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> stacks-block-height (get end-block proposal)) err-voting-active)
    (asserts! (not (get executed proposal)) err-proposal-executed)
    (asserts! quorum-met err-quorum-not-met)
    (asserts! approval-met err-proposal-not-passed)
    
    (if (is-eq (get proposal-type proposal) proposal-type-funding)
      (begin
        (asserts! (>= (var-get treasury-balance) (get amount-requested proposal)) err-insufficient-funds)
        (var-set treasury-balance (- (var-get treasury-balance) (get amount-requested proposal)))
        true
      )
      true
    )
    
    (map-set proposals proposal-id
      (merge proposal { executed: true, passed: true })
    )
    
    (ok true)
  )
)

(define-public (deposit-funds (amount uint))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (current-contribution (default-to
        { total-contributed: u0, last-contribution: u0 }
        (map-get? member-contributions caller)
      ))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-active member-data) err-not-member)
    (asserts! (> amount u0) err-invalid-amount)
    
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    
    (map-set member-contributions caller {
      total-contributed: (+ (get total-contributed current-contribution) amount),
      last-contribution: stacks-block-height
    })
    
    (ok true)
  )
)

(define-public (record-impact
  (proposal-id uint)
  (impact-description (string-ascii 500))
  (beneficiaries uint)
  (outcome-value uint)
)
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) err-not-member))
      (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (record-id (+ (var-get impact-record-counter) u1))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-active member-data) err-not-member)
    (asserts! (get executed proposal) err-proposal-not-passed)
    (asserts! (get passed proposal) err-proposal-not-passed)
    
    (map-set impact-records record-id {
      proposal-id: proposal-id,
      recorder: caller,
      impact-description: impact-description,
      beneficiaries: beneficiaries,
      outcome-value: outcome-value,
      recorded-at: stacks-block-height
    })
    
    (var-set impact-record-counter record-id)
    (ok record-id)
  )
)

(define-public (update-member-stake (additional-stake uint))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members caller) err-not-member))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get is-active member-data) err-not-member)
    (asserts! (> additional-stake u0) err-invalid-stake)
    
    (map-set members caller
      (merge member-data { stake: (+ (get stake member-data) additional-stake) })
    )
    
    (ok true)
  )
)

(define-public (deactivate-member (member principal))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members member) err-not-member))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (is-admin caller) err-not-authorized)
    
    (map-set members member
      (merge member-data { is-active: false })
    )
    
    (var-set total-members (- (var-get total-members) u1))
    (ok true)
  )
)

(define-public (grant-admin (member principal))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members member) err-not-member))
    )
    (asserts! (or (is-eq caller contract-owner) (is-admin caller)) err-not-authorized)
    
    (map-set members member
      (merge member-data { is-admin: true })
    )
    
    (ok true)
  )
)

(define-public (revoke-admin (member principal))
  (let
    (
      (caller tx-sender)
      (member-data (unwrap! (map-get? members member) err-not-member))
    )
    (asserts! (or (is-eq caller contract-owner) (is-admin caller)) err-not-authorized)
    (asserts! (not (is-eq member contract-owner)) err-not-authorized)
    
    (map-set members member
      (merge member-data { is-admin: false })
    )
    
    (ok true)
  )
)

(define-public (update-voting-period (new-period uint))
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (var-set voting-period new-period)
    (ok true)
  )
)

(define-public (update-quorum-percentage (new-percentage uint))
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (asserts! (<= new-percentage u100) err-invalid-amount)
    (var-set quorum-percentage new-percentage)
    (ok true)
  )
)

(define-public (update-approval-threshold (new-threshold uint))
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (asserts! (<= new-threshold u100) err-invalid-amount)
    (var-set approval-threshold new-threshold)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-admin tx-sender) err-not-authorized)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Initialize contract owner as first admin member
(map-set members contract-owner {
  stake: u10000000,
  joined-at: u0,
  is-active: true,
  is-admin: true,
  total-votes-cast: u0,
  proposals-created: u0
})

(var-set total-members u1)

;; title: coop-governance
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

