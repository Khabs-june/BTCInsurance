;; title: BTCInsurance
;; version: 1.0.0
;; summary: Cross-chain AMM liquidity pool for Bitcoin transaction insurance on Stacks
;; description: A decentralized insurance protocol that provides coverage for Bitcoin transactions
;;              through an automated market maker mechanism with liquidity pools

;; traits
;;

;; token definitions
(define-fungible-token insurance-token)
(define-non-fungible-token insurance-policy uint)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-AUTHORIZED (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-POLICY-NOT-FOUND (err u104))
(define-constant ERR-POLICY-EXPIRED (err u105))
(define-constant ERR-POLICY-ALREADY-CLAIMED (err u106))
(define-constant ERR-INVALID-PROOF (err u107))
(define-constant ERR-SLIPPAGE-TOO-HIGH (err u108))
(define-constant ERR-POOL-NOT-INITIALIZED (err u109))

(define-constant PRECISION u1000000) ;; 6 decimal places
(define-constant MIN-LIQUIDITY u1000)
(define-constant MAX-SLIPPAGE u5000) ;; 5% max slippage (in basis points)

;; data vars
(define-data-var contract-enabled bool true)
(define-data-var policy-counter uint u0)
(define-data-var total-stx-reserves uint u0)
(define-data-var total-token-reserves uint u0)
(define-data-var total-liquidity-tokens uint u0)
(define-data-var protocol-fee-rate uint u300) ;; 0.3% in basis points

;; data maps
(define-map liquidity-providers principal uint)
(define-map insurance-policies
  uint
  {
    insured: principal,
    btc-amount: uint,
    premium-paid: uint,
    coverage-amount: uint,
    expiry-block: uint,
    claimed: bool,
    btc-tx-id: (buff 32)
  }
)

(define-map policy-claims
  uint
  {
    claim-amount: uint,
    claim-block: uint,
    proof-submitted: bool
  }
)

(define-map user-balances principal uint)

;; private functions

;; Calculate absolute difference
(define-private (abs-diff (a uint) (b uint))
  (if (>= a b) (- a b) (- b a))
)

;; Simple square root approximation using binary search (no recursion or complex dependencies)
(define-private (sqrt (n uint))
  (if (<= n u1)
    n
    (if (<= n u4)
      u2
      (if (<= n u9)
        u3
        (if (<= n u16)
          u4
          (if (<= n u25)
            u5
            (if (<= n u36)
              u6
              (if (<= n u49)
                u7
                (if (<= n u64)
                  u8
                  (if (<= n u81)
                    u9
                    (if (<= n u100)
                      u10
                      ;; For larger numbers, use a simple approximation
                      (/ n u10)
                    )
                  )
                )
              )
            )
          )
        )
      )
    )
  )
)

;; public functions

;; Initialize the liquidity pool with initial STX and token reserves
(define-public (initialize-pool (initial-stx uint) (initial-tokens uint))
  (let ((caller tx-sender))
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> initial-stx u0) ERR-INVALID-AMOUNT)
    (asserts! (> initial-tokens u0) ERR-INVALID-AMOUNT)
    (asserts! (is-eq (var-get total-stx-reserves) u0) ERR-POOL-NOT-INITIALIZED)

    (try! (stx-transfer? initial-stx caller (as-contract tx-sender)))
    (try! (ft-mint? insurance-token initial-tokens caller))

    (var-set total-stx-reserves initial-stx)
    (var-set total-token-reserves initial-tokens)
    (var-set total-liquidity-tokens (sqrt (* initial-stx initial-tokens)))
    (map-set liquidity-providers caller (var-get total-liquidity-tokens))

    (ok (var-get total-liquidity-tokens))
  )
)

;; Add liquidity to the pool
(define-public (add-liquidity (stx-amount uint) (max-tokens uint))
  (let (
    (caller tx-sender)
    (current-stx-reserves (var-get total-stx-reserves))
    (current-token-reserves (var-get total-token-reserves))
    (current-liquidity (var-get total-liquidity-tokens))
    (required-tokens (if (> current-stx-reserves u0)
                       (/ (* stx-amount current-token-reserves) current-stx-reserves)
                       max-tokens))
    (liquidity-minted (if (> current-liquidity u0)
                        (/ (* stx-amount current-liquidity) current-stx-reserves)
                        (sqrt (* stx-amount required-tokens))))
  )
    (asserts! (var-get contract-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= required-tokens max-tokens) ERR-SLIPPAGE-TOO-HIGH)
    (asserts! (>= liquidity-minted MIN-LIQUIDITY) ERR-INVALID-AMOUNT)

    (try! (stx-transfer? stx-amount caller (as-contract tx-sender)))
    (try! (ft-transfer? insurance-token required-tokens caller (as-contract tx-sender)))

    (var-set total-stx-reserves (+ current-stx-reserves stx-amount))
    (var-set total-token-reserves (+ current-token-reserves required-tokens))
    (var-set total-liquidity-tokens (+ current-liquidity liquidity-minted))

    (map-set liquidity-providers
             caller
             (+ (default-to u0 (map-get? liquidity-providers caller)) liquidity-minted))

    (ok liquidity-minted)
  )
)

