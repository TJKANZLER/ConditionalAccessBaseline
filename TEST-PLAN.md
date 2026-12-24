# Conditional Access acceptance test plan

Run this plan after import, after any policy change, and before promoting each package from Report-only. Packages 01–06 are the standard rollout (06 is optional); CA011 and CA013 within Package 01 remain Report-only until the tenant country and travel tests pass, and are promoted together. Use dedicated test identities and devices; never use an emergency-access account for normal administration.

Record for every test:

- tenant, date, tester, and package version;
- user or service principal;
- source public IP and named-location result;
- resource application ID, client type, platform, and device state;
- expected policy and result;
- actual sign-in correlation ID and Conditional Access result;
- pass, fail, remediation owner, and retest date.

For What If tests, select a concrete resource application rather than an aggregate such as Office 365 or Microsoft Admin Portals. Confirm the result against a real report-only sign-in; simulation does not replace an actual test.

## Package 01 — Core Identity and External Access P1

| Scenario | Test path | Expected result |
|---|---|---|
| Emergency access | Sign in with each monitored emergency account from a nontrusted network | No Shoothill user policy blocks the account; alerting records the use |
| Internal MFA | Internal user signs in to Exchange Online in a modern client | CA002 reports MFA/authentication-strength requirement |
| Trusted internal session frequency | Internal user at a confirmed IP-based trusted location accesses a resource with authentication older than 14 days | CA010 reports reauthentication; CA012 does not apply |
| Untrusted internal session frequency | Internal user outside trusted locations accesses a resource with authentication older than 24 hours | CA012 reports reauthentication; CA010 does not apply |
| Internal browser persistence | Internal user closes and reopens a browser after selecting “Stay signed in” | The matching CA010 or CA012 policy reports `persistentBrowser: never` |
| Temporary user service account session | Account in `MSP-CA-Exclude-MFA-Temporary` repeats its approved automation path | CA010 and CA012 do not apply; CA600 remains the location compensating control |
| Legacy authentication | Test account attempts an approved legacy-protocol test | CA001 reports block |
| Device code | Test account attempts device-code flow to a nonexcluded resource | CA005 reports block |
| Device registration dependency | Exercise the documented device-registration flow | CA005 does not block Device Registration Service |
| Authentication transfer | Attempt the Outlook desktop-to-mobile authentication-transfer workflow | CA006 reports block |
| Authentication-transfer exception | Add a test identity temporarily to `MSP-CA-Exclude-AuthenticationTransfer` and repeat | CA006 does not apply; remove the test membership immediately |
| Guest MFA | B2B collaboration guest accesses a normal permitted application | CA200 reports MFA while supported external MFA/OTP remains usable |
| Guest session | Guest uses a browser after the configured session interval | CA201 reports the hardened session controls |
| Guest admin portal | Ordinary guest opens a concrete Microsoft admin resource | CA202 reports block |
| Approved guest administrator | Approved test guest is placed in `MSP-CA-Allow-GuestAdminPortals` and repeats | CA202 does not apply; admin protection is tested separately |
| Administrator, trusted | Each targeted role signs in from a trusted egress | CA103 does not block |
| Administrator, untrusted | A targeted test administrator signs in from a nontrusted network | CA103 reports block |
| MFA-exempt service account, trusted | Test account in `MSP-CA-Exclude-MFA-Temporary` signs in from its approved egress | CA600 does not block |
| MFA-exempt service account, untrusted | The same account signs in from a nontrusted source | CA600 reports block |
| Resource account, trusted | Teams Rooms or test resource account in `MSP-CA-Include-ResourceAccounts` signs in from the room's trusted egress | CA002, CA010, CA011 and CA012 do not apply; CA601 does not block |
| Resource account, untrusted | The same account signs in from a nontrusted network | CA601 reports block |
| MFA-exempt service account bypass attempt | Inspect CA600 and exception memberships | CA600 has no ordinary exclusion group and the account cannot combine MFA and location exceptions |
| CIPP/GDAP | Perform a delegated CIPP tenant operation | `serviceProvider` exclusion prevents human/guest policies from interrupting the operation |
| Directory synchronization | Confirm normal Entra Connect synchronization and inspect applicable policies | Built-in Directory Synchronization Accounts role is excluded from all-user scopes |

Core is accepted only when both trusted and deliberately untrusted location tests pass and every tenant location marked **Trusted** has a current owner and valid public CIDR inventory.

### Package 01 — enforced pilot for CA003, CA004 and CA009

These three policies are scoped to user actions, which Report-only does not evaluate (*Report-only limits* in `DEPLOYMENT.md`). They never produce a report-only result, so test them enforced for a pilot group instead: deploy an enabled copy of the policy whose only change is that it includes the pilot group instead of all users, run the rows below, then remove the copy. The baseline policy stays Report-only until its rows pass.

