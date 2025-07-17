(define-non-fungible-token attendance-badge uint)

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-student (err u102))
(define-constant err-invalid-class (err u103))
(define-constant err-already-marked (err u104))
(define-constant err-insufficient-attendance (err u105))
(define-constant err-badge-already-claimed (err u106))
(define-constant err-invalid-badge-type (err u107))
(define-constant err-token-not-found (err u108))

(define-data-var next-token-id uint u1)
(define-data-var next-class-id uint u1)
(define-data-var next-student-id uint u1)

(define-map students
    { student-id: uint }
    {
        wallet: principal,
        name: (string-ascii 64),
        registered-at: uint,
        total-attendance: uint,
        active: bool,
    }
)

(define-map student-wallets
    { wallet: principal }
    { student-id: uint }
)

(define-map classes
    { class-id: uint }
    {
        name: (string-ascii 64),
        teacher: principal,
        created-at: uint,
        total-sessions: uint,
        active: bool,
    }
)

(define-map class-attendance
    {
        class-id: uint,
        student-id: uint,
    }
    {
        sessions-attended: uint,
        last-attendance: uint,
        attendance-record: (list 50 uint),
    }
)

(define-map session-attendance
    {
        class-id: uint,
        session-id: uint,
        student-id: uint,
    }
    {
        attended: bool,
        timestamp: uint,
    }
)

(define-map badge-types
    { badge-type: uint }
    {
        name: (string-ascii 64),
        description: (string-ascii 256),
        required-attendance: uint,
        image-uri: (string-ascii 256),
    }
)

(define-map student-badges
    {
        student-id: uint,
        badge-type: uint,
    }
    {
        claimed: bool,
        token-id: uint,
        claimed-at: uint,
    }
)

(define-map token-metadata
    { token-id: uint }
    {
        badge-type: uint,
        student-id: uint,
        class-id: uint,
        issued-at: uint,
        metadata-uri: (string-ascii 256),
    }
)

(define-map teachers
    { teacher: principal }
    {
        authorized: bool,
        added-at: uint,
    }
)

(define-public (get-last-token-id)
    (ok (- (var-get next-token-id) u1))
)

(define-public (get-token-uri (token-id uint))
    (match (map-get? token-metadata { token-id: token-id })
        metadata (ok (some (get metadata-uri metadata)))
        (err err-token-not-found)
    )
)

(define-public (get-owner (token-id uint))
    (ok (nft-get-owner? attendance-badge token-id))
)

(define-public (transfer
        (token-id uint)
        (sender principal)
        (recipient principal)
    )
    (begin
        (asserts! (is-eq tx-sender sender) err-not-authorized)
        (nft-transfer? attendance-badge token-id sender recipient)
    )
)

(define-public (initialize-badge-types)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (try! (create-badge-type u1 "Perfect Attendance" "Awarded for 100% attendance"
            u10 "ipfs://perfect-attendance-badge"
        ))
        (try! (create-badge-type u2 "Regular Attendee" "Awarded for 80% attendance" u8
            "ipfs://regular-attendee-badge"
        ))
        (try! (create-badge-type u3 "Participant" "Awarded for 50% attendance" u5
            "ipfs://participant-badge"
        ))
        (try! (create-badge-type u4 "Early Bird"
            "Awarded for attending first 3 sessions" u3
            "ipfs://early-bird-badge"
        ))
        (ok true)
    )
)

(define-public (authorize-teacher (teacher principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set teachers { teacher: teacher } {
            authorized: true,
            added-at: stacks-block-height,
        })
        (ok true)
    )
)

(define-public (revoke-teacher (teacher principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set teachers { teacher: teacher } {
            authorized: false,
            added-at: stacks-block-height,
        })
        (ok true)
    )
)

(define-public (register-student
        (wallet principal)
        (name (string-ascii 64))
    )
    (let ((student-id (var-get next-student-id)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-teacher tx-sender))
            err-not-authorized
        )
        (asserts! (is-none (map-get? student-wallets { wallet: wallet }))
            err-invalid-student
        )
        (map-set students { student-id: student-id } {
            wallet: wallet,
            name: name,
            registered-at: stacks-block-height,
            total-attendance: u0,
            active: true,
        })
        (map-set student-wallets { wallet: wallet } { student-id: student-id })
        (var-set next-student-id (+ student-id u1))
        (ok student-id)
    )
)

(define-public (create-class (name (string-ascii 64)))
    (let ((class-id (var-get next-class-id)))
        (asserts! (or (is-eq tx-sender contract-owner) (is-teacher tx-sender))
            err-not-authorized
        )
        (map-set classes { class-id: class-id } {
            name: name,
            teacher: tx-sender,
            created-at: stacks-block-height,
            total-sessions: u0,
            active: true,
        })
        (var-set next-class-id (+ class-id u1))
        (ok class-id)
    )
)

