# Laboratory Management Application — Requirements

**Document:** requirements.md  
**Version:** 1.0  
**Status:** Draft — Pending Final Blueprint Approval  
**Last Updated:** 28 November 2026

---

## 1. Project Overview

The Laboratory Management Application is a web/mobile application designed to manage user access, patient billing, laboratory test selection, laboratory report entry, and administrative dashboard information.

The application will have two user roles:

- **Admin**
- **Staff**

The frontend will be developed using Flutter and Dart. The backend will use Go (Golang), with MongoDB as the database.

The system must enforce role-based permissions on the backend, maintain reliable relationships between patients, bills, tests, and reports, and provide a responsive interface for desktop and mobile users.

## 2. Project Objectives

The main objectives are:

1. Provide secure login and authentication.
2. Restrict application functionality according to user roles.
3. Provide an Admin-only dashboard.
4. Allow authorized users to register and manage patient information.
5. Allow users to create bills by selecting laboratory tests.
6. Calculate bill totals accurately using test prices.
7. Allow users to enter and update laboratory test results.
8. Link reports to the correct patients, bills, and tests.
9. Provide a modern, responsive interface for desktop and mobile devices.
10. Maintain data integrity, security, and maintainability.

## 3. User Roles and Permissions

### 3.1 Admin

The Admin has access to all application modules.

| Module                  | Permission                          |
| ----------------------- | ----------------------------------- |
| Login                   | Allowed                             |
| Dashboard               | Allowed                             |
| Patient management      | Allowed                             |
| Test catalog management | Allowed                             |
| Billing                 | Allowed                             |
| Laboratory report entry | Allowed                             |
| Report management       | Allowed                             |
| User management         | Allowed, subject to finalized scope |

### 3.2 Staff

Staff members can access operational modules but must not access administrative dashboard functionality.

| Module                  | Permission                                        |
| ----------------------- | ------------------------------------------------- |
| Login                   | Allowed                                           |
| Dashboard               | Not allowed                                       |
| Patient management      | As required for billing and operational workflows |
| Test catalog            | View/select tests; management restricted          |
| Billing                 | Allowed                                           |
| Laboratory report entry | Allowed                                           |
| Report management       | Allowed within authorized workflow                |
| User management         | Not allowed                                       |

**Important security requirement:**

Role-based access control must be enforced by the Go backend.

Flutter navigation guards and hidden menu items are only user-interface protections. They must not be treated as the actual security mechanism.

A Staff user must receive an unauthorized/forbidden response when attempting to access Admin-only APIs, even if the request is sent outside the Flutter application.

## 4. Functional Requirements

### 4.1 Authentication

The application must provide a login screen.

Requirements:

- Users must log in using their registered credentials.
- Passwords must be securely hashed before storage.
- The backend must authenticate credentials.
- The authenticated user must have an Admin or Staff role.
- The backend must issue an authentication token.
- Protected API endpoints must validate authentication.
- Invalid credentials must produce an appropriate error response.
- Unauthorized requests must be rejected.
- Logout must clear the application's authentication state and stored credentials.

**Security baseline:**

- JWT-based authentication.
- bcrypt password hashing.
- Backend authentication middleware.
- Backend role authorization middleware.

Token expiration, refresh-token handling, and secure token storage will be finalized in the architecture document.

### 4.2 User Profile

Both Admin and Staff users must be able to view their own profile after signing in.
The profile displays the user's name, email address, role, and account creation date.
The user may update their display name. Email and role are read-only in this flow.
The backend must identify the account from the authenticated token; clients cannot
select another user's profile by supplying an account ID.

### 4.3 Admin Dashboard

The dashboard must be accessible only to Admin users.

It should provide useful laboratory statistics and operational information.

The initial dashboard requirements are:

- Total revenue.
- Today's collection.
- Total bills.
- Pending reports.
- Completed reports.
- Recent bills or activity.

The dashboard should retrieve statistics from the backend rather than calculate business totals using incomplete frontend data.

MongoDB aggregation may be used for dashboard statistics.

**Access restriction:**

- Admin can access the dashboard screen and dashboard APIs.
- Staff cannot access either the dashboard screen or its APIs.
- Dashboard authorization must be checked by the backend.

### 4.4 Patient Management

The application must support patient information required for billing and laboratory reports.

Initial patient information:

- Patient name.
- Age.
- Gender.
- Phone number.

Expected operations:

- Register a patient.
- Search for an existing patient.
- Retrieve patient information.
- Reuse existing patient information when creating another bill.

A separate patient collection is the current proposed architecture baseline. This differs from the supplementary architecture PDF, which proposes embedding patient details inside bills. The final decision will be documented in `architecture.md` and `decision-log.md`.

### 4.5 Test Catalog Management

The application must maintain a laboratory test catalog.

A test may contain:

- Test name.
- Test code.
- Category.
- Price.
- Result parameters.
- Parameter units.
- Reference ranges.

