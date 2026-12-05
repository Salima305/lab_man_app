# Laboratory Management Application – Architecture

**Document:** Architecture  
**Version:** 1.0  
**Status:** Draft – Pending Final Blueprint Approval  
**Last Updated:** 4 December 2026

---

## 1. Architecture Overview

The Laboratory Management Application will use a client-server architecture.

The Flutter application will provide the user interface. The Go backend will handle business logic, authentication, authorization, validation, and database operations. MongoDB will store application data.

### 1.1 Technology Stack

| Layer                     | Technology                 | Purpose                         |
| ------------------------- | -------------------------- | ------------------------------- |
| Frontend                  | Flutter                    | Cross-platform user interface   |
| Language                  | Dart                       | Flutter application development |
| Backend                   | Go (Golang)                | API and business logic          |
| HTTP Framework            | Gin                        | REST API routing and middleware |
| Database                  | MongoDB                    | Application data storage        |
| Database Driver           | Official MongoDB Go Driver | Go–MongoDB communication        |
| Authentication            | JWT                        | User authentication             |
| Password Security         | bcrypt                     | Password hashing                |
| Frontend State Management | Riverpod                   | Application state management    |
| Frontend Navigation       | GoRouter                   | Route management and guards     |
| API Communication         | Dio                        | HTTP requests and responses     |

**Note:** This is the proposed baseline stack. Final approval is required before implementation.

---

## 2. High-Level System Architecture

The application will follow a layered architecture with clear separation of responsibilities.

```text
              FLUTTER APPLICATION
        ┌─────────────────────────────┐
        │        Presentation         │
        │  Screens and UI Components  │
        ├─────────────────────────────┤
        │       State Management      │
        │           Riverpod          │
        ├─────────────────────────────┤
        │       Navigation            │
        │          GoRouter           │
        ├─────────────────────────────┤
        │       API Services          │
        │            Dio              │
        └──────────────┬──────────────┘
                       │
                  REST / JSON
                       │
        ┌──────────────▼──────────────┐
        │          GO BACKEND         │
        │                             │
        │       Gin HTTP Router       │
        ├─────────────────────────────┤
        │       Middleware            │
        │   JWT Authentication        │
        │   Role Authorization        │
        ├─────────────────────────────┤
        │         Handlers            │
        │      Request Handling       │
        ├─────────────────────────────┤
        │          Services           │
        │       Business Logic        │
        ├─────────────────────────────┤
        │        Repository           │
        │      Database Access        │
        ├─────────────────────────────┤
        │          Models             │
        │      Data Structures        │
        └──────────────┬──────────────┘
                       │
                 MongoDB Driver
                       │
        ┌──────────────▼──────────────┐
        │          MongoDB            │
        │                             │
        │  users                      │
        │  refresh_sessions           │
        │  patients                   │
        │  tests                      │
        │  bills                      │
        │  reports                    │
        └─────────────────────────────┘
```

---

## 3. Backend Architecture

### 3.1 Architectural Style

The backend will use a **layered modular monolith**.

The application will run as one Go backend application, with code organized into separate modules and layers.

This approach provides:

- Clear separation of responsibilities.
- Easier debugging and testing.
- Reusable business logic.
- Simpler deployment.
- Less complexity than microservices.

Microservices are not required for this assessment.

### 3.2 Backend Layers

**1. Router Layer**

Responsible for:

- Defining API routes.
- Connecting routes to handlers.
- Applying authentication and authorization middleware.

**2. Middleware Layer**

Responsible for:

- JWT token verification.
- Extracting authenticated user information.
- Role-based access control.
- Handling unauthorized requests.

**3. Handler Layer**

Responsible for:

- Receiving HTTP requests.
- Reading request parameters and JSON bodies.
- Validating request structure.
- Calling service methods.
- Returning appropriate HTTP responses.

Handlers should not contain complex business logic.

**4. Service Layer**

Responsible for:

