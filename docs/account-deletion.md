# FieldNote account deletion — API integration and release gate

**Status:** iOS implementation prepared; the actual mobile backend repository has not yet been located. Do not merge, ship, or resubmit the app until the backend contract is implemented, deployed, and tested against a disposable account. The original Lovable web repo is not the same mobile API.

## Proposed mobile API contract

- Endpoint: `POST /api/v1/auth/delete-account` on the existing FieldNote API.
- Headers: `Authorization: Bearer <access token>`, `Content-Type: application/json`.
- Body: `{"password":"<current account password>"}`.
- Identity: derive the account from the validated bearer token only, never a client-supplied user ID. Reauthenticate using the existing password verifier with rate limiting. Never log credentials.
- **204 No Content** only after the authenticated account and all data that is to be deleted have been deleted and all of its sessions are revoked. Do not use 200/204 for a request that is merely accepted, queued, or pending.
- 401 for unauthenticated/expired tokens; users can sign in again. 403 for an incorrect password; 429 for rate limiting; 500/503 for failed/incomplete deletion. Return the existing API problem format with a safe user-facing detail.
- If the backend needs asynchronous processing or legally required retention, adjust the client contract and disclosure before release; show truthful completion status and retention details. Do not make a successful deletion claim prematurely.

## Backend implementation checklist (verify against actual schema)

1. Require recent password reauthentication and serialize concurrent deletion/other writes for the target account.
2. Remove the user, profile, measurements, notes, journal entries, AI insights, preferences, push device registrations, and any other associated personal data.
3. Delete all associated uploaded progress images (including unlinked uploads) from the actual storage system. Do not delete objects owned by another user. Make cleanup retry-safe and verify completion.
4. Revoke all access/refresh tokens and sessions; old tokens must fail on every authenticated route including photo access and token refresh. Prevent workers or billing webhooks from recreating data after deletion.
5. Remove or anonymize personal billing linkage, retaining only records that must legally be retained, if any; disclose those appropriately. App Store subscription billing remains managed by Apple and must not block account deletion.
6. Use appropriate database transactions and durable, retry-safe storage cleanup. Confirm deletion across data stores before returning 204. Handle existing backups according to the actual retention policy.
7. Test with disposable accounts only; do not test destructive deletion on production customer accounts.

## iOS manual acceptance tests

- On free and subscribed test accounts, open the gear icon → Your data → Delete account.
- Confirm the irreversible warning and Apple subscription notice; subscription link opens Apple management. Cancel returns to Settings without deleting anything.
- Blank password cannot submit. Incorrect password, expired token, offline network, 404, 202 and 500 must not display a successful deletion confirmation.
- Confirm a valid password issues exactly one deletion request on repeated taps. The sheet cannot be dismissed while deletion is in progress.
- After a genuine 204, the app returns to sign-in with a deletion confirmation. Profile, history, entitlement, in-memory/cache data and home-screen widget data are cleared.
- Force-close/reopen the app: the deleted account must not sign in automatically. A delayed refresh must not restore its token.
- Verify normal sign-in, token refresh, sign-out, entry/photo upload and subscription refresh still work after the change.
- Backend: verify deleted credentials no longer authenticate, prior tokens cannot read or mutate data, personal records/photos no longer exist, and an unrelated account remains untouched. Recreate a test account with the same email and verify it has no old data. Test concurrent writes/deletion and cleanup failures.
- Build on a macOS Xcode runner and validate on a real iOS device/simulator. Only after the backend works and the new iOS build passes these checks should it be submitted for App Review.

Apple's account-deletion guidance: https://developer.apple.com/support/offering-account-deletion-in-your-app/
