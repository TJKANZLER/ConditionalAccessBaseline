# CIPP deployment runbook

The repository contains 39 Report-only Conditional Access templates, 23 group templates, stable migration mappings, and six standard capability packages.

## 1. Preflight

- Confirm Microsoft 365 Business Premium or equivalent licensing for every in-scope user.
- Create two cloud-only emergency-access accounts and monitor the emergency-access group.
- Confirm at least one independent Global Administrator session works.
- Verify CIPP/GDAP access and export the tenant's current Conditional Access policies.
- Record whether Security Defaults is enabled. Do not disable it until the CA replacement is ready to deploy.
- Validate Temporary Access Pass onboarding and administrator phishing-resistant methods.
- Inventory custom roles, administrative-unit-scoped roles, and privileged users outside Microsoft's 14 recommended built-in roles; approve membership for `MSP-CA-Include-PrivilegedUsers`.
- Inventory temporary user-based service accounts and every trusted egress while they are migrated to managed identities or service principals.
- If Microsoft Entra Connect is present, confirm its account holds the built-in Directory Synchronization Accounts role.
- Inventory Teams Rooms and other device-bound resource accounts and their egress; approve membership for `MSP-CA-Include-ResourceAccounts`.
- Confirm the Microsoft Intune Enrollment service principal (`d4ebce55-015a-49b5-a083-c84d1797ae8c`) exists where Intune is used.
- Check that **Entra ID → Devices → Overview → Device Settings → Require Multifactor Authentication to register or join devices with Microsoft Entra** is **Yes**, and leave it there. It changes to **No** only when CA004 is enforced (section 5).
- Name a pilot group of test identities for CA003, CA004 and CA009. Report-only does not evaluate these three, so they are accepted through an enforced pilot (section 4).
- Tell macOS, iOS and Android users that Report-only compliant-device policies can prompt them for a device certificate (section 4).

## 2. Import

1. Add `TJKANZLER/ConditionalAccessBaseline` in **Tools → Community Repositories**.
2. Import the 23 files under `Config/Groups`.
3. Import the 39 files under `Config/ConditionalAccess`.
4. Confirm CIPP resolves every template group ID through `Config/MigrationTable.json`.
5. Confirm CA011 and CA013 contain the companion named-location metadata from `Config/NamedLocations`.
6. Confirm every imported policy state is Report-only.

Do not import `MigrationTable.json`, `PolicyExtensions.psd1`, or `PolicyPackages.psd1` as templates.

When CIPP asks how to handle groups and users, choose **Replace by display name** after confirming the 23 target group names are unique. Do not choose **Remove all exclusions**; that would remove emergency-access and policy-specific safeguards. **Leave as is** is suitable only when the referenced object IDs already belong to that same tenant, which is not the portable community-repository path.

Older imports can contain `MSP-CA-Exclude-LocationPolicies`. It is retired because one membership bypassed unrelated controls. Move approved memberships, with fresh review, into either `MSP-CA-Exclude-RegistrationLocation` or `MSP-CA-Exclude-AdminLocation`; never carry the old group forward automatically.

## 3. Build the six CIPP packages

Use [Config/PolicyPackages.psd1](Config/PolicyPackages.psd1) as the source of truth.

Where **Add to package** is available, multi-select each manifest set and apply its exact package name. Package tags are stored in CIPP, not in the Graph policy JSON.

Where that table action is unavailable, create the Conditional Access standard with the individual templates from one manifest package selected together. This still deploys the set to a tenant in one standard run; it does not require 39 separate deployments.

## 4. Assign in Report-only

For each adopted package:

1. Add **Conditional Access Template** to the tenant or tenant-group Standards template.
2. Select the package, or its complete manifest policy set.
3. Set policy state to Report-only.
4. Enable **Create Groups**.
5. Disable Security Defaults only when package 01 is being deployed successfully in the same controlled change.
6. Run the standard and confirm all expected policies exist in Entra.
7. Re-run the standard to prove the deployment is idempotent.

If CIPP reports `Empty Payload. JSON content expected`, stop. Confirm the selected standard resolves actual Conditional Access template RowKeys rather than only a package label, and verify CIPP frontend/API versions match. Re-enable Security Defaults if no replacement CA policies were created.

### Report-only limits

Report-only evidence is incomplete in two ways that Microsoft documents (Microsoft Learn, read 2026-12-24).

**User-action policies are not evaluated.** Microsoft:

> Administrators can evaluate Conditional Access policies in report-only mode, except for items included in the "User Actions" scope.

CA003 and CA009 (Register security information) and CA004 (Register or join devices) are the baseline's user-action policies. In Report-only they produce no results and, like any Report-only policy, give no protection. Accept them through the enforced pilot in `TEST-PLAN.md`, not through report-only evidence.

**Compliant-device policies can still prompt users.** Microsoft:

> Policies in report-only mode that require a compliant device can prompt users on macOS, iOS, and Android devices to select a device certificate during policy evaluation, even though device compliance isn't enforced. These prompts can repeat until the device is compliant.

The baseline's compliant-device policies are CA102, CA111 and CA302–CA306. Of these, CA102, CA111, CA303, CA304 and CA305 cover macOS, iOS or Android. Microsoft's advice is:

> To prevent end users from receiving prompts during sign-in, exclude the Mac, iOS, and Android device platforms from report-only policies that perform device compliance checks.

The templates keep those platforms in scope, so treat the prompts as a known side effect: warn affected users before Package 02 is assigned, or make their devices compliant first.

## 5. Promotion sequence

| Order | Package | Evidence required before enforcement |
|---:|---|---|
| 1 | Core Identity and External Access | MFA, registration, device code, authentication transfer, 14-day trusted and 24-hour untrusted internal sessions, B2B collaboration, trusted egress, and allowed-country tests pass |
| 2 | Privileged, Endpoint and App Protection | Built-in and declared privileged users, all supported admin platforms, MAM resources, browser, compliance, and token-client testing pass |
| 3 | Identity Protection P2 | Licensing, SSPR, risk detections, and help-desk remediation pass |
| 4 | Workload Identity Premium | Licensing and all service-principal execution locations are verified |
| 5 | Defender and Purview Advanced | Defender integration and Purview/HR/legal response are operational |
| 6 | Restricted Guest Access (optional) | Report-only sign-in logs show no legitimate guest use of non-Office 365 resources, guest invitation redemption and MFA registration still succeed, and approved exceptions are in `MSP-CA-Allow-GuestAllApps` with an owner and expiry |

Promote one standard package at a time. Do not assign packages 3–5 without their named licence and service prerequisites. Package 6 is optional: adopt it only for tenants that share nothing with guests outside Office 365.

### Enforcing CA004 (device registration)

Microsoft (Microsoft Learn, read 2026-12-24):

> If a Conditional Access policy is configured with the Register or join devices user action, set Entra ID > Devices > Overview > Device Settings - Require Multifactor Authentication to register or join devices with Microsoft Entra to No. Otherwise, Conditional Access policies with this user action aren't properly enforced.

- While CA004 is Report-only, keep that tenant setting on **Yes**. A Report-only user-action policy gives no protection.
- Set it to **No** in the same change that enforces CA004. If CA004 goes back to Report-only, set it back to **Yes**.
- The companion Standards repository's `intuneRequireMFA` control manages this same toggle. Switch that control and CA004 together.

### Enforcing CA003 and CA009 (security-info registration)

Microsoft (Microsoft Learn, read 2026-12-24):

> Starting July 6, 2026, Conditional Access policies that target Register security information will apply during Windows Hello for Business and macOS Platform SSO credential registration.

CA003 and CA009 both target Register security information, so they also govern Windows Hello for Business and macOS Platform SSO registration. Once enforced, CA009 blocks those registrations outside trusted locations unless the user is in `MSP-CA-Exclude-RegistrationLocation`, and CA003 asks for MFA strength there. Set devices up at a trusted location, or use the exception group with an owner and expiry.

## 6. Core trusted-location controls

Eight policies use trusted locations through the `AllTrusted` selector. Seven are in the Core package:

| Policy | How it uses trusted locations |
|---|---|
| CA003 | Security-info registration needs MFA strength only outside trusted locations |
| CA009 | Blocks security-info registration outside trusted locations |
| CA010, CA012 | Internal sign-in frequency is 14 days at trusted locations (CA010) and 24 hours everywhere else (CA012) |
| CA103 | Blocks administrators outside trusted locations |
| CA600 | Blocks MFA-exempt user service accounts outside trusted locations |
| CA601 | Blocks resource accounts outside trusted locations |

CA501 in Package 04 blocks workload identities outside trusted locations with the same selector. CA011 and CA013 do not use `AllTrusted`; they use the operator-owned country locations (section 7). None of these closes the network to ordinary remote users. Before enforcement:

- verify each named location is marked trusted;
- test every office, VPN/ZTNA exit, and recovery path;
- test from a deliberately untrusted network;
- confirm the emergency-access accounts remain excluded;
- identify mobile and travelling-user handling;
- inventory every existing Entra named location marked **Trusted**, including its owner, current public CIDRs, purpose, and last review date;
- create or update tenant-specific named locations in **CIPP → Tenant → Conditional Access → Named Locations** and mark only approved IP-based locations as trusted;
- keep a rollback administrator signed in while each location policy is promoted.

`AllTrusted` is portable, but it means every location the tenant marks trusted. A stale or overly broad trusted location therefore weakens all eight policies at once: it widens where CA009, CA103, CA501, CA600 and CA601 allow access, where CA003 stops asking for MFA on security-info registration, and where CA010's 14-day interval replaces CA012's 24 hours. Remove the trusted flag from obsolete entries before enforcement.

CA009 and CA103 have separate exception groups. CA600 has no ordinary location exception because it is the compensating control for accounts temporarily exempted from MFA; CA601 has none either. Do not place a normal account in multiple exception groups to manufacture a composite bypass.

## 7. Core country-restriction readiness

CA011 and CA013 are part of `SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1` for every tenant. They are a coupled pair: `MSP-CA-Include-Travellers` is excluded from CA011 and restricted only by CA013. Enforce them in the same change; with CA011 enforced alone, travellers have no enforced country restriction. Leave both Report-only until:

1. Create a country-based named location with the exact display name `SHOOTHILL-CA-Allowed-Countries-Operator-Defined`.
2. Populate every country where the tenant permits ordinary-user sign-in.
   Also create a country-based named location with the exact display name `SHOOTHILL-CA-Travel-Countries-Operator-Defined` holding only the home country; CA013 needs it before Core can deploy.
3. Inventory cloud VPN, secure web gateway, proxy, mobile carrier, and disaster-recovery egress. Entra evaluates the public egress IP's country, not physical user presence.
4. Make an explicit decision for unknown countries/regions; excluding unknown locations from the allowed set is the safer default.
5. Record ownership, review cadence, travel handling, emergency recovery, and the approval path for `MSP-CA-Exclude-CountryRestriction`.
6. Run the country-restriction test section in `TEST-PLAN.md` while CA011 and CA013 remain Report-only.
7. Promote only after permitted, denied, travelling-user, proxy/VPN, and exception cases all match the approved model.

CA011 carries a stable placeholder ID plus a CIPP `ALLOWED COUNTRIES` companion containing only the type, display name, lookup method, and unknown-region behavior. CIPP resolves it to the pre-existing tenant location. The repository deliberately omits `countriesAndRegions`, so it does not create or overwrite the tenant's approved country list.

## 8. Additional MAM-protected resources

CA300 includes Office 365 as its protected target resource by default. A third-party MAM-capable client accessing Office 365 is already covered. Add an extension only when protecting a separate resource or API:

1. Fork or branch the community repository used for that tenant cohort.
2. Add an `ApplicationId` and descriptive `DisplayName` to `AdditionalMamProtectedResources` in `Config/PolicyExtensions.psd1`.
3. Confirm the ID belongs to the target resource service principal in the tenant, not the mobile client app.
4. Confirm the client genuinely supports Intune App Protection and matching iOS/Android App Protection policies are assigned.
5. Run the generator and validator, then inspect the CA300 JSON diff; only `includeApplications` should change.
6. Import the updated CA300 template and repeat mobile acceptance tests in Report-only.

Do not add application IDs directly to generated JSON; regeneration would correctly remove that untracked edit.

## 9. Exception governance

All exception groups start empty. For every member record:

- owner and approver;
- business reason;
- policy being bypassed;
- start and expiry date;
- migration/remediation action;
- last review date.

Emergency access is not a general exception mechanism.

## 10. Rollback

1. Use the prevalidated emergency-access account.
2. Return only the newly enforced policy or package to Report-only.
3. Revoke affected user sessions only if necessary.
4. Confirm sign-in recovery.
5. Correct the prerequisite or scope before retrying.

Do not delete failed policies during an incident; retaining them in Report-only preserves evidence and makes the fix auditable.

Execute [TEST-PLAN.md](TEST-PLAN.md) for the package before and after promotion.
