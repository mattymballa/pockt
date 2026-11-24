# POCKT – Personal Finance Tracker

POCKT is a mobile personal finance application designed to help students manage their allowances, monitor daily expenses, track savings, and stay on top of their financial responsibilities.

The application aims to make personal money management easier and more accessible through a simple and student-friendly interface.

## Target Users

Students aged 16–24 who want to develop better financial habits and manage their money more effectively.

## Key Features

- **Daily Spending Limit** – Calculates how much a user can spend each day based on their available allowance and recorded expenses.
- **Savings Goals** – Allows users to create savings goals, monitor their progress, and record deposits.
- **Utang Tracker** – Helps users keep track of money they owe and money owed to them.
- **Subscription Tracker** – Records recurring subscriptions and reminds users of upcoming payment dates.
- **Transaction History** – Provides a record of the user's financial activities.

## Technology Stack

| Component | Technology |
|---|---|
| Mobile Frontend | Flutter |
| Programming Language | Dart |
| Backend | Java |
| Backend Framework | Spring Boot |
| Database | MySQL |
| API Architecture | REST API |
| Version Control | Git and GitHub |

## Development Tools

| Tool | Purpose |
|---|---|
| Visual Studio Code | Main code editor for frontend and backend development |
| MySQL Workbench | Database management and SQL queries |
| Postman | Testing backend API requests and responses |
| Git | Version control |
| GitHub | Source code hosting and team collaboration |

## Prerequisites

All developers should install the following:

### Required for All Developers

- **Visual Studio Code** – Main code editor.
- **Git** – Version control system.
- **Flutter SDK** – Required for mobile application development.
- **Android Studio** – Provides the Android SDK and emulator.
- **Flutter Extension** – Provides Flutter development support in VS Code.
- **Dart Extension** – Provides Dart language support in VS Code.

### Backend Requirements

Developers working on the backend should also install:

- **Java Development Kit (JDK 21)** – Required to develop and run the Spring Boot backend.
- **Spring Boot Extension Pack** – Provides Spring Boot development support in VS Code.
- **Extension Pack for Java** – Provides Java language support, debugging, and project management.
- **MySQL Server** – Stores the application's data.
- **MySQL Workbench** – Provides a graphical interface for managing the database.
- **Postman** – Used to test backend REST APIs.

## VS Code Extensions

Install the following extensions through the VS Code Extensions Marketplace:

| Extension | Purpose |
|---|---|
| Flutter | Flutter application development |
| Dart | Dart language support |
| Extension Pack for Java | Java development and debugging |
| Spring Boot Extension Pack | Spring Boot development support |

## Getting Started

### 1. Clone the Repository

Open your terminal and run:

```bash
git clone https://github.com/mattymballa/pockt.git
```

Navigate to the project directory:

```bash
cd pockt
```

Open the project in VS Code:

```bash
code .
```

### 2. Frontend Setup (Flutter)

Install the Flutter dependencies:

```bash
flutter pub get
```

Check your Flutter installation:

```bash
flutter doctor
```

Make sure an Android emulator is running or an Android device is connected.

Run the application:

```bash
flutter run
```

### 3. Backend Setup (Java + Spring Boot)

The backend project will be located inside the `backend/` directory.

**Creating the Spring Boot Project**

1. Visit [Spring Initializr](https://start.spring.io/).
2. Select the following configurations:

| Setting | Configuration |
|---|---|
| Project | Maven |
| Language | Java |
| Spring Boot | Latest stable version compatible with JDK 21 |
| Packaging | Jar |
| Java | 21 |

3. Add the following dependencies:
   - Spring Web
   - Spring Data JPA
   - MySQL Driver
   - Validation
   - Spring Boot DevTools

4. Generate the project and place its contents inside the repository's `backend/` directory.

**Running the Backend**

Open a terminal inside the `backend/` directory and run:

Windows:

```powershell
.\mvnw.cmd spring-boot:run
```

macOS/Linux:

```bash
./mvnw spring-boot:run
```

### 4. Database Setup (MySQL)

1. Install and start MySQL Server.
2. Open MySQL Workbench.
3. Create the POCKT database:

```sql
CREATE DATABASE pockt_db;
```

4. Configure the Spring Boot database connection in `application.properties`:

```properties
spring.datasource.url=jdbc:mysql://localhost:3306/pockt_db
spring.datasource.username=${DB_USERNAME}
spring.datasource.password=${DB_PASSWORD}

spring.jpa.hibernate.ddl-auto=update
spring.jpa.show-sql=true
```

Set the `DB_USERNAME` and `DB_PASSWORD` environment variables to your local MySQL credentials before running the backend.

**Important:** Do not commit database passwords or other private credentials to GitHub. Each developer should configure their own local credentials.

### 5. API Testing (Postman)

Postman will be used to test the backend REST API independently from the Flutter application.

It can be used to:
- Test user registration and login.
- Send and retrieve transaction records.
- Test savings and allowance operations.
- Verify API responses and identify errors.

Download Postman: https://www.postman.com/downloads/

## Project Structure

The repository will follow this planned structure:

```text
pockt/
│
├── android/
├── ios/
├── lib/
│   ├── main.dart
│   ├── models/
│   ├── screens/
│   ├── services/
│   ├── widgets/
│   └── utils/
│
├── backend/
│   ├── src/
│   │   ├── main/
│   │   │   ├── java/
│   │   │   │   └── com/pockt/
│   │   │   │       ├── controller/
│   │   │   │       ├── service/
│   │   │   │       ├── repository/
│   │   │   │       ├── model/
│   │   │   │       ├── dto/
│   │   │   │       └── config/
│   │   │   └── resources/
│   │   │       └── application.properties
│   │   └── test/
│   ├── pom.xml
│   └── mvnw
│
├── test/
├── pubspec.yaml
├── pubspec.lock
├── .gitignore
└── README.md
```

*Note: This is the planned structure. Some directories and files will be created as development progresses.*

## Git Collaboration Workflow

To keep development organized, all members should follow the same Git workflow.

**1. Clone the Repository**

```bash
git clone https://github.com/mattymballa/pockt.git
```

**2. Create a Branch**

Before working on a feature, create a separate branch:

```bash
git switch -c feature/feature-name
```

Example:

```bash
git switch -c feature/login
```

**3. Commit and Push Changes**

After completing your changes:

```bash
git add .
git commit -m "Describe your changes"
git push -u origin feature/feature-name
```

**4. Create a Pull Request**

1. Open the POCKT repository on GitHub.
2. Create a Pull Request from your branch into `main`.
3. Review the changes.
4. Merge the Pull Request once approved.

**Important:** Do not push directly to the `main` branch. All changes should go through Pull Requests.

## Team Members

| Member | Role |
|---|---|
| Chloe Bernardo | Frontend Developer |
| Cedrick Eusebio | Frontend Developer |
| Joriz Panti | Backend Developer |
| Isaac Tilos | Backend Developer |
| Mattheus Ymballa | Backend Developer |
| Ludwig calayo | Database |

## Repository

GitHub: https://github.com/mattymballa/pockt

---

*POCKT – Making every peso count.*
