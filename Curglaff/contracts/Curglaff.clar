;; Curglaff - Sanitation Infrastructure Funding & Tracking Protocol
;; A novel DeFi protocol for funding, tracking, and validating hygiene infrastructure projects
;; through milestone-based releases, impact bonds, and community validation

;; ========================================
;; Constants
;; ========================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u1001))
(define-constant ERR_PROJECT_NOT_FOUND (err u1002))
(define-constant ERR_INVALID_AMOUNT (err u1003))
(define-constant ERR_PROJECT_INACTIVE (err u1004))
(define-constant ERR_MILESTONE_NOT_FOUND (err u1005))
(define-constant ERR_MILESTONE_ALREADY_COMPLETED (err u1006))
(define-constant ERR_INSUFFICIENT_FUNDS (err u1007))
(define-constant ERR_VALIDATION_PENDING (err u1008))
(define-constant ERR_ALREADY_VALIDATED (err u1009))
(define-constant ERR_INVALID_PROJECT_TYPE (err u1010))
(define-constant ERR_BOND_NOT_FOUND (err u1011))
(define-constant ERR_BOND_NOT_MATURED (err u1012))
(define-constant ERR_ALREADY_CLAIMED (err u1013))
(define-constant ERR_INVALID_MILESTONE (err u1014))
(define-constant ERR_QUORUM_NOT_MET (err u1015))
(define-constant ERR_VOTING_CLOSED (err u1016))
(define-constant ERR_ALREADY_VOTED (err u1017))
(define-constant ERR_PROJECT_FUNDED (err u1018))
(define-constant ERR_INVALID_REGION (err u1019))
(define-constant ERR_EMERGENCY_ACTIVE (err u1020))
(define-constant ERR_NOT_VALIDATOR (err u1021))
(define-constant ERR_INVALID_IMPACT_SCORE (err u1022))
(define-constant ERR_COOLDOWN_ACTIVE (err u1023))

;; Project types
(define-constant PROJECT_TYPE_LATRINE u1)
(define-constant PROJECT_TYPE_WATER_TREATMENT u2)
(define-constant PROJECT_TYPE_WASTE_MANAGEMENT u3)
(define-constant PROJECT_TYPE_HANDWASHING u4)
(define-constant PROJECT_TYPE_SEWAGE u5)

;; Project status
(define-constant STATUS_PROPOSED u1)
(define-constant STATUS_FUNDING u2)
(define-constant STATUS_ACTIVE u3)
(define-constant STATUS_COMPLETED u4)
(define-constant STATUS_CANCELLED u5)

;; Protocol parameters
(define-constant VALIDATION_QUORUM u3)
(define-constant MIN_VALIDATORS u5)
(define-constant IMPACT_BOND_DURATION u52560) ;; ~1 year in blocks
(define-constant MILESTONE_VOTING_PERIOD u1440) ;; ~10 days in blocks
(define-constant VALIDATOR_STAKE_AMOUNT u1000000000) ;; 1000 STX
(define-constant IMPACT_MULTIPLIER_BASE u100)
(define-constant MAX_IMPACT_MULTIPLIER u300) ;; 3x maximum
(define-constant PROTOCOL_FEE_BPS u50) ;; 0.5%
(define-constant EARLY_COMPLETION_BONUS_BPS u500) ;; 5%

;; ========================================
;; Data Variables
;; ========================================

(define-data-var project-nonce uint u0)
(define-data-var bond-nonce uint u0)
(define-data-var total-funded uint u0)
(define-data-var total-projects-completed uint u0)
(define-data-var total-beneficiaries uint u0)
(define-data-var protocol-treasury uint u0)
(define-data-var emergency-shutdown bool false)
(define-data-var governance-token-enabled bool false)

;; ========================================
;; Data Maps
;; ========================================

;; Project registry
(define-map projects
    uint
    {
        creator: principal,
        project-type: uint,
        region-id: uint,
        name: (string-ascii 64),
        description: (string-ascii 256),
        target-funding: uint,
        current-funding: uint,
        status: uint,
        beneficiary-count: uint,
        milestone-count: uint,
        completed-milestones: uint,
        created-at: uint,
        funded-at: uint,
        completed-at: uint,
        impact-score: uint,
        validator-count: uint
    }
)

