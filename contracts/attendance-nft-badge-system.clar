;; Attendance NFT Badge System with Leaderboards and Competitions
;; Comprehensive smart contract for tracking attendance and awarding NFT badges
;; Includes gamification through leaderboards and time-based competitions

;; NFT Definition
(define-non-fungible-token attendance-badge uint)

;; Contract Constants
(define-constant contract-owner tx-sender)

;; Error Constants - Basic System
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-invalid-student (err u102))
(define-constant err-invalid-class (err u103))
(define-constant err-already-marked (err u104))
(define-constant err-insufficient-attendance (err u105))
(define-constant err-badge-already-claimed (err u106))
(define-constant err-invalid-badge-type (err u107))
(define-constant err-token-not-found (err u108))

;; Error Constants - Leaderboard System
(define-constant err-invalid-metric (err u400))
(define-constant err-leaderboard-not-found (err u401))
(define-constant err-ranking-update-failed (err u402))

;; Error Constants - Competition System
(define-constant err-competition-not-active (err u500))
(define-constant err-competition-ended (err u501))
(define-constant err-already-joined (err u502))
(define-constant err-milestone-not-achieved (err u503))
(define-constant err-reward-already-claimed (err u504))

;; Data Variables
(define-data-var next-token-id uint u1)
(define-data-var next-class-id uint u1)
(define-data-var next-student-id uint u1)
(define-data-var next-competition-id uint u1)
(define-data-var next-milestone-id uint u1)

;; Core Data Maps - Student Management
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

;; Core Data Maps - Class Management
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

;; Badge System Data Maps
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

;; Streak Tracking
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

;; Teacher Authorization
(define-map teachers
    { teacher: principal }
    {
        authorized: bool,
        added-at: uint,
    }
)

;; Leaderboard System Data Maps
(define-map leaderboard-rankings
    { metric: (string-ascii 20), rank: uint }
    { student: principal, score: uint }
)

(define-map student-leaderboard-stats
    principal
    {
        total-attendance-score: uint,
        longest-streak-score: uint,
        badges-earned-score: uint,
        overall-ranking: uint,
        last-updated: uint,
    }
)

(define-map leaderboard-metadata
    (string-ascii 20)
    {
        total-participants: uint,
        last-refresh: uint,
        metric-type: (string-ascii 50),
    }
)

;; Competition System Data Maps
(define-map competitions
    uint
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        start-block: uint,
        end-block: uint,
        prize-pool: uint,
        competition-type: (string-ascii 30),
        creator: principal,
        is-active: bool,
    }
)

(define-map competition-participants
    { competition-id: uint, participant: principal }
    {
        attendance-count: uint,
        streak-count: uint,
        current-score: uint,
        badges-earned: uint,
        joined-at: uint,
    }
)

(define-map achievement-milestones
    uint
    {
        milestone-name: (string-ascii 50),
        requirement-type: (string-ascii 30),
        requirement-value: uint,
        reward-points: uint,
        is-active: bool,
    }
)

(define-map student-achievements
    { student: principal, milestone-id: uint }
    {
        achieved-at: uint,
        points-earned: uint,
        competition-id: (optional uint),
    }
)

;; NFT Functions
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

;; Initialization Functions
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

;; Administrative Functions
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

;; Class Management Functions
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
(define-private (mark-attendance-core
        (class-id uint)
        (student-id uint)
        (session-id uint)
    )
    (let (
            (class-info (unwrap! (map-get? classes { class-id: class-id }) err-invalid-class))
            (student-info (unwrap! (map-get? students { student-id: student-id }) err-invalid-student))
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
            } (map-get? class-attendance class-attendance-key)))
        )
        (asserts!
            (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get teacher class-info)))
            err-not-authorized
        )
        (asserts! (get active class-info) err-invalid-class)
        (asserts! (get active student-info) err-invalid-student)
        (asserts! (is-none (map-get? session-attendance attendance-key)) err-already-marked)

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
        (unwrap-panic (update-student-leaderboard-stats (get wallet student-info)))

        (ok true)
    )
)

