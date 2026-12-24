# Troubleshooting

## CIPP deployment returns “Empty Payload. JSON content expected”

This means CIPP reached its Conditional Access deployment path without a resolved policy JSON body. It is not a Microsoft Graph policy validation error.

1. Stop the rollout and check whether any CA policy was actually created.
2. If Security Defaults was disabled and no replacement policies exist, re-enable it.
3. Open the selected Conditional Access template in CIPP and confirm it has a GUID/RowKey and visible JSON.
4. If a package was selected, confirm it expands to real templates rather than only returning a package label.
5. Retry with one known template in Report-only. If that works, the problem is package expansion, not the policy JSON.
6. Verify the CIPP frontend and API are on compatible releases and inspect **Conditional Access Logs**.

GitHub package membership is documented in `Config/PolicyPackages.psd1`, but CIPP package tags are local metadata. Importing policy JSON alone does not create those tags.

## Policy created but expected groups are missing

- Import `Config/Groups` before `Config/ConditionalAccess`.
- Confirm **Create Groups** is enabled in the CIPP standard.
- Confirm `Config/MigrationTable.json` was detected by the community repository.
- Do not choose “remove all exclusions”; that removes the emergency-access and control-specific safeguards.
- When CIPP asks how to handle users/groups, use display-name replacement only after confirming every target group name is unique.

## Common sign-in failures

| Symptom or code | Likely policy | Check |
|---|---|---|
| AADSTS50076 / AADSTS50079 | CA002, CA003, CA004, CA100, CA200 | Registered methods, TAP bootstrap, and phishing-resistant method availability |
| AADSTS53000 / AADSTS53001 | CA102, CA111, CA302–CA306 | Intune enrollment, current compliance state, managed-mobile membership, and platform match |
| AADSTS53003 | Any enforced CA policy | Sign-in log → Conditional Access tab → failed policy and unmet control |
| AADSTS50131 or location-based blocks | CA009, CA103, CA501, CA600, CA601 (trusted locations); CA011, CA013 (countries) | Source IP, trusted flag, VPN/ZTNA egress, and named-location contents |
| Native Microsoft 365 clients fail but browsers work | CA307 | Supported client version, registered device/PRT, and token-protection result |
| Mobile Office app fails | CA300 | App Protection assignment, supported app, broker, and user licensing |
| Browser can view but cannot download | CA301 | Expected behavior on noncompliant devices; verify app-enforced restrictions |
| High-value user cannot use a browser | CA111 | Confirm group membership, supported browser device identification, Intune registration, and current compliance state |
| CLI device login fails | CA005 | Replace device-code authentication or use a documented temporary exception |
| Outlook QR/mobile transfer fails | CA006 | Expected when authentication transfer is blocked; verify whether the workflow has an approved requirement |
| Ordinary users reauthenticate or cannot persist browser sessions | CA010/CA012 | Confirm the request is classified against the expected trusted IP location, then review the 14-day trusted or 24-hour untrusted interval and report-only evidence |
| Ordinary internal user receives a geographic block | CA011 | Confirm the resolved allowed-country location, unknown-country behavior, travel status, and exception membership |
| Traveller blocked abroad | CA013 | Confirm the destination is in `SHOOTHILL-CA-Travel-Countries-Operator-Defined`, the user is in `MSP-CA-Include-Travellers`, and the sign-in's egress country matches |
| Teams Room signed out or blocked | CA601, or a policy missing the resource-account exclusion | Confirm the account is in `MSP-CA-Include-ResourceAccounts` (not the temporary MFA exception) and the room's egress is a trusted location; then see Teams Rooms and Teams Android devices below |
| Unexpected MFA prompt during Intune enrollment | CA014 | Expected: sign-in frequency is every time. Bulk/Autopilot enrollment accounts belong in `MSP-CA-Exclude-Registration` |
| Custom/AU-scoped privileged user misses admin controls | CA100–CA103 | Confirm membership in `MSP-CA-Include-PrivilegedUsers` and rerun What If after a fresh token is issued |
| Temporary user service account repeatedly reauthenticates | CA010/CA012 | Confirm it is in the governed MFA-temporary group while migration is active; do not use the emergency group |
| MFA prompt appears because of risk | CA400 | Confirm P2 licensing and review the exact sign-in risk detection |
| User is forced through password remediation | CA401 | Review high user-risk evidence, SSPR, and password-writeback health |
| Service principal is blocked | CA500/CA501 | Review workload risk and the automation source IP. There is no exception group for these two policies: see *04 — Workload Identity Premium* in `POLICY-GUIDE.md` |
| External user in a Teams shared channel is blocked | CA200 | B2B direct connect needs inbound MFA trust for that organisation in cross-tenant access settings: see *Check the tenant first* in `DEPLOYMENT.md` |
| Guest cannot redeem an invitation | CA203 | Confirm Microsoft Invitation Acceptance Portal is in the policy's excluded apps in the tenant. CIPP leaves it out when the tenant has no service principal for it |
| No report-only result for security-info or device registration | CA003, CA004, CA009 | Expected: Report-only does not evaluate user-action policies. Use the enforced pilot in `TEST-PLAN.md` |
| macOS, iOS or Android user is asked to choose a device certificate while policies are Report-only | CA102, CA111, CA303, CA304, CA305 | Documented Report-only side effect of compliant-device policies; it can repeat until the device is compliant. See *Report-only limits* in `DEPLOYMENT.md` |
| CA004 is enforced but device registration or join does not behave as expected | CA004 | The tenant device setting **Require Multifactor Authentication to register or join devices with Microsoft Entra** must be **No** once CA004 is enforced, and the Standards `intuneRequireMFA` control must agree. See *Enforcing CA004* in `DEPLOYMENT.md` |
| Windows Hello for Business or macOS Platform SSO setup fails off site | CA009 (block), CA003 (MFA prompt) | Both target Register security information, which covers these registrations. Use a trusted location or `MSP-CA-Exclude-RegistrationLocation` |

