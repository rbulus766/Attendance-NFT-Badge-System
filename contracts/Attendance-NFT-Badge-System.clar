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
(define-constant err-portfolio-not-found (err u109))
(define-constant err-portfolio-private (err u110))
(define-constant err-invalid-showcase-slot (err u111))

(define-data-var next-token-id uint u1)
(define-data-var next-class-id uint u1)
(define-data-var next-student-id uint u1)
(define-data-var next-portfolio-id uint u1)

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

(define-map student-streaks
    {
        class-id: uint,
        student-id: uint,
    }
    {
        current-streak: uint,
        longest-streak: uint,
        last-session-attended: uint,
        streak-started-at: uint,
    }
)

(define-map teachers
    { teacher: principal }
    {
        authorized: bool,
        added-at: uint,
    }
)

(define-map student-portfolios
    { student-id: uint }
    {
        portfolio-id: uint,
        title: (string-ascii 128),
        description: (string-ascii 512),
        is-public: bool,
        created-at: uint,
        last-updated: uint,
        total-badges: uint,
    }
)

(define-map portfolio-showcase
    {
        portfolio-id: uint,
        slot: uint,
    }
    {
        token-id: uint,
        featured: bool,
        display-order: uint,
    }
)

(define-map portfolio-stats
    { portfolio-id: uint }
    {
        total-views: uint,
        unique-visitors: uint,
        badge-types-count: uint,
        completion-score: uint,
    }
)

