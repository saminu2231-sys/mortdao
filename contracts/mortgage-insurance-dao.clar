;; MortDAO - Blockchain Mortgage Insurance DAO
;; Collective lender protection through decentralized mortgage insurance

;; Constants
(define-constant err-owner-only (err u100))
(define-constant err-not-member (err u101))
(define-constant err-already-member (err u102))
(define-constant err-insufficient-stake (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-claim-not-found (err u106))
(define-constant err-claim-already-voted (err u107))
(define-constant err-claim-already-processed (err u108))
(define-constant err-voting-ended (err u109))
(define-constant err-voting-active (err u110))
(define-constant err-proposal-not-found (err u111))
(define-constant err-already-voted (err u112))
(define-constant err-proposal-executed (err u113))
(define-constant err-quorum-not-met (err u114))
(define-constant err-contract-paused (err u115))
(define-constant err-unauthorized (err u116))

;; Minimum stake required to join DAO (in microSTX)
(define-constant minimum-stake u1000000)

;; Premium rate (basis points, 100 = 1%)
(define-constant base-premium-rate u100)

;; Maximum coverage per claim (in microSTX)
(define-constant max-claim-amount u100000000)

;; Voting duration (in blocks)
(define-constant voting-period u144)

;; Quorum requirement (percentage of total voting power)
(define-constant quorum-threshold u51)

;; Data Variables
(define-data-var total-pool-balance uint u0)
(define-data-var total-members uint u0)
(define-data-var total-voting-power uint u0)
(define-data-var claim-counter uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var contract-paused bool false)
(define-data-var reserve-ratio uint u20)
(define-data-var current-premium-rate uint base-premium-rate)
(define-data-var owner (optional principal) none)

;; Member Information
(define-map members
  principal
  {
    stake-amount: uint,
    voting-power: uint,
    total-premiums-paid: uint,
    total-claims-filed: uint,
    total-claims-received: uint,
    joined-at: uint,
    active: bool
  }
)

;; Member Premium Tracking
(define-map premium-payments
  { member: principal, payment-id: uint }
  {
    amount: uint,
    timestamp: uint,
    coverage-period: uint
  }
)

;; Insurance Claims
(define-map claims
  uint
  {
    claimant: principal,
    amount: uint,
    mortgage-id: (string-ascii 64),
    description: (string-utf8 256),
    submitted-at: uint,
    voting-ends: uint,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint,
    status: (string-ascii 20),
    processed: bool
  }
)

;; Claim Votes
(define-map claim-votes
  { claim-id: uint, voter: principal }
  {
    vote: bool,
    voting-power: uint,
    timestamp: uint
  }
)

;; Governance Proposals
(define-map proposals
  uint
  {
    proposer: principal,
    proposal-type: (string-ascii 32),
    description: (string-utf8 256),
    new-value: uint,
    submitted-at: uint,
    voting-ends: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool
  }
)

;; Proposal Votes
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool,
    voting-power: uint
  }
)

;; Read-Only Functions

(define-read-only (get-pool-balance)
  (ok (var-get total-pool-balance))
)

(define-read-only (get-total-members)
  (ok (var-get total-members))
)

(define-read-only (get-member-info (member principal))
  (ok (map-get? members member))
)

(define-read-only (is-member (address principal))
  (match (map-get? members address)
    member-data (ok (get active member-data))
    (ok false)
  )
)

(define-read-only (get-claim-info (claim-id uint))
  (ok (map-get? claims claim-id))
)

(define-read-only (get-claim-vote (claim-id uint) (voter principal))
  (ok (map-get? claim-votes { claim-id: claim-id, voter: voter }))
)

(define-read-only (get-proposal-info (proposal-id uint))
  (ok (map-get? proposals proposal-id))
)

(define-read-only (get-voting-power (member principal))
  (match (map-get? members member)
    member-data (ok (get voting-power member-data))
    (ok u0)
  )
)

(define-read-only (get-current-premium-rate)
  (ok (var-get current-premium-rate))
)

(define-read-only (calculate-required-premium (coverage-amount uint))
  (let
    (
      (rate (var-get current-premium-rate))
      (premium (/ (* coverage-amount rate) u10000))
    )
    (ok premium)
  )
)