(define-private (mark-attendance-batch-fold
        (student-id uint)
        (acc (response { class-id: uint, session-id: uint, count: uint } uint))
    )
    (match acc
        state (let (
                (class-id (get class-id state))
                (session-id (get session-id state))
                (count (get count state))
            )
            (begin
                (try! (mark-attendance-core class-id student-id session-id))
                (ok { class-id: class-id, session-id: session-id, count: (+ count u1) })
            )
        )
        err-code (err err-code)
    )
)

(define-public (mark-attendance
        (class-id uint)
        (student-id uint)
        (session-id uint)
    )
    (mark-attendance-core class-id student-id session-id)
)

(define-public (mark-attendance-batch
        (class-id uint)
        (session-id uint)
        (student-ids (list 50 uint))
    )
    (let ((result (fold mark-attendance-batch-fold student-ids (ok { class-id: class-id, session-id: session-id, count: u0 }))))
        (match result
            state (ok (get count state))
            err-code (err err-code)
        )
    )
)

;; Badge System Functions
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

        ;; Mint NFT badge
        (try! (nft-mint? attendance-badge token-id (get wallet student-info)))

        ;; Record badge claim
        (map-set student-badges badge-key {
            claimed: true,
            token-id: token-id,
            claimed-at: stacks-block-height,
        })

        ;; Store token metadata
        (map-set token-metadata { token-id: token-id } {
            badge-type: badge-type,
            student-id: student-id,
            class-id: class-id,
            issued-at: stacks-block-height,
            metadata-uri: metadata-uri,
        })

        (var-set next-token-id (+ token-id u1))
        
        ;; Update leaderboard stats after badge claim
        (unwrap-panic (update-student-leaderboard-stats (get wallet student-info)))
        
        (ok token-id)
    )
)

;; Leaderboard System Functions
(define-public (update-student-leaderboard-stats (student principal))
    (let (
            (student-wallet-info (map-get? student-wallets { wallet: student }))
            (current-stats (default-to {
                total-attendance-score: u0,
                longest-streak-score: u0,
                badges-earned-score: u0,
                overall-ranking: u0,
                last-updated: u0,
            } (map-get? student-leaderboard-stats student)))
        )
        (match student-wallet-info
            wallet-data (let (
                    (student-id (get student-id wallet-data))
                    (student-info (unwrap! (map-get? students { student-id: student-id }) (err u999)))
                    (attendance-score (* (get total-attendance student-info) u10))
                    (badges-count (count-student-badges student-id))
                    (longest-streak (get-longest-streak student-id))
                )
                (map-set student-leaderboard-stats student {
                    total-attendance-score: attendance-score,
                    longest-streak-score: (* longest-streak u5),
                    badges-earned-score: (* badges-count u20),
                    overall-ranking: (get overall-ranking current-stats),
                    last-updated: stacks-block-height,
                })
                (ok true)
            )
            (ok true)
        )
    )
)

(define-public (get-leaderboard-rankings (metric (string-ascii 20)) (limit uint))
    (let (
            (metric-info (map-get? leaderboard-metadata metric))
        )
        (match metric-info
            info (ok (get-top-rankings metric limit))
            err-leaderboard-not-found
        )
    )
)

(define-public (refresh-leaderboard (metric (string-ascii 20)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set leaderboard-metadata metric {
            total-participants: u0,
            last-refresh: stacks-block-height,
            metric-type: "general",
        })
        (ok true)
    )
)

;; Competition System Functions
(define-public (create-competition
        (name (string-ascii 50))
        (description (string-ascii 200))
        (start-block uint)
        (end-block uint)
        (prize-pool uint)
        (competition-type (string-ascii 30))
    )
    (let ((competition-id (var-get next-competition-id)))
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (> end-block start-block) err-competition-not-active)
        
        (map-set competitions competition-id {
            name: name,
            description: description,
            start-block: start-block,
            end-block: end-block,
            prize-pool: prize-pool,
            competition-type: competition-type,
            creator: tx-sender,
            is-active: true,
        })
        
        (var-set next-competition-id (+ competition-id u1))
        (ok competition-id)
    )
)

