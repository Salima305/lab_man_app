# Laboratory Management Application – Decision Log

**Version:** 1.0  
**Status:** Draft – Pending Final Blueprint Approval  
**Last Updated:** 29 November 2026

This document records important technical and architectural decisions made during project planning.

## DEC-001: Frontend Technology

**Decision:** Flutter and Dart.

**Reason:** The application must support desktop and mobile environments with a consistent codebase.

**Status:** Proposed baseline.

## DEC-002: Backend Technology

**Decision:** Go (Golang).

**Reason:** Go provides a compiled, statically typed backend language suitable for building efficient APIs.

**Status:** Proposed baseline.

## DEC-003: Backend Framework

**Decision:** Gin.

**Reason:** Gin provides HTTP routing, middleware support, request handling, and JSON responses for Go applications.

**Alternative considered:** Fiber.

**Reason for selection:** Gin is a suitable, widely used choice for a straightforward REST API. We will avoid unnecessary framework complexity.

**Status:** Proposed baseline.

## DEC-004: Database

**Decision:** MongoDB.

**Reason:** MongoDB supports flexible document storage and is suitable for the application's patient, billing, test, and report records.

**Status:** Approved preference.

## DEC-005: Backend Architecture

**Decision:** Layered modular monolith.

**Layers:**

- Routes
- Middleware
- Handlers
- Services
- Repositories
- Models

**Reason:** This structure separates HTTP handling, business logic, and database operations without introducing unnecessary microservice complexity.

**Status:** Proposed baseline.

## DEC-006: Authentication

**Decision:** JWT-based authentication with bcrypt password hashing.

**Reason:** JWT allows authenticated API access, while bcrypt securely hashes user passwords.

**Status:** Proposed baseline.

## DEC-007: Role-Based Access Control

**Decision:** Support only Admin and Staff roles in the initial assessment.

**Permissions:**

- Admin: Access to the dashboard and all approved application modules.
- Staff: Access to billing and laboratory report entry, but not the dashboard or Admin-only management features.

**Reason:** This follows the practical assessment requirements.

**Important:** Backend authorization is mandatory. Frontend navigation restrictions alone are insufficient.

**Status:** Approved requirement.

## DEC-008: Database Collections

**Decision:** Use five initial MongoDB collections:

1. `users`
2. `patients`
3. `tests`
4. `bills`
5. `reports`

**Reason:** A separate patient collection supports reusable patient records and patient lookup.

**Alternative considered:** Four collections with patient details embedded directly in bills, as proposed in the supplementary architecture PDF.

**Status:** Proposed baseline; final schema approval pending.

## DEC-009: Frontend State Management

**Decision:** Riverpod.

**Reason:** It provides structured state management and supports separation between UI and application logic.

**Status:** Proposed baseline.

## DEC-010: Frontend Navigation

**Decision:** GoRouter.

**Reason:** It supports structured navigation and route guards for authenticated and role-restricted screens.

**Status:** Proposed baseline.

## DEC-011: API Communication

**Decision:** Dio.

**Reason:** It provides HTTP communication, request configuration, interceptors, and error handling for Flutter.

**Status:** Proposed baseline.

## DEC-012: Billing Calculation

**Decision:** The Go backend will calculate and validate the final bill amount.

**Reason:** Frontend-calculated amounts must not be trusted for financial records. The backend will retrieve current test prices and calculate the authoritative total.

**Status:** Approved architectural principle.

## DEC-013: Historical Billing Information

**Decision:** Preserve relevant patient and test information in historical billing records.

**Reason:** Changes to patient details or test catalog prices should not silently change previously generated bills.

**Status:** Proposed baseline.

## DEC-014: Laboratory Report Relationships

**Decision:** Each report will be associated with its corresponding bill and laboratory test.

**Reason:** This maintains traceability between patient billing and laboratory results.

**Additional rule:** Overall bill report status must reflect all associated reports. Completing one report must not automatically complete the entire bill if other reports remain pending.

**Status:** Approved architectural principle.

## DEC-015: Dashboard Access

**Decision:** Dashboard access is restricted to Admin.

**Reason:** This is an explicit practical assessment requirement.

**Implementation:** Protect dashboard APIs using backend authorization middleware and restrict dashboard navigation in Flutter.

**Status:** Approved requirement.

## DEC-016: Responsive UI

**Decision:** Desktop, tablet, and mobile are first-class environments.

**Reason:** The application must provide a usable experience on both desktop workstations and mobile devices.

**Status:** Approved requirement.

## DEC-017: Theme

**Decision:** Dark mode will be the default, with a user-accessible light/dark theme switch.

**Reason:** This reflects the selected UI direction while preserving a light-theme option.

**Status:** Approved UI decision.

## DEC-018: PDF Generation and Printing

**Decision:** Conditional feature.

**Reason:** Mandatory assessment functionality takes priority because of the December 1 deadline.

**Implementation rule:** Add PDF generation, report print preview, or bill printing only if the mandatory features are implemented and tested before the deadline. Otherwise, defer them.

**Status:** Approved scope decision.

## DEC-019: Additional Laboratory Roles

**Decision:** Do not introduce separate Phlebotomist or Pathologist roles in the initial assessment implementation.

**Reason:** The assessment requires only Admin and Staff. Additional roles would increase implementation time and complexity.

**Status:** Proposed scope decision.

## DEC-020: Microservices

**Decision:** Do not use microservices.

**Reason:** A modular monolith is sufficient for the current application and deadline.

**Status:** Proposed baseline.

## DEC-021: Testing Priorities

**Decision:** Prioritize tests for authentication, role permissions, billing calculations, report creation, report updates, and data consistency.

**Reason:** These features directly affect the assessment's core requirements.

**Status:** Approved testing priority.

---

## Pending Final Approval

The following decisions must be confirmed before implementation:

- Final five-collection database schema and document relationships.
- Exact API routes and request/response formats.
- Final Flutter and Go project folder structures.
- Authentication token storage approach.

## DEC-022: User Profile Scope

**Decision:** Admin and Staff can view their own name, email, role, and account creation date. They can update only their display name.

**Reason:** Email and role changes affect account identity and authorization and need a separate verified workflow. The backend derives the account from the authenticated token rather than accepting a user ID from the client.

**Status:** Implemented.
- Final report status workflow.
- Whether any additional billing fields are mandatory.

No unapproved requirement should be silently introduced during implementation.


## DEC-023: Test Catalog Removal

**Decision:** Admin removal deactivates a test instead of physically deleting its MongoDB document.

**Behavior:** Deactivated tests no longer appear in the active catalog or new bill selection. Existing bills and reports retain their historical snapshots; report initialization and updates can still resolve the archived test definition. Documents created before this field existed remain active by default.

**Reason:** Preserve historical billing and report traceability while preventing removed tests from being selected for future work.

**Status:** Implemented.


## DEC-024: Separate access and refresh tokens

**Decision:** Use a short-lived signed access JWT (15 minutes) and a rotating opaque refresh token (30 days). Store refresh tokens in secure Flutter storage and store only SHA-256 hashes in MongoDB.

**Behavior:** Refresh tokens rotate on use, logout revokes the presented session, and password reset revokes all sessions for the account. Protected API 401 responses trigger one refresh-and-retry attempt.

**Reason:** Limit the lifetime of bearer access credentials and support durable sign-in without reusing a long-lived JWT.

**Status:** Implemented; runtime rotation and revocation verification pending. Existing single-token sessions require a one-time sign-in.
