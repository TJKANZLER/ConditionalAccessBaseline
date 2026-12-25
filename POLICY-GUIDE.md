# Operator policy guide

All policies begin Report-only in Packages 01–06. Promote a package only after its readiness gate in `Config/PolicyPackages.psd1` is satisfied. Within Package 01, CA011 and CA013 are a coupled pair with their own country-restriction readiness steps in `DEPLOYMENT.md`; promote the two together, never CA011 on its own.

## 01 — Core Identity and External Access P1

Deploy to every managed P1 tenant. It blocks legacy authentication, device-code phishing, and authentication transfer; requires internal and guest MFA; protects security-info/device registration; hardens internal and guest sessions; blocks ordinary guests from admin portals; and applies trusted-location guardrails to high-risk identities and workflows.

CA005 excludes Device Registration Service. CA006 uses a separate empty-by-default authentication-transfer exception group. CA003 exempts trusted locations, so staff can register their first method on site without a TAP; off site, TAP is the supported registration bootstrap. CIPP/GDAP service-provider identities are outside guest scope and are excluded from every all-user and administrator policy in every package.

CA009 restricts security-info registration, CA103 restricts administrators, and CA600 constrains MFA-exempt user service accounts. CA009 and CA103 use separate, policy-specific location-exception groups. CA600 deliberately has no ordinary location bypass: add legitimate service-account egress to a trusted named location or migrate the account. Every admin, registration, VPN/ZTNA, service-account, and recovery egress must be marked trusted.

CA201 gives guests a 7-day sign-in frequency and non-persistent browser sessions. It was 12 hours until 3.9.1, which re-prompted guests who work in a customer's Teams for MFA several times a day and pushed tenants into per-user exclusions. Do not exclude individual guests from CA201: lengthen the interval for the tenant instead.

The guest policies also cover B2B direct connect users, who are people from another organisation in a Teams shared channel. Microsoft supports the MFA requirement for them only when the tenant's cross-tenant access settings trust MFA from their home organisation; without that trust they are blocked. Sign-in frequency and persistent browser session, which CA201 sets, are not supported for direct connect users. A tenant that uses shared channels needs the inbound MFA trust in place before CA200 is enforced.

CA010 sets internal users to a 14-day sign-in frequency at IP-based trusted locations. CA012 applies a 24-hour frequency outside trusted locations. Both disable persistent browser sessions. The location scopes are mutually exclusive so the 24-hour policy cannot override the trusted-location interval. Treat both values as documented starting points and tune them only after reviewing user experience, network egress, application behavior, and report-only evidence. Temporary user-based service accounts are excluded and remain governed by CA600 while they are migrated to workload identities.

### Country restriction and travel

CA011 blocks ordinary internal users outside the tenant-owned named location `SHOOTHILL-CA-Allowed-Countries-Operator-Defined`. It deliberately does not use `AllTrusted`, because allowed operating countries and trusted network egress are different security decisions. Country detection uses the public IP address seen by Entra; cloud VPN, secure web gateway and proxy traffic is evaluated at its egress country.

Travel no longer removes the country restriction. For an approved trip, add the destination country to the tenant-owned `SHOOTHILL-CA-Travel-Countries-Operator-Defined` location and add the user to `MSP-CA-Include-Travellers`. CA011 then stops applying to them and CA013 allows only the allowed countries plus the travel countries. On return, remove the user and the destination. When no trip is active, the travel location holds only the home country, because a country location cannot be empty. Name the trip's ticket in the group membership record. The travel location is shared, so every current traveller can sign in from every listed destination; keep the list to active trips only. `MSP-CA-Exclude-CountryRestriction` remains the full bypass for both CA011 and CA013 and should be rare.

### Resource accounts

Teams Rooms, Teams Android devices and similar device-bound accounts go in `MSP-CA-Include-ResourceAccounts`, never in the temporary MFA exception. Microsoft documents that Teams Rooms do not support sign-in frequency or persistent browser session controls, and that MFA is not supported on Teams Rooms on Windows. These accounts are therefore excluded wherever `MSP-CA-Exclude-MFA-Temporary` is excluded (CA002, CA010–CA012, CA014, CA400–CA402), and CA601 blocks them outside trusted locations with no bypass other than emergency access. They are also excluded from CA300 and CA307, because Microsoft lists app protection and token protection as not supported for Teams Rooms and Teams Android devices. They stay in scope for device compliance; use `MSP-CA-Exclude-DeviceCompliance` only for devices that cannot be enrolled. Never add a person to this group.

