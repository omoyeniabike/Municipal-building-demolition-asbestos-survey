;; Asbestos Survey Coordinator Smart Contract
;; Require pre-demolition surveys, review testing results, coordinate abatement, verify removal, and ensure EPA compliance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-data (err u104))
(define-constant err-survey-required (err u105))
(define-constant err-abatement-required (err u106))
(define-constant err-not-approved (err u107))
(define-constant err-clearance-failed (err u108))

;; Data Variables
(define-data-var building-nonce uint u0)
(define-data-var survey-nonce uint u0)
(define-data-var sample-nonce uint u0)
(define-data-var project-nonce uint u0)
(define-data-var verification-nonce uint u0)
(define-data-var disposal-nonce uint u0)

;; Data Maps

;; Certified Inspectors
(define-map inspectors
  principal
  {
    active: bool,
    license-number: (string-ascii 50),
    certification-date: uint,
    state: (string-ascii 20)
  }
)

;; Buildings Requiring Surveys
(define-map buildings
  uint
  {
    address: (string-ascii 200),
    construction-year: uint,
    building-type: (string-ascii 100),
    demolition-planned: bool,
    survey-required: bool,
    survey-completed: bool,
    survey-id: (optional uint),
    registered-at: uint
  }
)

;; Asbestos Surveys
(define-map surveys
  uint
  {
    building-id: uint,
    inspector: principal,
    survey-date: uint,
    scope: (string-ascii 200),
    samples-collected: uint,
    asbestos-found: bool,
    status: (string-ascii 20),
    approved: bool
  }
)

;; Test Samples
(define-map samples
  uint
  {
    survey-id: uint,
    location: (string-ascii 100),
    material-type: (string-ascii 100),
    asbestos-present: bool,
    asbestos-type: (optional (string-ascii 50)),
    concentration: uint,
    friable: bool,
    lab-id: (string-ascii 50),
    analysis-date: uint
  }
)

;; Abatement Contractors
(define-map contractors
  principal
  {
    active: bool,
    business-name: (string-ascii 100),
    license-number: (string-ascii 50),
    insurance-verified: bool,
    registration-date: uint
  }
)

;; Abatement Projects
(define-map abatement-projects
  uint
  {
    building-id: uint,
    survey-id: uint,
    contractor: principal,
    start-date: uint,
    estimated-completion: uint,
    removal-quantity: uint,
    status: (string-ascii 20),
    clearance-required: bool
  }
)

;; Removal Verifications
(define-map verifications
  uint
  {
    project-id: uint,
    clearance-inspector: principal,
    inspection-date: uint,
    air-monitoring-passed: bool,
    visual-inspection-passed: bool,
    clearance-granted: bool,
    certificate-issued: bool,
    notes: (string-ascii 200)
  }
)

;; Disposal Records
(define-map disposals
  uint
  {
    project-id: uint,
    waste-quantity: uint,
    disposal-facility: (string-ascii 100),
    manifest-number: (string-ascii 50),
    disposal-date: uint,
    epa-approved: bool,
    documented-by: principal
  }
)

;; EPA Notifications
(define-map epa-notifications
  uint
  {
    notification-type: (string-ascii 50),
    building-id: uint,
    project-id: (optional uint),
    submission-date: uint,
    agency: (string-ascii 50),
    confirmation-number: (string-ascii 50),
    submitted-by: principal
  }
)

(define-map notification-nonce
  uint
  uint
)

;; Disposal Facilities
(define-map approved-facilities
  (string-ascii 100)
  {
    epa-approved: bool,
    facility-type: (string-ascii 50),
    address: (string-ascii 200),
    approval-date: uint
  }
)

;; Read-Only Functions

(define-read-only (get-building (building-id uint))
  (map-get? buildings building-id)
)

(define-read-only (get-survey (survey-id uint))
  (map-get? surveys survey-id)
)

(define-read-only (get-sample (sample-id uint))
  (map-get? samples sample-id)
)

(define-read-only (get-contractor (contractor principal))
  (map-get? contractors contractor)
)

(define-read-only (get-project (project-id uint))
  (map-get? abatement-projects project-id)
)

(define-read-only (get-verification (verification-id uint))
  (map-get? verifications verification-id)
)

(define-read-only (get-disposal (disposal-id uint))
  (map-get? disposals disposal-id)
)

(define-read-only (is-inspector (address principal))
  (match (map-get? inspectors address)
    inspector (get active inspector)
    false
  )
)