(define-map portfolio-visitors
    {
        portfolio-id: uint,
        visitor: principal,
    }
    {
        last-visit: uint,
        total-visits: uint,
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
        (try! (create-badge-type u5 "Streak Master"
            "Awarded for 5 consecutive sessions" u5
            "ipfs://streak-master-badge"
        ))
        (try! (create-badge-type u6 "Consistency Champion"
            "Awarded for 10 consecutive sessions" u10
            "ipfs://consistency-champion-badge"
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

        (unwrap-panic (update-attendance-streak class-id student-id session-id))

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

(define-private (update-attendance-streak
        (class-id uint)
        (student-id uint)
        (session-id uint)
    )
    (let (
            (streak-key {
                class-id: class-id,
                student-id: student-id,
            })
            (current-streak-info (default-to {
                current-streak: u0,
                longest-streak: u0,
                last-session-attended: u0,
                streak-started-at: u0,
            }
                (map-get? student-streaks streak-key)
            ))
            (is-consecutive (is-eq session-id
                (+ (get last-session-attended current-streak-info) u1)
            ))
            (new-streak (if (or
                    (is-eq (get current-streak current-streak-info) u0)
                    is-consecutive
                )
                (+ (get current-streak current-streak-info) u1)
                u1
            ))
            (new-longest (if (> new-streak (get longest-streak current-streak-info))
                new-streak
                (get longest-streak current-streak-info)
            ))
            (streak-start (if (is-eq new-streak u1)
                stacks-block-height
                (get streak-started-at current-streak-info)
            ))
        )
        (map-set student-streaks streak-key {
            current-streak: new-streak,
            longest-streak: new-longest,
            last-session-attended: session-id,
            streak-started-at: streak-start,
        })
        (ok true)
    )
)

(define-public (claim-streak-badge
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
            (streak-info (unwrap!
                (map-get? student-streaks {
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
            (>= (get current-streak streak-info)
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

(define-read-only (get-student-streak
        (class-id uint)
        (student-id uint)
    )
    (map-get? student-streaks {
        class-id: class-id,
        student-id: student-id,
    })
)

(define-read-only (check-streak-badge-eligibility
        (student-id uint)
        (badge-type uint)
        (class-id uint)
    )
    (match (map-get? badge-types { badge-type: badge-type })
        badge-info (match (map-get? student-streaks {
            class-id: class-id,
            student-id: student-id,
        })
            streak-info (ok (>= (get current-streak streak-info)
                (get required-attendance badge-info)
            ))
            (ok false)
        )
        (ok false)
    )
)

(define-public (create-portfolio
        (student-id uint)
        (title (string-ascii 128))
        (description (string-ascii 512))
        (is-public bool)
    )
    (let (
            (student-info (unwrap! (map-get? students { student-id: student-id })
                err-invalid-student
            ))
            (portfolio-id (var-get next-portfolio-id))
        )
        (asserts! (is-eq tx-sender (get wallet student-info)) err-not-authorized)
        (asserts!
            (is-none (map-get? student-portfolios { student-id: student-id }))
            (err u999)
        )
        (map-set student-portfolios { student-id: student-id } {
            portfolio-id: portfolio-id,
            title: title,
            description: description,
            is-public: is-public,
            created-at: stacks-block-height,
            last-updated: stacks-block-height,
            total-badges: u0,
        })
        (map-set portfolio-stats { portfolio-id: portfolio-id } {
            total-views: u0,
            unique-visitors: u0,
            badge-types-count: u0,
            completion-score: u0,
        })
        (var-set next-portfolio-id (+ portfolio-id u1))
        (ok portfolio-id)
    )
)

(define-public (update-portfolio
        (student-id uint)
        (title (string-ascii 128))
        (description (string-ascii 512))
        (is-public bool)
    )
    (let (
            (student-info (unwrap! (map-get? students { student-id: student-id })
                err-invalid-student
            ))
            (portfolio-info (unwrap! (map-get? student-portfolios { student-id: student-id })
                err-portfolio-not-found
            ))
        )
        (asserts! (is-eq tx-sender (get wallet student-info)) err-not-authorized)
        (map-set student-portfolios { student-id: student-id }
            (merge portfolio-info {
                title: title,
                description: description,
                is-public: is-public,
                last-updated: stacks-block-height,
            })
        )
        (ok true)
    )
)

(define-public (add-badge-to-showcase
        (student-id uint)
        (token-id uint)
        (slot uint)
        (featured bool)
        (display-order uint)
    )
    (let (
            (student-info (unwrap! (map-get? students { student-id: student-id })
                err-invalid-student
            ))
            (portfolio-info (unwrap! (map-get? student-portfolios { student-id: student-id })
                err-portfolio-not-found
            ))
            (token-info (unwrap! (map-get? token-metadata { token-id: token-id })
                err-token-not-found
            ))
            (portfolio-id (get portfolio-id portfolio-info))
            (showcase-key {
                portfolio-id: portfolio-id,
                slot: slot,
            })
        )
        (asserts! (is-eq tx-sender (get wallet student-info)) err-not-authorized)
        (asserts! (is-eq student-id (get student-id token-info))
            err-not-authorized
        )
        (asserts! (<= slot u12) err-invalid-showcase-slot)
        (asserts!
            (is-eq (some (get wallet student-info))
                (nft-get-owner? attendance-badge token-id)
            )
            err-not-authorized
        )
        (map-set portfolio-showcase showcase-key {
            token-id: token-id,
            featured: featured,
            display-order: display-order,
        })
        (unwrap-panic (update-portfolio-stats portfolio-id))
        (ok true)
    )
)

(define-public (remove-badge-from-showcase
        (student-id uint)
        (slot uint)
    )
    (let (
            (student-info (unwrap! (map-get? students { student-id: student-id })
                err-invalid-student
            ))
            (portfolio-info (unwrap! (map-get? student-portfolios { student-id: student-id })
                err-portfolio-not-found
            ))
            (portfolio-id (get portfolio-id portfolio-info))
            (showcase-key {
                portfolio-id: portfolio-id,
                slot: slot,
            })
        )
        (asserts! (is-eq tx-sender (get wallet student-info)) err-not-authorized)
        (asserts! (is-some (map-get? portfolio-showcase showcase-key))
            err-invalid-showcase-slot
        )
        (map-delete portfolio-showcase showcase-key)
        (unwrap-panic (update-portfolio-stats portfolio-id))
        (ok true)
    )
)

(define-public (visit-portfolio (portfolio-id uint))
    (let (
            (stats (default-to {
                total-views: u0,
                unique-visitors: u0,
                badge-types-count: u0,
                completion-score: u0,
            }
                (map-get? portfolio-stats { portfolio-id: portfolio-id })
            ))
            (visitor-key {
                portfolio-id: portfolio-id,
                visitor: tx-sender,
            })
            (visitor-info (default-to {
                last-visit: u0,
                total-visits: u0,
            }
                (map-get? portfolio-visitors visitor-key)
            ))
            (is-new-visitor (is-eq (get total-visits visitor-info) u0))
        )
        (map-set portfolio-visitors visitor-key {
            last-visit: stacks-block-height,
            total-visits: (+ (get total-visits visitor-info) u1),
        })
        (map-set portfolio-stats { portfolio-id: portfolio-id }
            (merge stats {
                total-views: (+ (get total-views stats) u1),
                unique-visitors: (if is-new-visitor
                    (+ (get unique-visitors stats) u1)
                    (get unique-visitors stats)
                ),
            })
        )
        (ok true)
    )
)

(define-private (update-portfolio-stats (portfolio-id uint))
    (let (
            (current-stats (default-to {
                total-views: u0,
                unique-visitors: u0,
                badge-types-count: u0,
                completion-score: u0,
            }
                (map-get? portfolio-stats { portfolio-id: portfolio-id })
            ))
            (slot-1 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u1,
            }))
            (slot-2 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u2,
            }))
            (slot-3 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u3,
            }))
            (slot-4 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u4,
            }))
            (slot-5 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u5,
            }))
            (slot-6 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u6,
            }))
            (slot-7 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u7,
            }))
            (slot-8 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u8,
            }))
            (slot-9 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u9,
            }))
            (slot-10 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u10,
            }))
            (slot-11 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u11,
            }))
            (slot-12 (map-get? portfolio-showcase {
                portfolio-id: portfolio-id,
                slot: u12,
            }))
            (total-count (+
                (if (is-some slot-1)
                    u1
                    u0
                )
                (if (is-some slot-2)
                    u1
                    u0
                )
                (if (is-some slot-3)
                    u1
                    u0
                )
                (if (is-some slot-4)
                    u1
                    u0
                )
                (if (is-some slot-5)
                    u1
                    u0
                )
                (if (is-some slot-6)
                    u1
                    u0
                )
                (if (is-some slot-7)
                    u1
                    u0
                )
                (if (is-some slot-8)
                    u1
                    u0
                )
                (if (is-some slot-9)
                    u1
                    u0
                )
                (if (is-some slot-10)
                    u1
                    u0
                )
                (if (is-some slot-11)
                    u1
                    u0
                )
                (if (is-some slot-12)
                    u1
                    u0
                )))
        )
        (map-set portfolio-stats { portfolio-id: portfolio-id }
            (merge current-stats {
                badge-types-count: total-count,
                completion-score: (* total-count u10),
            })
        )
        (ok true)
    )
)