Main risks: unregistered users, legacy scanners/apps, CLI device-code workflows, Outlook/mobile authentication transfer, incomplete trusted-location data, session interruption, guest-admin access, and user-based service accounts.

## 02 — Privileged, Endpoint and App Protection

Targets Microsoft's current 14 recommended administrator roles plus `MSP-CA-Include-PrivilegedUsers`, the explicit extension for custom roles, administrative-unit-scoped roles, and other privileged users. CA100–CA103 give the combined scope phishing-resistant MFA, hardened sessions, trusted-location enforcement, and compliant-device enforcement on Windows, macOS, iOS, Android, and Linux. CA110–CA111 give the separately governed `MSP-CA-Include-HighValueUsers` group phishing-resistant MFA across all resources and compliant-device enforcement for browser access. This is intended for finance, payroll, executives, legal, and other identities whose data or authority makes a stolen session unusually damaging. It also provides the complete Intune access layer:

- unsupported-platform blocking;
- iOS/Android App Protection;
- unmanaged Exchange/SharePoint browser restrictions;
- Windows, macOS, Linux, and managed-mobile compliance;
- Windows token protection for Exchange, SharePoint, and Teams Services, with declared Windows App resource extensions.

Main risks: incomplete privileged/high-value include groups, admin lockout, unenrolled devices, unsupported apps or ChromeOS, stale clients, and missing platform compliance policies. Populate `MSP-CA-Include-PrivilegedUsers` from the tenant's privileged-role inventory, populate `MSP-CA-Include-HighValueUsers` from a documented business-impact review, and populate `MSP-CA-Include-ManagedMobileDeviceCompliance` only for users whose mobile devices are organization-managed.

CA300 remains Office 365-only in the default generated baseline. A MAM-capable third-party client accessing Office 365 is already evaluated by CA300; do not add its mobile client-app ID. To protect a separate resource or API, add an `ApplicationId` and `DisplayName` entry to `AdditionalMamProtectedResources` in `Config/PolicyExtensions.psd1`. Confirm the value identifies the target resource service principal, the client supports Intune App Protection, and a matching App Protection policy is assigned. Regenerate, validate, and review the CA300 diff before deployment. The empty default keeps CA300 unchanged and auditable.

CA014 requires MFA every time a user signs in to Microsoft Intune Enrollment, so an existing (possibly stolen) session cannot enroll a new device. Microsoft lists Intune enrollment as an every-time sign-in frequency scenario and says not to put device-based conditions on Intune Enrollment, so CA014 has none. New tenants may need the Microsoft Intune Enrollment service principal (`d4ebce55-015a-49b5-a083-c84d1797ae8c`) created first. Test Autopilot, bulk-enrollment and provisioning-package flows; their enrollment accounts go in `MSP-CA-Exclude-Registration`.

CA307 covers Exchange Online, SharePoint Online, and Teams by default. If the tenant deploys Windows App, declare Azure Virtual Desktop, Windows 365, and Windows Cloud Login under `AdditionalWindowsTokenProtectionResources` in `Config/PolicyExtensions.psd1`, regenerate, and test supported and unsupported registration types before enforcement. Only the three documented optional IDs are accepted by the generator.

## 03 — Identity Protection P2

CA400 requires MFA every time for medium/high sign-in risk. CA401 combines high user-risk remediation with MFA authentication strength using `AND`, as required by the current Microsoft Graph contract. Confirm P2 licensing, SSPR, password writeback for hybrid users, and a tested risk-response process.

## 04 — Workload Identity Premium

CA500 blocks high-risk tenant-owned service principals. CA501 blocks them outside trusted locations. Inventory automation, CI/CD, Azure, third-party hosting, and disaster-recovery egress before enforcement.

