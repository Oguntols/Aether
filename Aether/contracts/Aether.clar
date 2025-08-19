;; Aether - Advanced Certificate Management Subsidiary Contract
;; Extends STXCertify with specialized certification workflows and analytics

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-CERTIFICATE-NOT-FOUND (err u301))
(define-constant ERR-INVALID-PATHWAY (err u302))
(define-constant ERR-PATHWAY-NOT-FOUND (err u303))
(define-constant ERR-INVALID-PREREQUISITE (err u304))
(define-constant ERR-PREREQUISITE-NOT-MET (err u305))
(define-constant ERR-INVALID-BATCH-SIZE (err u306))
(define-constant ERR-BATCH-PROCESSING-FAILED (err u307))
(define-constant ERR-INVALID-ANALYTICS-PERIOD (err u308))
(define-constant ERR-CREDENTIAL-ALREADY-EXISTS (err u309))
(define-constant ERR-INVALID-ENDORSEMENT (err u310))

;; Contract owner and main STXCertify contract
(define-constant CONTRACT-OWNER tx-sender)
(define-constant STXCERTIFY-CONTRACT .stxcertify-platform)

;; Certificate pathway levels
(define-constant PATHWAY-FOUNDATION u1)
(define-constant PATHWAY-SPECIALIZATION u2)
(define-constant PATHWAY-MASTERY u3)
(define-constant PATHWAY-LEADERSHIP u4)

;; Batch processing constants
(define-constant MAX-BATCH-SIZE u50)
(define-constant MIN-BATCH-SIZE u1)

;; Learning pathways - structured certification sequences
(define-map learning-pathways
  { pathway-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    level: uint,
    prerequisites: (list 10 uint), ;; Required pathway IDs
    certificate-sequence: (list 20 uint), ;; Template IDs in order
    estimated-duration: uint, ;; in blocks
    difficulty-rating: uint, ;; 1-10 scale
    created-by: principal,
    created-at: uint,
    is-active: bool
  }
)

;; User pathway progress tracking
(define-map pathway-progress
  { user: principal, pathway-id: uint }
  {
    started-at: uint,
    current-step: uint,
    completed-certificates: (list 20 uint),
    progress-percentage: uint,
    estimated-completion: uint,
    last-updated: uint,
    status: uint ;; 1=in-progress, 2=completed, 3=paused
  }
)

;; Batch certificate operations for institutions
(define-map batch-operations
  { batch-id: uint }
  {
    institution: principal,
    template-id: uint,
    recipients: (list 50 principal),
    processing-status: uint, ;; 1=pending, 2=processing, 3=completed, 4=failed
    certificates-issued: uint,
    initiated-at: uint,
    completed-at: (optional uint),
    metadata: (string-ascii 200)
  }
)

;; Certificate endorsements - peer validation system
(define-map certificate-endorsements
  { certificate-id: uint, endorser: principal }
  {
    endorsement-type: uint, ;; 1=skill-validation, 2=work-quality, 3=peer-review
    rating: uint, ;; 1-5 scale
    comments: (string-ascii 300),
    endorsed-at: uint,
    is-verified: bool
  }
)

;; Analytics and insights storage
(define-map certificate-analytics
  { period: (string-ascii 20), metric-type: (string-ascii 50) }
  {
    value: uint,
    trend: int, ;; positive/negative change
    last-calculated: uint,
    data-points: (list 30 uint) ;; historical values
  }
)

;; Micro-credentials for skill granularity
(define-map micro-credentials
  { credential-id: uint }
  {
    skill-name: (string-ascii 100),
    skill-category: (string-ascii 50),
    competency-level: uint, ;; 1-5 scale
    holder: principal,
    issuer: principal,
    evidence-hash: (string-ascii 64),
    issued-at: uint,
    expires-at: (optional uint),
    parent-certificate: (optional uint)
  }
)

;; Professional development tracking
(define-map professional-development
  { user: principal }
  {
    total-certificates: uint,
    completed-pathways: uint,
    skill-diversity-score: uint, ;; calculated metric
    learning-velocity: uint, ;; certs per time period
    endorsement-score: uint,
    last-activity: uint,
    career-stage: uint ;; 1=entry, 2=mid, 3=senior, 4=expert
  }
)

;; Data variables
(define-data-var total-pathways uint u0)
(define-data-var total-batch-operations uint u0)
(define-data-var total-endorsements uint u0)
(define-data-var total-micro-credentials uint u0)
(define-data-var next-pathway-id uint u1)
(define-data-var next-batch-id uint u1)
(define-data-var next-credential-id uint u1)