;; Project milestones
(define-map milestones
    { project-id: uint, milestone-id: uint }
    {
        description: (string-ascii 128),
        funding-percentage: uint,
        required-validators: uint,
        validation-count: uint,
        rejection-count: uint,
        is-completed: bool,
        completed-at: uint,
        voting-deadline: uint,
        funds-released: uint
    }
)

;; Milestone validations
(define-map milestone-validations
    { project-id: uint, milestone-id: uint, validator: principal }
    {
        approved: bool,
        evidence-hash: (buff 32),
        validated-at: uint,
        impact-assessment: uint
    }
)

;; Project funders
(define-map project-funders
    { project-id: uint, funder: principal }
    {
        amount: uint,
        funded-at: uint,
        impact-bond-id: (optional uint),
        rewards-claimed: bool
    }
)

;; Impact bonds - novel DeFi primitive for sanitation funding
(define-map impact-bonds
    uint
    {
        holder: principal,
        project-id: uint,
        principal-amount: uint,
        expected-yield: uint,
        maturity-block: uint,
        impact-multiplier: uint,
        is-redeemed: bool,
        created-at: uint
    }
)

;; Validators registry
(define-map validators
    principal
    {
        stake-amount: uint,
        projects-validated: uint,
        successful-validations: uint,
        reputation-score: uint,
        registered-at: uint,
        is-active: bool,
        last-validation: uint,
        slashed-amount: uint
    }
)

;; Regional impact tracking
(define-map regional-impact
    uint
    {
        total-projects: uint,
        completed-projects: uint,
        total-funding: uint,
        total-beneficiaries: uint,
        average-impact-score: uint
    }
)

;; Funder portfolio tracking
(define-map funder-portfolios
    principal
    {
        total-funded: uint,
        projects-funded: uint,
        total-impact-generated: uint,
        bonds-held: uint,
        rewards-earned: uint
    }
)

;; Project voting records
(define-map project-votes
    { project-id: uint, voter: principal }
    {
        vote-type: uint,
        voted-at: uint
    }
)

;; ========================================
;; Private Functions
;; ========================================

;; Calculate impact bond yield based on project performance
(define-private (calculate-bond-yield (principal-amount uint) (impact-score uint))
    (let
        (
            (base-yield (/ (* principal-amount u5) u100)) ;; 5% base yield
            (impact-bonus (/ (* base-yield impact-score) u100))
        )
        (+ base-yield impact-bonus)
    )
)

;; Calculate protocol fee
(define-private (calculate-protocol-fee (amount uint))
    (/ (* amount PROTOCOL_FEE_BPS) u10000)
)

;; Update regional statistics
(define-private (update-regional-stats (region-id uint) (funding-amount uint) (beneficiaries uint) (completed bool))
    (let
        (
            (current-stats (default-to
                {
                    total-projects: u0,
                    completed-projects: u0,
                    total-funding: u0,
                    total-beneficiaries: u0,
                    average-impact-score: u0
                }
                (map-get? regional-impact region-id)
            ))
        )
        (map-set regional-impact region-id
            {
                total-projects: (+ (get total-projects current-stats) u1),
                completed-projects: (if completed 
                    (+ (get completed-projects current-stats) u1)
                    (get completed-projects current-stats)
                ),
                total-funding: (+ (get total-funding current-stats) funding-amount),
                total-beneficiaries: (+ (get total-beneficiaries current-stats) beneficiaries),
                average-impact-score: (get average-impact-score current-stats)
            }
        )
    )
)

