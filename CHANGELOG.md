# Changelog

## 3.11.4 — 2026-12-26

Documentation only. No policy, group or package changed, so CIPP has nothing to re-import.

- `POLICY-MATRIX.md` explains the numbering and why CA008 and CA308 are missing.
- `DEPLOYMENT.md` says that CIPP keeps retired templates after they leave this repository, how to recognise them, and that four share a number with a current policy.

## 3.11.3 — 2026-12-25

Documentation only: the deployment steps now use CIPP **Baselines**. No policy, group or package changed, so CIPP has nothing to re-import.

- CIPP 11.6 hides the classic Standards pages once Baselines is switched on, so the Standards template the guide told you to build could no longer be reached. Section 3 of `DEPLOYMENT.md` now builds a baseline with **Conditional Access Template Package** and runs it with **Run Baseline Now**.
- In a baseline, deploying a policy counts as a fix. The steps turn on **Automatically fix this when the setting drifts**; without it a run only reports the policies as missing.
- The state field defaults to **Report only** in a baseline. The steps change it to **Do not change state**, for the same reason as before.
- Written from CIPP's Baselines screens, documentation and source. Not yet run against a tenant.

## 3.11.2 — 2026-12-24

Documentation only: four gaps from the review that were still open. No policy, group or package changed.

- CIPP leaves an app out of a policy's exclusions when the tenant has no service principal for it, and only logs a warning. The pre-checks now list the three apps that matter (Microsoft Intune, Microsoft Intune Enrollment, Microsoft Invitation Acceptance Portal), what breaks without each, and the logbook text to search for after the first run. The test plan checks the exclusions in the tenant.
- The guest policies cover B2B direct connect users. Documented that Microsoft blocks them unless inbound MFA trust is set, and that CA201's session controls are not supported for them.
- CA500 and CA501 have no exception group and a Standards run clears a service principal excluded in the tenant. Documented the route for a tenant that needs an exemption.
- A Standards run sets unknown countries/regions to not included on the two country locations every time. The country-restriction steps now say so instead of asking for a per-tenant decision that would not last.

## 3.11.1 — 2026-12-24

- Tidied the documentation around deployment. The README is now a short overview with the deployment steps, and `DEPLOYMENT.md` uses the menu and button names in CIPP 11.6.
- The deployment steps now use **Do not change state** in the Standards template. **Set to report only** switches enforced policies back to Report-only on every run.
- Moved the design decisions and references into `POLICY-GUIDE.md`. Removed `BENCHMARK.md`, `CONTRIBUTING.md`, `SECURITY.md` and `SOURCE-MAPPING.md`.
- The validator now checks that no guest policy includes service-provider identities, not only CA200 and CA203.
- Added CA111 to the compliant-device rows in `TROUBLESHOOTING.md`.

## 3.11.0 — 2026-12-24

- CA300 (app protection) and CA307 (token protection) now exclude `MSP-CA-Include-ResourceAccounts`. Microsoft lists both controls as not supported for Teams Rooms and Teams Android devices. CA002 and the other policies that exclude temporary MFA exceptions already excluded the group; CA601 still blocks these accounts outside trusted locations.
- Relaxed the validator's resource-account parity rule: the group must be excluded wherever the temporary MFA exception is, plus on CA300 and CA307, and nowhere else.

## 3.10.0 — 2026-12-24

- Excluded CIPP/GDAP `serviceProvider` identities from the 18 internal all-user policies that still applied to them: CA002–CA004, CA009–CA012, CA014, CA300–CA303, CA306, CA307, CA309 and CA400–CA402. The README already said service providers were excluded from human scopes, but only CA001, CA005–CA007 and CA100–CA103 did so. With this change no all-user, administrator or guest policy in the suite applies to service-provider identities.
- Added a validator check that every policy targeting all users excludes `serviceProvider` for all external tenants.

## 3.9.3 — 2026-12-24

No policy changes: the generated templates are identical to 3.9.2.

