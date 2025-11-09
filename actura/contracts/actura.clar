;; Simplified Decentralized Autonomous Organization (DAO)
;; Core functionality with membership management, proposals, and voting

;; Define SIP-010 fungible token trait
(define-trait sip-010-trait
  (
    ;; Transfer from the caller to a new principal
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    ;; the human readable name of the token
    (get-name () (response (string-ascii 32) uint))
    ;; the ticker symbol, or empty if none
    (get-symbol () (response (string-ascii 32) uint))
    ;; the number of decimals used, e.g. 6 would mean 1_000_000 represents 1 token
    (get-decimals () (response uint uint))
    ;; the balance of the passed principal
    (get-balance (principal) (response uint uint))
    ;; the current total supply (which does not need to be a constant)
    (get-total-supply () (response uint uint))
    ;; an optional URI that represents metadata of this token
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

;; <CHANGE> Renamed error constants to consistent error-* format
(define-constant error-not-found (err u404))
(define-constant error-access-denied (err u401))
(define-constant error-invalid-params (err u400))
(define-constant error-insufficient-funds (err u402))
(define-constant error-inactive (err u403))
(define-constant error-voting-ended (err u405))
(define-constant error-already-voted (err u406))

;; <CHANGE> Renamed DAO basic information map and fields
(define-map organization-registry
  { organization-id: uint }
  {
    organization-name: (string-utf8 64),
    organization-description: (string-utf8 256),
    organization-creator: principal,
    creation-height: uint,
    governance-token-address: principal,
    minimum-membership-requirement: uint,
    is-active: bool
  }
)

;; <CHANGE> Renamed governance settings map and fields
(define-map governance-settings
  { organization-id: uint }
  {
    voting-duration: uint,
    quorum-requirement: uint,
    approval-threshold: uint,
    proposal-requirement: uint
  }
)

;; <CHANGE> Renamed organization members map and fields
(define-map organization-members
  { organization-id: uint, member-principal: principal }
  {
    membership-start: uint,
    is-active: bool,
    has-admin-role: bool,
    governance-power: uint
  }
)

;; <CHANGE> Renamed proposals map and fields
(define-map governance-proposals
  { organization-id: uint, proposal-id: uint }
  {
    proposal-title: (string-utf8 128),
    proposal-description: (string-utf8 512),
    proposal-originator: principal,
    creation-height: uint,
    voting-deadline: uint,
    proposal-status: (string-ascii 16),
    affirmative-votes: uint,
    negative-votes: uint,
    total-vote-count: uint
  }
)

;; <CHANGE> Renamed votes map and fields
(define-map voting-records
  { organization-id: uint, proposal-id: uint, voting-principal: principal }
  {
    support: bool,
    governance-power: uint,
    recorded-height: uint
  }
)

;; <CHANGE> Renamed treasury map and fields
(define-map organization-treasury
  { organization-id: uint }
  {
    stx-reserve: uint,
    last-updated-height: uint
  }
)

;; <CHANGE> Renamed counters
(define-data-var next-organization-id uint u1)
(define-map proposal-id-counter { organization-id: uint } { id: uint })

;; Helper functions
(define-private (validate-organization-id (organization-id uint))
  (is-some (map-get? organization-registry { organization-id: organization-id }))
)

(define-private (check-organization-active (organization-id uint))
  (match (map-get? organization-registry { organization-id: organization-id })
    organization-data (get is-active organization-data)
    false
  )
)

(define-private (check-member-active (organization-id uint) (user principal))
  (match (map-get? organization-members { organization-id: organization-id, member-principal: user })
    member-info (get is-active member-info)
    false
  )
)

(define-private (check-member-admin (organization-id uint) (user principal))
  (match (map-get? organization-members { organization-id: organization-id, member-principal: user })
    member-info (and (get is-active member-info) (get has-admin-role member-info))
    false
  )
)

;; Create a new organization
(define-public (new-organization
                (organization-name (string-utf8 64))
                (organization-description (string-utf8 256))
                (governance-token-address principal)
                (minimum-membership-requirement uint))
  (let ((organization-id (var-get next-organization-id)))
    
    ;; Validate parameters
    (asserts! (> minimum-membership-requirement u0) error-invalid-params)
    (asserts! (> (len organization-name) u0) error-invalid-params)
    
    ;; Create organization
    (map-set organization-registry
      { organization-id: organization-id }
      {
        organization-name: organization-name,
        organization-description: organization-description,
        organization-creator: tx-sender,
        creation-height: block-height,
        governance-token-address: governance-token-address,
        minimum-membership-requirement: minimum-membership-requirement,
        is-active: true
      }
    )
    
    ;; Set default governance settings
    (map-set governance-settings
      { organization-id: organization-id }
      {
        voting-duration: u1440,    ;; ~10 days
        quorum-requirement: u2000,    ;; 20%
        approval-threshold: u5000, ;; 50%
        proposal-requirement: minimum-membership-requirement
      }
    )
    
    ;; Initialize treasury
    (map-set organization-treasury
      { organization-id: organization-id }
      {
        stx-reserve: u0,
        last-updated-height: block-height
      }
    )
    
    ;; Add creator as admin member
    (map-set organization-members
      { organization-id: organization-id, member-principal: tx-sender }
      {
        membership-start: block-height,
        is-active: true,
        has-admin-role: true,
        governance-power: u0
      }
    )
    
    ;; Initialize proposal counter
    (map-set proposal-id-counter { organization-id: organization-id } { id: u0 })
    
    ;; Increment organization counter
    (var-set next-organization-id (+ organization-id u1))
    
    (ok organization-id)
  )
)

;; Join organization as member (simplified without token balance check)
(define-public (join-simple (organization-id uint))
  (let ((organization-data (unwrap! (map-get? organization-registry { organization-id: organization-id }) error-not-found)))
    
    ;; Validate
    (asserts! (get is-active organization-data) error-inactive)
    (asserts! (not (check-member-active organization-id tx-sender)) error-invalid-params)
    
    ;; Add member with basic governance power
    (map-set organization-members
      { organization-id: organization-id, member-principal: tx-sender }
      {
        membership-start: block-height,
        is-active: true,
        has-admin-role: false,
        governance-power: u1000000 ;; Default governance power
      }
    )
    
    (ok true)
  )
)

;; Join organization with token balance check
(define-public (join-with-token (organization-id uint) (token-balance uint))
  (let ((organization-data (unwrap! (map-get? organization-registry { organization-id: organization-id }) error-not-found)))
    
    ;; Validate
    (asserts! (get is-active organization-data) error-inactive)
    (asserts! (>= token-balance (get minimum-membership-requirement organization-data)) error-insufficient-funds)
    (asserts! (not (check-member-active organization-id tx-sender)) error-invalid-params)
    
    ;; Add member
    (map-set organization-members
      { organization-id: organization-id, member-principal: tx-sender }
      {
        membership-start: block-height,
        is-active: true,
        has-admin-role: false,
        governance-power: token-balance
      }
    )
    
    (ok true)
  )
)

;; Update governance settings (admin only)
(define-public (update-governance-settings
                (organization-id uint)
                (voting-duration uint)
                (quorum-requirement uint)
                (approval-threshold uint)
                (proposal-requirement uint))
  (begin
    ;; Validate
    (asserts! (validate-organization-id organization-id) error-not-found)
    (asserts! (check-organization-active organization-id) error-inactive)
    (asserts! (check-member-admin organization-id tx-sender) error-access-denied)
    (asserts! (and (> voting-duration u0) (<= quorum-requirement u10000) (<= approval-threshold u10000)) error-invalid-params)
    
    ;; Update settings
    (map-set governance-settings
      { organization-id: organization-id }
      {
        voting-duration: voting-duration,
        quorum-requirement: quorum-requirement,
        approval-threshold: approval-threshold,
        proposal-requirement: proposal-requirement
      }
    )
    
    (ok true)
  )
)

;; Create proposal
(define-public (new-proposal
                (organization-id uint)
                (proposal-title (string-utf8 128))
                (proposal-description (string-utf8 512)))
  (let ((organization-data (unwrap! (map-get? organization-registry { organization-id: organization-id }) error-not-found))
        (governance-rules (unwrap! (map-get? governance-settings { organization-id: organization-id }) error-not-found))
        (member-info (unwrap! (map-get? organization-members { organization-id: organization-id, member-principal: tx-sender }) error-access-denied))
        (next-proposal-info (unwrap! (map-get? proposal-id-counter { organization-id: organization-id }) error-not-found))
        (proposal-id (get id next-proposal-info)))
    
    ;; Validate
    (asserts! (get is-active organization-data) error-inactive)
    (asserts! (get is-active member-info) error-access-denied)
    (asserts! (>= (get governance-power member-info) (get proposal-requirement governance-rules)) error-insufficient-funds)
    (asserts! (> (len proposal-title) u0) error-invalid-params)
    
    ;; Create proposal
    (map-set governance-proposals
      { organization-id: organization-id, proposal-id: proposal-id }
      {
        proposal-title: proposal-title,
        proposal-description: proposal-description,
        proposal-originator: tx-sender,
        creation-height: block-height,
        voting-deadline: (+ block-height (get voting-duration governance-rules)),
        proposal-status: "active",
        affirmative-votes: u0,
        negative-votes: u0,
        total-vote-count: u0
      }
    )
    
    ;; Increment proposal counter
    (map-set proposal-id-counter
      { organization-id: organization-id }
      { id: (+ proposal-id u1) }
    )
    
    (ok proposal-id)
  )
)

;; Vote on proposal
(define-public (cast-vote
                (organization-id uint)
                (proposal-id uint)
                (support-proposal bool))
  (let ((organization-data (unwrap! (map-get? organization-registry { organization-id: organization-id }) error-not-found))
        (proposal (unwrap! (map-get? governance-proposals { organization-id: organization-id, proposal-id: proposal-id }) error-not-found))
        (member-info (unwrap! (map-get? organization-members { organization-id: organization-id, member-principal: tx-sender }) error-access-denied))
        (governance-power (get governance-power member-info)))
    
    ;; Validate
    (asserts! (get is-active organization-data) error-inactive)
    (asserts! (get is-active member-info) error-access-denied)
    (asserts! (is-eq (get proposal-status proposal) "active") error-invalid-params)
    (asserts! (< block-height (get voting-deadline proposal)) error-voting-ended)
    (asserts! (is-none (map-get? voting-records { organization-id: organization-id, proposal-id: proposal-id, voting-principal: tx-sender })) error-already-voted)
    (asserts! (> governance-power u0) error-insufficient-funds)
    
    ;; Record vote
    (map-set voting-records
      { organization-id: organization-id, proposal-id: proposal-id, voting-principal: tx-sender }
      {
        support: support-proposal,
        governance-power: governance-power,
        recorded-height: block-height
      }
    )
    
    ;; Update proposal vote counts
    (map-set governance-proposals
      { organization-id: organization-id, proposal-id: proposal-id }
      (merge proposal
        {
          affirmative-votes: (if support-proposal (+ (get affirmative-votes proposal) governance-power) (get affirmative-votes proposal)),
          negative-votes: (if support-proposal (get negative-votes proposal) (+ (get negative-votes proposal) governance-power)),
          total-vote-count: (+ (get total-vote-count proposal) governance-power)
        }
      )
    )
    
    (ok true)
  )
)

;; Finalize proposal
(define-public (settle-proposal (organization-id uint) (proposal-id uint))
  (let ((proposal (unwrap! (map-get? governance-proposals { organization-id: organization-id, proposal-id: proposal-id }) error-not-found))
        (governance-rules (unwrap! (map-get? governance-settings { organization-id: organization-id }) error-not-found)))
    
    ;; Validate
    (asserts! (is-eq (get proposal-status proposal) "active") error-invalid-params)
    (asserts! (>= block-height (get voting-deadline proposal)) error-voting-ended)
    
    ;; Calculate results
    (let ((total-supply u100000000) ;; Simplified total supply
          (quorum-met (>= (get total-vote-count proposal) (/ (* total-supply (get quorum-requirement governance-rules)) u10000)))
          (majority-met (>= (get affirmative-votes proposal) (/ (* (get total-vote-count proposal) (get approval-threshold governance-rules)) u10000))))
      
      ;; Update proposal status
      (map-set governance-proposals
        { organization-id: organization-id, proposal-id: proposal-id }
        (merge proposal
          {
            proposal-status: (if (and quorum-met majority-met) "passed" "rejected")
          }
        )
      )
      
      (ok (and quorum-met majority-met))
    )
  )
)

;; Add funds to treasury
(define-public (deposit-funds (organization-id uint) (transfer-amount uint))
  (let ((treasury-info (unwrap! (map-get? organization-treasury { organization-id: organization-id }) error-not-found)))
    
    ;; Validate
    (asserts! (validate-organization-id organization-id) error-not-found)
    (asserts! (check-organization-active organization-id) error-inactive)
    (asserts! (> transfer-amount u0) error-invalid-params)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? transfer-amount tx-sender (as-contract tx-sender)))
    
    ;; Update treasury
    (map-set organization-treasury
      { organization-id: organization-id }
      {
        stx-reserve: (+ (get stx-reserve treasury-info) transfer-amount),
        last-updated-height: block-height
      }
    )
    
    (ok true)
  )
)