;; Update funder portfolio
(define-private (update-funder-portfolio (funder principal) (amount uint) (impact uint))
    (let
        (
            (current-portfolio (default-to
                {
                    total-funded: u0,
                    projects-funded: u0,
                    total-impact-generated: u0,
                    bonds-held: u0,
                    rewards-earned: u0
                }
                (map-get? funder-portfolios funder)
            ))
        )
        (map-set funder-portfolios funder
            {
                total-funded: (+ (get total-funded current-portfolio) amount),
                projects-funded: (+ (get projects-funded current-portfolio) u1),
                total-impact-generated: (+ (get total-impact-generated current-portfolio) impact),
                bonds-held: (get bonds-held current-portfolio),
                rewards-earned: (get rewards-earned current-portfolio)
            }
        )
    )
)

;; Validate project type
(define-private (is-valid-project-type (project-type uint))
    (or
        (is-eq project-type PROJECT_TYPE_LATRINE)
        (or
            (is-eq project-type PROJECT_TYPE_WATER_TREATMENT)
            (or
                (is-eq project-type PROJECT_TYPE_WASTE_MANAGEMENT)
                (or
                    (is-eq project-type PROJECT_TYPE_HANDWASHING)
                    (is-eq project-type PROJECT_TYPE_SEWAGE)
                )
            )
        )
    )
)

;; Calculate impact multiplier based on project metrics
(define-private (calculate-impact-multiplier (beneficiaries uint) (completion-time uint) (target-time uint))
    (let
        (
            (beneficiary-bonus (if (> beneficiaries u1000) u50 (if (> beneficiaries u500) u25 u0)))
            (time-bonus (if (< completion-time target-time) EARLY_COMPLETION_BONUS_BPS u0))
            (total-multiplier (+ IMPACT_MULTIPLIER_BASE (+ beneficiary-bonus (/ time-bonus u100))))
        )
        (if (> total-multiplier MAX_IMPACT_MULTIPLIER)
            MAX_IMPACT_MULTIPLIER
            total-multiplier
        )
    )
)

;; ========================================
;; Public Functions - Project Management
;; ========================================

;; Create a new sanitation project
(define-public (create-project
    (project-type uint)
    (region-id uint)
    (name (string-ascii 64))
    (description (string-ascii 256))
    (target-funding uint)
    (beneficiary-count uint)
    (milestone-count uint)
)
    (let
        (
            (project-id (+ (var-get project-nonce) u1))
        )
        ;; Validations
        (asserts! (not (var-get emergency-shutdown)) ERR_EMERGENCY_ACTIVE)
        (asserts! (is-valid-project-type project-type) ERR_INVALID_PROJECT_TYPE)
        (asserts! (> target-funding u0) ERR_INVALID_AMOUNT)
        (asserts! (> region-id u0) ERR_INVALID_REGION)
        (asserts! (> milestone-count u0) ERR_INVALID_MILESTONE)
        
        ;; Create project
        (map-set projects project-id
            {
                creator: tx-sender,
                project-type: project-type,
                region-id: region-id,
                name: name,
                description: description,
                target-funding: target-funding,
                current-funding: u0,
                status: STATUS_PROPOSED,
                beneficiary-count: beneficiary-count,
                milestone-count: milestone-count,
                completed-milestones: u0,
                created-at: stacks-block-height,
                funded-at: u0,
                completed-at: u0,
                impact-score: u0,
                validator-count: u0
            }
        )
        
        ;; Update nonce
        (var-set project-nonce project-id)
        
        ;; Update regional stats
        (update-regional-stats region-id u0 u0 false)
        
        (ok project-id)
    )
)

;; Add milestone to project
(define-public (add-milestone
    (project-id uint)
    (milestone-id uint)
    (description (string-ascii 128))
    (funding-percentage uint)
)
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
        )
        ;; Validations
        (asserts! (is-eq (get creator project) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status project) STATUS_PROPOSED) ERR_PROJECT_FUNDED)
        (asserts! (<= milestone-id (get milestone-count project)) ERR_INVALID_MILESTONE)
        (asserts! (<= funding-percentage u100) ERR_INVALID_AMOUNT)
        
        ;; Create milestone
        (map-set milestones
            { project-id: project-id, milestone-id: milestone-id }
            {
                description: description,
                funding-percentage: funding-percentage,
                required-validators: VALIDATION_QUORUM,
                validation-count: u0,
                rejection-count: u0,
                is-completed: false,
                completed-at: u0,
                voting-deadline: u0,
                funds-released: u0
            }
        )
        
        (ok true)
    )
)

