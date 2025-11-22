;; title: AgendaVote
;; version: 1.0.0
;; summary: Collaborative conference agenda voting platform
;; description: Enables workshop prioritization and session scheduling through
;;              multi-round voting and escrow-based program commitment

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-voting-closed (err u104))
(define-constant err-voting-not-started (err u105))
(define-constant err-already-voted (err u106))
(define-constant err-insufficient-escrow (err u107))
(define-constant err-invalid-round (err u108))
(define-constant err-session-full (err u109))
(define-constant err-not-participant (err u110))
(define-constant err-invalid-weight (err u111))

;; data vars
(define-data-var next-session-id uint u0)
(define-data-var next-round-id uint u0)
(define-data-var current-round-id uint u0)
(define-data-var escrow-amount uint u1000000) ;; 1 STX default escrow

;; data maps

;; Session structure: id, proposer, title, description, max-participants, current-participants
(define-map sessions
  { session-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    max-participants: uint,
    current-participants: uint,
    total-votes: uint,
    active: bool
  }
)

;; Voting rounds
(define-map voting-rounds
  { round-id: uint }
  {
    start-height: uint,
    end-height: uint,
    active: bool,
    total-voters: uint
  }
)

;; Track votes per session per round
(define-map session-votes
  { session-id: uint, round-id: uint }
  { vote-count: uint, weighted-score: uint }
)

;; Track individual votes to prevent double-voting
(define-map user-votes
  { voter: principal, session-id: uint, round-id: uint }
  { vote-weight: uint, timestamp: uint }
)

;; Escrow deposits for commitment
(define-map user-escrow
  { user: principal, session-id: uint }
  { amount: uint, committed: bool, withdrawn: bool }
)

;; Session participants who committed via escrow
(define-map session-participants
  { session-id: uint, participant: principal }
  { joined-at: uint, attended: bool }
)

;; Conference organizers
(define-map organizers
  { organizer: principal }
  { authorized: bool, added-at: uint }
)

;; public functions