;; Transfer funds from treasury (admin only)
(define-public (withdraw-funds (organization-id uint) (transfer-recipient principal) (transfer-amount uint))
  (let ((treasury-info (unwrap! (map-get? organization-treasury { organization-id: organization-id }) error-not-found)))
    
    ;; Validate
    (asserts! (validate-organization-id organization-id) error-not-found)
    (asserts! (check-organization-active organization-id) error-inactive)
    (asserts! (check-member-admin organization-id tx-sender) error-access-denied)
    (asserts! (>= (get stx-reserve treasury-info) transfer-amount) error-insufficient-funds)
    (asserts! (> transfer-amount u0) error-invalid-params)
    
    ;; Transfer STX
    (try! (as-contract (stx-transfer? transfer-amount tx-sender transfer-recipient)))
    
    ;; Update treasury
    (map-set organization-treasury
      { organization-id: organization-id }
      {
        stx-reserve: (- (get stx-reserve treasury-info) transfer-amount),
        last-updated-height: block-height
      }
    )
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (fetch-organization (organization-id uint))
  (map-get? organization-registry { organization-id: organization-id })
)

(define-read-only (fetch-proposal (organization-id uint) (proposal-id uint))
  (map-get? governance-proposals { organization-id: organization-id, proposal-id: proposal-id })
)

(define-read-only (fetch-member (organization-id uint) (member-principal principal))
  (map-get? organization-members { organization-id: organization-id, member-principal: member-principal })
)

(define-read-only (fetch-treasury (organization-id uint))
  (map-get? organization-treasury { organization-id: organization-id })
)

(define-read-only (fetch-governance-settings (organization-id uint))
  (map-get? governance-settings { organization-id: organization-id })
)

(define-read-only (fetch-vote (organization-id uint) (proposal-id uint) (voting-principal principal))
  (map-get? voting-records { organization-id: organization-id, proposal-id: proposal-id, voting-principal: voting-principal })
)

(define-read-only (fetch-organization-counter)
  (var-get next-organization-id)
)