;; Fund a project and receive impact bond
(define-public (fund-project (project-id uint) (amount uint))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
            (current-funding (get current-funding project))
            (target-funding (get target-funding project))
            (new-funding (+ current-funding amount))
            (protocol-fee (calculate-protocol-fee amount))
            (net-amount (- amount protocol-fee))
            (bond-id (+ (var-get bond-nonce) u1))
        )
        ;; Validations
        (asserts! (not (var-get emergency-shutdown)) ERR_EMERGENCY_ACTIVE)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (or (is-eq (get status project) STATUS_PROPOSED) (is-eq (get status project) STATUS_FUNDING)) ERR_PROJECT_INACTIVE)
        
        ;; Transfer funds
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update protocol treasury
        (var-set protocol-treasury (+ (var-get protocol-treasury) protocol-fee))
        
        ;; Create impact bond for funder
        (map-set impact-bonds bond-id
            {
                holder: tx-sender,
                project-id: project-id,
                principal-amount: net-amount,
                expected-yield: (calculate-bond-yield net-amount u50), ;; Base 50% impact assumption
                maturity-block: (+ stacks-block-height IMPACT_BOND_DURATION),
                impact-multiplier: IMPACT_MULTIPLIER_BASE,
                is-redeemed: false,
                created-at: stacks-block-height
            }
        )
        
        ;; Update bond nonce
        (var-set bond-nonce bond-id)
        
        ;; Record funder contribution
        (map-set project-funders
            { project-id: project-id, funder: tx-sender }
            {
                amount: net-amount,
                funded-at: stacks-block-height,
                impact-bond-id: (some bond-id),
                rewards-claimed: false
            }
        )
        
        ;; Update project funding status
        (map-set projects project-id
            (merge project {
                current-funding: (+ current-funding net-amount),
                status: (if (>= (+ current-funding net-amount) target-funding) STATUS_ACTIVE STATUS_FUNDING),
                funded-at: (if (>= (+ current-funding net-amount) target-funding) stacks-block-height (get funded-at project))
            })
        )
        
        ;; Update global stats
        (var-set total-funded (+ (var-get total-funded) net-amount))
        
        ;; Update funder portfolio
        (update-funder-portfolio tx-sender net-amount u0)
        
        (ok bond-id)
    )
)

;; ========================================
;; Public Functions - Validation System
;; ========================================

;; Register as validator
(define-public (register-validator)
    (begin
        (asserts! (not (var-get emergency-shutdown)) ERR_EMERGENCY_ACTIVE)
        (asserts! (is-none (map-get? validators tx-sender)) ERR_ALREADY_VALIDATED)
        
        ;; Transfer stake
        (try! (stx-transfer? VALIDATOR_STAKE_AMOUNT tx-sender (as-contract tx-sender)))
        
        ;; Register validator
        (map-set validators tx-sender
            {
                stake-amount: VALIDATOR_STAKE_AMOUNT,
                projects-validated: u0,
                successful-validations: u0,
                reputation-score: u100,
                registered-at: stacks-block-height,
                is-active: true,
                last-validation: u0,
                slashed-amount: u0
            }
        )
        
        (ok true)
    )
)

