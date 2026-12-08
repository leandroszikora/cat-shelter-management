# Permissions

What each role can do in the app. This table is the reference for authorization: the backend enforces it and the frontend follows it.

## Rules

- Login is required for everything. There is no public sign-up: coordinators create users.
- Authorization is **always** enforced in the backend (`require_role` and the checks in each module's service); the frontend only hides what doesn't apply.
- Anything not listed here is not allowed.

## Roles

- `volunteer`: signs up for shifts and sees their own.
- `coordinator`: manages shifts and users.

## Permissions (v0)

| Action | volunteer | coordinator |
|---|:-:|:-:|
| Log in / view own profile | ✅ | ✅ |
| Edit own preferences (UI language) | ✅ | ✅ |
| View the shift calendar | ✅ | ✅ |
| Sign up for / drop out of a shift with open spots | ✅ | ✅ |
| View "my shifts" | ✅ | ✅ |
| Create, edit, and delete shifts | ❌ | ✅ |
| Assign / remove volunteers from a shift | ❌ | ✅ |
| Create and deactivate users, change their role | ❌ | ✅ |

## Changing permissions

- A change to this table goes in the same PR as the backend change that enforces it (and the frontend change that follows it).
- Adding or removing a **role** changes the role enum and the shape of this table: record it in an ADR (`docs/adr/`) first.