- Application business rules.
- Billing calculations.
- Patient and test operations.
- Report creation and updates.
- Dashboard statistics.
- Workflow validation.

**5. Repository Layer**

Responsible for:

- MongoDB queries.
- Creating, reading, updating, and deleting records.
- Database filtering and aggregation.
- Managing database operations.

**6. Model Layer**

Contains Go structures representing application data and database documents.

---

## 4. Proposed Backend Folder Structure

```text
backend/
│
├── cmd/
│   └── api/
│       └── main.go
│
├── config/
│   └── config.go
│
├── internal/
│   │
│   ├── database/
│   │   └── mongodb.go
│   │
│   ├── models/
│   │
│   ├── middleware/
│   │
│   ├── handlers/
│   │
│   ├── services/
│   │
│   ├── repositories/
│   │
│   ├── routes/
│   │
│   ├── validators/
│   │
│   └── utils/
│
├── tests/
│
├── .env
├── .env.example
├── .gitignore
├── go.mod
└── go.sum
```

The exact files and module boundaries will be finalized during implementation planning. Avoid creating empty or unnecessary packages.

---

## 5. Database Architecture

### 5.1 Database

MongoDB will be used as the primary database.

The initial architecture baseline contains five collections:

1. `users`
2. `patients`
3. `tests`
4. `bills`
5. `reports`

### 5.2 Collection Responsibilities

| Collection | Responsibility                                       |
| ---------- | ---------------------------------------------------- |
| users      | Stores Admin and Staff accounts                      |
| patients   | Stores reusable patient records                      |
| tests      | Stores laboratory test catalog and parameters        |
| bills      | Stores patient billing and selected test information |
| reports    | Stores laboratory test results                       |

### 5.3 Relationships

The proposed relationships are:

```text
users
  │
  ├── Creates bills
  │
  └── Creates or updates reports

patients
  │
  └── Has multiple bills

bills
  │
  ├── References one patient
  │
  ├── Contains multiple selected tests
  │
  └── Has multiple reports

tests
  │
  ├── Can be included in multiple bills
  │
  └── Can be referenced by multiple reports

reports
  │
  ├── References one bill
  │
  └── References one test
```

MongoDB references will be used where records need independent management and reuse.

Historical snapshots of relevant patient and test information will be retained in bills and reports where appropriate. This helps preserve historical records if patient details or test prices change later.

Catalog lifecycle: tests removed by an Admin are deactivated (`isActive: false`) rather than physically deleted. The active catalog and new billing lookup exclude deactivated tests. Historical report workflows may still load the stored test definition, while bills and reports retain their saved snapshots. Existing test documents without an `isActive` field remain active for backward compatibility.

### 5.4 Important Database Design Decisions

- Use MongoDB ObjectIDs for document identifiers.
- Store passwords only as secure hashes.
- Validate required fields before database operations.
- Use appropriate unique indexes.
- Index frequently queried reference fields.
- Store timestamps for record creation and updates.
- Store the user responsible for important changes.
- Calculate bill totals on the backend.
- Preserve the price charged at the time a bill was created.
- Keep reports linked to their corresponding bills and tests.

### 5.5 Schema Approval Note

The supplementary architecture PDF proposes four collections by embedding patient information inside bills.

This architecture document instead proposes a separate `patients` collection to support reusable patient records and patient lookup.

The five-collection approach is the current architecture baseline, but this difference must be considered during final blueprint approval.

---

## 6. Authentication and Authorization Architecture

### 6.1 Authentication

JWT-based authentication will be used.

Proposed login flow:

1. User enters email and password in Flutter.
2. Flutter sends the credentials to the Go backend.
3. Backend finds the user account.
4. Backend compares the submitted password with the stored bcrypt hash.
5. Backend generates a JWT if the credentials are valid.
6. Flutter stores the authentication token securely.
7. Flutter includes the token in subsequent protected API requests.