;; Validate milestone completion
(define-public (validate-milestone
    (project-id uint)
    (milestone-id uint)
    (approved bool)
    (evidence-hash (buff 32))
    (impact-assessment uint)
)
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
            (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) ERR_MILESTONE_NOT_FOUND))
            (validator (unwrap! (map-get? validators tx-sender) ERR_NOT_VALIDATOR))
        )
        ;; Validations
        (asserts! (not (var-get emergency-shutdown)) ERR_EMERGENCY_ACTIVE)
        (asserts! (get is-active validator) ERR_NOT_VALIDATOR)
        (asserts! (is-eq (get status project) STATUS_ACTIVE) ERR_PROJECT_INACTIVE)
        (asserts! (not (get is-completed milestone)) ERR_MILESTONE_ALREADY_COMPLETED)
        (asserts! (<= impact-assessment u100) ERR_INVALID_IMPACT_SCORE)
        (asserts! (is-none (map-get? milestone-validations { project-id: project-id, milestone-id: milestone-id, validator: tx-sender })) ERR_ALREADY_VALIDATED)
        
        ;; Record validation
        (map-set milestone-validations
            { project-id: project-id, milestone-id: milestone-id, validator: tx-sender }
            {
                approved: approved,
                evidence-hash: evidence-hash,
                validated-at: stacks-block-height,
                impact-assessment: impact-assessment
            }
        )
        
        ;; Update milestone counts
        (let
            (
                (new-validation-count (if approved (+ (get validation-count milestone) u1) (get validation-count milestone)))
                (new-rejection-count (if approved (get rejection-count milestone) (+ (get rejection-count milestone) u1)))
            )
            (map-set milestones
                { project-id: project-id, milestone-id: milestone-id }
                (merge milestone {
                    validation-count: new-validation-count,
                    rejection-count: new-rejection-count,
                    voting-deadline: (if (is-eq (get voting-deadline milestone) u0)
                        (+ stacks-block-height MILESTONE_VOTING_PERIOD)
                        (get voting-deadline milestone)
                    )
                })
            )
        )
        
        ;; Update validator stats
        (map-set validators tx-sender
            (merge validator {
                projects-validated: (+ (get projects-validated validator) u1),
                last-validation: stacks-block-height
            })
        )
        
        (ok true)
    )
)

;; Complete milestone and release funds
(define-public (complete-milestone (project-id uint) (milestone-id uint))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
            (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) ERR_MILESTONE_NOT_FOUND))
        )
        ;; Validations
        (asserts! (is-eq (get creator project) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (not (get is-completed milestone)) ERR_MILESTONE_ALREADY_COMPLETED)
        (asserts! (>= (get validation-count milestone) (get required-validators milestone)) ERR_QUORUM_NOT_MET)
        (asserts! (> (get validation-count milestone) (get rejection-count milestone)) ERR_VALIDATION_PENDING)
        
        ;; Calculate funds to release
        (let
            (
                (funds-to-release (/ (* (get current-funding project) (get funding-percentage milestone)) u100))
                (new-completed-milestones (+ (get completed-milestones project) u1))
            )
            ;; Transfer funds to project creator
            (try! (as-contract (stx-transfer? funds-to-release tx-sender (get creator project))))
            
            ;; Update milestone
            (map-set milestones
                { project-id: project-id, milestone-id: milestone-id }
                (merge milestone {
                    is-completed: true,
                    completed-at: stacks-block-height,
                    funds-released: funds-to-release
                })
            )
            
            ;; Update project
            (map-set projects project-id
                (merge project {
                    completed-milestones: new-completed-milestones,
                    status: (if (is-eq new-completed-milestones (get milestone-count project)) STATUS_COMPLETED (get status project)),
                    completed-at: (if (is-eq new-completed-milestones (get milestone-count project)) stacks-block-height (get completed-at project))
                })
            )
            
            ;; Update global stats if project completed
            (if (is-eq new-completed-milestones (get milestone-count project))
                (begin
                    (var-set total-projects-completed (+ (var-get total-projects-completed) u1))
                    (var-set total-beneficiaries (+ (var-get total-beneficiaries) (get beneficiary-count project)))
                    true
                )
                false
            )
            
            (ok funds-to-release)
        )
    )
)

;; ========================================
;; Public Functions - Impact Bonds
;; ========================================