;; Create a new learning pathway
(define-public (create-learning-pathway
  (name (string-ascii 100))
  (description (string-ascii 500))
  (level uint)
  (prerequisites (list 10 uint))
  (certificate-sequence (list 20 uint))
  (estimated-duration uint)
  (difficulty-rating uint))
  (let
    (
      (pathway-id (var-get next-pathway-id))
    )
    ;; Validate inputs
    (asserts! (and (>= level PATHWAY-FOUNDATION) (<= level PATHWAY-LEADERSHIP)) ERR-INVALID-PATHWAY)
    (asserts! (and (>= difficulty-rating u1) (<= difficulty-rating u10)) ERR-INVALID-PATHWAY)
    (asserts! (> estimated-duration u0) ERR-INVALID-PATHWAY)
    (asserts! (> (len certificate-sequence) u0) ERR-INVALID-PATHWAY)
    
    ;; Validate prerequisites exist
    (asserts! (validate-prerequisites prerequisites) ERR-INVALID-PREREQUISITE)
    
    ;; Create pathway
    (map-set learning-pathways
      { pathway-id: pathway-id }
      {
        name: name,
        description: description,
        level: level,
        prerequisites: prerequisites,
        certificate-sequence: certificate-sequence,
        estimated-duration: estimated-duration,
        difficulty-rating: difficulty-rating,
        created-by: tx-sender,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    
    ;; Update counters
    (var-set next-pathway-id (+ pathway-id u1))
    (var-set total-pathways (+ (var-get total-pathways) u1))
    
    (ok pathway-id)
  )
)

;; Enroll user in a learning pathway
(define-public (enroll-in-pathway (pathway-id uint))
  (let
    (
      (pathway (unwrap! (map-get? learning-pathways { pathway-id: pathway-id }) ERR-PATHWAY-NOT-FOUND))
      (existing-progress (map-get? pathway-progress { user: tx-sender, pathway-id: pathway-id }))
    )
    ;; Check pathway is active
    (asserts! (get is-active pathway) ERR-PATHWAY-NOT-FOUND)
    
    ;; Check user isn't already enrolled
    (asserts! (is-none existing-progress) ERR-CREDENTIAL-ALREADY-EXISTS)
    
    ;; Validate prerequisites are met
    (asserts! (check-pathway-prerequisites tx-sender (get prerequisites pathway)) ERR-PREREQUISITE-NOT-MET)
    
    ;; Create progress entry
    (map-set pathway-progress
      { user: tx-sender, pathway-id: pathway-id }
      {
        started-at: stacks-block-height,
        current-step: u0,
        completed-certificates: (list),
        progress-percentage: u0,
        estimated-completion: (+ stacks-block-height (get estimated-duration pathway)),
        last-updated: stacks-block-height,
        status: u1
      }
    )
    
    (ok true)
  )
)

;; Update pathway progress when certificate is earned
(define-public (update-pathway-progress (pathway-id uint) (certificate-id uint))
  (let
    (
      (pathway (unwrap! (map-get? learning-pathways { pathway-id: pathway-id }) ERR-PATHWAY-NOT-FOUND))
      (progress (unwrap! (map-get? pathway-progress { user: tx-sender, pathway-id: pathway-id }) ERR-CERTIFICATE-NOT-FOUND))
      (sequence (get certificate-sequence pathway))
      (completed-certs (get completed-certificates progress))
      (new-completed (unwrap! (as-max-len? (append completed-certs certificate-id) u20) ERR-INVALID-PATHWAY))
      (new-progress (calculate-progress-percentage (len new-completed) (len sequence)))
      (new-step (+ (get current-step progress) u1))
    )
    ;; Validate certificate belongs to this pathway
    (asserts! (is-some (index-of sequence certificate-id)) ERR-INVALID-PATHWAY)
    
    ;; Update progress
    (map-set pathway-progress
      { user: tx-sender, pathway-id: pathway-id }
      (merge progress {
        current-step: new-step,
        completed-certificates: new-completed,
        progress-percentage: new-progress,
        last-updated: stacks-block-height,
        status: (if (is-eq new-progress u100) u2 u1)
      })
    )
    
    ;; Update professional development if pathway completed
    (if (is-eq new-progress u100)
      (update-professional-development tx-sender)
      (ok true)
    )
  )
)

;; Batch certificate issuance for institutions
(define-public (initiate-batch-issuance
  (template-id uint)
  (recipients (list 50 principal))
  (metadata (string-ascii 200)))
  (let
    (
      (batch-id (var-get next-batch-id))
      (batch-size (len recipients))
    )
    ;; Validate batch size
    (asserts! (and (>= batch-size MIN-BATCH-SIZE) (<= batch-size MAX-BATCH-SIZE)) ERR-INVALID-BATCH-SIZE)
    
    ;; Create batch operation
    (map-set batch-operations
      { batch-id: batch-id }
      {
        institution: tx-sender,
        template-id: template-id,
        recipients: recipients,
        processing-status: u1,
        certificates-issued: u0,
        initiated-at: stacks-block-height,
        completed-at: none,
        metadata: metadata
      }
    )
    
    ;; Update counters
    (var-set next-batch-id (+ batch-id u1))
    (var-set total-batch-operations (+ (var-get total-batch-operations) u1))
    
    (ok batch-id)
  )
)

;; Process batch certificate issuance (would be called by automated system)
(define-public (process-batch-certificates (batch-id uint))
  (let
    (
      (batch (unwrap! (map-get? batch-operations { batch-id: batch-id }) ERR-CERTIFICATE-NOT-FOUND))
    )
    ;; Only institution can process their own batch
    (asserts! (is-eq tx-sender (get institution batch)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get processing-status batch) u1) ERR-BATCH-PROCESSING-FAILED)
    
    ;; Update status to processing
    (map-set batch-operations
      { batch-id: batch-id }
      (merge batch {
        processing-status: u2,
        certificates-issued: (len (get recipients batch)),
        completed-at: (some stacks-block-height)
      })
    )
    
    ;; In production, this would trigger individual certificate issuance
    ;; For now, mark as completed
    (map-set batch-operations
      { batch-id: batch-id }
      (merge batch { processing-status: u3 })
    )
    
    (ok true)
  )
)

;; Add endorsement to a certificate
(define-public (endorse-certificate
  (certificate-id uint)
  (endorsement-type uint)
  (rating uint)
  (comments (string-ascii 300)))
  (begin
    ;; Validate inputs
    (asserts! (and (>= endorsement-type u1) (<= endorsement-type u3)) ERR-INVALID-ENDORSEMENT)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-ENDORSEMENT)
    
    ;; Create endorsement
    (map-set certificate-endorsements
      { certificate-id: certificate-id, endorser: tx-sender }
      {
        endorsement-type: endorsement-type,
        rating: rating,
        comments: comments,
        endorsed-at: stacks-block-height,
        is-verified: false
      }
    )
    
    ;; Update counter
    (var-set total-endorsements (+ (var-get total-endorsements) u1))
    
    (ok true)
  )
)

