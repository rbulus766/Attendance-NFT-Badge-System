import { describe, expect, it, beforeEach } from "vitest";
import { Cl } from "@stacks/transactions";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const teacher1 = accounts.get("wallet_1")!;
const student1 = accounts.get("wallet_2")!;
const student2 = accounts.get("wallet_3")!;
const student3 = accounts.get("wallet_4")!;

const contractName = "attendance-nft-badge-system";

describe("Attendance NFT Badge System Tests", () => {
    // Basic functionality tests
    describe("Contract Initialization", () => {
        it("should initialize badge types successfully", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "initialize-badge-types",
                [],
                deployer
            );
            expect(result).toBeOk(Cl.bool(true));
        });

        it("should only allow contract owner to initialize badge types", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "initialize-badge-types",
                [],
                teacher1
            );
            expect(result).toBeErr(Cl.uint(100)); // err-owner-only
        });
    });

    describe("Teacher Authorization", () => {
        beforeEach(() => {
            // Initialize badge types for each test
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
        });

        it("should authorize a teacher successfully", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "authorize-teacher",
                [Cl.principal(teacher1)],
                deployer
            );
            expect(result).toBeOk(Cl.bool(true));
        });

        it("should verify teacher authorization status", () => {
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "is-teacher",
                [Cl.principal(teacher1)],
                deployer
            );
            expect(result).toBeBool(true);
        });

        it("should return false for unauthorized teachers", () => {
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "is-teacher",
                [Cl.principal(student1)],
                deployer
            );
            expect(result).toBeBool(false);
        });
    });

    describe("Student Registration", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
        });

        it("should register a student successfully", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            expect(result).toBeOk(Cl.uint(1));
        });

        it("should retrieve student info after registration", () => {
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-student-info",
                [Cl.uint(1)],
                deployer
            );
            
            // Student info should be present (not none)
            expect(result).not.toBeNone();
        });

        it("should prevent duplicate student registration", () => {
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            
            const { result } = simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Duplicate")],
                teacher1
            );
            expect(result).toBeErr(Cl.uint(102)); // err-invalid-student
        });
    });

    describe("Class Management", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
        });

        it("should create a class successfully", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "create-class",
                [Cl.stringAscii("Mathematics 101")],
                teacher1
            );
            expect(result).toBeOk(Cl.uint(1));
        });

        it("should retrieve class info after creation", () => {
            simnet.callPublicFn(
                contractName,
                "create-class",
                [Cl.stringAscii("Mathematics 101")],
                teacher1
            );
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-class-info",
                [Cl.uint(1)],
                deployer
            );
            
            // Class info should be present (not none)
            expect(result).not.toBeNone();
        });
    });

    describe("Attendance Tracking", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "create-class",
                [Cl.stringAscii("Mathematics 101")],
                teacher1
            );
        });

        it("should mark attendance successfully", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)], // class-id, student-id, session-id
                teacher1
            );
            expect(result).toBeOk(Cl.bool(true));
        });

        it("should retrieve attendance record", () => {
            simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)],
                teacher1
            );
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-attendance-record",
                [Cl.uint(1), Cl.uint(1)], // class-id, student-id
                deployer
            );
            
            // Attendance record should be present (not none)
            expect(result).not.toBeNone();
        });

        it("should prevent duplicate attendance marking", () => {
            simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)],
                teacher1
            );
            
            const { result } = simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)], // Same session
                teacher1
            );
            expect(result).toBeErr(Cl.uint(104)); // err-already-marked
        });
    });

    describe("Badge System", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "create-class",
                [Cl.stringAscii("Mathematics 101")],
                teacher1
            );
        });

        it("should retrieve badge type information", () => {
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-badge-info",
                [Cl.uint(1)], // Perfect Attendance badge
                deployer
            );
            // Badge info should be present (not none)
            expect(result).not.toBeNone();
        });

        it("should claim badge after sufficient attendance", () => {
            // Mark enough attendance sessions for Participant badge (requires 5)
            for (let session = 1; session <= 5; session++) {
                simnet.callPublicFn(
                    contractName,
                    "mark-attendance",
                    [Cl.uint(1), Cl.uint(1), Cl.uint(session)],
                    teacher1
                );
            }
            
            const { result } = simnet.callPublicFn(
                contractName,
                "claim-badge",
                [Cl.uint(1), Cl.uint(3), Cl.uint(1)], // student-id, badge-type (Participant), class-id
                student1
            );
            expect(result).toBeOk(Cl.uint(1)); // First token ID
        });

        it("should prevent badge claim without sufficient attendance", () => {
            // Mark only 2 sessions (insufficient for Participant badge which requires 5)
            simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(2)],
                teacher1
            );
            
            const { result } = simnet.callPublicFn(
                contractName,
                "claim-badge",
                [Cl.uint(1), Cl.uint(3), Cl.uint(1)], // Participant badge
                student1
            );
            expect(result).toBeErr(Cl.uint(105)); // err-insufficient-attendance
        });
    });

    describe("Leaderboard System", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student2), Cl.stringAscii("Bob Smith")],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "create-class",
                [Cl.stringAscii("Mathematics 101")],
                teacher1
            );
        });

        it("should update student leaderboard stats", () => {
            // Mark attendance for student1
            simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)],
                teacher1
            );
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-student-leaderboard-stats",
                [Cl.principal(student1)],
                deployer
            );
            // Leaderboard stats should be present (not none)
            expect(result).not.toBeNone();
        });

        it("should calculate composite score correctly", () => {
            // Mark attendance for student1
            simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)],
                teacher1
            );
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "calculate-composite-score",
                [Cl.principal(student1)],
                deployer
            );
            expect(result).toBeUint(4); // Based on weighted scoring algorithm
        });

        it("should refresh leaderboard metadata", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "refresh-leaderboard",
                [Cl.stringAscii("attendance")],
                deployer
            );
            expect(result).toBeOk(Cl.bool(true));
        });

        it("should prevent non-owners from refreshing leaderboard", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "refresh-leaderboard",
                [Cl.stringAscii("attendance")],
                teacher1
            );
            expect(result).toBeErr(Cl.uint(100)); // err-owner-only
        });
    });

    describe("Competition System", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student2), Cl.stringAscii("Bob Smith")],
                teacher1
            );
        });

        it("should create competition successfully", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "create-competition",
                [
                    Cl.stringAscii("Spring Challenge"),
                    Cl.stringAscii("Attend 10 sessions to win prizes"),
                    Cl.uint(100), // start-block
                    Cl.uint(200), // end-block
                    Cl.uint(1000), // prize-pool
                    Cl.stringAscii("attendance-challenge")
                ],
                deployer
            );
            expect(result).toBeOk(Cl.uint(1)); // First competition ID
        });

        it("should retrieve competition info", () => {
            simnet.callPublicFn(
                contractName,
                "create-competition",
                [
                    Cl.stringAscii("Spring Challenge"),
                    Cl.stringAscii("Attend 10 sessions to win prizes"),
                    Cl.uint(100),
                    Cl.uint(200),
                    Cl.uint(1000),
                    Cl.stringAscii("attendance-challenge")
                ],
                deployer
            );
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-competition-info",
                [Cl.uint(1)],
                deployer
            );
            // Competition info should be present (not none)
            expect(result).not.toBeNone();
        });

        it("should join competition successfully", () => {
            simnet.callPublicFn(
                contractName,
                "create-competition",
                [
                    Cl.stringAscii("Spring Challenge"),
                    Cl.stringAscii("Attend 10 sessions to win prizes"),
                    Cl.uint(1), // start-block (current block)
                    Cl.uint(1000), // end-block (future)
                    Cl.uint(1000),
                    Cl.stringAscii("attendance-challenge")
                ],
                deployer
            );
            
            const { result } = simnet.callPublicFn(
                contractName,
                "join-competition",
                [Cl.uint(1)], // competition-id
                student1
            );
            expect(result).toBeOk(Cl.bool(true));
        });

        it("should prevent duplicate competition joining", () => {
            simnet.callPublicFn(
                contractName,
                "create-competition",
                [
                    Cl.stringAscii("Spring Challenge"),
                    Cl.stringAscii("Attend 10 sessions to win prizes"),
                    Cl.uint(1),
                    Cl.uint(1000),
                    Cl.uint(1000),
                    Cl.stringAscii("attendance-challenge")
                ],
                deployer
            );
            
            simnet.callPublicFn(contractName, "join-competition", [Cl.uint(1)], student1);
            
            const { result } = simnet.callPublicFn(
                contractName,
                "join-competition",
                [Cl.uint(1)], // Same competition
                student1
            );
            expect(result).toBeErr(Cl.uint(502)); // err-already-joined
        });
    });

    describe("Achievement System", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
        });

        it("should create achievement milestone", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "create-achievement-milestone",
                [
                    Cl.stringAscii("First Week Champion"),
                    Cl.stringAscii("attendance"),
                    Cl.uint(7), // requirement-value
                    Cl.uint(100) // reward-points
                ],
                deployer
            );
            expect(result).toBeOk(Cl.uint(1)); // First milestone ID
        });

        it("should retrieve achievement milestone info", () => {
            simnet.callPublicFn(
                contractName,
                "create-achievement-milestone",
                [
                    Cl.stringAscii("First Week Champion"),
                    Cl.stringAscii("attendance"),
                    Cl.uint(7),
                    Cl.uint(100)
                ],
                deployer
            );
            
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-achievement-milestone",
                [Cl.uint(1)],
                deployer
            );
            // Achievement milestone should be present (not none)
            expect(result).not.toBeNone();
        });

        it("should claim achievement reward", () => {
            simnet.callPublicFn(
                contractName,
                "create-achievement-milestone",
                [
                    Cl.stringAscii("First Week Champion"),
                    Cl.stringAscii("attendance"),
                    Cl.uint(7),
                    Cl.uint(100)
                ],
                deployer
            );
            
            const { result } = simnet.callPublicFn(
                contractName,
                "claim-achievement-reward",
                [Cl.uint(1), Cl.none()], // milestone-id, competition-id (optional)
                student1
            );
            expect(result).toBeOk(Cl.bool(true));
        });

        it("should prevent duplicate achievement claims", () => {
            simnet.callPublicFn(
                contractName,
                "create-achievement-milestone",
                [
                    Cl.stringAscii("First Week Champion"),
                    Cl.stringAscii("attendance"),
                    Cl.uint(7),
                    Cl.uint(100)
                ],
                deployer
            );
            
            simnet.callPublicFn(
                contractName,
                "claim-achievement-reward",
                [Cl.uint(1), Cl.none()],
                student1
            );
            
            const { result } = simnet.callPublicFn(
                contractName,
                "claim-achievement-reward",
                [Cl.uint(1), Cl.none()], // Same milestone
                student1
            );
            expect(result).toBeErr(Cl.uint(504)); // err-reward-already-claimed
        });
    });

    describe("Integration Tests", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "create-class",
                [Cl.stringAscii("Mathematics 101")],
                teacher1
            );
        });

        it("should update leaderboard stats when marking attendance", () => {
            // Mark attendance which should trigger leaderboard update
            simnet.callPublicFn(
                contractName,
                "mark-attendance",
                [Cl.uint(1), Cl.uint(1), Cl.uint(1)],
                teacher1
            );
            
            // Check that leaderboard stats were updated
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-student-leaderboard-stats",
                [Cl.principal(student1)],
                deployer
            );
            // Leaderboard stats should be present after attendance marking
            expect(result).not.toBeNone();
        });

        it("should update leaderboard stats when claiming badges", () => {
            // Mark sufficient attendance for badge
            for (let session = 1; session <= 5; session++) {
                simnet.callPublicFn(
                    contractName,
                    "mark-attendance",
                    [Cl.uint(1), Cl.uint(1), Cl.uint(session)],
                    teacher1
                );
            }
            
            // Claim badge which should trigger leaderboard update
            simnet.callPublicFn(
                contractName,
                "claim-badge",
                [Cl.uint(1), Cl.uint(3), Cl.uint(1)], // Participant badge
                student1
            );
            
            // Verify token was minted
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-token-info",
                [Cl.uint(1)], // First token
                deployer
            );
            // Token metadata should be present
            expect(result).not.toBeNone();
        });

        it("should handle competition and achievement interaction", () => {
            // Create competition
            simnet.callPublicFn(
                contractName,
                "create-competition",
                [
                    Cl.stringAscii("Spring Challenge"),
                    Cl.stringAscii("Attend sessions to win"),
                    Cl.uint(1),
                    Cl.uint(1000),
                    Cl.uint(1000),
                    Cl.stringAscii("attendance-challenge")
                ],
                deployer
            );
            
            // Create achievement milestone
            simnet.callPublicFn(
                contractName,
                "create-achievement-milestone",
                [
                    Cl.stringAscii("Competition Winner"),
                    Cl.stringAscii("competition"),
                    Cl.uint(1),
                    Cl.uint(500)
                ],
                deployer
            );
            
            // Join competition
            simnet.callPublicFn(contractName, "join-competition", [Cl.uint(1)], student1);
            
            // Claim achievement with competition context
            const { result } = simnet.callPublicFn(
                contractName,
                "claim-achievement-reward",
                [Cl.uint(1), Cl.some(Cl.uint(1))], // milestone-id, competition-id
                student1
            );
            expect(result).toBeOk(Cl.bool(true));
        });
    });

    describe("NFT Functions", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
            simnet.callPublicFn(
                contractName,
                "register-student",
                [Cl.principal(student1), Cl.stringAscii("Alice Johnson")],
                teacher1
            );
            simnet.callPublicFn(
                contractName,
                "create-class",
                [Cl.stringAscii("Mathematics 101")],
                teacher1
            );
            
            // Mark sufficient attendance and claim a badge
            for (let session = 1; session <= 5; session++) {
                simnet.callPublicFn(
                    contractName,
                    "mark-attendance",
                    [Cl.uint(1), Cl.uint(1), Cl.uint(session)],
                    teacher1
                );
            }
            simnet.callPublicFn(
                contractName,
                "claim-badge",
                [Cl.uint(1), Cl.uint(3), Cl.uint(1)],
                student1
            );
        });

        it("should get last token ID", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "get-last-token-id",
                [],
                deployer
            );
            expect(result).toBeOk(Cl.uint(1));
        });

        it("should get token URI", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "get-token-uri",
                [Cl.uint(1)],
                deployer
            );
            expect(result).toBeOk(Cl.some(Cl.stringAscii("ipfs://participant-badge")));
        });

        it("should get token owner", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "get-owner",
                [Cl.uint(1)],
                deployer
            );
            expect(result).toBeOk(Cl.some(Cl.principal(student1)));
        });

        it("should transfer token", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "transfer",
                [Cl.uint(1), Cl.principal(student1), Cl.principal(student2)],
                student1
            );
            expect(result).toBeOk(Cl.bool(true));
        });
    });

    describe("Error Handling", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
        });

        it("should handle invalid metric in leaderboard functions", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "get-leaderboard-rankings",
                [Cl.stringAscii("invalid-metric"), Cl.uint(10)],
                deployer
            );
            expect(result).toBeErr(Cl.uint(401)); // err-leaderboard-not-found
        });

        it("should handle non-existent competition", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "join-competition",
                [Cl.uint(999)], // Non-existent competition
                student1
            );
            expect(result).toBeErr(Cl.uint(500)); // err-competition-not-active
        });

        it("should handle non-existent milestone", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "claim-achievement-reward",
                [Cl.uint(999), Cl.none()], // Non-existent milestone
                student1
            );
            expect(result).toBeErr(Cl.uint(503)); // err-milestone-not-achieved
        });

        it("should handle invalid token ID in NFT functions", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "get-token-uri",
                [Cl.uint(999)], // Non-existent token
                deployer
            );
            // Should return an error (not ok)
            expect(result).not.toBeOk();
        });
    });

    describe("Edge Cases", () => {
        beforeEach(() => {
            simnet.callPublicFn(contractName, "initialize-badge-types", [], deployer);
            simnet.callPublicFn(contractName, "authorize-teacher", [Cl.principal(teacher1)], deployer);
        });

        it("should handle competition with invalid time range", () => {
            const { result } = simnet.callPublicFn(
                contractName,
                "create-competition",
                [
                    Cl.stringAscii("Invalid Competition"),
                    Cl.stringAscii("End before start"),
                    Cl.uint(200), // start-block
                    Cl.uint(100), // end-block (before start)
                    Cl.uint(1000),
                    Cl.stringAscii("test")
                ],
                deployer
            );
            expect(result).toBeErr(Cl.uint(500)); // err-competition-not-active
        });

        it("should handle empty attendance record access", () => {
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-attendance-record",
                [Cl.uint(1), Cl.uint(1)], // Non-existent records
                deployer
            );
            expect(result).toBeNone();
        });

        it("should handle non-existent student leaderboard stats", () => {
            const { result } = simnet.callReadOnlyFn(
                contractName,
                "get-student-leaderboard-stats",
                [Cl.principal(student3)], // Unregistered student
                deployer
            );
            expect(result).toBeNone();
        });
    });
});