;; Redeem matured impact bond
(define-public (redeem-impact-bond (bond-id uint))
    (let
        (
            (bond (unwrap! (map-get? impact-bonds bond-id) ERR_BOND_NOT_FOUND))
            (project (unwrap! (map-get? projects (get project-id bond)) ERR_PROJECT_NOT_FOUND))
        )
        ;; Validations
        (asserts! (is-eq (get holder bond) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (not (get is-redeemed bond)) ERR_ALREADY_CLAIMED)
        (asserts! (>= stacks-block-height (get maturity-block bond)) ERR_BOND_NOT_MATURED)
        
        ;; Calculate final payout based on actual project impact
        (let
            (
                (actual-multiplier (calculate-impact-multiplier 
                    (get beneficiary-count project)
                    (if (> (get completed-at project) u0)
                        (- (get completed-at project) (get funded-at project))
                        IMPACT_BOND_DURATION
                    )
                    IMPACT_BOND_DURATION
                ))
                (adjusted-yield (/ (* (get expected-yield bond) actual-multiplier) IMPACT_MULTIPLIER_BASE))
                (total-payout (+ (get principal-amount bond) adjusted-yield))
            )
            ;; Transfer payout
            (try! (as-contract (stx-transfer? total-payout tx-sender (get holder bond))))
            
            ;; Mark bond as redeemed
            (map-set impact-bonds bond-id
                (merge bond {
                    is-redeemed: true,
                    impact-multiplier: actual-multiplier
                })
            )
            
            ;; Update funder portfolio
            (let
                (
                    (portfolio (default-to
                        {
                            total-funded: u0,
                            projects-funded: u0,
                            total-impact-generated: u0,
                            bonds-held: u0,
                            rewards-earned: u0
                        }
                        (map-get? funder-portfolios tx-sender)
                    ))
                )
                (map-set funder-portfolios tx-sender
                    (merge portfolio {
                        rewards-earned: (+ (get rewards-earned portfolio) adjusted-yield),
                        total-impact-generated: (+ (get total-impact-generated portfolio) (get beneficiary-count project))
                    })
                )
            )
            
            (ok total-payout)
        )
    )
)

;; Transfer impact bond
(define-public (transfer-impact-bond (bond-id uint) (recipient principal))
    (let
        (
            (bond (unwrap! (map-get? impact-bonds bond-id) ERR_BOND_NOT_FOUND))
        )
        ;; Validations
        (asserts! (is-eq (get holder bond) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (not (get is-redeemed bond)) ERR_ALREADY_CLAIMED)
        
        ;; Transfer bond
        (map-set impact-bonds bond-id
            (merge bond {
                holder: recipient
            })
        )
        
        (ok true)
    )
)

;; ========================================
;; Public Functions - Governance
;; ========================================

;; Vote on project approval (for community governance)
(define-public (vote-on-project (project-id uint) (approve bool))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
        )
        ;; Validations
        (asserts! (is-eq (get status project) STATUS_PROPOSED) ERR_PROJECT_FUNDED)
        (asserts! (is-none (map-get? project-votes { project-id: project-id, voter: tx-sender })) ERR_ALREADY_VOTED)
        
        ;; Record vote
        (map-set project-votes
            { project-id: project-id, voter: tx-sender }
            {
                vote-type: (if approve u1 u0),
                voted-at: stacks-block-height
            }
        )
        
        (ok true)
    )
)

;; Update project impact score (validator consensus)
(define-public (update-impact-score (project-id uint) (new-score uint))
    (let
        (
            (project (unwrap! (map-get? projects project-id) ERR_PROJECT_NOT_FOUND))
            (validator (unwrap! (map-get? validators tx-sender) ERR_NOT_VALIDATOR))
        )
        ;; Validations
        (asserts! (get is-active validator) ERR_NOT_VALIDATOR)
        (asserts! (<= new-score u100) ERR_INVALID_IMPACT_SCORE)
        
        ;; Update score (simplified - in production would use weighted average)
        (map-set projects project-id
            (merge project {
                impact-score: new-score,
                validator-count: (+ (get validator-count project) u1)
            })
        )
        
        (ok true)
    )
)

;; ========================================
;; Admin Functions
;; ========================================

;; Emergency shutdown
(define-public (trigger-emergency-shutdown)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set emergency-shutdown true)
        (ok true)
    )
)

;; Resume operations
(define-public (resume-operations)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set emergency-shutdown false)
        (ok true)
    )
)