## Triage order

1. Identify the exact sign-in event and failing policy.
2. Confirm user, resource, client type, device platform, device compliance, source IP, and grant result.
3. Use the Conditional Access **What If** tool with the same attributes.
4. Return only the suspect policy to Report-only if access must be restored.
5. Fix the prerequisite or scope; do not solve an unrelated failure by adding a broad exception.

## Location lockout

Use a prevalidated emergency-access account, return the failing location policy to Report-only, and confirm recovery. Then verify every named location used by `AllTrusted` is marked trusted and contains the current public egress addresses. Test trusted and untrusted paths before re-enforcement.

Eight policies depend on `AllTrusted`. CA009, CA103, CA501, CA600 and CA601 block outside trusted locations. The other three do not block: CA003 asks for MFA strength on security-info registration outside them, and CA010 and CA012 choose the 14-day or 24-hour sign-in frequency from them. CA011 and CA013 use the country locations instead.

For CA011, do not troubleshoot against `AllTrusted`. Confirm CIPP resolved the placeholder to the exact `SHOOTHILL-CA-Allowed-Countries-Operator-Defined` location, then inspect its country list and `includeUnknownCountriesAndRegions` value. Compare the public IP in the sign-in log with cloud VPN, secure web gateway, proxy, and mobile-carrier egress; Entra does not prove the user's physical position. If the named location does not exist, create it before assigning the Core package; the repository intentionally does not invent it.

The retired `MSP-CA-Exclude-LocationPolicies` group must not be reused. CA009 uses `MSP-CA-Exclude-RegistrationLocation`; CA103 uses `MSP-CA-Exclude-AdminLocation`; CA600 has no ordinary location bypass.

## Device compliance deadlock

The baseline already excludes Microsoft Intune and Microsoft Intune Enrollment resources from CA102, CA111 and CA302–CA306. First confirm both are really in the policy's excluded apps in the tenant: CIPP leaves an app out when the tenant has no service principal for it, and logs `excludes apps that are not in this tenant` (see *Check the tenant first* in `DEPLOYMENT.md`). If both are there and enrollment still fails, inspect the sign-in audience and resource. Add an application exclusion only when Microsoft documents that enrollment dependency and record it as a baseline change—not as an arbitrary tenant exception.

## Teams Rooms and Teams Android devices

Microsoft's table "Supported Conditional Access and Intune device compliance policies for Microsoft Teams Rooms and Teams Android Devices" (Microsoft Learn, read 2026-12-24) lists three controls as not supported, both for Teams Rooms on Windows and for Teams Rooms on Android, Teams phone and Teams Panels. These baseline policies use them:

| Control listed as not supported | Baseline policies that use it |
|---|---|
| Require app protection policy | CA300 |
| Require token protection for sign-in sessions | CA307 |
| Sign-in frequency | CA010, CA012, CA014, CA101, CA201, CA400, CA401 |

CA300 and CA307 exclude `MSP-CA-Include-ResourceAccounts`, and so do the internal-user sign-in frequency policies CA010, CA012, CA014, CA400 and CA401. CA101 and CA201 target administrators and guests. When a resource account is signed out, loops or is blocked, check its sign-in log for one of these policies; if one applies, first confirm the account is in that group.

## Rollback evidence

Keep the failed policy in Report-only, preserve its sign-in results, and record:

- affected users and applications;
- first and last failure;
- failed control;
- root cause;
- temporary mitigation;
- permanent fix and retest evidence.