| Scenario | Test path | Expected result |
|---|---|---|
| Security-info registration, trusted | Pilot user registers a first method with no TAP through a trusted office or VPN/ZTNA exit | Registration succeeds: CA003 does not apply (trusted locations exempt) and CA009 does not block |
| Security-info registration, untrusted | Pilot user attempts security-info registration from a deliberately nontrusted network | CA009 blocks the registration |
| Security-info registration, off-site with TAP | Pilot user in `MSP-CA-Exclude-RegistrationLocation` registers a method using TAP from a nontrusted network | CA009 does not apply; CA003 requires MFA strength and the TAP satisfies it |
| Windows Hello for Business or macOS Platform SSO, untrusted | Pilot user sets up Windows Hello for Business or Platform SSO from a nontrusted network | CA009 blocks the credential registration; it does not block from a trusted location or with the user in `MSP-CA-Exclude-RegistrationLocation` |
| Device registration | With the tenant setting **Require Multifactor Authentication to register or join devices with Microsoft Entra** set to **No** for the test window, pilot user registers or joins a test device | CA004 requires MFA and no enrollment deadlock results |

The device-registration row changes a tenant setting that covers every user, not only the pilot group. Keep the window short and end it by either enforcing CA004 for all users or setting it back to **Yes** (*Enforcing CA004* in `DEPLOYMENT.md`).

## Package 02 — Privileged, Endpoint and App Protection

| Scenario | Test path | Expected result |
|---|---|---|
| Admin method | Targeted administrator uses phishing-resistant and non-phishing-resistant methods | CA100 accepts only the phishing-resistant method |
| Admin method, every role | Each targeted role signs in from a trusted egress | CA100 reports phishing-resistant MFA |
| Built-in admin device | Targeted administrator uses compliant and noncompliant Windows and macOS devices | CA102 accepts only compliant devices |
| Mobile/Linux admin device | Targeted administrator uses compliant and noncompliant iOS, Android, and Linux devices | CA102 accepts only compliant devices on every supported platform |
| Declared privileged user | User without one of the 14 built-in role assignments is added to `MSP-CA-Include-PrivilegedUsers` | CA100–CA103 apply exactly as they do to a role-targeted administrator |
| Admin session | Targeted administrator uses browser and native clients | CA101 reports the configured sign-in frequency and browser persistence controls |
| High-value authentication | User in `MSP-CA-Include-HighValueUsers` tests phishing-resistant and ordinary MFA methods | CA110 accepts only the phishing-resistant method across all resources |
| High-value browser device | The same user accesses Exchange in browsers on compliant and noncompliant devices | CA111 accepts only the compliant device; capture device ID and compliance state in both results |
| Unknown platform | Use an explicitly unsupported platform or a controlled user-agent test | CA007 reports block |
| Mobile App Protection | iOS and Android test users access Microsoft 365 with protected and unprotected apps | CA300 accepts only a supported app with the assigned App Protection policy |
| Additional MAM-protected resource | Add a test resource service-principal ID and display name through `PolicyExtensions.psd1`, regenerate, and use protected/unprotected mobile clients | CA300 includes the target resource ID and accepts only a client with its assigned App Protection policy |
| Unmanaged browser | Noncompliant device accesses Exchange Online and SharePoint Online | CA301 allows restricted web access and blocks downloads through service-side restrictions |
| Desktop compliance | Windows, macOS, and Linux users test compliant and noncompliant devices | CA302, CA303, and CA306 report the correct per-platform result |
| Managed mobile compliance | User in the managed-mobile include group tests compliant and noncompliant iOS/Android devices | CA304 or CA305 reports the correct result |
| Report-only device prompts | macOS, iOS and Android test users on noncompliant devices sign in while Package 02 is Report-only | Any device-certificate prompt is recorded as the documented Report-only side effect (*Report-only limits* in `DEPLOYMENT.md`), not as a policy failure |
| Excluded apps present | Open CA102, CA111 and CA302–CA306 in the tenant after CIPP deploys them | Excluded apps list both Microsoft Intune and Microsoft Intune Enrollment, and the CIPP logbook has no `apps that are not in this tenant` warning |
| Enrollment bootstrap | Enroll a new supported device | Intune and Intune Enrollment exclusions prevent a circular compliance dependency |
| Enrollment re-authentication | Enroll a device with a user who completed MFA minutes earlier | CA014 reports a fresh MFA prompt (sign-in frequency every time) |
| Bulk/Autopilot enrollment | Run the tenant's Autopilot, bulk-enrollment or provisioning-package flow with its enrollment account in `MSP-CA-Exclude-Registration` | CA014 does not apply to the excluded account and enrollment completes |
| Token protection | Supported Windows native clients access Exchange, SharePoint, and Teams Services | CA307 reports bound-token success on supported clients and exposes unbound clients before enforcement |
| Windows App token protection | Where Windows App is deployed, declare and test Azure Virtual Desktop, Windows 365, and Windows Cloud Login | CA307 includes the declared resources and reports bound-token success without blocking unsupported host registration types |
| Resource account app and token protection | Teams Rooms on Windows and Teams Android test accounts in `MSP-CA-Include-ResourceAccounts` sign in from the room's trusted egress | CA300 and CA307 do not apply; CA601 does not block |

