# How to deploy

These steps use the menu and button names in CIPP 11.6. Every policy template is Report-only, so nothing is enforced in a tenant until a policy is switched on there.

> Section 3 deploys through **Baselines**, which replaced the classic Standards pages in CIPP 11.6. With Baselines switched on, CIPP hides the Standards pages. Section 3 was written on 25 December 2026 from CIPP's Baselines screens, documentation and source. It has not yet been run against a tenant. If a screen differs from what is described, follow the screen and correct this guide.

## 1. Set up CIPP (once)

1. **Register the repository.** Open **Tools → Catalog**, select **Add Source**, and enter `TJKANZLER/ConditionalAccessBaseline`.
2. **Import the templates.** Open **Tools → Template Library**, choose the repository under **Community Repository**, leave the branch as `main`, and select **Submit**. CIPP imports the 39 policy templates and the 23 group templates, and re-imports them every seven days.
3. **Tag the packages.** On the **CA Templates** page, select the policies of one package, choose **Add to package**, and enter the package name exactly as it appears below. Repeat for each package you use. [POLICY-MATRIX.md](POLICY-MATRIX.md) lists the policies in each package.
4. **Check the result.** **Tools → Template Package Manager** should show these member counts:

| Package name | Policies |
|---|---:|
| `SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1` | 17 |
| `SHOOTHILL-CA-02-Privileged-Endpoint-and-App-Protection` | 15 |
| `SHOOTHILL-CA-03-Identity-Protection-P2` | 2 |
| `SHOOTHILL-CA-04-Workload-Identity-Premium` | 2 |
| `SHOOTHILL-CA-05-Defender-and-Purview-Advanced` | 2 |
| `SHOOTHILL-CA-06-Restricted-Guest-Access` | 1 |

Things to know:

- Package tags are stored in CIPP, not in this repository. They are kept when the templates update.
- `Config/MigrationTable.json` and the files in `Config/NamedLocations` are read by CIPP during the import to resolve group and country-location references. They do not appear as templates.
- Templates imported by the Template Library cannot be edited in CIPP. Change the generator in this repository, or use **Clone Template** for a one-off variation.
- To import once without the weekly update, open the source in **Tools → Catalog**, tick the templates, and select **Import Selected**. Import the 23 group templates as well as the policies. Use one method or the other, not both.

CIPP adds and updates templates from this repository but never removes one that has been retired here, so an older CIPP can hold more than the 39 policies and 23 groups. Under **Conditional Access** templates, any `MSP-CA` policy that is not in [POLICY-MATRIX.md](POLICY-MATRIX.md) is a leftover: do not deploy it, and delete it from the template list. Four leftovers share a number with a current policy (CA103, CA304, CA305 and CA309), so compare the full name. Deleting a template changes no tenant, but check first that no baseline uses it.

Older imports can contain `MSP-CA-Exclude-LocationPolicies`. It is retired because one membership bypassed unrelated controls. Move approved memberships, with fresh review, into either `MSP-CA-Exclude-RegistrationLocation` or `MSP-CA-Exclude-AdminLocation`; never carry the old group forward automatically.

## 2. Check the tenant first

- Confirm Microsoft 365 Business Premium or equivalent licensing for every in-scope user.
- Create two cloud-only emergency-access accounts and monitor the emergency-access group.
- Confirm at least one independent Global Administrator session works.
- Verify CIPP/GDAP access and export the tenant's current Conditional Access policies. If one has the same name as a baseline policy, stop: deploying would overwrite it.
- Record whether Security Defaults is enabled. Leave it on while the policies are Report-only; it comes off in the same change that enforces Package 01.
- Validate Temporary Access Pass onboarding and administrator phishing-resistant methods.
- Inventory custom roles, administrative-unit-scoped roles, and privileged users outside Microsoft's 14 recommended built-in roles; approve membership for `MSP-CA-Include-PrivilegedUsers`.
- Inventory temporary user-based service accounts and every trusted egress while they are migrated to managed identities or service principals.
- If Microsoft Entra Connect is present, confirm its account holds the built-in Directory Synchronization Accounts role.
- Inventory Teams Rooms and other device-bound resource accounts and their egress; approve membership for `MSP-CA-Include-ResourceAccounts`.
- Confirm these Microsoft apps have a service principal in the tenant. Search for the application ID in **Entra ID → Enterprise applications** with the **Application type** filter set to **All applications**:
  - Microsoft Intune (`0000000a-0000-0000-c000-000000000000`) and Microsoft Intune Enrollment (`d4ebce55-015a-49b5-a083-c84d1797ae8c`), where Intune is used. Microsoft does not create Microsoft Intune Enrollment automatically in a new tenant.
  - Microsoft Invitation Acceptance Portal (`4660504c-45b3-4674-a709-71951a6b0763`), before Package 06.

  Create a missing one with `New-MgServicePrincipal -AppId <application ID>`. CIPP leaves an app out of a policy's exclusions when the tenant has no service principal for it, and only writes a warning to its logbook. Without the two Intune exclusions a compliant-device policy blocks enrolment; without the invitation portal CA203 blocks invitation redemption; and CA014, which targets Microsoft Intune Enrollment, does not deploy at all.
