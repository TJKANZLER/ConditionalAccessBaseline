# Shoothill CIPP Conditional Access Baseline

Microsoft Entra Conditional Access policies for CIPP: 39 policies and the 23 groups they use. CIPP imports them straight from this repository. Every policy is Report-only, so importing and deploying them enforces nothing until a policy is switched on in a tenant.

## Packages

The policies are deployed in six packages. [POLICY-MATRIX.md](POLICY-MATRIX.md) lists the policies in each.

| CIPP package name | Policies | Use it for |
|---|---:|---|
| `SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1` | 17 | Every managed tenant with Entra ID P1 |
| `SHOOTHILL-CA-02-Privileged-Endpoint-and-App-Protection` | 15 | Tenants with Intune compliance and app protection policies |
| `SHOOTHILL-CA-03-Identity-Protection-P2` | 2 | Tenants with Entra ID P2 |
| `SHOOTHILL-CA-04-Workload-Identity-Premium` | 2 | Tenants with Workload ID Premium |
| `SHOOTHILL-CA-05-Defender-and-Purview-Advanced` | 2 | Tenants with Defender for Cloud Apps and Purview |
| `SHOOTHILL-CA-06-Restricted-Guest-Access` | 1 | Optional: tenants whose guests only use Office 365 |

## Deploy

This is the short version. [DEPLOYMENT.md](DEPLOYMENT.md) has every step.

1. **Get the templates into CIPP.** Open **Tools → Template Library**, choose `TJKANZLER/ConditionalAccessBaseline` under **Community Repository**, and select **Submit**. CIPP imports the 39 policy templates and 23 group templates and re-imports them every seven days.
2. **Tag the packages.** On the **CA Templates** page, select the policies of one package, choose **Add to package**, and enter the package name exactly as above. This is done once: the tags are kept when the templates update.
3. **Prepare the tenant.** It needs two emergency-access accounts and the two country named locations that Package 01 looks up by name.
4. **Deploy in Report-only.** In **Baselines**, add a baseline for the tenant with **Disable Scheduled Runs** on. Add **Conditional Access Template Package**, choose the package, set the state to **Do not change state**, and turn on **Create groups if they do not exist** and **Automatically fix this when the setting drifts**. Save it, then choose **Run Baseline Now** and pick the tenant.
5. **Enforce later.** Review the report-only sign-in results, run [TEST-PLAN.md](TEST-PLAN.md), then switch policies on one package at a time with **Enable Policy** on the tenant's **CA Policies** page.

Two rules:

- Never leave the state on **Report only** in a baseline for a tenant that has policies switched on. Every run would switch them back to Report-only. Choose **Do not change state**.
- Do not edit a deployed policy in the tenant. The next run puts it back the way the template describes it. Tenant differences belong in the `MSP-CA-*` exception groups.

## What is in the repository

| Path | Purpose |
|---|---|
| `Config/ConditionalAccess/` | The 39 policy templates CIPP imports. Generated, so never edit them by hand. |
| `Config/Groups/` | The 23 group templates CIPP imports. Generated. |
| `Config/NamedLocations/`, `Config/MigrationTable.json` | Read by CIPP during import to resolve the group and country-location references. Not templates. |
| `Config/PolicyPackages.psd1` | Which policy belongs to which package, and what each package needs before it is enforced. |
| `Config/PolicyExtensions.psd1` | Optional extra protected resources for CA300 and CA307. |
| `tools/New-CippCaBlueprint.ps1` | Generates everything under `Config/ConditionalAccess`, `Config/Groups` and `Config/NamedLocations`, and the migration table. |
| `tools/Test-CippCaBlueprint.ps1` | Checks the generated files. Also run by GitHub Actions on every push. |
| [DEPLOYMENT.md](DEPLOYMENT.md) | How to deploy and enforce. |
| [POLICY-MATRIX.md](POLICY-MATRIX.md) | Every policy: package, scope, control and licence. |
| [POLICY-GUIDE.md](POLICY-GUIDE.md) | What each package does to users, the design decisions, and references. |
| [TEST-PLAN.md](TEST-PLAN.md) | The tests to pass before a package is enforced. |
| [TROUBLESHOOTING.md](TROUBLESHOOTING.md) | Common deployment and sign-in failures. |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each release. |

No tenant names, tenant IDs, user names, IP addresses, country lists or other customer data belong in this repository. Those are set in each tenant.

## Change a policy

PowerShell 7 is required.

1. Edit `tools/New-CippCaBlueprint.ps1`. Keep every policy in `enabledForReportingButNotEnforced` state.
2. Add or update the matching check in `tools/Test-CippCaBlueprint.ps1`.
3. Regenerate and check:

   ```powershell
   ./tools/New-CippCaBlueprint.ps1
   ./tools/Test-CippCaBlueprint.ps1
   ```

4. Read the generated JSON diff. Only the intended policies should change.
5. Update `POLICY-MATRIX.md`, `POLICY-GUIDE.md`, `TEST-PLAN.md` and `CHANGELOG.md` where behaviour changes.

The checker prints every error it finds and exits non-zero. A pass does not replace report-only sign-in evidence or the test plan. Review the baseline quarterly and whenever Microsoft changes Conditional Access behaviour or licensing, or CIPP changes its template format.