Expected operations:

- Retrieve available tests.
- Search tests.
- Select tests during billing.
- Allow authorized Admin users to create, update, or manage tests.

Staff should be able to view and select available tests but must not receive unrestricted test-management permissions.

The exact test fields and validation rules will be finalized during database design.

### 4.6 Billing

The application must allow authorized users to create and manage patient bills.

Billing workflow:

1. Select an existing patient or register a new patient.
2. Enter or confirm patient details.
3. Search and select one or more laboratory tests.
4. Retrieve the applicable test prices.
5. Calculate the bill total.
6. Display a bill summary.
7. Generate and save the bill.
8. Make the selected tests available for laboratory report entry.

Initial bill information:

- Bill/order identifier.
- Patient reference.
- Patient information snapshot.
- Selected tests.
- Test price snapshots.
- Total amount.
- Creation date and time.
- Created-by user.
- Relevant bill and report statuses.

**Calculation requirement:**

The Go backend must calculate the authoritative bill total using the current valid test prices.

Flutter may display an estimated total, but the backend must validate the selected tests and calculate the final amount independently.

Historical bill prices must remain unchanged if an Admin updates a test's catalog price later.

Discounts, payment modes, and payment-status workflows are supplementary suggestions and require final scope approval before implementation.

### 4.7 Laboratory Report Entry

The application must provide a module for entering laboratory test results.

Reports must be linked to:

- The correct patient.
- The corresponding bill/order.
- The corresponding laboratory test.

The report-entry workflow should allow authorized users to:

1. View bills or tests awaiting report entry.
2. Select the relevant patient and test.
3. View the test's configured result parameters.
4. Enter observed values.
5. View parameter units and reference ranges.
6. Identify values outside the configured reference range.
7. Enter clinical remarks where applicable.
8. Save a report as a draft.
9. Update an existing report.
10. Mark a report as completed.

The report may contain:

- Patient reference and snapshot.
- Bill reference.
- Test reference.
- Result parameter values.
- Units.
- Reference ranges.
- Abnormal indicators.
- Remarks.
- Created-by and updated-by information.
- Creation and update timestamps.
- Report status.

**Important workflow requirement:**

Each billed test must be tracked independently for report entry.

Completing one report must not automatically mark the entire bill as completed when other test reports are still pending.

The overall bill/report status should reflect the statuses of its associated test reports.

Abnormal-result indicators are informational flags based on configured reference ranges. They are not medical diagnoses or substitutes for clinical validation.

### 4.8 Report Viewing and Updates

Authorized users must be able to retrieve and update reports according to their permissions.

The system should:

- Display the patient and bill information associated with a report.
- Display the corresponding test.
- Retrieve saved result values.
- Support report updates.
- Maintain appropriate update information.
- Prevent unrelated patient, bill, and test records from being linked accidentally.

Report amendment history and finalized-report locking are recommended engineering considerations. Their exact behavior remains subject to final workflow approval.

### 4.9 Responsive User Interface

The application must support both desktop and mobile usage as first-class environments.

Tablet layouts must also be considered.

The UI must provide:

- Responsive layouts.
- Consistent navigation.
- Readable typography.
- Accessible controls.
- Clear form validation.
- Loading indicators.
- Success and error feedback.
- Appropriate empty states.
- Consistent spacing and components.
- Keyboard-friendly desktop interactions.
- Touch-friendly mobile interactions.

The approved initial theme direction is:

- Dark mode as the default.
- A user-accessible switch between dark and light themes.
- Both themes must remain readable and usable.

The exact colors, component styles, typography, and responsive breakpoints will be finalized in `architecture.md` or a dedicated UI specification, following the supplied UI/UX reference.

Laboratory reports intended for printing or PDF export should use a print-friendly white layout regardless of the application theme.

## 5. Data Integrity and Business Rules

The application must preserve correct relationships between its records.

Initial business rules:

1. A bill must belong to a valid patient.
2. A bill must contain at least one valid selected test.
3. Test prices must be validated by the backend.
4. The backend must calculate the final bill amount.
5. Historical test prices in existing bills must be preserved.
6. Reports must reference valid bills and tests.
7. A report must belong to the correct patient and bill.
8. Each billed test must have its own report workflow.
9. A completed report must not incorrectly complete other pending reports.
10. Only authenticated and authorized users may perform protected operations.

Database indexes, unique constraints, and transaction boundaries will be finalized in the database design.

## 6. Audit and Security Requirements

The system should maintain sufficient information to identify who created or updated important records.

Where applicable, records should include:

- Created-by user.
- Updated-by user.
- Creation timestamp.
- Update timestamp.

Security requirements:

- Passwords must never be stored in plain text.
- JWT secrets must be stored securely outside source code.
- Protected APIs must validate authentication.
- Admin-only APIs must validate the Admin role.
- Input must be validated on the backend.
- Sensitive information must not be exposed in error responses.
- Database access must use appropriate validation and error handling.
- Staff must not bypass authorization by directly calling APIs.

