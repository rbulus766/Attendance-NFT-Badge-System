# 🎓 Attendance NFT Badge System

A comprehensive smart contract system built on Stacks blockchain that awards students NFT badges for class attendance, encouraging consistent participation and creating verifiable achievement records.

## 🌟 Features

### 👨‍🏫 For Teachers & Administrators
- **Teacher Authorization**: Contract owner can authorize teachers to manage classes
- **Class Creation**: Teachers can create and manage their own classes
- **Attendance Tracking**: Mark student attendance for individual sessions
- **Student Registration**: Register students with their wallet addresses

### 🎒 For Students
- **NFT Badge Collection**: Earn unique NFT badges based on attendance milestones
- **Achievement Levels**: Multiple badge types for different attendance thresholds
- **Verifiable Records**: Blockchain-verified attendance history
- **Transferable Badges**: Own and transfer your achievement NFTs

### 🏆 Badge Types
- **🎯 Perfect Attendance**: 100% attendance (10+ sessions)
- **⭐ Regular Attendee**: 80% attendance (8+ sessions)
- **🎈 Participant**: 50% attendance (5+ sessions)
- **🐦 Early Bird**: First 3 sessions attended

## 🚀 Quick Start

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js for testing

### Installation
```bash
git clone <repository-url>
cd Attendance-NFT-Badge-System
clarinet check
```

### Testing
```bash
npm install
npm test
```

## 📚 Contract Functions

### 🔧 Administrative Functions

#### Initialize Badge Types
```clarity
(initialize-badge-types)
```
Sets up the default badge types (run once after deployment).

#### Authorize Teacher
```clarity
(authorize-teacher (teacher principal))
```
Grants teaching permissions to a user.

#### Register Student
```clarity
(register-student (wallet principal) (name (string-ascii 64)))
```
Registers a new student with their wallet address.

### 📖 Class Management

#### Create Class
```clarity
(create-class (name (string-ascii 64)))
```
Creates a new class (teachers and admins only).

#### Mark Attendance
```clarity
(mark-attendance (class-id uint) (student-id uint) (session-id uint))
```
Records attendance for a specific session.

### 🏅 Badge Management

#### Claim Badge
```clarity
(claim-badge (student-id uint) (badge-type uint) (class-id uint))
```
Students can claim badges they've earned based on attendance.

#### Check Eligibility
```clarity
(check-badge-eligibility (student-id uint) (badge-type uint) (class-id uint))
```
Verify if a student is eligible for a specific badge.

### 🔍 Read-Only Functions

#### Get Student Info
```clarity
(get-student-info (student-id uint))
```
Retrieve student details and total attendance.

#### Get Attendance Record
```clarity
(get-attendance-record (class-id uint) (student-id uint))
```
View detailed attendance history for a student in a class.

#### Get Badge Info
```clarity
(get-badge-info (badge-type uint))
```
Get details about a specific badge type.

## 🎯 Usage Examples

### Setting up the System
1. Deploy the contract
2. Run `initialize-badge-types` to set up default badges
3. Use `authorize-teacher` to grant teaching permissions
4. Register students with `register-student`

### Daily Workflow
1. Teacher creates a class with `create-class`
2. For each session, use `mark-attendance` to record who attended
3. Students can check their eligibility and claim badges
4. NFT badges are automatically minted when claimed

### Student Experience
1. Check attendance record with `get-attendance-record`
2. View available badges with `get-badge-info`
3. Claim earned badges with `claim-badge`
4. Transfer or showcase NFT badges

## 🛡️ Security Features

- **Owner Controls**: Only contract owner can authorize teachers and create badge types
- **Teacher Permissions**: Only authorized teachers can manage their classes
- **Student Verification**: Students can only claim badges they've earned
- **Duplicate Prevention**: Prevents duplicate attendance marking and badge claiming
- **Data Integrity**: Immutable attendance records on blockchain

## 🎨 NFT Metadata

Each badge NFT includes:
- Badge type and description
- Student information
- Class association
- Issuance timestamp
- Metadata URI for visual representation

## 📊 Data Structure

The contract maintains several key data maps:
- **Students**: Wallet addresses, names, and total attendance
- **Classes**: Class information and associated teachers
- **Attendance Records**: Detailed session-by-session tracking
- **Badge Types**: Configurable achievement levels
- **Student Badges**: Claimed badges and NFT tokens

## 🔮 Future Enhancements

- **Semester/Term Support**: Group classes by academic periods
- **Attendance Streaks**: Reward consecutive attendance
- **Class-Specific Badges**: Custom badges for individual classes
- **Attendance Analytics**: Detailed reporting and insights
- **Integration APIs**: Connect with existing school systems

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly with `clarinet check`
5. Submit a pull request

## 📄 License

This project is open source and available under the [MIT License](LICENSE).

## 🆘 Support

For questions or issues:
- Check the contract documentation
- Review test files for usage examples
- Open an issue on GitHub

---

**Built with ❤️ on Stacks blockchain**