- The validator now prints every error instead of only the first, and checks that every user-scoped policy excludes `MSP-CA-Exclude-All-EmergencyAccess` (only the workload-identity policies CA500 and CA501 have no user scope), that CA201 keeps its 7-day sign-in frequency, and that CA003 uses exactly the built-in Multifactor authentication strength.
- Both scripts declare `#Requires -Version 7.0` and resolve `-RepositoryRoot` to an absolute path. A relative root made the validator report `MigrationTable.json` as non-template JSON, and made the generator fail when PowerShell's location was not the process working directory.
- CI now fails when regeneration leaves untracked files, not only modified ones.
- Corrected the documentation: PowerShell 7 is required, not recommended; the benchmark's package and group counts (six and 23); the missing Package 06 row in the deployment promotion table; the full list of `AllTrusted` policies (CA003, CA009, CA010, CA012, CA103, CA501, CA600, CA601) in the README, deployment runbook and troubleshooting guide; the CA100 test row, moved to Package 02; the source-mapping Registration row; and CA011 and CA013, now described as a coupled pair promoted together instead of CA011 being individually gated.
- Documented that Report-only does not evaluate the user-action policies CA003, CA004 and CA009. The test plan replaces their report-only rows with an enforced pilot for a pilot group.
- Documented three more Microsoft behaviours: Report-only compliant-device policies can prompt macOS, iOS and Android users for a device certificate; the tenant setting that requires MFA to register or join devices must change to No when CA004 is enforced, together with the Standards `intuneRequireMFA` control; and CA003 and CA009 also apply to Windows Hello for Business and macOS Platform SSO registration.
- Documented that Microsoft lists app protection, token protection and sign-in frequency as not supported for Teams Rooms and Teams Android devices, with the baseline policies that use each control.

## 3.9.2 — 2026-12-03

- CA003 now exempts trusted locations (`excludeLocations: AllTrusted`). New and returning staff can register their first MFA method on site without a TAP, which matches what most inherited tenants already had and removes the registration friction seen in a customer tenant. Off-site registration still needs MFA strength or a TAP, and CA009 still blocks it where enforced.
- Added validator checks for CA003's trusted-location exemption and MFA-strength grant.

## 3.9.1 — 2026-11-27

- Lengthened CA201's guest sign-in frequency from 12 hours to 7 days. The 12-hour interval re-prompted guests who live in a customer's Teams for MFA several times a day (seen in a customer tenant as repeated 50079/70043 failures) and was being worked around with per-user exclusions. Non-persistent browser sessions are unchanged.

## 3.9.0 — 2026-11-23

- Added CA013 and `MSP-CA-Include-Travellers`: travellers leave CA011 but stay limited to the allowed countries plus a tenant-owned `SHOOTHILL-CA-Travel-Countries-Operator-Defined` location, instead of losing country restriction entirely. `MSP-CA-Exclude-CountryRestriction` stays as the full bypass for both.
- Added CA601 and `MSP-CA-Include-ResourceAccounts` for Teams Rooms and other device-bound accounts. They are excluded wherever temporary MFA exceptions are (CA002, CA010–CA012, CA014, CA400–CA402) and blocked outside trusted locations, so they no longer have to borrow the temporary MFA-exception group.
- Added CA014 to Package 02: MFA every time for Microsoft Intune Enrollment, excluding registration and enrollment accounts.
- Added optional Package 06 with CA203 and `MSP-CA-Allow-GuestAllApps`, confining ordinary guests to Office 365 plus invitation redemption.
- Added the travel-country CIPP companion file; its name contains `ALLOWED COUNTRIES` because CIPP's importer only reads named-location files with that text.
- Replaced the stale Package 06 country-restriction section in the policy guide (removed in 3.7.0) with the travel and resource-account guidance.
- Expanded the suite to 39 Report-only policies, 23 supporting groups and six packages, with validator checks for traveller scope, resource-account parity, CA014's every-time control and CA203's guest scope.

## 3.8.0 — 2026-08-27

- Corrected CA012's 24-hour sign-in frequency to the Graph-valid equivalent of one day.
- Added CIPP companion metadata that resolves CA011 to a pre-created country named location without defining or overwriting the tenant's approved countries.
- Added regression checks for both live-deployment failures found during the first live Standards run.

## 3.7.0 — 2026-08-27

- Moved CA011 country restriction into the standard Core P1 package so every tenant receives it in Report-only by default.
- Removed the separate optional country-restriction package while retaining tenant-owned country lists, travel exceptions, and enforcement readiness gates.
- Corrected the deployment runbook group-template count from 19 to 20.

## 3.6.0 — 2026-08-27

