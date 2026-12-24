# Shoothill CIPP Conditional Access Baseline

A production-focused Microsoft Entra Conditional Access suite for repeatable deployment through CIPP. It contains **39 policies and 23 supporting groups**. Every policy starts in **Report-only**.

The suite has six standard deployment packages covering the Entra ID P1/Intune foundation, Entra ID Protection P2, Workload ID Premium, Defender for Cloud Apps, Purview Adaptive Protection, and optional guest confinement. Country restriction and traveller handling are part of the Core P1 baseline and remain Report-only until the tenant-owned allowed-country and travel-country locations are ready.

Preview controls, conflicting alternatives, and inert tenant-specific scaffolding are not shipped. Licence- or capability-dependent controls remain available through clearly named packages with enforceable readiness gates.

## Activation packages

Package membership is defined in [Config/PolicyPackages.psd1](Config/PolicyPackages.psd1) and validated by the test suite.

| CIPP package | Track | Policies | Activation gate |
|---|---|---:|---|
| `SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1` | Standard | 17 | MFA, registration, authentication flows, internal/guest sessions, trusted/country/travel-location guardrails, and resource accounts |
| `SHOOTHILL-CA-02-Privileged-Endpoint-and-App-Protection` | Standard | 15 | Admin/high-value methods and devices, MAM, compliance, platforms, token clients, and Intune enrollment re-authentication |
| `SHOOTHILL-CA-03-Identity-Protection-P2` | Standard | 2 | P2 licensing, SSPR, and risk-response operations |
| `SHOOTHILL-CA-04-Workload-Identity-Premium` | Standard | 2 | Workload ID Premium and service-principal location inventory |
| `SHOOTHILL-CA-05-Defender-and-Purview-Advanced` | Standard | 2 | Defender App Control plus Purview/HR/legal governance |
| `SHOOTHILL-CA-06-Restricted-Guest-Access` | Standard (optional) | 1 | No legitimate guest use outside Office 365; redemption and guest MFA registration tested |

Every package remains Report-only until its readiness gate is satisfied. CA011 and CA013 are created with Package 01 for every tenant, but must not be enforced until the tenant-owned country lists, travel model, and exception governance are validated. They are a coupled pair and are enforced together: travellers are excluded from CA011 and restricted only by CA013.

## Safety and portability decisions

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

## Repository layout

```text
Config/
  ConditionalAccess/   39 CIPP Conditional Access templates
  Groups/              23 portable security-group templates
  NamedLocations/      CIPP metadata for resolving the operator-owned allowed-country and travel-country locations
  MigrationTable.json  stable template-ID mappings
  PolicyExtensions.psd1 validated MAM and Windows App resource extensions
  PolicyPackages.psd1  exact package membership and readiness gates
tools/
  New-CippCaBlueprint.ps1
  Test-CippCaBlueprint.ps1
```

`MigrationTable.json` is metadata and is not a selectable template.

## Import and deploy through CIPP

1. Add `TJKANZLER/ConditionalAccessBaseline` under **Tools → Community Repositories**.
2. Import the 23 templates in `Config/Groups` before the 39 templates in `Config/ConditionalAccess`.
3. Confirm CIPP applies `Config/MigrationTable.json` mappings and consumes the `ALLOWED COUNTRIES` companion metadata so every policy resolves its group and location references.
4. Keep all imported policies Report-only.
5. In **Available Conditional Access Templates**, assign policies to the six manifest package names.
6. In a CIPP Standards template, add **Conditional Access Template**, select a package, choose Report-only, enable **Create Groups**, and disable Security Defaults only as part of the controlled CA rollout.
7. Review report-only sign-ins and complete the package readiness gate before changing policy state.

CIPP package tags are local CIPP metadata; GitHub template JSON cannot safely embed them in the Microsoft Graph policy payload. If the installed CIPP table does not show **Add to package**, use the manifest to select all policies for one package in the multi-select Conditional Access standard. Do not create one catch-all package.

See [DEPLOYMENT.md](DEPLOYMENT.md) for the rollout runbook, [TEST-PLAN.md](TEST-PLAN.md) for repeatable acceptance evidence, [POLICY-MATRIX.md](POLICY-MATRIX.md) for exact coverage, [POLICY-GUIDE.md](POLICY-GUIDE.md) for operator impact, and [BENCHMARK.md](BENCHMARK.md) for the dated peer comparison and remaining gaps.

## Validate or regenerate

PowerShell 7 or later is required; both scripts declare `#Requires -Version 7.0`. Run them from any directory; `-RepositoryRoot` accepts a relative or absolute path:

```powershell
./tools/New-CippCaBlueprint.ps1
./tools/Test-CippCaBlueprint.ps1
```

The validator checks counts, JSON parsing, Report-only state, group and named-location mappings, the emergency-access exclusion on every user-scoped policy, dedicated exception ownership, service-account scoping, complete and non-overlapping package membership, Core country-restriction coverage, internal and guest session controls, CA003's exact authentication strength, privileged/high-value-user coverage, all supported admin platforms, CA300 protected-resource extensions, CA401's required remediation/authentication-strength relationship, directory-sync exclusion, service-provider exclusion on every all-user policy, Device Registration Service exclusion, authentication-transfer coverage, token-protection scope, preview-field absence, and retired approved-client-app controls.

Review the baseline quarterly and whenever Microsoft changes Conditional Access behavior, licensing, supported token-protection resources, or CIPP's template schema.