;; Add or remove organizers (owner only)
(define-public (add-organizer (new-organizer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set organizers
      { organizer: new-organizer }
      { authorized: true, added-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (remove-organizer (organizer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete organizers { organizer: organizer }))
  )
)

;; Set escrow amount (organizers only)
(define-public (set-escrow-amount (amount uint))
  (begin
    (asserts! (is-organizer tx-sender) err-unauthorized)
    (ok (var-set escrow-amount amount))
  )
)

;; Create a new session proposal
(define-public (propose-session
  (title (string-ascii 100))
  (description (string-utf8 500))
  (max-participants uint))
  (let
    (
      (session-id (var-get next-session-id))
    )
    (map-set sessions
      { session-id: session-id }
      {
        proposer: tx-sender,
        title: title,
        description: description,
        max-participants: max-participants,
        current-participants: u0,
        total-votes: u0,
        active: true
      }
    )
    (var-set next-session-id (+ session-id u1))
    (ok session-id)
  )
)

;; Create a new voting round (organizers only)
(define-public (create-voting-round (duration-blocks uint))
  (begin
    (asserts! (is-organizer tx-sender) err-unauthorized)
    (let
      (
        (round-id (var-get next-round-id))
        (start-height stacks-block-height)
        (end-height (+ stacks-block-height duration-blocks))
      )
      (map-set voting-rounds
        { round-id: round-id }
        {
          start-height: start-height,
          end-height: end-height,
          active: true,
          total-voters: u0
        }
      )
      (var-set next-round-id (+ round-id u1))
      (var-set current-round-id round-id)
      (ok round-id)
    )
  )
)

;; Close a voting round (organizers only)
(define-public (close-voting-round (round-id uint))
  (begin
    (asserts! (is-organizer tx-sender) err-unauthorized)
    (match (map-get? voting-rounds { round-id: round-id })
      round-data
        (ok (map-set voting-rounds
          { round-id: round-id }
          (merge round-data { active: false })
        ))
      err-not-found
    )
  )
)

;; Vote for a session with weight (1-5)
(define-public (vote-for-session (session-id uint) (round-id uint) (vote-weight uint))
  (begin
    ;; Validate vote weight (1-5)
    (asserts! (and (>= vote-weight u1) (<= vote-weight u5)) err-invalid-weight)

    ;; Check if session exists
    (asserts! (is-some (map-get? sessions { session-id: session-id })) err-not-found)

    ;; Check if voting round is active
    (asserts! (is-round-active round-id) err-voting-closed)

    ;; Check if user already voted for this session in this round
    (asserts! (is-none (map-get? user-votes
      { voter: tx-sender, session-id: session-id, round-id: round-id }))
      err-already-voted)

    ;; Record the vote
    (map-set user-votes
      { voter: tx-sender, session-id: session-id, round-id: round-id }
      { vote-weight: vote-weight, timestamp: stacks-block-height }
    )

    ;; Update session vote count
    (let
      (
        (current-votes (default-to
          { vote-count: u0, weighted-score: u0 }
          (map-get? session-votes { session-id: session-id, round-id: round-id })
        ))
      )
      (map-set session-votes
        { session-id: session-id, round-id: round-id }
        {
          vote-count: (+ (get vote-count current-votes) u1),
          weighted-score: (+ (get weighted-score current-votes) vote-weight)
        }
      )
    )

    ;; Update total votes for session
    (match (map-get? sessions { session-id: session-id })
      session-data
        (ok (map-set sessions
          { session-id: session-id }
          (merge session-data { total-votes: (+ (get total-votes session-data) u1) })
        ))
      err-not-found
    )
  )
)

;; Commit to attending a session by depositing escrow
(define-public (commit-to-session (session-id uint))
  (begin
    ;; Check if session exists and is active
    (match (map-get? sessions { session-id: session-id })
      session-data
        (begin
          (asserts! (get active session-data) err-not-found)
          (asserts! (< (get current-participants session-data) (get max-participants session-data))
            err-session-full)

          ;; Check if user already committed
          (asserts! (is-none (map-get? user-escrow
            { user: tx-sender, session-id: session-id }))
            err-already-exists)

          ;; Transfer escrow to contract
          (try! (stx-transfer? (var-get escrow-amount) tx-sender (as-contract tx-sender)))

          ;; Record escrow
          (map-set user-escrow
            { user: tx-sender, session-id: session-id }
            { amount: (var-get escrow-amount), committed: true, withdrawn: false }
          )

          ;; Add to participants
          (map-set session-participants
            { session-id: session-id, participant: tx-sender }
            { joined-at: stacks-block-height, attended: false }
          )

          ;; Update participant count
          (ok (map-set sessions
            { session-id: session-id }
            (merge session-data { current-participants: (+ (get current-participants session-data) u1) })
          ))
        )
      err-not-found
    )
  )
)

;; Mark attendance (organizers only) - allows escrow return
(define-public (mark-attendance (session-id uint) (participant principal))
  (begin
    (asserts! (is-organizer tx-sender) err-unauthorized)

    (match (map-get? session-participants { session-id: session-id, participant: participant })
      participant-data
        (ok (map-set session-participants
          { session-id: session-id, participant: participant }
          (merge participant-data { attended: true })
        ))
      err-not-participant
    )
  )
)

;; Withdraw escrow after attendance confirmation
(define-public (withdraw-escrow (session-id uint))
  (begin
    ;; Check if user is a participant
    (match (map-get? session-participants { session-id: session-id, participant: tx-sender })
      participant-data
        (begin
          ;; Check if attended
          (asserts! (get attended participant-data) err-unauthorized)

          ;; Check escrow status
          (match (map-get? user-escrow { user: tx-sender, session-id: session-id })
            escrow-data
              (begin
                (asserts! (not (get withdrawn escrow-data)) err-not-found)

                ;; Return escrow
                (try! (as-contract (stx-transfer? (get amount escrow-data) tx-sender (unwrap-panic (some tx-sender)))))

                ;; Mark as withdrawn
                (ok (map-set user-escrow
                  { user: tx-sender, session-id: session-id }
                  (merge escrow-data { withdrawn: true })
                ))
              )
            err-not-found
          )
        )
      err-not-participant
    )
  )
)

;; Deactivate a session (proposer or organizer only)
(define-public (deactivate-session (session-id uint))
  (begin
    (match (map-get? sessions { session-id: session-id })
      session-data
        (begin
          (asserts! (or
            (is-eq tx-sender (get proposer session-data))
            (is-organizer tx-sender))
            err-unauthorized)

          (ok (map-set sessions
            { session-id: session-id }
            (merge session-data { active: false })
          ))
        )
      err-not-found
    )
  )
)

;; read only functions

;; Check if address is an organizer
(define-read-only (is-organizer (address principal))
  (or
    (is-eq address contract-owner)
    (default-to false (get authorized (map-get? organizers { organizer: address })))
  )
)

;; Check if voting round is active
(define-read-only (is-round-active (round-id uint))
  (match (map-get? voting-rounds { round-id: round-id })
    round-data
      (and
        (get active round-data)
        (>= stacks-block-height (get start-height round-data))
        (<= stacks-block-height (get end-height round-data))
      )
    false
  )
)

;; Get session details
(define-read-only (get-session (session-id uint))
  (map-get? sessions { session-id: session-id })
)

;; Get voting round details
(define-read-only (get-voting-round (round-id uint))
  (map-get? voting-rounds { round-id: round-id })
)

;; Get session votes for a specific round
(define-read-only (get-session-votes (session-id uint) (round-id uint))
  (map-get? session-votes { session-id: session-id, round-id: round-id })
)

;; Get user's vote for a session in a round
(define-read-only (get-user-vote (voter principal) (session-id uint) (round-id uint))
  (map-get? user-votes { voter: voter, session-id: session-id, round-id: round-id })
)

;; Get user's escrow status for a session
(define-read-only (get-user-escrow (user principal) (session-id uint))
  (map-get? user-escrow { user: user, session-id: session-id })
)

;; Get participant status
(define-read-only (get-participant-status (session-id uint) (participant principal))
  (map-get? session-participants { session-id: session-id, participant: participant })
)

;; Get current escrow amount
(define-read-only (get-escrow-amount)
  (ok (var-get escrow-amount))
)

;; Get current round ID
(define-read-only (get-current-round-id)
  (ok (var-get current-round-id))
)

;; Get next session ID
(define-read-only (get-next-session-id)
  (ok (var-get next-session-id))
)