- Corrected CA401 to combine `riskRemediation` with the built-in MFA authentication strength using `AND`, and added regression checks for the current Microsoft Graph requirements.
- Added CA110 and CA111 plus `MSP-CA-Include-HighValueUsers`, giving finance and other high-impact users phishing-resistant MFA across all resources and compliant-device enforcement for browser access.
- Extended CA307 configuration to accept only the documented Azure Virtual Desktop, Windows 365, and Windows Cloud Login resource IDs when Windows App is deployed.
- Made regeneration prune retired `MSP-CA*.json` policy and group artifacts from the dedicated generated directories.
- Expanded the suite to 35 Report-only policies and 20 supporting groups, with updated package readiness and acceptance tests.

## 3.5.0 — 2026-08-27

- Split ordinary internal-user session enforcement into mutually exclusive location scopes: CA010 now applies a 14-day sign-in frequency at trusted locations, while new CA012 retains 24 hours outside trusted locations.
- Kept persistent browser sessions disabled in both policies and retained the emergency-access and temporary MFA-exception exclusions.
- Expanded the suite to 33 Report-only policies and added validation that the trusted and untrusted scopes cannot overlap.

## 3.4.0 — 2026-07-29

- Extended CA102 compliant-device enforcement from Windows/macOS to Windows, macOS, iOS, Android, and Linux.
- Added `MSP-CA-Include-PrivilegedUsers` so custom-role, administrative-unit-scoped, and other explicitly declared privileged identities receive CA100–CA103 alongside Microsoft's 14 recommended built-in roles.
- Replaced the shared `MSP-CA-Exclude-LocationPolicies` group with dedicated CA009 registration and CA103 administrator location exceptions; CA600 now has no ordinary bypass, preserving its compensating control for MFA-exempt user accounts.
- Excluded temporary user-based service accounts from CA010 session hardening, CA011 country restriction, and CA402 insider-risk enforcement while retaining CA600 trusted-egress enforcement.
- Replaced the ambiguous CA300 client-app extension with `AdditionalMamProtectedResources`, requiring a display name and target resource/API service-principal application ID. The default CA300 output remains unchanged.
- Expanded the suite to 19 supporting groups while retaining 32 Report-only policies, five standard packages, and one explicit-adoption package.
- Added validation for dedicated location exceptions, non-bypassable CA600 scope, declared privileged users, every supported admin platform, service-account exclusions, CA300 resource metadata, and exact new schema versions.
- Documented public-egress IP behavior for country restrictions, including cloud VPN, proxy, secure web gateway, and mobile-carrier paths.

## 3.3.0 — 2026-07-28

- Added CA010 to apply a 24-hour sign-in frequency and nonpersistent browser sessions to ordinary internal users; documented the value as a tenant-tunable starting point.
- Added CA011 and `SHOOTHILL-CA-06-Optional-Country-Restriction` as an explicit-adoption path outside the standard five-package rollout.
- Gave CA011 its own travel/exception group and the resolvable `SHOOTHILL-CA-Allowed-Countries-Operator-Defined` placeholder instead of reusing `AllTrusted`.
- Added `Config/PolicyExtensions.psd1` so audited third-party Intune-MAM-enlightened application IDs can extend CA300 while its default Office 365 output remains unchanged.
- Expanded the generated suite to 32 Report-only policies, 17 supporting groups, five standard packages, and one optional package.
- Extended validation for internal session settings, tenant-owned location references, optional-package isolation, CA300 application extensions, complete package membership, and non-overlap.

## 3.2.0 — 2026-07-28

- Merged the three trusted-location guardrails into the Core P1 activation package and reduced the suite from six packages to five without removing location protection.
- Added CA006 to block authentication transfer, now part of Microsoft's advanced-protection rollout guidance, with a dedicated empty-by-default exception group.
- Expanded the generated suite to 30 Report-only policies and 16 supporting groups.
- Added validator coverage for the authentication-transfer policy, its block control, and its dedicated exception mapping.
- Added a peer-baseline comparison and continuous validation workflow.
- Added a package-by-package acceptance test matrix and explicit `AllTrusted` named-location inventory controls.

## 3.1.0 — 2026-07-28

