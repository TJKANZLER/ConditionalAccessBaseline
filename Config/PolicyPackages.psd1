@{
    SchemaVersion = '5.2'
    Packages = @(
        @{
            Name = 'SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1'
            PromotionTrack = 'Standard'
            Purpose = 'Universal identity, registration, authentication-flow, internal/guest session, trusted-location, allowed-country, travel, and resource-account controls for every managed Entra ID P1 tenant.'
            ReadinessGate = 'Emergency access, MFA registration, TAP onboarding, legacy-auth/device-code/authentication-transfer inventory, trusted IP locations, allowed countries, the travel-countries location (holding only the home country when no trip is active) and travel process, resource-account inventory (Teams Rooms and similar devices on trusted egress only), 14-day trusted and 24-hour untrusted internal session impact, user service-account migration inventory, representative B2B collaboration, and every admin/registration/service-account egress are complete.'
            Policies = @(
                'MSP-CA001-Global-Block-LegacyAuthentication'
                'MSP-CA002-Global-Require-MFA'
                'MSP-CA003-Global-Protect-SecurityInfoRegistration'
                'MSP-CA004-Global-Protect-DeviceRegistration'
                'MSP-CA005-Global-Block-DeviceCodeFlow'
                'MSP-CA006-Global-Block-AuthenticationTransfer'
                'MSP-CA200-Guests-Require-MFA'
                'MSP-CA201-Guests-Session-Hardening'
                'MSP-CA202-Guests-Block-AdminPortals'
                'MSP-CA009-Registration-Block-Outside-TrustedLocations'
                'MSP-CA010-InternalUsers-TrustedLocation-Session-Hardening'
                'MSP-CA011-Global-Block-Outside-AllowedCountries'
                'MSP-CA013-Travellers-Block-Outside-AllowedAndTravelCountries'
                'MSP-CA012-InternalUsers-UntrustedLocation-Session-Hardening'
                'MSP-CA103-Admins-Block-Outside-TrustedLocations'
                'MSP-CA600-MFAExceptionAccounts-Block-Outside-TrustedLocations'
                'MSP-CA601-ResourceAccounts-Block-Outside-TrustedLocations'
            )
        }
        @{
            Name = 'SHOOTHILL-CA-02-Privileged-Endpoint-and-App-Protection'
            PromotionTrack = 'Standard'
            Purpose = 'Built-in and explicitly declared privileged/high-value-user, supported-platform, Intune MAM/compliance, unmanaged-browser, Windows token, and Intune enrollment re-authentication controls.'
            ReadinessGate = 'The privileged-user and high-value-user include groups are reviewed; both populations have phishing-resistant methods; admins have compliant devices on every supported platform; high-value users have compliant browser devices; every targeted Intune platform, protected resource, MAM flow, managed-mobile assignment, and supported client is verified; the Microsoft Intune Enrollment service principal exists and Autopilot, bulk-enrollment and provisioning-package flows are tested against the every-time MFA prompt.'
            Policies = @(
                'MSP-CA100-Admins-Require-PhishingResistantMFA'
                'MSP-CA101-Admins-Session-Hardening'
                'MSP-CA102-Admins-Require-CompliantDevice'
                'MSP-CA110-HighValueUsers-Require-PhishingResistantMFA'
                'MSP-CA111-HighValueUsers-Browser-Require-CompliantDevice'
                'MSP-CA007-Global-Block-UnknownOrUnsupportedPlatforms'
                'MSP-CA300-Mobile-Require-AppProtection'
                'MSP-CA301-UnmanagedBrowser-Restrict-Downloads'
                'MSP-CA302-Windows-Require-CompliantDevice'
                'MSP-CA303-macOS-Require-CompliantDevice'
                'MSP-CA304-Managed-iOS-Require-CompliantDevice'
                'MSP-CA305-Managed-Android-Require-CompliantDevice'
                'MSP-CA306-Linux-Require-CompliantDevice'
                'MSP-CA307-Windows-Require-TokenProtection'
                'MSP-CA014-Global-IntuneEnrollment-Require-MFA-EveryTime'
            )
        }
        @{
            Name = 'SHOOTHILL-CA-03-Identity-Protection-P2'
            PromotionTrack = 'Standard'
            Purpose = 'Automated sign-in and user-risk remediation using Entra ID Protection.'
            ReadinessGate = 'Every in-scope user has Entra ID P2 or Entra Suite, SSPR writeback works where required, and the risk help-desk process is tested.'
            Policies = @(
                'MSP-CA400-Risk-SignIn-MediumHigh-Require-MFA'
                'MSP-CA401-Risk-User-High-Require-Remediation'
            )
        }
        @{
            Name = 'SHOOTHILL-CA-04-Workload-Identity-Premium'
            PromotionTrack = 'Standard'
            Purpose = 'Risk and network controls for tenant-owned service principals.'
            ReadinessGate = 'Workload ID Premium is licensed and every service-principal execution location is inventoried.'
            Policies = @(
                'MSP-CA500-Workloads-HighRisk-Block'
                'MSP-CA501-Workloads-Block-Outside-TrustedLocations'
            )
        }
        @{
            Name = 'SHOOTHILL-CA-05-Defender-and-Purview-Advanced'
            PromotionTrack = 'Standard'
            Purpose = 'Defender for Cloud Apps session monitoring and Purview Adaptive Protection enforcement.'
            ReadinessGate = 'Defender App Control is integrated; Entra ID P2 and Purview Adaptive Protection are licensed; HR/legal governance and incident handling are approved and tested.'
            Policies = @(
                'MSP-CA309-M365-Browser-Monitor-With-DefenderAppControl'
                'MSP-CA402-InsiderRisk-Elevated-Block'
            )
        }
        @{
            Name = 'SHOOTHILL-CA-06-Restricted-Guest-Access'
            PromotionTrack = 'Standard'
            Purpose = 'Optional confinement of ordinary B2B guests to Office 365 collaboration, for tenants that share nothing with guests outside Office 365.'
            ReadinessGate = 'Report-only sign-in logs show no legitimate guest use of non-Office 365 resources (Power BI, line-of-business, Azure, third-party SSO); guest invitation redemption and MFA registration still succeed; approved exceptions are in MSP-CA-Allow-GuestAllApps with an owner and expiry.'
            Policies = @(
                'MSP-CA203-Guests-Block-NonOffice365-Apps'
            )
        }
    )
}
