# Conditional Access policy matrix

All 39 policies start Report-only in six standard rollout packages.

| Package | Policies | Production coverage |
|---:|---|---|
| 01 Core Identity and External Access | CA001–CA006, CA009–CA013, CA103, CA200–CA202, CA600–CA601 | Authentication, registration, authentication-flow, internal/guest session, trusted-location, country, travel, and resource-account controls |
| 02 Privileged, Endpoint and App Protection | CA007, CA014, CA100–CA102, CA110–CA111, CA300–CA307 | Administrator/high-value identity, platform, MAM, browser, compliance, token, and enrollment re-authentication controls |
| 03 Identity Protection P2 | CA400–CA401 | Sign-in risk MFA and high user-risk remediation |
| 04 Workload Identity Premium | CA500–CA501 | Service-principal risk and location controls |
| 05 Defender and Purview | CA309, CA402 | Defender App Control monitoring and insider-risk enforcement |
| 06 Restricted Guest Access (optional) | CA203 | Confines ordinary guests to Office 365 collaboration |

## Exact policies

| ID | Policy | Primary prerequisite |
|---|---|---|
| CA001 | Block legacy authentication | Legacy-client remediation |
| CA002 | Require MFA for internal users | MFA registration; user service and resource accounts excluded |
| CA003 | Require MFA for security-info registration outside trusted locations | Temporary Access Pass for off-site registration |
| CA004 | Require MFA for device registration | Enrollment testing |
| CA005 | Block device-code flow | CLI and Teams-device inventory |
| CA006 | Block authentication transfer | Outlook/mobile transfer workflow inventory |
| CA007 | Block unknown or unsupported platforms | Supported-platform decision |
| CA009 | Block security-info registration outside trusted locations | Trusted registration paths |
| CA010 | Harden internal-user sessions at trusted locations | IP-based trusted named locations; 14-day sign-in frequency; user service and resource accounts excluded |
| CA011 | Block internal users outside allowed countries | Operator-owned named location; travellers move to CA013; user service and resource accounts excluded |
| CA012 | Harden internal-user sessions outside trusted locations | 24-hour sign-in frequency; user service and resource accounts excluded |
| CA013 | Block travellers outside allowed plus travel countries | Operator-owned travel-countries location and `MSP-CA-Include-Travellers` trip process |
| CA014 | Require MFA every time for Intune enrollment | Microsoft Intune Enrollment service principal; Autopilot/bulk-enrollment testing |
| CA100 | Require phishing-resistant MFA for admins | Resistant methods for 14 recommended roles plus declared privileged users |
| CA101 | Harden admin sessions | Separate admin identities |
| CA102 | Require compliant admin devices | Windows, macOS, iOS, Android, and Linux |
| CA103 | Block admin access outside trusted locations | Admin VPN/ZTNA egress |
| CA110 | Require phishing-resistant MFA for high-value users | Governed high-value group and resistant methods |
| CA111 | Require compliant devices for high-value browser access | Intune compliance and supported browsers |
| CA200 | Require guest MFA | Cross-tenant authentication testing |
| CA201 | Harden guest sessions | Guest communications |
| CA202 | Block ordinary guests from admin portals | Guest-admin allow group |
| CA203 | Block ordinary guests outside Office 365 (optional) | No legitimate guest use of non-Office 365 resources; `MSP-CA-Allow-GuestAllApps` |
| CA300 | Require mobile App Protection | Office 365 plus audited protected resource/API IDs; resource accounts excluded |
| CA301 | Restrict unmanaged-browser downloads | Exchange/SharePoint restrictions |
| CA302 | Require compliant Windows native clients | Windows compliance |
| CA303 | Require compliant macOS native clients | macOS compliance |
| CA304 | Require compliance for managed iOS users | Managed-mobile include group |
| CA305 | Require compliance for managed Android users | Managed-mobile include group |
| CA306 | Require compliant Linux devices | Supported Intune Linux fleet |
| CA307 | Require Windows token protection | Supported registered native clients; optional Windows App resources declared in extensions; resource accounts excluded |
| CA309 | Monitor M365 browsers through Defender App Control | Defender for Cloud Apps |
| CA400 | Require MFA every time for medium/high sign-in risk | Entra ID P2 |
| CA401 | Require remediation for high user risk | Entra ID P2, SSPR/password writeback |
| CA402 | Block elevated insider risk | Purview Adaptive Protection; user service and resource accounts excluded |
| CA500 | Block high-risk workload identities | Workload ID Premium |
| CA501 | Block workloads outside trusted locations | Workload ID Premium and known egress |
| CA600 | Block MFA-exempt user accounts outside trusted locations | Complete service-account inventory |
| CA601 | Block resource accounts outside trusted locations | Teams Rooms/device-account inventory on trusted egress |

## Numbering

The first digit is the area: 0 everyone, 1 administrators and high-value users, 2 guests, 3 devices and apps, 4 risk, 5 workload identities, 6 service and resource accounts. Gaps are deliberate. CA008 (block everything outside trusted locations) and CA308 (Apple token protection, preview) were retired. Policies are not renumbered to close a gap, because a tenant's deployed policies are matched by name.

## Deliberate exclusions

Strict-location CAE, Apple token protection, browser token protection outside Microsoft's supported preview scenarios, and Agent ID controls remain excluded while preview. The hybrid-join and mobile alternatives were replaced by one declared production model. Sensitive-action authentication context was removed because it is inert until tenant-specific PIM/application wiring exists.

Tenant-specific resource IDs, country lists, IP ranges, Terms of Use documents, and permanent exceptions are not fabricated. Additional MAM-protected target resources and documented Windows App token-protection resources enter through `Config/PolicyExtensions.psd1`; mobile client-app IDs do not. CA011 resolves the separately maintained `SHOOTHILL-CA-Allowed-Countries-Operator-Defined` tenant location by display name. The underlying values remain tenant configuration with explicit ownership.