## Package 03 — Identity Protection P2

| Scenario | Test path | Expected result |
|---|---|---|
| Medium/high sign-in risk | Use an approved Identity Protection simulation or existing detection | CA400 reports MFA every time |
| High user risk | Use an approved high-risk test identity | CA401 reports MFA-strength satisfaction followed by risk remediation, and the password reset/writeback path succeeds |
| Risk exception | Temporarily add a test identity to the risk-exception group | Both risk policies stop applying; remove membership and record the exception test |

## Package 04 — Workload Identity Premium

| Scenario | Test path | Expected result |
|---|---|---|
| High-risk workload | Use an approved workload-risk test or captured detection | CA500 reports block for a tenant-owned service principal |
| Trusted workload location | Execute a test service principal from every approved automation egress | CA501 does not block |
| Untrusted workload location | Execute the same test from a deliberately nontrusted egress | CA501 reports block |

## Package 05 — Defender and Purview Advanced

| Scenario | Test path | Expected result |
|---|---|---|
| Defender App Control | Internal user opens a Microsoft 365 browser session | CA309 reports routing to Defender App Control and the session appears in Defender |
| Elevated insider risk | Use the approved Purview Adaptive Protection test procedure | CA402 reports block and the HR/legal/security incident path receives the event |
| Service-account insider-risk scope | Inspect a temporary user service account and CA402 What If result | CA402 does not apply to the account while CA600 continues to constrain its egress |

## Package 06 — Restricted Guest Access (optional)

| Scenario | Test path | Expected result |
|---|---|---|
| Guest Office 365 access | Guest opens a shared Team, SharePoint site and OneDrive file | CA203 does not block |
| Invitation portal excluded | Open CA203 in the tenant after CIPP deploys it | Excluded apps list Microsoft Invitation Acceptance Portal |
| Guest invitation redemption | New guest redeems an invitation | CA203 does not block the invitation portal |
| Guest non-Office 365 resource | Guest opens Power BI or another non-Office 365 app | CA203 reports block |
| Approved guest | Add a test guest to `MSP-CA-Allow-GuestAllApps` and repeat | CA203 does not apply; remove the membership afterwards |
| CIPP/GDAP | Perform a delegated CIPP tenant operation | CA203 does not apply to `serviceProvider` identities |

## Package 01 — Country Restriction Readiness

CA011 and CA013 deploy in Report-only with the Core package and are enforced together, because travellers are excluded from CA011 and restricted only by CA013. Before enforcement, create the exact tenant-owned named location `SHOOTHILL-CA-Allowed-Countries-Operator-Defined` and populate its approved countries.

| Scenario | Test path | Expected result |
|---|---|---|
| Initial deployment | Inspect CA011 and CA013 after the Core package run | Both exist in Report-only |
| Allowed country | Internal test user signs in from each approved operating country | CA011 does not block |
| Disallowed country | Internal test user signs in through a controlled egress outside the approved list | CA011 reports block |
| Unknown location | Exercise the tenant's approved unknown-country test path | Result matches the documented `includeUnknownCountriesAndRegions` decision |
| VPN/proxy egress | Sign in through every cloud VPN, secure web gateway, and proxy path | CA011 evaluates the egress IP's country and the result matches the documented network design |
| Traveller, destination listed | Add a test user to `MSP-CA-Include-Travellers`, add a test country to `SHOOTHILL-CA-Travel-Countries-Operator-Defined`, and sign in through that country | CA011 does not apply; CA013 does not block |
| Traveller, destination not listed | The same user signs in through a country in neither location | CA013 reports block |
| Trip closed | Remove the user and the test country | CA011 applies again; the travel location holds only the home country |
| Full country bypass | Add a test user temporarily to `MSP-CA-Exclude-CountryRestriction` and repeat the denied path | Neither CA011 nor CA013 applies; membership is removed and the time-bound exception record is retained |
| Emergency recovery | Test both emergency-access accounts from outside the approved list | CA011 does not apply and emergency-use monitoring records the sign-in |

CA011 and CA013 are accepted for enforcement, as a pair, only when the country list has an owner and review date, permitted and denied paths pass, unknown-location behavior is deliberate, and travel/recovery processes are operational.

## Promotion and rollback acceptance

An adopted package can be enforced only when:

1. every applicable row passes in Report-only, and every enforced-pilot row passes for CA003, CA004 and CA009, which Report-only does not evaluate;
2. exclusions are empty or have an owner, approval, expiry, and remediation action;
3. report-only results have been reviewed for at least the agreed observation period;
4. support communications and rollback ownership are confirmed;
5. both emergency-access accounts were tested independently;
6. the rollback administrator session remains available during enforcement.

After enforcement, repeat the permitted and denied paths. If the actual outcome differs, return only the affected policy to Report-only, preserve the sign-in evidence, correct the dependency, and rerun the failed case.