Both cover only single-tenant service principals registered in the tenant. Microsoft and third-party multitenant apps and managed identities are outside them.

Neither policy has an exception group, because Conditional Access does not enforce a group assignment for a service principal. The only exemption is the policy's own list of excluded service principals in the tenant, and a baseline run with automatic fixing on puts the template's empty list back. For a tenant that needs an exemption, keep Package 04 out of its baseline: deploy CA500 and CA501 once with **Deploy Template**, then add the excluded service principal to the policy in the tenant and record it.

## 05 — Defender and Purview Advanced

CA309 routes Microsoft 365 browser sessions through Defender App Control in monitor mode. CA402 blocks elevated Purview insider risk while excluding temporary user-based service accounts. Deploy only after integrations and licensing are live; CA402 also requires HR/legal governance and an incident path.

## 06 — Restricted Guest Access (optional)

CA203 blocks ordinary B2B guests from everything except Office 365 and the Microsoft Invitation Acceptance Portal (needed for invitation redemption). It suits tenants that share only Teams, SharePoint, OneDrive and Exchange with guests. It breaks guest access to Power BI, Azure, line-of-business and third-party SSO apps, so it is a separate package and is never part of Core. Before enforcement, review the Report-only sign-in logs for guest access to other resources and confirm invitation redemption and guest MFA registration still work. Approved guests who need more go in `MSP-CA-Allow-GuestAllApps`, with an owner and expiry. CIPP/GDAP service providers are outside guest scope.

## Exception rule

Every exception needs an owner, approver, affected policy, reason, expiry, remediation action, and review date. Emergency access is not a general exception mechanism.

## Design decisions

- Emergency-access accounts are mapped through `MSP-CA-Exclude-All-EmergencyAccess`. Use two cloud-only accounts, monitor membership, and test them regularly.
- Microsoft Entra Connect identities holding the built-in **Directory Synchronization Accounts** role are excluded from all-user policy scopes.
- CA005 excludes Microsoft Entra Device Registration Service, preventing device-code blocking from breaking device registration.
- CA006 blocks authentication transfer and has its own empty-by-default exception group, separate from device-code exceptions.
- CA010 gives internal users a 14-day sign-in frequency at IP-based trusted locations; CA012 applies 24 hours everywhere else. Both disable persistent browser sessions and exclude temporary user service accounts. Because the scopes are mutually exclusive, the shorter untrusted interval does not override the trusted-location interval.
- CA011 uses the dedicated `SHOOTHILL-CA-Allowed-Countries-Operator-Defined` location, not `AllTrusted`; CIPP must resolve that precreated tenant location before Core can deploy. It excludes temporary user service accounts, which remain constrained by CA600.
- CA013 keeps travellers country-restricted: `MSP-CA-Include-Travellers` leaves CA011 for CA013, which allows the allowed countries plus the tenant-owned `SHOOTHILL-CA-Travel-Countries-Operator-Defined` location.
- Device-bound resource accounts (Teams Rooms and similar) use `MSP-CA-Include-ResourceAccounts`: excluded wherever temporary MFA exceptions are, excluded from CA300 (app protection) and CA307 (token protection) because Microsoft lists those controls as not supported for Teams Rooms and Teams Android devices, and blocked outside trusted locations by CA601.
- CA014 requires MFA every time for Microsoft Intune Enrollment.
- CIPP/GDAP `serviceProvider` identities are excluded from every all-user and administrator scope and are never included in a guest scope, so no all-user, administrator or guest policy applies to them. The validator enforces the all-user exclusion.
- CA100–CA103 target Microsoft's 14 recommended built-in roles plus the empty-by-default `MSP-CA-Include-PrivilegedUsers` group for custom, administrative-unit-scoped, and other privileged identities.
- CA110 requires phishing-resistant MFA and CA111 requires compliant browser devices for the empty-by-default `MSP-CA-Include-HighValueUsers` group. Populate it with finance, payroll, executive, legal, and other high-impact identities only after method and device readiness is proven.
- CA102 requires compliant devices for administrators on Windows, macOS, iOS, Android, and Linux.
- CA307 targets supported Windows native-client resources: Exchange Online, SharePoint Online, and Microsoft Teams Services. `PolicyExtensions.psd1` can add Azure Virtual Desktop, Windows 365, and Windows Cloud Login together where Windows App is deployed. It never targets browsers or the whole Office 365 bundle.
- Eight policies use trusted locations through `AllTrusted`: CA003 (security-info registration needs MFA strength only outside them), CA009 (blocks security-info registration outside them), CA010 and CA012 (14-day sign-in frequency inside, 24 hours outside), and CA103, CA501, CA600 and CA601 (block administrators, workload identities, MFA-exempt user service accounts and resource accounts outside them). CA011 and CA013 use the operator-owned country locations instead. None imposes a closed-network model on ordinary remote users.
- CA009 and CA103 have separate location-exception groups. CA600 has no ordinary bypass group, so an MFA exception cannot also escape its compensating location control.
- Intune enrollment applications are excluded from device-compliance grants to avoid an enrollment deadlock.
- CA300 remains scoped to Office 365 by default. `Config/PolicyExtensions.psd1` can append audited protected resource/API service-principal application IDs without changing the baseline default; these are target resources, not mobile client-app IDs.
- Temporary exception groups start empty. Every member needs an owner, reason, expiry, and review date.