(define-read-only (get-reserve-requirement)
  (let
    (
      (pool (var-get total-pool-balance))
      (ratio (var-get reserve-ratio))
      (reserve (/ (* pool ratio) u100))
    )
    (ok reserve)
  )
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Public Functions

;; Join DAO as a member
(define-public (join-dao (stake uint))
  (let
    (
      (member-exists (is-some (map-get? members tx-sender)))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (not member-exists) err-already-member)
    (asserts! (>= stake minimum-stake) err-insufficient-stake)
    
    (try! (stx-transfer? stake tx-sender (as-contract tx-sender)))
    
    (map-set members tx-sender {
      stake-amount: stake,
      voting-power: stake,
      total-premiums-paid: u0,
      total-claims-filed: u0,
      total-claims-received: u0,
      joined-at: stacks-block-height,
      active: true
    })
    
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-voting-power (+ (var-get total-voting-power) stake))
    (var-set total-pool-balance (+ (var-get total-pool-balance) stake))
    
    (ok true)
  )
)

;; Pay insurance premium
(define-public (pay-premium (amount uint) (coverage-period uint))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-member))
      (payment-id (get total-premiums-paid member-data))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get active member-data) err-not-member)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set premium-payments
      { member: tx-sender, payment-id: payment-id }
      {
        amount: amount,
        timestamp: stacks-block-height,
        coverage-period: coverage-period
      }
    )
    
    (map-set members tx-sender (merge member-data {
      total-premiums-paid: (+ (get total-premiums-paid member-data) amount)
    }))
    
    (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
    
    (ok true)
  )
)

;; File an insurance claim
(define-public (file-claim (amount uint) (mortgage-id (string-ascii 64)) (description (string-utf8 256)))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-member))
      (claim-id (+ (var-get claim-counter) u1))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get active member-data) err-not-member)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount max-claim-amount) err-invalid-amount)
    
    (map-set claims claim-id {
      claimant: tx-sender,
      amount: amount,
      mortgage-id: mortgage-id,
      description: description,
      submitted-at: stacks-block-height,
      voting-ends: (+ stacks-block-height voting-period),
      votes-for: u0,
      votes-against: u0,
      total-voters: u0,
      status: "pending",
      processed: false
    })
    
    (map-set members tx-sender (merge member-data {
      total-claims-filed: (+ (get total-claims-filed member-data) u1)
    }))
    
    (var-set claim-counter claim-id)
    
    (ok claim-id)
  )
)

;; Vote on a claim
(define-public (vote-on-claim (claim-id uint) (vote bool))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-member))
      (claim-data (unwrap! (map-get? claims claim-id) err-claim-not-found))
      (voter-power (get voting-power member-data))
      (already-voted (is-some (map-get? claim-votes { claim-id: claim-id, voter: tx-sender })))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get active member-data) err-not-member)
    (asserts! (not already-voted) err-claim-already-voted)
    (asserts! (not (get processed claim-data)) err-claim-already-processed)
    (asserts! (<= stacks-block-height (get voting-ends claim-data)) err-voting-ended)
    
    (map-set claim-votes
      { claim-id: claim-id, voter: tx-sender }
      {
        vote: vote,
        voting-power: voter-power,
        timestamp: stacks-block-height
      }
    )
    
    (map-set claims claim-id (merge claim-data {
      votes-for: (if vote (+ (get votes-for claim-data) voter-power) (get votes-for claim-data)),
      votes-against: (if vote (get votes-against claim-data) (+ (get votes-against claim-data) voter-power)),
      total-voters: (+ (get total-voters claim-data) u1)
    }))
    
    (ok true)
  )
)

;; Process claim after voting period
(define-public (process-claim (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? claims claim-id) err-claim-not-found))
      (total-votes (+ (get votes-for claim-data) (get votes-against claim-data)))
      (quorum-met (>= (* total-votes u100) (* (var-get total-voting-power) quorum-threshold)))
      (approved (> (get votes-for claim-data) (get votes-against claim-data)))
      (claimant (get claimant claim-data))
      (amount (get amount claim-data))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> stacks-block-height (get voting-ends claim-data)) err-voting-active)
    (asserts! (not (get processed claim-data)) err-claim-already-processed)
    (asserts! quorum-met err-quorum-not-met)
    
    (if (and approved (<= amount (var-get total-pool-balance)))
      (begin
        (try! (as-contract (stx-transfer? amount tx-sender claimant)))
        (var-set total-pool-balance (- (var-get total-pool-balance) amount))
        
        (let
          (
            (member-data (unwrap! (map-get? members claimant) err-not-member))
          )
          (map-set members claimant (merge member-data {
            total-claims-received: (+ (get total-claims-received member-data) amount)
          }))
        )
        
        (map-set claims claim-id (merge claim-data {
          status: "approved",
          processed: true
        }))
        (ok true)
      )
      (begin
        (map-set claims claim-id (merge claim-data {
          status: "rejected",
          processed: true
        }))
        (ok false)
      )
    )
  )
)