- If the tenant uses Teams shared channels with another organisation (B2B direct connect), turn on **Trust multifactor authentication from Microsoft Entra tenants** for that organisation under **External Identities → Cross-tenant access settings → Inbound access → Trust settings** before CA200 is enforced. Without that trust Microsoft blocks those users.
- Check that **Entra ID → Devices → Overview → Device Settings → Require Multifactor Authentication to register or join devices with Microsoft Entra** is **Yes**, and leave it there. It changes to **No** only when CA004 is enforced (see *Enforcing CA004*).
- Name a pilot group of test identities for CA003, CA004 and CA009. Report-only does not evaluate these three, so they are accepted through an enforced pilot (see *Report-only limits*).
- Tell macOS, iOS and Android users that Report-only compliant-device policies can prompt them for a device certificate (see *Report-only limits*).
- Create the two country named locations that Package 01 looks up by name (see *Country restriction*, steps 1 and 2). CA011 and CA013 cannot deploy without them.

## 3. Deploy a package in Report-only

Use a baseline, so the same set deploys the same way to the next tenant. In a baseline, deploying a policy counts as a fix: with automatic fixing off, a run only reports the policies as missing.

1. Open **Baselines**, select **Add Baseline** and name it after the package. Under **Assigned Tenants**, pick the one tenant. Turn on **Disable Scheduled Runs**.
2. Select **Add Standards** and add **Conditional Access Template Package**.
3. Under **Select a package of Conditional Access Templates**, choose the package. To deploy only some policies from a package, add **Conditional Access Template** once for each policy instead and pick it under **Select Conditional Access Template**.
4. Change **What state should we deploy these templates in?** from **Report only** to **Do not change state**. The templates are Report-only, so new policies are created Report-only, and a policy that has since been switched on in the tenant stays on. **Report only** switches every policy in the package back to Report-only each time the baseline fixes it.
5. Turn on **Create groups if they do not exist**. CIPP creates the `MSP-CA-*` groups from the imported group templates. They start empty.
6. Leave **Disable Security Defaults when deploying policy** off. Report-only policies enforce nothing, so the tenant still needs Security Defaults until Package 01 is enforced.
7. Leave **Only create missing named locations (never change existing ones)** off. Section 6 relies on CIPP keeping the two country locations in line with the template.
8. Turn on **Automatically fix this when the setting drifts** on the standard. Leave **Alert on new deviation** off for the first run, or each missing policy can raise an alert.
9. Select **Save Baseline** and then **Confirm**. Saving runs nothing.
10. On the baseline's row, choose **Run Baseline Now**, pick the tenant under **Select Tenant**, and select **Confirm**.
11. On the tenant's **CA Policies** page, confirm every expected policy exists and is Report-only, and that the tenant's own policies are unchanged. The **Alignment** tab in **Baselines** shows the result for each policy.
12. Run the baseline a second time and confirm nothing changes.

For the next tenant, add it under **Assigned Tenants** and run the baseline for that tenant only. **All Tenants in Template** in the run dialog applies the package again to every tenant on the baseline.

To deploy a few policies once without a baseline, select them on the **CA Templates** page and choose **Deploy Template**. In the drawer, pick the tenant, choose **Replace by display name**, set **Policy State** to report only, turn on **Create groups if they do not exist**, and leave **Overwrite Existing Policy** off. Do not choose **Remove all exclusions, apply to all users**; that removes the emergency-access exclusion.

With automatic fixing on, a run puts each policy back to its template, so a condition or exclusion edited directly in the tenant is undone. Keep tenant differences in the exception groups, not in the policy.

After the first run on a tenant, search CIPP's **Logbook** for `apps that are not in this tenant`. A hit names a policy that was deployed without one of its excluded or targeted apps. Create the missing service principal (see the list above) and run the baseline again.

If CIPP reports `Empty Payload. JSON content expected`, stop and do not retry. The standard has resolved a package label instead of real templates: pick the policies one at a time as in step 3, and check that CIPP's frontend and API are on the same version.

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

## 4. Enforce

Switch a policy on with **Enable Policy** on the tenant's **CA Policies** page. **Set policy to report only** puts it back.

- Check the baseline first. Its state must be **Do not change state**, or its next run switches the policy back.
- Turn Security Defaults off in the same change that enforces the first Package 01 policy. Microsoft does not allow an enabled Conditional Access policy while Security Defaults is on.
- Emergency-access accounts must be in `MSP-CA-Exclude-All-EmergencyAccess` and tested before anything is enforced.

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

## 5. Trusted locations

Eight policies use trusted locations through the `AllTrusted` selector. Seven are in the Core package:

| Policy | How it uses trusted locations |
|---|---|
| CA003 | Security-info registration needs MFA strength only outside trusted locations |
| CA009 | Blocks security-info registration outside trusted locations |
| CA010, CA012 | Internal sign-in frequency is 14 days at trusted locations (CA010) and 24 hours everywhere else (CA012) |
| CA103 | Blocks administrators outside trusted locations |
| CA600 | Blocks MFA-exempt user service accounts outside trusted locations |
| CA601 | Blocks resource accounts outside trusted locations |