- Consolidated nine narrowly split packages into six operational packages aligned to real deployment and licence boundaries.
- Merged identity foundation with external collaboration, and privileged access with endpoint/app protection.
- Removed the one-policy closed-network perimeter package and CA008; retained safer location guardrails for administrators, registration, and MFA-exempt service accounts.
- Updated package validation and all operator documentation for the 29-policy, six-package suite.

## 3.0.0 — 2026-07-28

- Rebuilt the library as a deterministic, licence-aware production suite: 30 Report-only policies and 15 supporting groups.
- Added nine descriptive, non-overlapping capability packages with machine-validated membership and readiness gates.
- Retained trusted-location enforcement as a separately controlled package rather than an optional/lab template.
- Removed preview controls, P2/Purview/Defender for Cloud Apps/Workload ID Premium policies, inert scaffolding, and mutually exclusive device alternatives.
- Excluded the stable Directory Synchronization Accounts role from all-user scopes.
- Excluded Microsoft Entra Device Registration Service from CA005 so device-code blocking does not break device registration.
- Added Microsoft Teams Services to the supported Windows token-protection resource scope.
- Aligned CA100, CA101, and CA102 to Microsoft's current 14-role administrator protection set instead of carrying unrelated framework-specific roles.
- Restored generally available production coverage for unsupported platforms, managed mobile and Linux compliance, Entra ID Protection risk remediation, workload identities, Defender App Control, and Purview insider risk.
- Added trusted-location guardrails for administrator access, security-info registration, and MFA-exempt user service accounts.
- Changed guest MFA to the interoperable MFA grant instead of authentication strength so email OTP, SAML/WS-Fed, and Google-federated guests remain supported.
- Removed preview-only condition fields from generated production payloads.
- Expanded validation to enforce Report-only state, complete package coverage, role/app exclusions, supported token resources, and absence of preview schema.
- Rewrote deployment, operator, troubleshooting, and source-mapping documentation around repeatable CIPP package rollout.

## 2.1.0 — 2026-07-20

- Gave CA007 (unknown-platform block) and CA301 (unmanaged-browser download restriction) their own dedicated exception groups (`MSP-CA-Exclude-UnknownPlatforms`, `MSP-CA-Exclude-UnmanagedBrowser`) instead of reusing `MSP-CA-Exclude-DeviceCompliance`, so a device-compliance exception can no longer silently bypass an unrelated control.
- Added `MSP-CA-Exclude-MFA-Temporary` to CA400 and CA401's exclusions so legacy service accounts exempted from baseline MFA (CA002) aren't still challenged for MFA by the risk-based policies.
- Simplified CA401's grant control to `riskRemediation` alone, removing a stacked `authenticationStrength` requirement that duplicated what risk remediation already enforces and was unverified against the current Graph schema.
- Added MSP-CA310, a Disabled alternative to CA302 that accepts `compliantDevice` OR `domainJoinedDevice`, covering hybrid-Azure-AD-joined Windows environments that aren't fully on Intune compliance.
- Expanded supporting groups from 14 to 16 and Conditional Access policies from 36 to 37 (19 Report-only, 18 Disabled).
- Extended `Test-CippCaBlueprint.ps1` to assert the new group scoping and the MFA-Temporary/risk-policy relationship so these regressions can't reappear silently.

## 2.0.0 — 2026-07-20

- Expanded the library from 17 to 36 Conditional Access policies.
- Added trusted-location, unknown-platform, administrator device, strict CAE, and sensitive-action modules.
- Added Windows and Apple token-protection templates and Defender for Cloud Apps session control.
- Added optional mobile and Linux compliance policies.
- Added insider-risk and Workload ID policies.
- Added five Disabled Agent 365 Preview policies.
- Expanded supporting groups from 9 to 14.
- Split safe initial posture into 19 Report-only and 17 Disabled policies.

## 1.0.0 — 2026-07-20

- Created a 17-policy, non-overlapping Conditional Access blueprint.
- Added Entra ID P1, Intune, and Entra ID P2 tiers.
- Added CIPP-compatible group templates and migration mappings.
- Used phishing-resistant MFA for privileged roles.
- Used risk remediation for high user risk.
- Replaced approved-client-app requirements with App Protection.
- Defaulted every policy to Report-only.
- Excluded CIPP/GDAP service-provider identities from the guest persona.
- Added a phased CIPP deployment and rollback runbook.
- Added validation for CIPP template identification and repository-safe JSON layout.