### 6.2 Authorization

The application supports two roles:

- Admin
- Staff

Backend middleware will enforce role permissions.

| Feature                 | Admin | Staff |
| ----------------------- | ----- | ----- |
| Login                   | Yes   | Yes   |
| Dashboard               | Yes   | No    |
| Billing                 | Yes   | Yes   |
| Patient management      | Yes   | Yes   |
| Laboratory report entry | Yes   | Yes   |
| Test catalog management | Yes   | No    |
| User management         | Yes   | No    |

These permissions are the proposed baseline and must remain consistent with the approved requirements.

### 6.3 Security Rule

Flutter route guards and navigation visibility are not security boundaries.

The Go backend must independently verify the JWT and the user's role before allowing access to protected endpoints.

A Staff user must not be able to access Admin-only dashboard APIs by manually sending an HTTP request.

---

## 7. API Architecture

The backend will expose REST APIs using JSON request and response bodies.

API routes will be grouped by feature.

### 7.1 Proposed API Modules

| Module         | Responsibility                      |
| -------------- | ----------------------------------- |
| Authentication | Login and authentication            |
| Profiles       | Read and update the authenticated user's display name |
| Users          | Staff invitations and activation    |
| Patients       | Patient registration and lookup     |
| Tests          | Laboratory test catalog             |
| Bills          | Bill creation and management        |
| Reports        | Laboratory report entry and updates |
| Dashboard      | Admin dashboard statistics          |

The profile API is implemented at `GET /api/profile` and `PATCH /api/profile`.
Both routes require a valid bearer token. The user ID comes from token claims;
profile updates accept only a display name.

### 7.2 API Design Principles

- Use appropriate HTTP methods.
- Return consistent JSON responses.
- Use meaningful HTTP status codes.
- Validate all incoming requests.
- Handle errors consistently.
- Protect restricted endpoints with middleware.
- Apply pagination to large lists where required.
- Never trust frontend-calculated billing totals.

**Important:** These are API modules, not finalized endpoint definitions. Exact paths, methods, request fields, and response formats must be established before implementation. No endpoint should be assumed to exist until it is designed and implemented.

---

## 8. Billing Workflow Architecture

Proposed billing execution flow:

```text
Staff/Admin
    │
    ▼
Search or Register Patient
    │
    ▼
Select Laboratory Tests
    │
    ▼
Flutter Displays Estimated Total
    │
    ▼
Send Bill Request to Backend
    │
    ▼
Backend Validates Patient and Tests
    │
    ▼
Backend Retrieves Current Test Prices
    │
    ▼
Backend Calculates Final Total
    │
    ▼
Create Bill in MongoDB
    │
    ▼
Return Bill Details
```

### Important Rules

- The backend is responsible for the authoritative bill calculation.
- Test prices must be retrieved from the database.
- The frontend must not be trusted to determine the final amount.
- Bills should retain historical test names and prices.
- A bill can contain multiple laboratory tests.
- Each selected test should be associated with its corresponding report workflow.

Discounts and payment methods will only be implemented if confirmed in the final requirements.

---

## 9. Laboratory Report Workflow Architecture

A report belongs to a particular billed test.

Proposed workflow:

```text
Bill Created
    │
    ▼
Selected Tests Become Report Tasks
    │
    ▼
Staff/Admin Opens Report Worklist
    │
    ▼
Select Patient and Billed Test
    │
    ▼
Load Test Parameters and Reference Ranges
    │
    ▼
Enter Laboratory Results
    │
    ▼
Backend Validates and Saves Results
    │
    ▼
Save as Draft or Mark Complete
    │
    ▼
Update Corresponding Report Status
    │
    ▼
Recalculate Overall Bill Report Status
```

### Important Rules

- Reports must reference the correct bill and test.
- Each billed test should have its own report record.
- Results should retain parameter names, values, units, and reference ranges.
- Abnormal values may be flagged as high or low.
- Abnormal flags are informational indicators, not medical diagnoses.
- A report can be saved as a draft and updated.
- Completing one report must not automatically mark the entire bill as completed if other reports are still pending.