(define-read-only (is-contractor (address principal))
  (match (map-get? contractors address)
    contractor (get active contractor)
    false
  )
)

(define-read-only (check-survey-status (building-id uint))
  (match (map-get? buildings building-id)
    building
      (get survey-completed building)
    false
  )
)

(define-read-only (is-facility-approved (facility-name (string-ascii 100)))
  (match (map-get? approved-facilities facility-name)
    facility (get epa-approved facility)
    false
  )
)

;; Public Functions

;; Administration Functions

(define-public (register-inspector (inspector-address principal) (license (string-ascii 50)) (state (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? inspectors inspector-address)) err-already-exists)
    (ok (map-set inspectors inspector-address {
      active: true,
      license-number: license,
      certification-date: block-height,
      state: state
    }))
  )
)

(define-public (register-contractor (contractor-address principal) (business-name (string-ascii 100)) (license (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? contractors contractor-address)) err-already-exists)
    (ok (map-set contractors contractor-address {
      active: true,
      business-name: business-name,
      license-number: license,
      insurance-verified: false,
      registration-date: block-height
    }))
  )
)

(define-public (verify-contractor-insurance (contractor-address principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? contractors contractor-address)
      contractor
        (ok (map-set contractors contractor-address (merge contractor { insurance-verified: true })))
      err-not-found
    )
  )
)

(define-public (approve-disposal-facility (facility-name (string-ascii 100)) (facility-type (string-ascii 50)) (address (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set approved-facilities facility-name {
      epa-approved: true,
      facility-type: facility-type,
      address: address,
      approval-date: block-height
    }))
  )
)

;; Survey Management Functions

(define-public (require-survey (address (string-ascii 200)) (construction-year uint) (building-type (string-ascii 100)))
  (let
    (
      (building-id (+ (var-get building-nonce) u1))
    )
    (var-set building-nonce building-id)
    (map-set buildings building-id {
      address: address,
      construction-year: construction-year,
      building-type: building-type,
      demolition-planned: true,
      survey-required: true,
      survey-completed: false,
      survey-id: none,
      registered-at: block-height
    })
    (ok building-id)
  )
)

(define-public (schedule-survey (building-id uint) (scope (string-ascii 200)))
  (begin
    (asserts! (is-inspector tx-sender) err-unauthorized)
    (match (map-get? buildings building-id)
      building
        (let
          (
            (survey-id (+ (var-get survey-nonce) u1))
          )
          (asserts! (get survey-required building) err-invalid-data)
          (var-set survey-nonce survey-id)
          (map-set surveys survey-id {
            building-id: building-id,
            inspector: tx-sender,
            survey-date: block-height,
            scope: scope,
            samples-collected: u0,
            asbestos-found: false,
            status: "scheduled",
            approved: false
          })
          (ok survey-id)
        )
      err-not-found
    )
  )
)

(define-public (record-sample 
  (survey-id uint)
  (location (string-ascii 100))
  (material-type (string-ascii 100))
  (asbestos-present bool)
  (asbestos-type (optional (string-ascii 50)))
  (concentration uint)
  (friable bool)
  (lab-id (string-ascii 50))
)
  (match (map-get? surveys survey-id)
    survey
      (begin
        (asserts! (is-eq tx-sender (get inspector survey)) err-unauthorized)
        (let
          (
            (sample-id (+ (var-get sample-nonce) u1))
          )
          (var-set sample-nonce sample-id)
          (map-set samples sample-id {
            survey-id: survey-id,
            location: location,
            material-type: material-type,
            asbestos-present: asbestos-present,
            asbestos-type: asbestos-type,
            concentration: concentration,
            friable: friable,
            lab-id: lab-id,
            analysis-date: block-height
          })
          ;; Update survey
          (map-set surveys survey-id 
            (merge survey {
              samples-collected: (+ (get samples-collected survey) u1),
              asbestos-found: (or (get asbestos-found survey) asbestos-present)
            })
          )
          (ok sample-id)
        )
      )
    err-not-found
  )
)

(define-public (complete-survey (survey-id uint))
  (match (map-get? surveys survey-id)
    survey
      (begin
        (asserts! (is-eq tx-sender (get inspector survey)) err-unauthorized)
        (map-set surveys survey-id (merge survey { status: "completed" }))
        ;; Update building
        (match (map-get? buildings (get building-id survey))
          building
            (ok (map-set buildings (get building-id survey)
              (merge building {
                survey-completed: true,
                survey-id: (some survey-id)
              })
            ))
          err-not-found
        )
      )
    err-not-found
  )
)