CA501 in Package 04 blocks workload identities outside trusted locations with the same selector. CA011 and CA013 do not use `AllTrusted`; they use the operator-owned country locations (see *Country restriction*). None of these closes the network to ordinary remote users. Before enforcement:

- verify each named location is marked trusted;
- test every office, VPN/ZTNA exit, and recovery path;
- test from a deliberately untrusted network;
- confirm the emergency-access accounts remain excluded;
- identify mobile and travelling-user handling;
- inventory every existing Entra named location marked **Trusted**, including its owner, current public CIDRs, purpose, and last review date;
- create or update the tenant's named locations on CIPP's **Named Locations** page and mark only approved IP-based locations as trusted;
- keep a rollback administrator signed in while each location policy is promoted.

`AllTrusted` is portable, but it means every location the tenant marks trusted. A stale or overly broad trusted location therefore weakens all eight policies at once: it widens where CA009, CA103, CA501, CA600 and CA601 allow access, where CA003 stops asking for MFA on security-info registration, and where CA010's 14-day interval replaces CA012's 24 hours. Remove the trusted flag from obsolete entries before enforcement.

CA009 and CA103 have separate exception groups. CA600 has no ordinary location exception because it is the compensating control for accounts temporarily exempted from MFA; CA601 has none either. Do not place a normal account in multiple exception groups to manufacture a composite bypass.

## 6. Country restriction

CA011 and CA013 are part of `SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1` for every tenant. They are a coupled pair: `MSP-CA-Include-Travellers` is excluded from CA011 and restricted only by CA013. Enforce them in the same change; with CA011 enforced alone, travellers have no enforced country restriction. Leave both Report-only until:

1. Create a country-based named location with the exact display name `SHOOTHILL-CA-Allowed-Countries-Operator-Defined`.
2. Populate every country where the tenant permits ordinary-user sign-in.
   Also create a country-based named location with the exact display name `SHOOTHILL-CA-Travel-Countries-Operator-Defined` holding only the home country; CA013 needs it before Core can deploy.
3. Inventory cloud VPN, secure web gateway, proxy, mobile carrier, and disaster-recovery egress. Entra evaluates the public egress IP's country, not physical user presence.
4. Leave **Include unknown countries/regions** off on both locations. The templates carry that setting, and CIPP writes it back to the location whenever the baseline fixes the policy, so turning it on in the tenant does not last. A sign-in whose country Microsoft cannot determine is therefore outside the allowed set, and is blocked once CA011 is enforced. Handle a legitimate case through `MSP-CA-Exclude-CountryRestriction`.
5. Record ownership, review cadence, travel handling, emergency recovery, and the approval path for `MSP-CA-Exclude-CountryRestriction`.
6. Run the country-restriction test section in `TEST-PLAN.md` while CA011 and CA013 remain Report-only.
7. Promote only after permitted, denied, travelling-user, proxy/VPN, and exception cases all match the approved model.

CA011 carries a stable placeholder ID plus a CIPP `ALLOWED COUNTRIES` companion containing only the type, display name, lookup method, and unknown-region behavior. CIPP resolves it to the pre-existing tenant location. The repository deliberately omits `countriesAndRegions`, so it does not create or overwrite the tenant's approved country list. A baseline run does update the location's other two settings from the template: unknown countries/regions (not included) and the lookup method (client IP address). This is read from the CIPP 11.6 source (`New-CIPPCAPolicy.ps1`), not tested against a tenant.

## 7. Additional MAM-protected resources

CA300 includes Office 365 as its protected target resource by default. A third-party MAM-capable client accessing Office 365 is already covered. Add an extension only when protecting a separate resource or API:

1. Fork or branch the community repository used for that tenant cohort.
2. Add an `ApplicationId` and descriptive `DisplayName` to `AdditionalMamProtectedResources` in `Config/PolicyExtensions.psd1`.
3. Confirm the ID belongs to the target resource service principal in the tenant, not the mobile client app.
4. Confirm the client genuinely supports Intune App Protection and matching iOS/Android App Protection policies are assigned.
5. Run the generator and validator, then inspect the CA300 JSON diff; only `includeApplications` should change.
6. Import the updated CA300 template and repeat mobile acceptance tests in Report-only.

Do not add application IDs directly to generated JSON; regeneration would correctly remove that untracked edit.

## 8. Exceptions

All exception groups start empty. For every member record:

- owner and approver;
- business reason;
- policy being bypassed;
- start and expiry date;
- migration/remediation action;
- last review date.

Emergency access is not a general exception mechanism.

## 9. Roll back

1. Use the prevalidated emergency-access account.
2. Return only the newly enforced policy or package to Report-only with **Set policy to report only** on the tenant's **CA Policies** page.
3. Revoke affected user sessions only if necessary.
4. Confirm sign-in recovery.
5. Correct the prerequisite or scope before retrying.

Do not delete failed policies during an incident; retaining them in Report-only preserves evidence and makes the fix auditable.

Execute [TEST-PLAN.md](TEST-PLAN.md) for the package before and after promotion.