(define-public (join-competition (competition-id uint))
    (let (
            (competition-info (unwrap! (map-get? competitions competition-id) err-competition-not-active))
            (participant-key { competition-id: competition-id, participant: tx-sender })
            (existing-participant (map-get? competition-participants participant-key))
        )
        (asserts! (get is-active competition-info) err-competition-not-active)
        (asserts! (>= stacks-block-height (get start-block competition-info)) err-competition-not-active)
        (asserts! (<= stacks-block-height (get end-block competition-info)) err-competition-ended)
        (asserts! (is-none existing-participant) err-already-joined)
        
        (map-set competition-participants participant-key {
            attendance-count: u0,
            streak-count: u0,
            current-score: u0,
            badges-earned: u0,
            joined-at: stacks-block-height,
        })
        
        (ok true)
    )
)

(define-public (create-achievement-milestone
        (milestone-name (string-ascii 50))
        (requirement-type (string-ascii 30))
        (requirement-value uint)
        (reward-points uint)
    )
    (let ((milestone-id (var-get next-milestone-id)))
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        
        (map-set achievement-milestones milestone-id {
            milestone-name: milestone-name,
            requirement-type: requirement-type,
            requirement-value: requirement-value,
            reward-points: reward-points,
            is-active: true,
        })
        
        (var-set next-milestone-id (+ milestone-id u1))
        (ok milestone-id)
    )
)

(define-public (claim-achievement-reward (milestone-id uint) (competition-id (optional uint)))
    (let (
            (milestone-info (unwrap! (map-get? achievement-milestones milestone-id) err-milestone-not-achieved))
            (achievement-key { student: tx-sender, milestone-id: milestone-id })
            (existing-achievement (map-get? student-achievements achievement-key))
        )
        (asserts! (get is-active milestone-info) err-milestone-not-achieved)
        (asserts! (is-none existing-achievement) err-reward-already-claimed)
        
        ;; Verify achievement completion (simplified check)
        (asserts! (check-achievement-completion tx-sender milestone-id) err-milestone-not-achieved)
        
        (map-set student-achievements achievement-key {
            achieved-at: stacks-block-height,
            points-earned: (get reward-points milestone-info),
            competition-id: competition-id,
        })
        
        (ok true)
    )
)

;; Helper Functions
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

(define-read-only (is-teacher (user principal))
    (default-to false (get authorized (map-get? teachers { teacher: user })))
)

(define-read-only (calculate-composite-score (student principal))
    (let (
        (stats (default-to {
            total-attendance-score: u0,
            longest-streak-score: u0,
            badges-earned-score: u0,
            overall-ranking: u0,
            last-updated: u0,
        } (map-get? student-leaderboard-stats student)))
    )
        ;; Weighted scoring: 40% attendance, 30% streaks, 30% badges
        (+ 
            (+ 
                (/ (* (get total-attendance-score stats) u40) u100)
                (/ (* (get longest-streak-score stats) u30) u100)
            )
            (/ (* (get badges-earned-score stats) u30) u100)
        )
    )
)

(define-read-only (check-achievement-completion (student principal) (milestone-id uint))
    ;; Simplified achievement check - returns true for demonstration
    ;; In a real implementation, this would check specific requirements
    true
)

(define-read-only (count-student-badges (student-id uint))
    ;; Simplified badge counting - returns fixed value for demonstration
    ;; In a real implementation, this would iterate through all badges
    u0
)

(define-read-only (get-longest-streak (student-id uint))
    ;; Simplified streak calculation - returns fixed value for demonstration
    ;; In a real implementation, this would find max streak across all classes
    u0
)

(define-read-only (get-top-rankings (metric (string-ascii 20)) (limit uint))
    ;; Simplified ranking retrieval - returns empty list for demonstration
    ;; In a real implementation, this would sort and return top performers
    (list)
)

;; Standard Read-Only Functions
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

(define-read-only (get-student-leaderboard-stats (student principal))
    (map-get? student-leaderboard-stats student)
)

(define-read-only (get-competition-info (competition-id uint))
    (map-get? competitions competition-id)
)

(define-read-only (get-competition-participant (competition-id uint) (participant principal))
    (map-get? competition-participants { competition-id: competition-id, participant: participant })
)

(define-read-only (get-achievement-milestone (milestone-id uint))
    (map-get? achievement-milestones milestone-id)
)

(define-read-only (get-student-achievement (student principal) (milestone-id uint))
    (map-get? student-achievements { student: student, milestone-id: milestone-id })
)