A separate Pathologist role and approval workflow are not included in the initial two-role assessment scope.

---

## 10. Admin Dashboard Architecture

The dashboard will be accessible only to Admin users.

The backend will provide dashboard information using MongoDB aggregation queries where appropriate.

Proposed dashboard information:

- Total revenue.
- Today's collection.
- Total bills.
- Total patients.
- Pending reports.
- Completed reports.
- Recent bills.
- Popular laboratory tests.

The dashboard API must be protected by Admin authorization middleware.

Staff must receive an unauthorized or forbidden response when attempting to access dashboard data.

---

## 11. Flutter Frontend Architecture

### 11.1 Architectural Approach

Flutter will use a feature-based structure with separation between:

- Presentation.
- State management.
- API communication.
- Data models.
- Navigation.

Riverpod will manage application state, GoRouter will manage navigation, and Dio will handle API communication.

### 11.2 Proposed Frontend Folder Structure

```text
frontend/
│
├── lib/
│   │
│   ├── main.dart
│   │
│   ├── core/
│   │   ├── config/
│   │   ├── constants/
│   │   ├── network/
│   │   ├── router/
│   │   ├── theme/
│   │   ├── utils/
│   │   └── widgets/
│   │
│   ├── features/
│   │   │
│   │   ├── auth/
│   │   │   ├── data/
│   │   │   ├── providers/
│   │   │   └── presentation/
│   │   │
│   │   ├── dashboard/
│   │   │   ├── data/
│   │   │   ├── providers/
│   │   │   └── presentation/
│   │   │
│   │   ├── patients/
│   │   │   ├── data/
│   │   │   ├── providers/
│   │   │   └── presentation/
│   │   │
│   │   ├── tests/
│   │   │   ├── data/
│   │   │   ├── providers/
│   │   │   └── presentation/
│   │   │
│   │   ├── billing/
│   │   │   ├── data/
│   │   │   ├── providers/
│   │   │   └── presentation/
│   │   │
│   │   └── reports/
│   │       ├── data/
│   │       ├── providers/
│   │       └── presentation/
│   │
│   └── shared/
│       ├── models/
│       └── widgets/
│
├── test/
├── pubspec.yaml
└── README.md
```

The final structure may be adjusted to avoid unnecessary files or abstractions.

### 11.3 Responsive Design

The application must support:

- Desktop.
- Tablet.
- Mobile.

Desktop will use a sidebar navigation layout.

Mobile will use a compact navigation layout with bottom navigation where appropriate.

Tablet will use an adapted navigation layout.

The interface must not simply shrink desktop screens. Forms, tables, report entry, and navigation must adapt to the available screen size.

### 11.4 Theme Architecture

The application will support:

- Dark mode as the default theme.
- User-accessible light/dark theme switching.
- Consistent theme colors and reusable components.

The final theme colors must be checked for contrast, readability, and accessibility.

Reports intended for printing or PDF export should use a white print-friendly layout regardless of the application's selected theme.

---

## 12. Error Handling and Validation

### Backend

The backend must:

- Validate incoming request data.
- Return meaningful HTTP status codes.
- Avoid exposing internal errors or sensitive information.
- Handle database failures.
- Verify user permissions.
- Validate business rules before writing data.

### Frontend

The frontend must:

- Display validation messages.
- Show loading indicators.
- Handle API failures.
- Display success and error feedback.
- Prevent accidental duplicate submissions where appropriate.
- Handle expired or invalid authentication tokens.

---

## 13. Security Architecture

Important security measures:

1. Store passwords using bcrypt hashes.
2. Never store plain-text passwords.
3. Keep secrets and database credentials in environment variables.
4. Validate JWT tokens on protected routes.
5. Enforce role authorization on the backend.
6. Validate incoming data.
7. Avoid exposing sensitive patient information unnecessarily.
8. Use HTTPS in production.
9. Avoid logging passwords, JWTs, or other sensitive information.
10. Apply appropriate database access controls.

Security implementation must be tested rather than assumed to work.

---

## 14. Testing Architecture

Testing will cover important application behavior.

### Backend Testing

- Authentication success and failure.
- Invalid login credentials.
- Admin-only endpoint access.
- Staff access restrictions.
- Patient creation and lookup.
- Test catalog operations.
- Billing calculations.
- Invalid bill requests.
- Report creation and updates.
- Report and bill status consistency.

### Flutter Testing

- Login validation.
- Role-based navigation.
- Responsive layouts.
- Billing form behavior.
- Test selection and total display.
- Report result entry.
- API loading and error states.

### Integration Testing

Verify that Flutter communicates correctly with the Go backend and that data is saved and retrieved correctly from MongoDB.

---

## 15. Optional PDF and Printing Architecture

PDF generation, print preview, and bill printing are conditional features.

The mandatory assessment requirements take priority.

If all mandatory features are implemented and tested before the submission deadline, PDF generation and printing may be added.

Otherwise, these features will remain deferred.

The report and billing data structures should be designed so that a PDF generation feature can be added later without changing the core business logic.

---

## 16. Deferred Enhancements

The following features are outside the initial implementation scope unless additional requirements make them necessary:

- Barcode and QR-based sample tracking.
- Advanced specimen collection and processing workflows.
- Laboratory analyzer integrations.
- Inventory management.
- Separate Phlebotomist and Pathologist roles.
- Advanced report approval workflows.
- Payment gateway integration.
- Microservices architecture.
- Advanced accounting.
- PDF report generation and printing if the mandatory scope is not completed and tested before the deadline.

The architecture should avoid blocking these enhancements, but they must not delay the core assessment.

---

## 17. Architecture Approval Checklist

Before implementation begins, confirm:

- [ ] Flutter and Dart frontend.
- [ ] Go backend using Gin.
- [ ] MongoDB database.
- [ ] Official MongoDB Go Driver.
- [ ] Layered modular monolith.
- [ ] JWT authentication.
- [ ] bcrypt password hashing.
- [ ] Backend-enforced Admin and Staff authorization.
- [ ] Five-collection database baseline.
- [ ] Riverpod state management.
- [ ] GoRouter navigation.
- [ ] Dio API communication.
- [ ] Responsive desktop, tablet, and mobile design.
- [ ] Dark default theme with light/dark switching.
- [ ] Backend-authoritative billing calculations.
- [ ] Reports linked to bills and tests.
- [ ] Admin-only dashboard.
- [ ] Testing of important business and permission rules.
- [ ] PDF generation remains conditional.

**Implementation must not begin until the architecture, requirements, UI/UX, and outstanding decisions have been reviewed and approved.**


## Authentication token lifecycle (implemented 4 Dec 2026)

- Login and Google sign-in return a 15-minute signed JWT access token and a 30-day opaque refresh token. The access token carries an explicit `tokenType: access` claim; middleware rejects tokens without that claim.
- Refresh tokens contain 256 bits of cryptographically random data, are returned once, and are stored in MongoDB only as SHA-256 hashes. `refresh_sessions` has a unique hash index and TTL expiry index.
- `POST /api/auth/refresh` atomically rotates the presented refresh token, preventing reuse of the prior token. `POST /api/auth/logout` revokes the current session. Password reset revokes all refresh sessions for that account.
- Flutter stores both tokens using `flutter_secure_storage`, sends only the access token in the Authorization header, refreshes and retries a protected request once after HTTP 401, and clears local auth state when the server rejects the refresh token.
- Existing sessions from the previous single-token implementation must sign in once after deploying this change; old JWTs are not accepted as access tokens and old local sessions do not have a refresh token.