;; Issue micro-credential
(define-public (issue-micro-credential
  (skill-name (string-ascii 100))
  (skill-category (string-ascii 50))
  (competency-level uint)
  (holder principal)
  (evidence-hash (string-ascii 64))
  (expires-at (optional uint))
  (parent-certificate (optional uint)))
  (let
    (
      (credential-id (var-get next-credential-id))
    )
    ;; Validate inputs
    (asserts! (and (>= competency-level u1) (<= competency-level u5)) ERR-INVALID-ENDORSEMENT)
    
    ;; Create micro-credential
    (map-set micro-credentials
      { credential-id: credential-id }
      {
        skill-name: skill-name,
        skill-category: skill-category,
        competency-level: competency-level,
        holder: holder,
        issuer: tx-sender,
        evidence-hash: evidence-hash,
        issued-at: stacks-block-height,
        expires-at: expires-at,
        parent-certificate: parent-certificate
      }
    )
    
    ;; Update counters
    (var-set next-credential-id (+ credential-id u1))
    (var-set total-micro-credentials (+ (var-get total-micro-credentials) u1))
    
    (ok credential-id)
  )
)

;; Calculate and store analytics
(define-public (calculate-period-analytics (period (string-ascii 20)) (metric-type (string-ascii 50)))
  (let
    (
      (current-value (get-metric-value metric-type))
      (existing-analytics (map-get? certificate-analytics { period: period, metric-type: metric-type }))
      (trend-calculation (calculate-trend existing-analytics current-value))
    )
    ;; Store analytics
    (map-set certificate-analytics
      { period: period, metric-type: metric-type }
      {
        value: current-value,
        trend: trend-calculation,
        last-calculated: stacks-block-height,
        data-points: (update-data-points existing-analytics current-value)
      }
    )
    
    (ok true)
  )
)

;; Private helper functions

;; Validate that all prerequisite pathways exist
(define-private (validate-prerequisites (prerequisites (list 10 uint)))
  (fold validate-single-prerequisite prerequisites true)
)

(define-private (validate-single-prerequisite (prerequisite-id uint) (acc bool))
  (and acc (is-some (map-get? learning-pathways { pathway-id: prerequisite-id })))
)