;; Remove liquidity from the pool
(define-public (remove-liquidity (liquidity-amount uint))
  (let (
    (caller tx-sender)
    (user-liquidity (default-to u0 (map-get? liquidity-providers caller)))
    (total-liquidity (var-get total-liquidity-tokens))
    (stx-reserves (var-get total-stx-reserves))
    (token-reserves (var-get total-token-reserves))
    (stx-amount (/ (* liquidity-amount stx-reserves) total-liquidity))
    (token-amount (/ (* liquidity-amount token-reserves) total-liquidity))
  )
    (asserts! (var-get contract-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (>= user-liquidity liquidity-amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> liquidity-amount u0) ERR-INVALID-AMOUNT)

    (try! (as-contract (stx-transfer? stx-amount tx-sender caller)))
    (try! (as-contract (ft-transfer? insurance-token token-amount tx-sender caller)))

    (var-set total-stx-reserves (- stx-reserves stx-amount))
    (var-set total-token-reserves (- token-reserves token-amount))
    (var-set total-liquidity-tokens (- total-liquidity liquidity-amount))

    (map-set liquidity-providers caller (- user-liquidity liquidity-amount))

    (ok {stx-amount: stx-amount, token-amount: token-amount})
  )
)

;; Purchase insurance policy for a Bitcoin transaction
(define-public (purchase-insurance (btc-amount uint) (coverage-amount uint) (btc-tx-id (buff 32)))
  (let (
    (caller tx-sender)
    (policy-id (+ (var-get policy-counter) u1))
    (premium (calculate-premium btc-amount coverage-amount))
    (expiry-block (+ block-height u2016)) ;; ~2 weeks in Bitcoin blocks
  )
    (asserts! (var-get contract-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (> btc-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> coverage-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= coverage-amount (* btc-amount u2)) ERR-INVALID-AMOUNT) ;; Max 2x coverage

    (try! (stx-transfer? premium caller (as-contract tx-sender)))

    (map-set insurance-policies policy-id {
      insured: caller,
      btc-amount: btc-amount,
      premium-paid: premium,
      coverage-amount: coverage-amount,
      expiry-block: expiry-block,
      claimed: false,
      btc-tx-id: btc-tx-id
    })

    (try! (nft-mint? insurance-policy policy-id caller))
    (var-set policy-counter policy-id)

    ;; Add premium to reserves (minus protocol fee)
    (let ((protocol-fee (/ (* premium (var-get protocol-fee-rate)) u10000))
          (net-premium (- premium protocol-fee)))
      (var-set total-stx-reserves (+ (var-get total-stx-reserves) net-premium))
    )

    (ok policy-id)
  )
)

;; Submit a claim for an insurance policy
(define-public (submit-claim (policy-id uint) (claim-amount uint))
  (let (
    (caller tx-sender)
    (policy (unwrap! (map-get? insurance-policies policy-id) ERR-POLICY-NOT-FOUND))
  )
    (asserts! (var-get contract-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq caller (get insured policy)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get claimed policy)) ERR-POLICY-ALREADY-CLAIMED)
    (asserts! (<= block-height (get expiry-block policy)) ERR-POLICY-EXPIRED)
    (asserts! (<= claim-amount (get coverage-amount policy)) ERR-INVALID-AMOUNT)

    (map-set policy-claims policy-id {
      claim-amount: claim-amount,
      claim-block: block-height,
      proof-submitted: true
    })

    (ok true)
  )
)

;; Process a valid claim (simplified - in reality would need oracle verification)
(define-public (process-claim (policy-id uint))
  (let (
    (caller tx-sender)
    (policy (unwrap! (map-get? insurance-policies policy-id) ERR-POLICY-NOT-FOUND))
    (claim (unwrap! (map-get? policy-claims policy-id) ERR-POLICY-NOT-FOUND))
    (claim-amount (get claim-amount claim))
  )
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-OWNER-ONLY) ;; In practice, would be oracle
    (asserts! (not (get claimed policy)) ERR-POLICY-ALREADY-CLAIMED)
    (asserts! (get proof-submitted claim) ERR-INVALID-PROOF)

    (try! (as-contract (stx-transfer? claim-amount tx-sender (get insured policy))))

    (map-set insurance-policies policy-id (merge policy {claimed: true}))
    (var-set total-stx-reserves (- (var-get total-stx-reserves) claim-amount))

    (ok claim-amount)
  )
)