## References

- [Plan a Conditional Access deployment](https://learn.microsoft.com/en-us/entra/identity/conditional-access/plan-conditional-access)
- [Conditional Access policy model](https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-conditional-access-policies)
- [Authentication flows and Device Registration Service exclusion](https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-authentication-flows)
- [Block device code and authentication transfer flows](https://learn.microsoft.com/en-us/entra/identity/conditional-access/policy-block-authentication-flows)
- [Require phishing-resistant MFA for administrators](https://learn.microsoft.com/en-us/entra/identity/conditional-access/policy-admin-phish-resistant-mfa)
- [Conditional Access authentication strengths](https://learn.microsoft.com/en-us/entra/identity/authentication/concept-authentication-strengths)
- [Block access by location](https://learn.microsoft.com/en-us/entra/identity/conditional-access/policy-block-by-location)
- [Authentication and Conditional Access for B2B users](https://learn.microsoft.com/en-us/entra/external-id/authentication-conditional-access)
- [Conditional Access for workload identities](https://learn.microsoft.com/en-us/entra/identity/conditional-access/workload-identity)
- [Require MFA for Intune device enrollment (Microsoft Intune Enrollment service principal)](https://learn.microsoft.com/en-us/intune/device-enrollment/configure-multifactor-authentication)
- [Block unknown or unsupported platforms](https://learn.microsoft.com/en-us/entra/identity/conditional-access/policy-all-users-device-unknown-unsupported)
- [Require device compliance](https://learn.microsoft.com/en-us/entra/identity/conditional-access/policy-all-users-device-compliance)
- [Configure identity risk policies](https://learn.microsoft.com/en-us/entra/id-protection/howto-identity-protection-configure-risk-policies)
- [Conditional Access for workload identities](https://learn.microsoft.com/en-us/entra/identity/conditional-access/workload-identity)
- [Token Protection deployment guide for Windows](https://learn.microsoft.com/en-us/entra/identity/conditional-access/deployment-guide-token-protection-windows)
- [Microsoft Entra built-in role IDs](https://learn.microsoft.com/en-us/entra/identity/role-based-access-control/permissions-reference)
- [Conditional Access grant controls](https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-conditional-access-grant)
- [Microsoft Graph Conditional Access grant controls](https://learn.microsoft.com/en-us/graph/api/resources/conditionalaccessgrantcontrols?view=graph-rest-1.0)
- [Conditional Access session controls](https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-conditional-access-session)
- [Protected actions in Microsoft Entra ID](https://learn.microsoft.com/en-us/entra/identity/role-based-access-control/protected-actions-overview)
- [CIPP named locations](https://docs.cipp.app/user-documentation/tenant/conditional/list-named-locations/add)
- [CIPP Baselines](https://docs.cipp.app/user-documentation/tenant/baselines/templates)
- [CIPP Standards and drift management](https://docs.cipp.app/user-documentation/tenant/standards)
