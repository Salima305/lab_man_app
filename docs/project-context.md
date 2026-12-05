# Laboratory Management Application

## Project Context

**Project Type:** Practical Technical Assessment  
**Project Status:** Planning and Documentation  
**Original Submission Deadline:** 1 December 2026

---

## 1. Project Overview

The Laboratory Management Application is a software application designed to support the essential operational activities of a diagnostic laboratory.

The application will provide a centralized system for managing user access, patient billing, laboratory test records, laboratory report entry, and administrative information.

The application is being developed as a practical technical assessment. However, the implementation should follow professional software engineering practices and reflect the structure and quality expected of a maintainable real-world application.

The initial scope will focus on the assessment requirements while allowing the architecture to accommodate future enhancements without unnecessary complexity.

## 2. Project Objectives

The primary objectives are:

1. Implement secure user authentication.
2. Support Admin and Staff user roles.
3. Enforce role-based access control on the backend.
4. Provide an administrative dashboard accessible exclusively to Admin users.
5. Manage patient information and laboratory test selection.
6. Generate patient bills with accurate billing calculations.
7. Support laboratory test result entry and report updates.
8. Maintain relationships between patients, bills, laboratory tests, and reports.
9. Provide a responsive and user-friendly application for desktop and mobile devices.
10. Maintain clean, secure, scalable, and understandable application architecture.

## 3. Technology Stack

The following technology choices have been approved as the initial project baseline.

| Layer                     | Technology                 |
| ------------------------- | -------------------------- |
| Frontend                  | Flutter                    |
| Programming Language      | Dart                       |
| Backend                   | Go (Golang)                |
| Backend Framework         | Gin (recommended baseline) |
| Database                  | MongoDB                    |
| Database Driver           | Official MongoDB Go Driver |
| API Architecture          | REST API                   |
| Data Exchange             | JSON                       |
| Frontend State Management | Riverpod                   |
| Frontend Navigation       | GoRouter                   |
| HTTP Client               | Dio                        |

These technologies form the approved starting architecture. Specific package versions and implementation details will be finalized during project setup.

## 4. User Roles

The application will support two user roles.

### 4.1 Admin

Admin users will have access to:

- Administrative dashboard.
- Patient management.
- Billing and order management.
- Laboratory report entry and management.
- Laboratory test catalog management.
- Other approved administrative functions.

### 4.2 Staff

Staff users will have access to:

- Patient lookup and required patient information entry.
- Billing and order management.
- Laboratory report entry and updates.

Staff users must not access the administrative dashboard or its backend APIs.

Role-based authorization must be enforced by the Go backend. Flutter navigation restrictions are additional user-interface protections and must not be treated as the security boundary.

## 5. Core Application Modules

The initial application will contain the following modules:

### 5.1 Authentication and Authorization

- User login.
- Secure password storage.
- Authentication token management.
- Admin and Staff role identification.
- Backend authorization middleware.
- Protected frontend navigation.

### 5.2 Admin Dashboard

- Administrative statistics.
- Revenue and billing information.
- Patient and bill counts.
- Pending and completed report statistics.
- Recent laboratory activity.

Only Admin users can access dashboard screens and dashboard APIs.

### 5.3 Patient Management

- Patient registration and information management.
- Patient lookup.
- Reuse of existing patient records during billing.
- Association of patients with their bills and laboratory reports.

### 5.4 Laboratory Test Catalog

- Laboratory test information.
- Test names and codes.
- Test categories.
- Test prices.
- Test parameters and reference ranges where applicable.

Test catalog management is intended primarily for Admin users.

### 5.5 Billing and Order Management

- Patient information entry or lookup.
- Selection of multiple laboratory tests.
- Calculation of the bill amount.
- Bill and order identification.
- Association of selected tests with the patient.
- Access to previously generated bills.

The backend must calculate and validate the authoritative bill total.

### 5.6 Laboratory Report Entry

- Display of laboratory work items linked to bills.
- Dynamic result entry based on the selected test.
- Storage of result values, units, and reference ranges.
- Identification of values outside configured reference ranges.
- Saving draft reports.
- Updating existing reports.
- Marking reports as completed.

Reports must remain correctly linked to their patients, bills, and laboratory tests.

## 6. Application Workflow

The intended initial workflow is:

1. An authorized user logs into the application.
2. The backend authenticates the user and identifies their role.
3. The application displays navigation appropriate to that role.
4. Admin users can access the dashboard; Staff users cannot.
5. An Admin or Staff user registers a patient or searches for an existing patient.
6. The user selects the required laboratory tests.
7. The backend validates the selected tests and calculates the bill total.
8. The bill is created and associated with the patient and selected tests.
9. The selected tests become available for laboratory report entry.
10. An authorized user enters and saves laboratory results.
11. The report can be updated while it is in the appropriate editable state.
12. The report is marked completed when the entry process is finished.

