# Staff And Owner Roadmap

This file lists the current staff and owner feature work in the order it should be implemented.

## Priority 1: Operational Gaps

### 1. Staff reward application
- Status: Implemented
- Why first: Staff can award points, but they cannot apply a reward for a customer at checkout. That is a real workflow gap.
- Scope:
  - Let staff see available rewards for a customer's enrolled program.
  - Let staff redeem/apply a reward when the customer has enough points.
  - Deduct points and create a redemption transaction with `staffUserId`.
  - Show clear confirmation and updated balance.

### 2. Owner program management
- Status: Implemented
- Why next: Owners can create a business and manage staff, but they cannot create or edit loyalty programs in-app.
- Scope:
  - Create loyalty program
  - Edit loyalty program
  - Archive/deactivate loyalty program
  - Basic list view of business programs

### 3. Owner reward management
- Status: Implemented
- Why next: Reward repository methods exist, but there is no owner-facing UI.
- Scope:
  - Create reward
  - Edit reward
  - Deactivate reward
  - Show rewards grouped under each program

### 4. Dedicated staff dashboard and cleaner routing
- Status: Implemented
- Why next: Staff currently drops into scanner-first flows. Routing works, but it is not a clean operational workspace.
- Scope:
  - Add one staff home/dashboard screen
  - Route scanner, manual lookup, history, and program QR from there
  - Standardize back behavior across Android and web
  - Keep Settings/Profile as the owner/customer parent flow

## Priority 2: Owner Visibility And Reporting

### 5. Owner business transaction history
- Status: Implemented
- Scope:
  - Show transactions for the selected business
  - Filter by earn/redeem
  - Filter by date range if practical

### 6. Staff activity reporting for owners
- Status: Implemented
- Scope:
  - Show which staff member processed each action
  - Summary counts by staff member
  - Surface unusual activity more clearly later

### 7. Business profile editing
- Status: Implemented
- Scope:
  - Edit business name, description, category, address, phone
  - Optionally add logo later

## Priority 3: UX And Product Completion

### 8. Better interface polish for staff and owner tools
- Status: Partial
- Scope:
  - Cleaner layouts
  - Better empty states
  - Stronger hierarchy and labels
  - Clearer action placement

### 9. Role-aware tool visibility
- Status: Implemented
- Scope:
  - Show owner tools only when relevant
  - Show staff tools only when relevant
  - Rename access points more clearly

### 10. Better audit detail on staff actions
- Status: Partial
- Scope:
  - Keep recording `staffUserId`
  - Improve descriptions for award/redemption actions
  - Add customer-facing or owner-facing audit details later

## Priority 4: Support And Stability

### 11. Automated tests for staff and owner workflows
- Status: Partial
- Scope:
  - Staff login and business selection
  - Owner implicit staff access
  - Scanner and manual lookup flows
  - Staff add/remove/restore
  - Reward application flow

### 12. Notifications and operational messaging
- Status: Partial
- Scope:
  - Real notifications for reward thresholds or important events
  - Better in-app notices for staff and owners

## Currently Implemented

### Staff
- Staff login with email/password and Google
- Business-scoped access checks
- Owner implicit access to owned businesses
- Business selection for multi-business access
- QR scanner for awarding points
- Manual customer lookup
- Staff transaction history
- Business program QR generation and sharing

### Owner
- Owner onboarding with business creation
- Owner role assignment during onboarding
- Staff management by email
- Remove and restore staff access

### Shared UX/Routing
- Staff route guard
- Scanner exit path
- Owner staff screen exit path
- Basic settings entry points for owner and staff tools

## Implementation Start

Start with `Staff reward application`.
It closes the biggest real-world gap with the least amount of new backend work because rewards, points, and transactions already exist in the codebase.