;; Withdraw protocol fees
(define-public (withdraw-protocol-fees (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= amount (var-get protocol-treasury)) ERR_INSUFFICIENT_FUNDS)
        
        (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
        (var-set protocol-treasury (- (var-get protocol-treasury) amount))
        
        (ok amount)
    )
)

;; Slash validator for misconduct
(define-public (slash-validator (validator-address principal) (slash-amount uint))
    (let
        (
            (validator (unwrap! (map-get? validators validator-address) ERR_NOT_VALIDATOR))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= slash-amount (get stake-amount validator)) ERR_INSUFFICIENT_FUNDS)
        
        ;; Update validator record
        (map-set validators validator-address
            (merge validator {
                stake-amount: (- (get stake-amount validator) slash-amount),
                slashed-amount: (+ (get slashed-amount validator) slash-amount),
                reputation-score: (if (> (get reputation-score validator) u10)
                    (- (get reputation-score validator) u10)
                    u0
                ),
                is-active: (if (< (- (get stake-amount validator) slash-amount) (/ VALIDATOR_STAKE_AMOUNT u2))
                    false
                    (get is-active validator)
                )
            })
        )
        
        ;; Add slashed amount to treasury
        (var-set protocol-treasury (+ (var-get protocol-treasury) slash-amount))
        
        (ok true)
    )
)

;; ========================================
;; Read-Only Functions
;; ========================================

;; Get project details
(define-read-only (get-project (project-id uint))
    (map-get? projects project-id)
)

;; Get milestone details
(define-read-only (get-milestone (project-id uint) (milestone-id uint))
    (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

;; Get impact bond details
(define-read-only (get-impact-bond (bond-id uint))
    (map-get? impact-bonds bond-id)
)

;; Get validator details
(define-read-only (get-validator (validator-address principal))
    (map-get? validators validator-address)
)

;; Get funder contribution
(define-read-only (get-funder-contribution (project-id uint) (funder principal))
    (map-get? project-funders { project-id: project-id, funder: funder })
)

;; Get funder portfolio
(define-read-only (get-funder-portfolio (funder principal))
    (map-get? funder-portfolios funder)
)

;; Get regional impact
(define-read-only (get-regional-impact (region-id uint))
    (map-get? regional-impact region-id)
)

;; Get protocol statistics
(define-read-only (get-protocol-stats)
    {
        total-funded: (var-get total-funded),
        total-projects: (var-get project-nonce),
        completed-projects: (var-get total-projects-completed),
        total-beneficiaries: (var-get total-beneficiaries),
        treasury-balance: (var-get protocol-treasury),
        total-bonds-issued: (var-get bond-nonce)
    }
)

;; Check if validator can validate
(define-read-only (can-validate (validator-address principal))
    (match (map-get? validators validator-address)
        validator (get is-active validator)
        false
    )
)

;; Calculate current bond value
(define-read-only (get-bond-value (bond-id uint))
    (match (map-get? impact-bonds bond-id)
        bond 
        (let
            (
                (project (unwrap! (map-get? projects (get project-id bond)) (err u0)))
                (multiplier (calculate-impact-multiplier 
                    (get beneficiary-count project)
                    (if (> (get completed-at project) u0)
                        (- (get completed-at project) (get funded-at project))
                        (- stacks-block-height (get created-at bond))
                    )
                    IMPACT_BOND_DURATION
                ))
            )
            (ok (+ (get principal-amount bond) (/ (* (get expected-yield bond) multiplier) IMPACT_MULTIPLIER_BASE)))
        )
        (err u0)
    )
)

;; Get milestone validation status
(define-read-only (get-milestone-validation (project-id uint) (milestone-id uint) (validator principal))
    (map-get? milestone-validations { project-id: project-id, milestone-id: milestone-id, validator: validator })
)

;; Check project funding progress
(define-read-only (get-funding-progress (project-id uint))
    (match (map-get? projects project-id)
        project
        (ok {
            current: (get current-funding project),
            target: (get target-funding project),
            percentage: (/ (* (get current-funding project) u100) (get target-funding project))
        })
        (err u0)
    )
)

;; Get emergency status
(define-read-only (get-emergency-status)
    (ok (var-get emergency-shutdown))
)