The status of an individual test report must not incorrectly mark an entire multi-test order as completed while other reports remain pending.

## 7. UI/UX Direction

The application will follow a modern, professional clinical software design.

### 7.1 Responsive Design

Desktop and mobile devices are equally important target environments.

The application must provide appropriate layouts for:

- Desktop and web workstations.
- Tablets.
- Mobile smartphones.

Desktop layouts should prioritize efficient data management and keyboard interaction.

Mobile layouts should prioritize touch-friendly controls, simplified workflows, and readable information.

The mobile interface must not simply be a compressed desktop layout.

### 7.2 Theme and Visual Identity

The approved visual direction is:

- Dark mode as the default theme.
- A user-accessible switch between dark mode and light mode.
- Deep navy and charcoal surfaces for the dark theme.
- Teal as the primary brand accent.
- Clear visual hierarchy.
- Subtle borders and restrained use of gradients.
- Consistent typography, spacing, and components.

The light theme must also receive proper design attention rather than being treated as an afterthought.

### 7.3 Usability and Accessibility

The application should be comfortable and easy to use for laboratory personnel across different age groups and levels of technical experience.

Important principles include:

- Simple and predictable navigation.
- Minimal unnecessary steps.
- Readable typography.
- Appropriate contrast.
- Comfortable touch targets.
- Clearly labelled form fields.
- Helpful validation messages.
- Clear loading, saving, success, and error feedback.
- Keyboard-friendly desktop workflows.
- Screen-reader and text-scaling considerations.

Laboratory result statuses must not rely on colour alone. Text labels and other visual indicators must also communicate the status.

### 7.4 Report Printing

Laboratory reports should have a professional, print-friendly presentation using a white background, regardless of the selected application theme.

## 8. Engineering Principles

The project will follow these engineering principles:

- Separation of Concerns.
- Single Responsibility Principle.
- DRY (Don't Repeat Yourself).
- KISS (Keep It Simple).
- SOLID principles where appropriate.
- Secure authentication and authorization.
- Proper input validation.
- Reliable database relationships and data integrity.
- Appropriate error handling and logging.
- Efficient database queries and indexing.
- Maintainable folder structures.
- Meaningful naming conventions.
- Reusable components where justified.
- Testing of critical business logic and permissions.

The project should be production-minded without introducing unnecessary abstractions or overengineering.

## 9. Development and Mentoring Approach

The project will be developed incrementally, one logical feature at a time.

For each implementation task, the development guidance should include:

1. Brief explanation of the feature's purpose.
2. Complete and runnable code where appropriate.
3. Explanation of what the code does.
4. Important language and framework concepts.
5. Execution flow and communication between files.
6. Exact file paths and terminal commands.
7. Instructions to run and verify the implementation.
8. Relevant interview concepts.

The developer is new to Go. Go fundamentals should therefore be introduced progressively as they become necessary for the application.

Explanations should remain practical and focused on implementation.

## 10. Project Documentation

The following documents will serve as the central project references:

| Document                  | Responsibility                                     |
| ------------------------- | -------------------------------------------------- |
| project-context.md        | Overall project context and development principles |
| requirements.md           | Functional and non-functional requirements         |
| architecture.md           | Technical architecture and database design         |
| decision-log.md           | Approved decisions and their rationale             |
| implementation-tracker.md | Development progress and verification              |

These documents must be updated when meaningful project decisions or implementation milestones occur.

Approved decisions must not be changed silently.

## 11. Scope Management

The initial development priority is to satisfy the original practical assessment requirements.

Additional professional features may be included when they improve usability, reliability, or maintainability without putting essential assessment completion at risk.

Advanced laboratory workflow features, integrations, and complex operational modules should remain outside the initial scope unless explicitly approved.

## 12. Project Completion Criteria

The application will be considered ready for assessment submission when:

- Admin and Staff authentication work correctly.
- Backend role-based access restrictions are verified.
- Staff cannot access dashboard APIs.
- Admin dashboard functionality is implemented.
- Patient billing and test selection work correctly.
- Billing totals are calculated and validated by the backend.
- Laboratory reports are correctly linked to patients, bills, and tests.
- Reports can be created, saved, updated, and completed.
- Desktop and mobile layouts are usable.
- Both dark and light themes work correctly.
- Important success and failure scenarios are tested.
- Setup and execution instructions are documented.
- The implementation has been reviewed for critical security and data-integrity issues.

---

**Document Status:** Initial project context baseline.  
**Approval Status:** Based on the project scope and decisions established during planning; subject to final consolidated blueprint approval.