(define-read-only (get-student-portfolio (student-id uint))
    (map-get? student-portfolios { student-id: student-id })
)

(define-read-only (get-portfolio-stats (portfolio-id uint))
    (map-get? portfolio-stats { portfolio-id: portfolio-id })
)

(define-read-only (get-showcase-badge
        (portfolio-id uint)
        (slot uint)
    )
    (map-get? portfolio-showcase {
        portfolio-id: portfolio-id,
        slot: slot,
    })
)

(define-read-only (get-portfolio-visitor-info
        (portfolio-id uint)
        (visitor principal)
    )
    (map-get? portfolio-visitors {
        portfolio-id: portfolio-id,
        visitor: visitor,
    })
)

(define-read-only (can-view-portfolio
        (portfolio-id uint)
        (viewer principal)
    )
    (let ((search-result (get-portfolio-by-id portfolio-id)))
        (match search-result
            portfolio-match (let (
                    (student-info (unwrap!
                        (map-get? students { student-id: (get student-id portfolio-match) })
                        false
                    ))
                    (portfolio-data (get portfolio-data portfolio-match))
                )
                (or
                    (get is-public portfolio-data)
                    (is-eq viewer (get wallet student-info))
                    (is-eq viewer contract-owner)
                )
            )
            false
        )
    )
)

(define-read-only (get-portfolio-by-id (portfolio-id uint))
    (get result
        (fold check-portfolio-match (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) {
            portfolio-id: portfolio-id,
            result: none,
        })
    )
)

(define-private (check-portfolio-match
        (student-id uint)
        (context {
            portfolio-id: uint,
            result: (optional {
                student-id: uint,
                portfolio-data: {
                    portfolio-id: uint,
                    title: (string-ascii 128),
                    description: (string-ascii 512),
                    is-public: bool,
                    created-at: uint,
                    last-updated: uint,
                    total-badges: uint,
                },
            }),
        })
    )
    (if (is-some (get result context))
        context
        (match (map-get? student-portfolios { student-id: student-id })
            portfolio-data (if (is-eq (get portfolio-id portfolio-data)
                    (get portfolio-id context)
                )
                (merge context { result: (some {
                    student-id: student-id,
                    portfolio-data: portfolio-data,
                }) }
                )
                context
            )
            context
        )
    )
)
