# Operator policy guide

All policies begin Report-only in Packages 01–06. Promote a package only after its readiness gate in `Config/PolicyPackages.psd1` is satisfied. Within Package 01, CA011 and CA013 are a coupled pair with their own country-restriction readiness steps in `DEPLOYMENT.md`; promote the two together, never CA011 on its own.

## 01 — Core Identity and External Access P1

Deploy to every managed P1 tenant. It blocks legacy authentication, device-code phishing, and authentication transfer; requires internal and guest MFA; protects security-info/device registration; hardens internal and guest sessions; blocks ordinary guests from admin portals; and applies trusted-location guardrails to high-risk identities and workflows.

CA005 excludes Device Registration Service. CA006 uses a separate empty-by-default authentication-transfer exception group. CA003 exempts trusted locations, so staff can register their first method on site without a TAP; off site, TAP is the supported registration bootstrap. CIPP/GDAP service-provider identities are outside guest scope and are excluded from every all-user and administrator policy in every package.

CA009 restricts security-info registration, CA103 restricts administrators, and CA600 constrains MFA-exempt user service accounts. CA009 and CA103 use separate, policy-specific location-exception groups. CA600 deliberately has no ordinary location bypass: add legitimate service-account egress to a trusted named location or migrate the account. Every admin, registration, VPN/ZTNA, service-account, and recovery egress must be marked trusted.

CA201 gives guests a 7-day sign-in frequency and non-persistent browser sessions. It was 12 hours until 3.9.1, which re-prompted guests who work in a customer's Teams for MFA several times a day and pushed tenants into per-user exclusions. Do not exclude individual guests from CA201: lengthen the interval for the tenant instead.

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

## 05 — Defender and Purview Advanced

CA309 routes Microsoft 365 browser sessions through Defender App Control in monitor mode. CA402 blocks elevated Purview insider risk while excluding temporary user-based service accounts. Deploy only after integrations and licensing are live; CA402 also requires HR/legal governance and an incident path.

## 06 — Restricted Guest Access (optional)

CA203 blocks ordinary B2B guests from everything except Office 365 and the Microsoft Invitation Acceptance Portal (needed for invitation redemption). It suits tenants that share only Teams, SharePoint, OneDrive and Exchange with guests. It breaks guest access to Power BI, Azure, line-of-business and third-party SSO apps, so it is a separate package and is never part of Core. Before enforcement, review the Report-only sign-in logs for guest access to other resources and confirm invitation redemption and guest MFA registration still work. Approved guests who need more go in `MSP-CA-Allow-GuestAllApps`, with an owner and expiry. CIPP/GDAP service providers are outside guest scope.

## Exception rule

Every exception needs an owner, approver, affected policy, reason, expiry, remediation action, and review date. Emergency access is not a general exception mechanism.
