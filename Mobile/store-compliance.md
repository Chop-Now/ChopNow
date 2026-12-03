# Store compliance report (ChopNow Mobile)

Checked 2026-12-03 against the code. Engineering checklist, not legal advice.

| # | Check | Result | Severity | Evidence | Fix |
|---|---|---|---|---|---|
| 1 | Delete account in 2 taps | pass | - | Profile > Settings > Delete account (`settings_screen.dart`) | - |
| 2 | Deletion removes server data, signs out | pass | - | `DELETE /users/profile`; dialog states what stays (orders/payments) | - |
| 3 | Public web URL to request deletion | pass (new) | - | `Frontend/src/Pages/DeleteAccount.jsx`, route `/delete-account`, `AppLinks.deleteAccount` | Deploy the website, then enter `https://www.chopnow.app/delete-account` in Play Console |
| 4 | Restore purchases / subscriptions | n/a | - | No in-app purchases; physical goods paid by mobile money | - |
| 5 | Privacy policy and terms links | pass | - | `AppLinks`, `test/app_links_test.dart` checks the site serves them | - |
| 6 | Privacy labels match collection | pass | - | `ios/Runner/PrivacyInfo.xcprivacy` | Re-check when adding SDKs |
| 7 | Sign in with Apple where Google offered | pass (needs server key) | high if unset | `apple_auth_service.dart`, `/users/apple-login` | Set `APPLE_CLIENT_ID` on the server; Apple token revocation on delete still open |
| 8 | Permission strings specific | pass | - | Info.plist camera, Face ID, location, photos; Android manifest | - |
| 9 | Secrets in the app | pass | - | Only Firebase client keys in `firebase_options.dart` / plist; restricted 2026-12-03 in Google Cloud (Android: package + debug/upload SHA-1; iOS: both bundle ids; Browser: chopnow.app referrers) | Add the Play App Signing SHA-1 to the Android key after the first Play upload |
| 10 | Signing keys not in git | pass | - | `key.properties` ignored; release build refuses to fall back to the debug key | - |
| 11 | Server auth, validation, rate limits | pass | - | `protect`/`authorize` on sensitive routes, global sanitiser, rate limiters (server.js) | - |
| 12 | Cleartext traffic / backups | pass | - | `usesCleartextTraffic=false`, `allowBackup=false` | - |
| 13 | Hosts contacted | pass | - | chopnow-backend.onrender.com, www.chopnow.app, Google, Play | Repoint `api.chopnow.app` when DNS is fixed |
| 14 | KYC documents private | pass (pending deploy + migration) | high | `Backend/utils/kycDocuments.js`, `cloudinaryUpload.js` privateAsset, `scripts/migrateKycToPrivate.js` | Deploy with the Cloudinary keys set; run the migration (dry run first, with a backup) for documents uploaded before this change |
| 15 | Device attestation (Play Integrity / App Attest) | not checked | - | Not configured | Optional for launch |
| 16 | Dependency audit | pass (moderate only) | low | 2026-12-03 `npm audit --omit=dev`: Frontend 0; Backend 7 moderate, all in `archiver` (backup script) and `swagger-jsdoc` (docs) via glob/minimatch. The fix needs archiver 8 (breaking), and minimatch is pinned below v11 on purpose (newer crashes swagger-jsdoc) | Revisit when swagger-jsdoc ships a fix |
| 17 | Accessibility | pass | - | Layout tests at 6 sizes x text 1.0/1.3, semantics on controls | Screen-reader pass on a real device |
| 18 | Dark mode | n/a | - | Design is light only; text follows system size (capped 130%) | - |

Result: PASS once the backend is deployed and the migration has run (#14 is fixed in code). Everything else blocks nothing.
