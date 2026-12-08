# Permissions

What each role can do in the app. This table is the reference for authorization: the backend enforces it and the frontend follows it.

## Rules

- Login is required for everything. There is no public sign-up: coordinators create users.
- Authorization is **always** enforced in the backend (`require_role` and the checks in each module's service); the frontend only hides what doesn't apply.
- Anything not listed here is not allowed.

## Roles

- `volunteer`: signs up for shifts and sees their own.
- `coordinator`: manages shifts and users.

**Delegates** are not a role: a delegate is a volunteer (or coordinator) with the `is_delegate` attribute. It doesn't change what they can do; it only counts for shift coverage (see [docs/roadmap.md](roadmap.md), v0.3). If delegates ever need their own permissions, it becomes a role, with a migration and an ADR.

## Permissions (v0)

| Action | volunteer | coordinator |
|---|:-:|:-:|
| Log in / view own profile | ✅ | ✅ |
| Edit own preferences (UI language) | ✅ | ✅ |
| View the shift calendar | ✅ | ✅ |
| Sign up for / drop out of a shift with open spots | ✅ | ✅ |
| View "my shifts" | ✅ | ✅ |
| Create, edit, and delete shifts | ❌ | ✅ |
| Generate a week of shifts from the slot templates (v0.3) | ❌ | ✅ |
| Edit the slot templates (v0.3) | ❌ | ✅ |
| Assign / remove volunteers from a shift | ❌ | ✅ |
| Create and deactivate users, change their role | ❌ | ✅ |
| Mark / unmark users as delegates (v0.3) | ❌ | ✅ |

Rows marked with a version describe planned behavior: the backend doesn't enforce them until that version ships.

## Changing permissions

- A change to this table goes in the same PR as the backend change that enforces it (and the frontend change that follows it).
- Adding or removing a **role** changes the role enum and the shape of this table: record it in an ADR (`docs/adr/`) first.