;; Swap STX for insurance tokens (AMM function)
(define-public (swap-stx-for-tokens (stx-amount uint) (min-tokens uint))
  (let (
    (caller tx-sender)
    (stx-reserves (var-get total-stx-reserves))
    (token-reserves (var-get total-token-reserves))
    (tokens-out (get-amount-out stx-amount stx-reserves token-reserves))
  )
    (asserts! (var-get contract-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= tokens-out min-tokens) ERR-SLIPPAGE-TOO-HIGH)

    (try! (stx-transfer? stx-amount caller (as-contract tx-sender)))
    (try! (as-contract (ft-transfer? insurance-token tokens-out tx-sender caller)))

    (var-set total-stx-reserves (+ stx-reserves stx-amount))
    (var-set total-token-reserves (- token-reserves tokens-out))

    (ok tokens-out)
  )
)

;; Swap insurance tokens for STX (AMM function)
(define-public (swap-tokens-for-stx (token-amount uint) (min-stx uint))
  (let (
    (caller tx-sender)
    (stx-reserves (var-get total-stx-reserves))
    (token-reserves (var-get total-token-reserves))
    (stx-out (get-amount-out token-amount token-reserves stx-reserves))
  )
    (asserts! (var-get contract-enabled) ERR-NOT-AUTHORIZED)
    (asserts! (> token-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= stx-out min-stx) ERR-SLIPPAGE-TOO-HIGH)

    (try! (ft-transfer? insurance-token token-amount caller (as-contract tx-sender)))
    (try! (as-contract (stx-transfer? stx-out tx-sender caller)))

    (var-set total-stx-reserves (- stx-reserves stx-out))
    (var-set total-token-reserves (+ token-reserves token-amount))

    (ok stx-out)
  )
)

;; read only functions

;; Get insurance policy details
(define-read-only (get-policy (policy-id uint))
  (map-get? insurance-policies policy-id)
)

;; Get policy claim details
(define-read-only (get-claim (policy-id uint))
  (map-get? policy-claims policy-id)
)

;; Get user liquidity balance
(define-read-only (get-liquidity-balance (user principal))
  (default-to u0 (map-get? liquidity-providers user))
)

;; Get pool reserves
(define-read-only (get-pool-info)
  {
    stx-reserves: (var-get total-stx-reserves),
    token-reserves: (var-get total-token-reserves),
    total-liquidity: (var-get total-liquidity-tokens)
  }
)

;; Calculate premium for insurance policy
(define-read-only (calculate-premium (btc-amount uint) (coverage-amount uint))
  (let (
    (base-rate u100) ;; 1% base rate
    (risk-multiplier (/ coverage-amount btc-amount))
  )
    (/ (* coverage-amount base-rate risk-multiplier) u10000)
  )
)

;; Get amount out for AMM swap (with 0.3% fee)
(define-read-only (get-amount-out (amount-in uint) (reserve-in uint) (reserve-out uint))
  (let (
    (amount-in-with-fee (* amount-in u997)) ;; 0.3% fee
    (numerator (* amount-in-with-fee reserve-out))
    (denominator (+ (* reserve-in u1000) amount-in-with-fee))
  )
    (/ numerator denominator)
  )
)

;; Get quote for adding liquidity
(define-read-only (get-liquidity-quote (stx-amount uint))
  (let (
    (stx-reserves (var-get total-stx-reserves))
    (token-reserves (var-get total-token-reserves))
  )
    (if (> stx-reserves u0)
      (/ (* stx-amount token-reserves) stx-reserves)
      u0
    )
  )
)

;; Check if contract is enabled
(define-read-only (is-contract-enabled)
  (var-get contract-enabled)
)

;; Get protocol fee rate
(define-read-only (get-protocol-fee-rate)
  (var-get protocol-fee-rate)
)

;; Admin functions (owner only)

;; Enable/disable contract
(define-public (set-contract-enabled (enabled bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set contract-enabled enabled)
    (ok enabled)
  )
)

;; Update protocol fee rate
(define-public (set-protocol-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (<= new-rate u1000) ERR-INVALID-AMOUNT) ;; Max 10% fee
    (var-set protocol-fee-rate new-rate)
    (ok new-rate)
  )
)