(define-public (mark-attendance
        (class-id uint)
        (student-id uint)
        (session-id uint)
    )
    (let (
            (class-info (unwrap! (map-get? classes { class-id: class-id }) err-invalid-class))
            (student-info (unwrap! (map-get? students { student-id: student-id })
                err-invalid-student
            ))
            (attendance-key {
                class-id: class-id,
                session-id: session-id,
                student-id: student-id,
            })
            (class-attendance-key {
                class-id: class-id,
                student-id: student-id,
            })
            (current-attendance (default-to {
                sessions-attended: u0,
                last-attendance: u0,
                attendance-record: (list),
            }
                (map-get? class-attendance class-attendance-key)
            ))
        )
        (asserts!
            (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get teacher class-info)))
            err-not-authorized
        )
        (asserts! (get active class-info) err-invalid-class)
        (asserts! (get active student-info) err-invalid-student)
        (asserts! (is-none (map-get? session-attendance attendance-key))
            err-already-marked
        )

        (map-set session-attendance attendance-key {
            attended: true,
            timestamp: stacks-block-height,
        })

        (map-set class-attendance class-attendance-key {
            sessions-attended: (+ (get sessions-attended current-attendance) u1),
            last-attendance: stacks-block-height,
            attendance-record: (unwrap!
                (as-max-len?
                    (append (get attendance-record current-attendance) session-id)
                    u50
                )
                (err u999)
            ),
        })

        (map-set students { student-id: student-id }
            (merge student-info { total-attendance: (+ (get total-attendance student-info) u1) })
        )

        (ok true)
    )
)

(define-public (create-badge-type
        (badge-type uint)
        (name (string-ascii 64))
        (description (string-ascii 256))
        (required-attendance uint)
        (image-uri (string-ascii 256))
    )
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set badge-types { badge-type: badge-type } {
            name: name,
            description: description,
            required-attendance: required-attendance,
            image-uri: image-uri,
        })
        (ok true)
    )
)

(define-public (claim-badge
        (student-id uint)
        (badge-type uint)
        (class-id uint)
    )
    (let (
            (student-info (unwrap! (map-get? students { student-id: student-id })
                err-invalid-student
            ))
            (badge-info (unwrap! (map-get? badge-types { badge-type: badge-type })
                err-invalid-badge-type
            ))
            (class-info (unwrap! (map-get? classes { class-id: class-id }) err-invalid-class))
            (attendance-info (unwrap!
                (map-get? class-attendance {
                    class-id: class-id,
                    student-id: student-id,
                })
                err-insufficient-attendance
            ))
            (badge-key {
                student-id: student-id,
                badge-type: badge-type,
            })
            (existing-badge (map-get? student-badges badge-key))
            (token-id (var-get next-token-id))
            (metadata-uri (get image-uri badge-info))
        )
        (asserts! (is-eq tx-sender (get wallet student-info)) err-not-authorized)
        (asserts!
            (>= (get sessions-attended attendance-info)
                (get required-attendance badge-info)
            )
            err-insufficient-attendance
        )
        (asserts! (is-none existing-badge) err-badge-already-claimed)

        (try! (nft-mint? attendance-badge token-id (get wallet student-info)))

        (map-set student-badges badge-key {
            claimed: true,
            token-id: token-id,
            claimed-at: stacks-block-height,
        })

        (map-set token-metadata { token-id: token-id } {
            badge-type: badge-type,
            student-id: student-id,
            class-id: class-id,
            issued-at: stacks-block-height,
            metadata-uri: metadata-uri,
        })

        (var-set next-token-id (+ token-id u1))
        (ok token-id)
    )
)

(define-read-only (is-teacher (user principal))
    (default-to false (get authorized (map-get? teachers { teacher: user })))
)

(define-read-only (get-student-info (student-id uint))
    (map-get? students { student-id: student-id })
)

(define-read-only (get-student-by-wallet (wallet principal))
    (map-get? student-wallets { wallet: wallet })
)

(define-read-only (get-class-info (class-id uint))
    (map-get? classes { class-id: class-id })
)

(define-read-only (get-attendance-record
        (class-id uint)
        (student-id uint)
    )
    (map-get? class-attendance {
        class-id: class-id,
        student-id: student-id,
    })
)

(define-read-only (get-badge-info (badge-type uint))
    (map-get? badge-types { badge-type: badge-type })
)

(define-read-only (get-student-badge
        (student-id uint)
        (badge-type uint)
    )
    (map-get? student-badges {
        student-id: student-id,
        badge-type: badge-type,
    })
)

(define-read-only (get-token-info (token-id uint))
    (map-get? token-metadata { token-id: token-id })
)

(define-read-only (check-badge-eligibility
        (student-id uint)
        (badge-type uint)
        (class-id uint)
    )
    (match (map-get? badge-types { badge-type: badge-type })
        badge-info (match (map-get? class-attendance {
            class-id: class-id,
            student-id: student-id,
        })
            attendance-info (ok (>= (get sessions-attended attendance-info)
                (get required-attendance badge-info)
            ))
            (ok false)
        )
        (ok false)
    )
)