## 7. Non-Functional Requirements

### 7.1 Maintainability

- Use a clear and consistent project structure.
- Separate UI, business logic, API handling, and database operations.
- Keep functions focused and reusable where appropriate.
- Follow Flutter and idiomatic Go conventions.
- Avoid unnecessary abstractions and dependencies.

### 7.2 Performance

- Use efficient database queries.
- Add appropriate indexes.
- Avoid unnecessary API calls.
- Use pagination for lists where appropriate.
- Avoid loading unnecessary data.

### 7.3 Reliability

- Handle invalid requests safely.
- Provide meaningful error responses.
- Preserve data consistency.
- Prevent incorrect billing calculations.
- Handle failed database operations appropriately.

### 7.4 Usability and Accessibility

- Maintain readable text and sufficient contrast.
- Provide clear form labels.
- Use appropriate touch-target sizes.
- Do not communicate report status through color alone.
- Support practical desktop and mobile workflows.

## 8. Optional Features — Subject to Time and Approval

These features are useful but are not mandatory for the initial assessment unless subsequently approved:

- PDF report generation.
- Report print preview.
- Bill printing.
- Dashboard charts.
- Popular-test statistics.
- Recent activity summaries.
- Advanced patient history.
- Discount management.
- Payment-mode management.
- Advanced report amendment history.
- Report verification and release workflow.

Optional features must not delay completion of the core assessment requirements.

## 9. Deferred Features

The following features are outside the initial implementation scope:

- Separate Phlebotomist role.
- Separate Pathologist role.
- Barcode and specimen-label management.
- Laboratory analyzer integrations.
- Advanced sample tracking.
- Inventory management.
- Payment gateway integration.
- Microservices architecture.
- Advanced accounting functionality.
- PDF generation and printing if the core assessment is not completed and tested in time.

The architecture should avoid unnecessarily blocking future expansion, but these features will not be implemented in the initial assessment version unless the requirements change.

## 10. Technology Requirements

| Layer                    | Technology                   |
| ------------------------ | ---------------------------- |
| Frontend                 | Flutter                      |
| Programming language     | Dart                         |
| Backend                  | Go (Golang)                  |
| Database                 | MongoDB                      |
| Backend framework        | Gin — proposed baseline      |
| API style                | REST                         |
| Data format              | JSON                         |
| Authentication           | JWT                          |
| Password hashing         | bcrypt                       |
| Flutter state management | Riverpod — proposed baseline |
| Flutter navigation       | GoRouter — proposed baseline |
| HTTP client              | Dio — proposed baseline      |

The final package versions and supporting libraries will be recorded during project setup.

## 11. Assessment Compliance Checklist

The following requirements are mandatory for assessment completion.

- [ ] Login functionality.
- [ ] Admin and Staff roles.
- [ ] Authentication implemented in Go.
- [ ] Backend-enforced role-based authorization.
- [ ] Admin-only dashboard.
- [ ] Staff blocked from dashboard APIs.
- [ ] Patient information entry.
- [ ] Laboratory test selection.
- [ ] Bill creation.
- [ ] Correct backend bill calculation.
- [ ] Laboratory report entry.
- [ ] Reports linked to patients, bills, and tests.
- [ ] Report saving and updating.
- [ ] Responsive Flutter interface.
- [ ] Important success and failure scenarios tested.

## 12. Deadline and Priority

**Original assessment submission deadline: 1 December 2026.**

The supplementary architecture PDF contains a different proposed timeline extending to 6 December 2026. This conflicts with the original assessment sheet.

Until an official extension is confirmed, the original deadline of **1 December 2026** remains the project deadline.

Implementation priority:

1. Authentication and role-based access control.
2. Patient and test management.
3. Billing.
4. Laboratory report entry.
5. Admin dashboard.
6. Flutter integration and responsive UI.
7. Testing and final verification.

Core assessment compliance takes priority over optional features.

## 13. Open Decisions

The following details must be finalized before implementation:

1. Exact API endpoint list and request/response formats.
2. Final MongoDB collection schemas and relationships.
3. Whether Admin user management is included in the initial UI.
4. Whether discounts and payment modes are required.
5. Whether reports require a verification/approval stage.
6. Whether completed reports can be edited and how amendments are recorded.
7. - PDF generation is conditional on completion of mandatory features before the deadline.
8. Token expiration, refresh-token strategy, and Flutter token storage.
9. Final UI component specifications and responsive breakpoints.
10. Deployment and submission environment.

These decisions must be recorded in `decision-log.md` rather than silently assumed.

---

**Document status:** Draft — Pending Final Blueprint Approval.

**Implementation status:** Not started. No implementation should begin until the requirements, architecture, database design, and UI/UX blueprint have been reviewed and approved.