;; Create governance proposal
(define-public (create-proposal (proposal-type (string-ascii 32)) (description (string-utf8 256)) (new-value uint))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-member))
      (proposal-id (+ (var-get proposal-counter) u1))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get active member-data) err-not-member)
    
    (map-set proposals proposal-id {
      proposer: tx-sender,
      proposal-type: proposal-type,
      description: description,
      new-value: new-value,
      submitted-at: stacks-block-height,
      voting-ends: (+ stacks-block-height voting-period),
      votes-for: u0,
      votes-against: u0,
      executed: false
    })
    
    (var-set proposal-counter proposal-id)
    
    (ok proposal-id)
  )
)

;; Vote on governance proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-member))
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (voter-power (get voting-power member-data))
      (already-voted (is-some (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender })))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get active member-data) err-not-member)
    (asserts! (not already-voted) err-already-voted)
    (asserts! (not (get executed proposal-data)) err-proposal-executed)
    (asserts! (<= stacks-block-height (get voting-ends proposal-data)) err-voting-ended)
    
    (map-set proposal-votes
      { proposal-id: proposal-id, voter: tx-sender }
      {
        vote: vote,
        voting-power: voter-power
      }
    )
    
    (map-set proposals proposal-id (merge proposal-data {
      votes-for: (if vote (+ (get votes-for proposal-data) voter-power) (get votes-for proposal-data)),
      votes-against: (if vote (get votes-against proposal-data) (+ (get votes-against proposal-data) voter-power))
    }))
    
    (ok true)
  )
)

;; Execute approved proposal
(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal-data (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
      (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
      (quorum-met (>= (* total-votes u100) (* (var-get total-voting-power) quorum-threshold)))
      (approved (> (get votes-for proposal-data) (get votes-against proposal-data)))
    )
    (asserts! (> stacks-block-height (get voting-ends proposal-data)) err-voting-active)
    (asserts! (not (get executed proposal-data)) err-proposal-executed)
    (asserts! quorum-met err-quorum-not-met)
    (asserts! approved err-unauthorized)
    
    (if (is-eq (get proposal-type proposal-data) "premium-rate")
      (var-set current-premium-rate (get new-value proposal-data))
      (if (is-eq (get proposal-type proposal-data) "reserve-ratio")
        (var-set reserve-ratio (get new-value proposal-data))
        true
      )
    )
    
    (map-set proposals proposal-id (merge proposal-data {
      executed: true
    }))
    
    (ok true)
  )
)

;; Increase member stake
(define-public (increase-stake (additional-stake uint))
  (let
    (
      (member-data (unwrap! (map-get? members tx-sender) err-not-member))
      (current-stake (get stake-amount member-data))
      (new-stake (+ current-stake additional-stake))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get active member-data) err-not-member)
    (asserts! (> additional-stake u0) err-invalid-amount)
    
    (try! (stx-transfer? additional-stake tx-sender (as-contract tx-sender)))
    
    (map-set members tx-sender (merge member-data {
      stake-amount: new-stake,
      voting-power: new-stake
    }))
    
    (var-set total-voting-power (+ (var-get total-voting-power) additional-stake))
    (var-set total-pool-balance (+ (var-get total-pool-balance) additional-stake))
    
    (ok true)
  )
)

;; One-time initialization to set owner
(define-public (init)
  (let
    (
      (maybe-owner (var-get owner))
    )
    (if (is-none maybe-owner)
      (begin
        (var-set owner (some tx-sender))
        (ok true)
      )
      err-already-member
    )
  )
)

(define-read-only (get-owner)
  (ok (var-get owner))
)

(define-private (ensure-owner (who principal))
  (match (var-get owner)
    owner-principal (is-eq owner-principal who)
    false
  )
)

;; Emergency pause (owner only)
(define-public (pause-contract)
  (begin
    (asserts! (ensure-owner tx-sender) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Unpause contract (owner only)
(define-public (unpause-contract)
  (begin
    (asserts! (ensure-owner tx-sender) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; title: mortgage-insurance-dao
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