;; Check if user has completed prerequisite pathways
(define-private (check-pathway-prerequisites (user principal) (prerequisites (list 10 uint)))
  (fold check-single-prerequisite prerequisites true)
)

(define-private (check-single-prerequisite (prerequisite-id uint) (acc bool))
  (let
    (
      (progress (map-get? pathway-progress { user: tx-sender, pathway-id: prerequisite-id }))
    )
    (and acc 
         (is-some progress)
         (is-eq (get status (unwrap-panic progress)) u2)) ;; completed
  )
)

;; Calculate progress percentage
(define-private (calculate-progress-percentage (completed uint) (total uint))
  (if (> total u0)
    (/ (* completed u100) total)
    u0
  )
)

;; Update professional development metrics
(define-private (update-professional-development (user principal))
  (let
    (
      (current-dev (default-to 
        { total-certificates: u0, completed-pathways: u0, skill-diversity-score: u0,
          learning-velocity: u0, endorsement-score: u0, last-activity: u0, career-stage: u1 }
        (map-get? professional-development { user: user })))
    )
    (map-set professional-development
      { user: user }
      (merge current-dev {
        completed-pathways: (+ (get completed-pathways current-dev) u1),
        last-activity: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Get metric value for analytics
(define-private (get-metric-value (metric-type (string-ascii 50)))
  (if (is-eq metric-type "total-certificates")
    (var-get total-micro-credentials)
    (if (is-eq metric-type "total-pathways")
      (var-get total-pathways)
      (var-get total-endorsements)
    )
  )
)

;; Calculate trend for analytics
(define-private (calculate-trend (existing-analytics (optional { value: uint, trend: int, last-calculated: uint, data-points: (list 30 uint) })) (current-value uint))
  (match existing-analytics
    analytics (if (> current-value (get value analytics)) 1 -1)
    0
  )
)

;; Update data points for analytics
(define-private (update-data-points (existing-analytics (optional { value: uint, trend: int, last-calculated: uint, data-points: (list 30 uint) })) (new-value uint))
  (match existing-analytics
    analytics (unwrap! (as-max-len? (append (get data-points analytics) new-value) u30) (list))
    (list new-value)
  )
)

;; Read-only functions

;; Get learning pathway details
(define-read-only (get-learning-pathway (pathway-id uint))
  (map-get? learning-pathways { pathway-id: pathway-id })
)

;; Get user's pathway progress
(define-read-only (get-pathway-progress (user principal) (pathway-id uint))
  (map-get? pathway-progress { user: user, pathway-id: pathway-id })
)

;; Get batch operation details
(define-read-only (get-batch-operation (batch-id uint))
  (map-get? batch-operations { batch-id: batch-id })
)

;; Get certificate endorsements
(define-read-only (get-certificate-endorsements (certificate-id uint))
  ;; In production, this would return a list of endorsements
  ;; For now, return placeholder
  (ok "Endorsements would be aggregated here")
)

;; Get micro-credential details
(define-read-only (get-micro-credential (credential-id uint))
  (map-get? micro-credentials { credential-id: credential-id })
)

;; Get user's professional development profile
(define-read-only (get-professional-development (user principal))
  (map-get? professional-development { user: user })
)

;; Get analytics for a period and metric
(define-read-only (get-analytics (period (string-ascii 20)) (metric-type (string-ascii 50)))
  (map-get? certificate-analytics { period: period, metric-type: metric-type })
)

;; Get platform statistics
(define-read-only (get-aether-stats)
  {
    total-pathways: (var-get total-pathways),
    total-batch-operations: (var-get total-batch-operations),
    total-endorsements: (var-get total-endorsements),
    total-micro-credentials: (var-get total-micro-credentials),
    next-pathway-id: (var-get next-pathway-id),
    next-batch-id: (var-get next-batch-id),
    next-credential-id: (var-get next-credential-id)
  }
)

;; Check if user can enroll in pathway
(define-read-only (can-enroll-in-pathway (user principal) (pathway-id uint))
  (match (map-get? learning-pathways { pathway-id: pathway-id })
    pathway (and (get is-active pathway)
                 (is-none (map-get? pathway-progress { user: user, pathway-id: pathway-id }))
                 (check-pathway-prerequisites user (get prerequisites pathway)))
    false
  )
)

;; Get user's active pathways
(define-read-only (get-user-active-pathways (user principal))
  ;; In production, this would iterate through user's pathways
  ;; For now, return placeholder
  (ok "Active pathways would be listed here")
)

;; Get pathway completion rate
(define-read-only (get-pathway-completion-rate (pathway-id uint))
  ;; In production, this would calculate completion statistics
  ;; For now, return placeholder percentage
  (ok u75)
)