(define-public (approve-survey (survey-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? surveys survey-id)
      survey
        (ok (map-set surveys survey-id (merge survey { approved: true })))
      err-not-found
    )
  )
)

;; Abatement Functions

(define-public (create-abatement-project 
  (building-id uint)
  (survey-id uint)
  (contractor-address principal)
  (estimated-days uint)
  (removal-quantity uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (check-survey-status building-id) err-survey-required)
    (asserts! (is-contractor contractor-address) err-unauthorized)
    (match (map-get? surveys survey-id)
      survey
        (begin
          (asserts! (get asbestos-found survey) err-invalid-data)
          (asserts! (get approved survey) err-not-approved)
          (let
            (
              (project-id (+ (var-get project-nonce) u1))
            )
            (var-set project-nonce project-id)
            (map-set abatement-projects project-id {
              building-id: building-id,
              survey-id: survey-id,
              contractor: contractor-address,
              start-date: block-height,
              estimated-completion: (+ block-height estimated-days),
              removal-quantity: removal-quantity,
              status: "planned",
              clearance-required: true
            })
            (ok project-id)
          )
        )
      err-not-found
    )
  )
)

(define-public (update-project-status (project-id uint) (new-status (string-ascii 20)))
  (match (map-get? abatement-projects project-id)
    project
      (begin
        (asserts! (or (is-eq tx-sender (get contractor project)) (is-eq tx-sender contract-owner)) err-unauthorized)
        (ok (map-set abatement-projects project-id (merge project { status: new-status })))
      )
    err-not-found
  )
)

;; Verification Functions

(define-public (conduct-clearance-test 
  (project-id uint)
  (air-passed bool)
  (visual-passed bool)
  (notes (string-ascii 200))
)
  (begin
    (asserts! (is-inspector tx-sender) err-unauthorized)
    (match (map-get? abatement-projects project-id)
      project
        (let
          (
            (verification-id (+ (var-get verification-nonce) u1))
            (clearance-granted (and air-passed visual-passed))
          )
          (var-set verification-nonce verification-id)
          (map-set verifications verification-id {
            project-id: project-id,
            clearance-inspector: tx-sender,
            inspection-date: block-height,
            air-monitoring-passed: air-passed,
            visual-inspection-passed: visual-passed,
            clearance-granted: clearance-granted,
            certificate-issued: false,
            notes: notes
          })
          (ok verification-id)
        )
      err-not-found
    )
  )
)

(define-public (issue-completion-certificate (verification-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? verifications verification-id)
      verification
        (begin
          (asserts! (get clearance-granted verification) err-clearance-failed)
          (ok (map-set verifications verification-id (merge verification { certificate-issued: true })))
        )
      err-not-found
    )
  )
)

;; Compliance Functions

(define-public (record-disposal 
  (project-id uint)
  (waste-quantity uint)
  (facility-name (string-ascii 100))
  (manifest (string-ascii 50))
)
  (begin
    (asserts! (is-facility-approved facility-name) err-not-approved)
    (match (map-get? abatement-projects project-id)
      project
        (begin
          (asserts! (or (is-eq tx-sender (get contractor project)) (is-eq tx-sender contract-owner)) err-unauthorized)
          (let
            (
              (disposal-id (+ (var-get disposal-nonce) u1))
            )
            (var-set disposal-nonce disposal-id)
            (map-set disposals disposal-id {
              project-id: project-id,
              waste-quantity: waste-quantity,
              disposal-facility: facility-name,
              manifest-number: manifest,
              disposal-date: block-height,
              epa-approved: true,
              documented-by: tx-sender
            })
            (ok disposal-id)
          )
        )
      err-not-found
    )
  )
)

(define-public (submit-epa-notification 
  (notification-type (string-ascii 50))
  (building-id uint)
  (project-id (optional uint))
  (agency (string-ascii 50))
  (confirmation (string-ascii 50))
)
  (let
    (
      (notification-id (default-to u0 (map-get? notification-nonce u0)))
      (new-id (+ notification-id u1))
    )
    (map-set notification-nonce u0 new-id)
    (map-set epa-notifications new-id {
      notification-type: notification-type,
      building-id: building-id,
      project-id: project-id,
      submission-date: block-height,
      agency: agency,
      confirmation-number: confirmation,
      submitted-by: tx-sender
    })
    (ok new-id)
  )
)

