#Requires -Version 7.0
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot),
    [bool]$PruneStaleGeneratedFiles = $true
)

$ErrorActionPreference = 'Stop'

# Resolve to an absolute path: the .NET file APIs used below resolve relative paths against the
# process working directory, which is not always PowerShell's current location.
$RepositoryRoot = (Resolve-Path -LiteralPath $RepositoryRoot).ProviderPath

$configRoot = Join-Path $RepositoryRoot 'Config'
$policyRoot = Join-Path $configRoot 'ConditionalAccess'
$groupRoot = Join-Path $configRoot 'Groups'
$namedLocationRoot = Join-Path $configRoot 'NamedLocations'
$extensionPath = Join-Path $configRoot 'PolicyExtensions.psd1'
foreach ($path in @($configRoot, $policyRoot, $groupRoot, $namedLocationRoot)) {
    New-Item -ItemType Directory -Path $path -Force | Out-Null
}

if (-not (Test-Path -LiteralPath $extensionPath)) {
    throw "Policy extension configuration is missing: $extensionPath"
}
$extensions = Import-PowerShellDataFile -LiteralPath $extensionPath
if ($extensions.SchemaVersion -ne '3.0') {
    throw "Unsupported PolicyExtensions.psd1 SchemaVersion: $($extensions.SchemaVersion)"
}
if (-not $extensions.ContainsKey('AdditionalMamProtectedResources')) {
    throw 'PolicyExtensions.psd1 must declare AdditionalMamProtectedResources.'
}
if (-not $extensions.ContainsKey('AdditionalWindowsTokenProtectionResources')) {
    throw 'PolicyExtensions.psd1 must declare AdditionalWindowsTokenProtectionResources.'
}
if ($extensions.ContainsKey('AdditionalMamApplicationIds')) {
    throw 'Retired AdditionalMamApplicationIds setting found; use AdditionalMamProtectedResources.'
}
$additionalMamProtectedResources = @($extensions.AdditionalMamProtectedResources)
$additionalMamProtectedResourceIds = foreach ($resource in $additionalMamProtectedResources) {
    if (-not $resource.ApplicationId -or -not $resource.DisplayName) {
        throw 'Every AdditionalMamProtectedResources entry requires ApplicationId and DisplayName.'
    }
    $parsedApplicationId = [guid]::Empty
    if (-not [guid]::TryParse([string]$resource.ApplicationId, [ref]$parsedApplicationId)) {
        throw "AdditionalMamProtectedResources contains a non-GUID ApplicationId: $($resource.ApplicationId)"
    }
    [string]$resource.ApplicationId
}
if (@($additionalMamProtectedResourceIds | Select-Object -Unique).Count -ne @($additionalMamProtectedResourceIds).Count) {
    throw 'AdditionalMamProtectedResources contains a duplicate ApplicationId.'
}
$mamProtectedResourceIds = @('Office365') + @($additionalMamProtectedResourceIds)

$supportedOptionalTokenProtectionResources = [ordered]@{
    '9cdead84-a844-4324-93f2-b2e6bb768d07' = 'Azure Virtual Desktop'
    '0af06dc6-e4b5-4f28-818e-e78e62d137a5' = 'Windows 365'
    '270efc09-cd0d-444b-a71f-39af4910ec45' = 'Windows Cloud Login'
}
$additionalWindowsTokenProtectionResources = @($extensions.AdditionalWindowsTokenProtectionResources)
$additionalWindowsTokenProtectionResourceIds = foreach ($resource in $additionalWindowsTokenProtectionResources) {
    if (-not $resource.ApplicationId -or -not $resource.DisplayName) {
        throw 'Every AdditionalWindowsTokenProtectionResources entry requires ApplicationId and DisplayName.'
    }
    $applicationId = [string]$resource.ApplicationId
    if (-not $supportedOptionalTokenProtectionResources.Contains($applicationId)) {
        throw "Unsupported optional Windows token-protection resource: $applicationId"
    }
    if ([string]$resource.DisplayName -ne $supportedOptionalTokenProtectionResources[$applicationId]) {
        throw "Windows token-protection resource $applicationId must use display name '$($supportedOptionalTokenProtectionResources[$applicationId])'."
    }
    $applicationId
}
if (@($additionalWindowsTokenProtectionResourceIds | Select-Object -Unique).Count -ne @($additionalWindowsTokenProtectionResourceIds).Count) {
    throw 'AdditionalWindowsTokenProtectionResources contains a duplicate ApplicationId.'
}

function Write-JsonFile {
    param(
        [Parameter(Mandatory)]$InputObject,
        [Parameter(Mandatory)][string]$Path,
        [int]$Depth = 30
    )

    $json = $InputObject | ConvertTo-Json -Depth $Depth
    $json = ($json -replace "`r`n", "`n") + "`n"
    [System.IO.File]::WriteAllText($Path, $json, [System.Text.UTF8Encoding]::new($false))
}

$ids = [ordered]@{
    ExcludeAll              = '10000000-0000-4000-8000-000000000001'
    ExcludeMfa              = '10000000-0000-4000-8000-000000000002'
    ExcludeDeviceCode       = '10000000-0000-4000-8000-000000000003'
    ExcludeAuthTransfer     = '10000000-0000-4000-8000-000000000004'
    ExcludeRegistration     = '10000000-0000-4000-8000-000000000005'
    ExcludeCompliance       = '10000000-0000-4000-8000-000000000006'
    ExcludeAppProtection    = '10000000-0000-4000-8000-000000000007'
    AllowGuestAdminPortals  = '10000000-0000-4000-8000-000000000008'
    ExcludeRisk             = '10000000-0000-4000-8000-000000000009'
    ExcludeAdminLocation    = '10000000-0000-4000-8000-000000000010'
    ExcludeTokenProtection  = '10000000-0000-4000-8000-000000000011'
    ExcludeCloudAppSecurity = '10000000-0000-4000-8000-000000000013'
    ExcludeInsiderRisk      = '10000000-0000-4000-8000-000000000014'
    ExcludeUnknownPlatforms = '10000000-0000-4000-8000-000000000015'
    ExcludeUnmanagedBrowser = '10000000-0000-4000-8000-000000000016'
    IncludeManagedMobile    = '10000000-0000-4000-8000-000000000017'
    ExcludeCountryRestriction = '10000000-0000-4000-8000-000000000018'
    ExcludeRegistrationLocation = '10000000-0000-4000-8000-000000000019'
    IncludePrivilegedUsers  = '10000000-0000-4000-8000-000000000020'
    IncludeHighValueUsers   = '10000000-0000-4000-8000-000000000021'
    IncludeTravellers       = '10000000-0000-4000-8000-000000000022'
    IncludeResourceAccounts = '10000000-0000-4000-8000-000000000023'
    AllowGuestAllApps       = '10000000-0000-4000-8000-000000000024'
}

$groupNames = [ordered]@{
    ExcludeAll             = 'MSP-CA-Exclude-All-EmergencyAccess'
    ExcludeMfa             = 'MSP-CA-Exclude-MFA-Temporary'
    ExcludeDeviceCode      = 'MSP-CA-Exclude-DeviceCodeFlow'
    ExcludeAuthTransfer    = 'MSP-CA-Exclude-AuthenticationTransfer'
    ExcludeRegistration    = 'MSP-CA-Exclude-Registration'
    ExcludeCompliance      = 'MSP-CA-Exclude-DeviceCompliance'
    ExcludeAppProtection   = 'MSP-CA-Exclude-AppProtection'
    AllowGuestAdminPortals = 'MSP-CA-Allow-GuestAdminPortals'
    ExcludeRisk            = 'MSP-CA-Exclude-RiskPolicies'
    ExcludeAdminLocation   = 'MSP-CA-Exclude-AdminLocation'
    ExcludeTokenProtection = 'MSP-CA-Exclude-TokenProtection'
    ExcludeCloudAppSecurity = 'MSP-CA-Exclude-DefenderAppControl'
    ExcludeInsiderRisk     = 'MSP-CA-Exclude-InsiderRisk'
    ExcludeUnknownPlatforms = 'MSP-CA-Exclude-UnknownPlatforms'
    ExcludeUnmanagedBrowser = 'MSP-CA-Exclude-UnmanagedBrowser'
    IncludeManagedMobile   = 'MSP-CA-Include-ManagedMobileDeviceCompliance'
    ExcludeCountryRestriction = 'MSP-CA-Exclude-CountryRestriction'
    ExcludeRegistrationLocation = 'MSP-CA-Exclude-RegistrationLocation'
    IncludePrivilegedUsers = 'MSP-CA-Include-PrivilegedUsers'
    IncludeHighValueUsers  = 'MSP-CA-Include-HighValueUsers'
    IncludeTravellers      = 'MSP-CA-Include-Travellers'
    IncludeResourceAccounts = 'MSP-CA-Include-ResourceAccounts'
    AllowGuestAllApps      = 'MSP-CA-Allow-GuestAllApps'
}

$groupDescriptions = [ordered]@{
    ExcludeAll             = 'Emergency access accounts only. Membership must be monitored and alerted.'
    ExcludeMfa             = 'Temporary exception for user-based service accounts pending migration. Keep empty by default.'
    ExcludeDeviceCode      = 'Approved identities that have a documented requirement for OAuth device code flow.'
    ExcludeAuthTransfer    = 'Approved identities that have a documented requirement for authentication transfer. Keep empty by default.'
    ExcludeRegistration    = 'Temporary exception for device or security-information registration workflows.'
    ExcludeCompliance      = 'Temporary device compliance exception, shared only by CA102 and CA302 through CA306. Keep empty by default.'
    ExcludeAppProtection   = 'Temporary Intune App Protection exception. Keep empty by default.'
    AllowGuestAdminPortals = 'Explicitly approved B2B guest administrators allowed to reach Microsoft admin portals.'
    ExcludeRisk            = 'Emergency exception from Entra ID Protection risk remediation. Keep empty by default.'
    ExcludeAdminLocation   = 'Temporary exception from CA103 administrator trusted-location restrictions only. Keep empty by default.'
    ExcludeTokenProtection = 'Temporary exception for token-protection compatibility issues. Keep empty by default.'
    ExcludeCloudAppSecurity = 'Temporary exception from Defender for Cloud Apps session controls. Keep empty by default.'
    ExcludeInsiderRisk     = 'Approved exception from Purview insider-risk enforcement. Keep empty by default.'
    ExcludeUnknownPlatforms = 'Temporary exception from the unsupported-platform block. Keep empty by default.'
    ExcludeUnmanagedBrowser = 'Temporary exception from the unmanaged-browser download restriction (CA301) only. Keep empty by default.'
    IncludeManagedMobile   = 'Users whose organization-managed iOS and Android devices must satisfy Intune device compliance in addition to App Protection.'
    ExcludeCountryRestriction = 'Time-bound travel or business exception from the Core country restriction. Keep empty by default.'
    ExcludeRegistrationLocation = 'Temporary exception from CA009 security-information registration location restrictions only. Keep empty by default.'
    IncludePrivilegedUsers = 'Custom-role, administrative-unit-scoped, and other privileged users not covered by the built-in administrator role list. Keep empty until explicitly populated.'
    IncludeHighValueUsers  = 'Finance, payroll, executive, legal, and other high-impact users requiring phishing-resistant authentication and managed browser access. Keep empty until explicitly populated.'
    IncludeTravellers      = 'Users on an approved trip. CA013 limits them to the allowed countries plus the travel-countries location instead of removing country restriction. Time-bound; remove on return.'
    IncludeResourceAccounts = 'Permanent device-bound resource accounts (Teams Rooms, Teams Android devices, shared panels) that cannot satisfy MFA or sign-in frequency. Constrained to trusted locations by CA601. Never add people.'
    AllowGuestAllApps      = 'Explicitly approved B2B guests allowed beyond Office 365 when CA203 is adopted. Keep empty by default.'
}

# Microsoft Entra Connect's built-in role is excluded from user-scoped policies.
# Role template IDs are stable across tenants.
$directorySynchronizationAccountsRoleTemplateId = 'd29b2b05-8046-44ba-8758-1e26182fcf32'

$mfaStrength = [ordered]@{
    id                    = '00000000-0000-0000-0000-000000000002'
    displayName           = 'Multifactor authentication'
    policyType            = 'builtIn'
    requirementsSatisfied = 'mfa'
}

$phishingResistantStrength = [ordered]@{
    id                    = '00000000-0000-0000-0000-000000000004'
    displayName           = 'Phishing-resistant MFA'
    policyType            = 'builtIn'
    requirementsSatisfied = 'mfa'
}

# Microsoft-recommended administrator roles for phishing-resistant MFA.
# Role template IDs are stable across tenants.
$adminRoleTemplateIds = @(
    '62e90394-69f5-4237-9190-012177145e10',
    '194ae4cb-b126-40b2-bd5b-6091b380977d',
    'f28a1f50-f6e7-4571-818b-6a12f2af6b6c',
    '29232cdf-9323-42fd-ade2-1d097af3e4de',
    'b1be1c3e-b65d-4f19-8427-f6fa0d97feb9',
    '729827e3-9c14-49f7-bb1b-9608f156bbb8',
    'b0f54661-2d74-4c50-afa3-1ec803f12efe',
    'fe930be7-5e62-47db-91af-98c3a49a38b1',
    'c4e39bd9-1100-46d3-8c65-fb160da0071f',
    '9b895d92-2cd3-44c7-9d02-a6ac2d5ea5c3',
    '158c047a-c907-4556-b7ef-446551a6b5f7',
    '966707d0-3269-4727-9be2-8c3a10f19b9d',
    '7be44c8a-adaf-4e2a-84d6-ab2649e08a13',
    'e8611ab8-c189-46e8-94e1-60213ab1f814'
)

function New-AllExternalUsersObject {
    param(
        # Adds CIPP/GDAP service-provider identities to the guest and external types.
        # Use it only for exclusions: a guest policy must never include serviceProvider.
        [switch]$WithServiceProviders
    )

    $guestOrExternalUserTypes = 'internalGuest,b2bCollaborationGuest,b2bCollaborationMember,b2bDirectConnectUser,otherExternalUser'
    if ($WithServiceProviders) {
        $guestOrExternalUserTypes += ',serviceProvider'
    }
    [ordered]@{
        '@odata.type'            = '#microsoft.graph.conditionalAccessGuestsOrExternalUsers'
        guestOrExternalUserTypes = $guestOrExternalUserTypes
        externalTenants          = [ordered]@{
            '@odata.type' = '#microsoft.graph.conditionalAccessAllExternalTenants'
            membershipKind = 'all'
        }
    }
}

function New-ServiceProviderUsersObject {
    [ordered]@{
        '@odata.type'            = '#microsoft.graph.conditionalAccessGuestsOrExternalUsers'
        guestOrExternalUserTypes = 'serviceProvider'
        externalTenants          = [ordered]@{
            '@odata.type' = '#microsoft.graph.conditionalAccessAllExternalTenants'
            membershipKind = 'all'
        }
    }
}

function New-UserScope {
    param(
        [ValidateSet('AllHuman', 'Internal', 'Guests', 'Admins', 'HighValue', 'ManagedMobile', 'MfaExceptionAccounts', 'Travellers', 'ResourceAccounts')]
        [string]$Scope,
        [string[]]$ExcludeGroups = @()
    )

    $users = [ordered]@{
        includeUsers                 = @()
        excludeUsers                 = @()
        includeGroups                = @()
        excludeGroups                = @($ExcludeGroups)
        includeRoles                 = @()
        excludeRoles                 = @()
        includeGuestsOrExternalUsers = $null
        excludeGuestsOrExternalUsers = $null
    }

    switch ($Scope) {
        'AllHuman' {
            $users.includeUsers = @('All')
            $users.excludeRoles = @($directorySynchronizationAccountsRoleTemplateId)
            $users.excludeGuestsOrExternalUsers = New-ServiceProviderUsersObject
        }
        'Internal' {
            # Internal means members only: every guest and external type is excluded, and so are
            # CIPP/GDAP service providers, exactly as the AllHuman scope excludes them.
            $users.includeUsers = @('All')
            $users.excludeRoles = @($directorySynchronizationAccountsRoleTemplateId)
            $users.excludeGuestsOrExternalUsers = New-AllExternalUsersObject -WithServiceProviders
        }
        'Guests' {
            $users.includeGuestsOrExternalUsers = New-AllExternalUsersObject
        }
        'Admins' {
            $users.includeRoles = @($adminRoleTemplateIds)
            $users.includeGroups = @($ids.IncludePrivilegedUsers)
            $users.excludeGuestsOrExternalUsers = New-ServiceProviderUsersObject
        }
        'HighValue' {
            $users.includeGroups = @($ids.IncludeHighValueUsers)
        }
        'ManagedMobile' {
            $users.includeGroups = @($ids.IncludeManagedMobile)
        }
        'MfaExceptionAccounts' {
            $users.includeGroups = @($ids.ExcludeMfa)
        }
        'Travellers' {
            $users.includeGroups = @($ids.IncludeTravellers)
        }
        'ResourceAccounts' {
            $users.includeGroups = @($ids.IncludeResourceAccounts)
        }
    }

    $users
}

function New-ApplicationsScope {
    param(
        [string[]]$IncludeApplications = @('All'),
        [string[]]$ExcludeApplications = @(),
        [string[]]$IncludeUserActions = @()
    )

    [ordered]@{
        includeApplications                         = @($IncludeApplications)
        excludeApplications                         = @($ExcludeApplications)
        includeUserActions                          = @($IncludeUserActions)
        includeAuthenticationContextClassReferences = @()
        applicationFilter                           = $null
    }
}

function New-Conditions {
    param(
        $Users = $null,
        $Applications = (New-ApplicationsScope),
        [string[]]$ClientAppTypes = @('all'),
        $Platforms = $null,
        $Devices = $null,
        $Locations = $null,
        $AuthenticationFlows = $null,
        [string[]]$SignInRiskLevels = @(),
        [string[]]$UserRiskLevels = @(),
        [string[]]$ServicePrincipalRiskLevels = @(),
        $InsiderRiskLevels = $null,
        $ClientApplications = $null
    )

    $conditions = [ordered]@{
        clientAppTypes      = @($ClientAppTypes)
        platforms           = $Platforms
        locations           = $Locations
        devices             = $Devices
        authenticationFlows = $AuthenticationFlows
        applications        = $Applications
        users               = $Users
    }
    if ($SignInRiskLevels.Count -gt 0) {
        $conditions.signInRiskLevels = @($SignInRiskLevels)
    }
    if ($UserRiskLevels.Count -gt 0) {
        $conditions.userRiskLevels = @($UserRiskLevels)
    }
    if ($ServicePrincipalRiskLevels.Count -gt 0) {
        $conditions.servicePrincipalRiskLevels = @($ServicePrincipalRiskLevels)
    }
    if ($null -ne $InsiderRiskLevels) {
        $conditions.insiderRiskLevels = $InsiderRiskLevels
    }
    if ($null -ne $ClientApplications) {
        $conditions.clientApplications = $ClientApplications
    }
    $conditions
}

function New-Grant {
    param(
        [string[]]$BuiltInControls = @(),
        [ValidateSet('AND', 'OR')]
        [string]$Operator = 'OR',
        $AuthenticationStrength = $null
    )

    [ordered]@{
        operator                    = $Operator
        builtInControls             = @($BuiltInControls)
        customAuthenticationFactors = @()
        termsOfUse                  = @()
        authenticationStrength      = $AuthenticationStrength
    }
}

function New-Policy {
    param(
        [Parameter(Mandatory)][string]$DisplayName,
        [Parameter(Mandatory)]$Conditions,
        $GrantControls = $null,
        $SessionControls = $null,
        [ValidateSet('enabled', 'disabled', 'enabledForReportingButNotEnforced')]
        [string]$State = 'enabledForReportingButNotEnforced'
    )

    [ordered]@{
        '@odata.type'   = '#microsoft.graph.conditionalAccessPolicy'
        displayName     = $DisplayName
        state           = $State
        conditions      = $Conditions
        grantControls   = $GrantControls
        sessionControls = $SessionControls
    }
}

$allGroup = $ids.ExcludeAll
$policies = @()
$intuneExclusions = @(
    '0000000a-0000-0000-c000-000000000000',
    'd4ebce55-015a-49b5-a083-c84d1797ae8c'
)
$deviceRegistrationServiceAppId = '01cb2876-7ebd-4aa4-9cc9-d28bd4d359a9'
$tokenProtectionResources = @(
    '00000002-0000-0ff1-ce00-000000000000',
    '00000003-0000-0ff1-ce00-000000000000',
    'cc15fd57-2c6c-4117-a88c-83b1d56b4bbe'
) + @($additionalWindowsTokenProtectionResourceIds)
$countryRestrictionLocation = [ordered]@{
    '@odata.type'                      = '#microsoft.graph.countryNamedLocation'
    id                                 = '20000000-0000-4000-8000-000000000001'
    displayName                        = 'SHOOTHILL-CA-Allowed-Countries-Operator-Defined'
    includeUnknownCountriesAndRegions = $false
    countryLookupMethod                = 'clientIpAddress'
}
# Travel destinations are a second operator-owned country location. Keep it holding only the
# home country when no trip is active; add a destination for the trip and remove it on return.
$travelCountriesLocation = [ordered]@{
    '@odata.type'                      = '#microsoft.graph.countryNamedLocation'
    id                                 = '20000000-0000-4000-8000-000000000002'
    displayName                        = 'SHOOTHILL-CA-Travel-Countries-Operator-Defined'
    includeUnknownCountriesAndRegions = $false
    countryLookupMethod                = 'clientIpAddress'
}
# Device-bound resource accounts cannot answer MFA or survive sign-in frequency, so they are
# excluded wherever temporary MFA-exception accounts are excluded and constrained by CA601.
# They are also excluded from CA300 and CA307: Microsoft lists app protection and token
# protection as not supported for Teams Rooms and Teams Android devices.
$resourceAccounts = $ids.IncludeResourceAccounts
$intuneEnrollmentAppId = 'd4ebce55-015a-49b5-a083-c84d1797ae8c'
$invitationAcceptancePortalAppId = '4660504c-45b3-4674-a709-71951a6b0763'

$policies += New-Policy -DisplayName 'MSP-CA001-Global-Block-LegacyAuthentication' `
    -Conditions (New-Conditions -Users (New-UserScope AllHuman -ExcludeGroups @($allGroup)) `
        -ClientAppTypes @('exchangeActiveSync', 'other')) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA002-Global-Require-MFA' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeMfa, $resourceAccounts))) `
    -GrantControls (New-Grant -Operator AND -AuthenticationStrength $mfaStrength)

# Trusted locations are exempt so staff can register their first method on site without a TAP
# (the previous behaviour of most inherited tenants). Off-site registration still needs MFA or a TAP.
$policies += New-Policy -DisplayName 'MSP-CA003-Global-Protect-SecurityInfoRegistration' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeRegistration)) `
        -Applications (New-ApplicationsScope -IncludeApplications @() -IncludeUserActions @('urn:user:registersecurityinfo')) `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @('AllTrusted') })) `
    -GrantControls (New-Grant -Operator AND -AuthenticationStrength $mfaStrength)

$policies += New-Policy -DisplayName 'MSP-CA004-Global-Protect-DeviceRegistration' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeRegistration)) `
        -Applications (New-ApplicationsScope -IncludeApplications @() -IncludeUserActions @('urn:user:registerdevice'))) `
    -GrantControls (New-Grant -Operator AND -AuthenticationStrength $mfaStrength)

$policies += New-Policy -DisplayName 'MSP-CA005-Global-Block-DeviceCodeFlow' `
    -Conditions (New-Conditions -Users (New-UserScope AllHuman -ExcludeGroups @($allGroup, $ids.ExcludeDeviceCode)) `
        -Applications (New-ApplicationsScope -ExcludeApplications @($deviceRegistrationServiceAppId)) `
        -AuthenticationFlows ([ordered]@{ transferMethods = 'deviceCodeFlow' })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA006-Global-Block-AuthenticationTransfer' `
    -Conditions (New-Conditions -Users (New-UserScope AllHuman -ExcludeGroups @($allGroup, $ids.ExcludeAuthTransfer)) `
        -AuthenticationFlows ([ordered]@{ transferMethods = 'authenticationTransfer' })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA007-Global-Block-UnknownOrUnsupportedPlatforms' `
    -Conditions (New-Conditions -Users (New-UserScope AllHuman -ExcludeGroups @($allGroup, $ids.ExcludeUnknownPlatforms)) `
        -Platforms ([ordered]@{
            includePlatforms = @('all')
            excludePlatforms = @('android', 'iOS', 'windows', 'macOS', 'linux')
        })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA009-Registration-Block-Outside-TrustedLocations' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeRegistration, $ids.ExcludeRegistrationLocation)) `
        -Applications (New-ApplicationsScope -IncludeApplications @() -IncludeUserActions @('urn:user:registersecurityinfo')) `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @('AllTrusted') })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA010-InternalUsers-TrustedLocation-Session-Hardening' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeMfa, $resourceAccounts)) `
        -Locations ([ordered]@{ includeLocations = @('AllTrusted'); excludeLocations = @() })) `
    -SessionControls ([ordered]@{
        signInFrequency = [ordered]@{
            value = 14; type = 'days'; authenticationType = 'primaryAndSecondaryAuthentication'; frequencyInterval = 'timeBased'; isEnabled = $true
        }
        persistentBrowser = [ordered]@{ mode = 'never'; isEnabled = $true }
    })

$policies += New-Policy -DisplayName 'MSP-CA012-InternalUsers-UntrustedLocation-Session-Hardening' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeMfa, $resourceAccounts)) `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @('AllTrusted') })) `
    -SessionControls ([ordered]@{
        signInFrequency = [ordered]@{
            value = 1; type = 'days'; authenticationType = 'primaryAndSecondaryAuthentication'; frequencyInterval = 'timeBased'; isEnabled = $true
        }
        persistentBrowser = [ordered]@{ mode = 'never'; isEnabled = $true }
    })

$countryRestrictionPolicy = New-Policy -DisplayName 'MSP-CA011-Global-Block-Outside-AllowedCountries' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeMfa, $resourceAccounts, $ids.ExcludeCountryRestriction, $ids.IncludeTravellers)) `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @($countryRestrictionLocation.id) })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))
$countryRestrictionPolicy['LocationInfo'] = @($countryRestrictionLocation)
$policies += $countryRestrictionPolicy

# Travellers leave CA011 but stay country-restricted: allowed countries plus the trip's destinations.
# MSP-CA-Exclude-CountryRestriction remains the full, time-bound bypass for both policies.
$travelPolicy = New-Policy -DisplayName 'MSP-CA013-Travellers-Block-Outside-AllowedAndTravelCountries' `
    -Conditions (New-Conditions -Users (New-UserScope Travellers -ExcludeGroups @($allGroup, $ids.ExcludeCountryRestriction)) `
        -Locations ([ordered]@{
            includeLocations = @('All')
            excludeLocations = @($countryRestrictionLocation.id, $travelCountriesLocation.id)
        })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))
$travelPolicy['LocationInfo'] = @($countryRestrictionLocation, $travelCountriesLocation)
$policies += $travelPolicy

# Intune enrollment re-prompts for MFA every time, so an existing (possibly stolen) session
# cannot enroll a new device. Microsoft lists Intune enrollment as an every-time scenario.
$policies += New-Policy -DisplayName 'MSP-CA014-Global-IntuneEnrollment-Require-MFA-EveryTime' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeMfa, $resourceAccounts, $ids.ExcludeRegistration)) `
        -Applications (New-ApplicationsScope -IncludeApplications @($intuneEnrollmentAppId))) `
    -GrantControls (New-Grant -Operator AND -AuthenticationStrength $mfaStrength) `
    -SessionControls ([ordered]@{
        signInFrequency = [ordered]@{
            value = $null; type = $null; authenticationType = 'primaryAndSecondaryAuthentication'; frequencyInterval = 'everyTime'; isEnabled = $true
        }
    })

$policies += New-Policy -DisplayName 'MSP-CA100-Admins-Require-PhishingResistantMFA' `
    -Conditions (New-Conditions -Users (New-UserScope Admins -ExcludeGroups @($allGroup))) `
    -GrantControls (New-Grant -Operator AND -AuthenticationStrength $phishingResistantStrength)

$policies += New-Policy -DisplayName 'MSP-CA101-Admins-Session-Hardening' `
    -Conditions (New-Conditions -Users (New-UserScope Admins -ExcludeGroups @($allGroup))) `
    -SessionControls ([ordered]@{
        signInFrequency = [ordered]@{
            value = 12; type = 'hours'; authenticationType = 'primaryAndSecondaryAuthentication';
            frequencyInterval = 'timeBased'; isEnabled = $true
        }
        persistentBrowser = [ordered]@{ mode = 'never'; isEnabled = $true }
    })

$policies += New-Policy -DisplayName 'MSP-CA102-Admins-Require-CompliantDevice' `
    -Conditions (New-Conditions -Users (New-UserScope Admins -ExcludeGroups @($allGroup, $ids.ExcludeCompliance)) `
        -Applications (New-ApplicationsScope -ExcludeApplications $intuneExclusions) `
        -Platforms ([ordered]@{ includePlatforms = @('windows', 'macOS', 'iOS', 'android', 'linux'); excludePlatforms = @() })) `
    -GrantControls (New-Grant -BuiltInControls @('compliantDevice'))

$policies += New-Policy -DisplayName 'MSP-CA103-Admins-Block-Outside-TrustedLocations' `
    -Conditions (New-Conditions -Users (New-UserScope Admins -ExcludeGroups @($allGroup, $ids.ExcludeAdminLocation)) `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @('AllTrusted') })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA110-HighValueUsers-Require-PhishingResistantMFA' `
    -Conditions (New-Conditions -Users (New-UserScope HighValue -ExcludeGroups @($allGroup))) `
    -GrantControls (New-Grant -Operator AND -AuthenticationStrength $phishingResistantStrength)

$policies += New-Policy -DisplayName 'MSP-CA111-HighValueUsers-Browser-Require-CompliantDevice' `
    -Conditions (New-Conditions -Users (New-UserScope HighValue -ExcludeGroups @($allGroup)) `
        -Applications (New-ApplicationsScope -ExcludeApplications $intuneExclusions) `
        -ClientAppTypes @('browser')) `
    -GrantControls (New-Grant -BuiltInControls @('compliantDevice'))

$policies += New-Policy -DisplayName 'MSP-CA200-Guests-Require-MFA' `
    -Conditions (New-Conditions -Users (New-UserScope Guests -ExcludeGroups @($allGroup))) `
    -GrantControls (New-Grant -BuiltInControls @('mfa'))

# Seven days, not 12 hours: guests who live in a customer's Teams were re-prompted for MFA several
# times a day and ended up as per-user exclusions. Non-persistent browser sessions stay.
$policies += New-Policy -DisplayName 'MSP-CA201-Guests-Session-Hardening' `
    -Conditions (New-Conditions -Users (New-UserScope Guests -ExcludeGroups @($allGroup))) `
    -SessionControls ([ordered]@{
        signInFrequency = [ordered]@{
            value = 7; type = 'days'; authenticationType = 'primaryAndSecondaryAuthentication';
            frequencyInterval = 'timeBased'; isEnabled = $true
        }
        persistentBrowser = [ordered]@{ mode = 'never'; isEnabled = $true }
    })

$policies += New-Policy -DisplayName 'MSP-CA202-Guests-Block-AdminPortals' `
    -Conditions (New-Conditions -Users (New-UserScope Guests -ExcludeGroups @($allGroup, $ids.AllowGuestAdminPortals)) `
        -Applications (New-ApplicationsScope -IncludeApplications @('MicrosoftAdminPortals'))) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

# Optional: confines ordinary guests to Office 365 collaboration. Breaks guest access to
# Power BI, line-of-business and other non-Office 365 apps until those guests are allowed.
$policies += New-Policy -DisplayName 'MSP-CA203-Guests-Block-NonOffice365-Apps' `
    -Conditions (New-Conditions -Users (New-UserScope Guests -ExcludeGroups @($allGroup, $ids.AllowGuestAllApps)) `
        -Applications (New-ApplicationsScope -ExcludeApplications @('Office365', $invitationAcceptancePortalAppId))) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA300-Mobile-Require-AppProtection' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeAppProtection, $resourceAccounts)) `
        -Applications (New-ApplicationsScope -IncludeApplications $mamProtectedResourceIds) `
        -ClientAppTypes @('mobileAppsAndDesktopClients') `
        -Platforms ([ordered]@{ includePlatforms = @('android', 'iOS'); excludePlatforms = @() })) `
    -GrantControls (New-Grant -BuiltInControls @('compliantApplication'))

$policies += New-Policy -DisplayName 'MSP-CA301-UnmanagedBrowser-Restrict-Downloads' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeUnmanagedBrowser)) `
        -Applications (New-ApplicationsScope -IncludeApplications @(
            '00000002-0000-0ff1-ce00-000000000000',
            '00000003-0000-0ff1-ce00-000000000000'
        )) `
        -ClientAppTypes @('browser') `
        -Devices ([ordered]@{
            deviceFilter = [ordered]@{ mode = 'include'; rule = 'device.isCompliant -ne True' }
        })) `
    -SessionControls ([ordered]@{
        applicationEnforcedRestrictions = [ordered]@{ isEnabled = $true }
    })

$policies += New-Policy -DisplayName 'MSP-CA302-Windows-Require-CompliantDevice' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeCompliance)) `
        -Applications (New-ApplicationsScope -ExcludeApplications $intuneExclusions) `
        -ClientAppTypes @('mobileAppsAndDesktopClients') `
        -Platforms ([ordered]@{ includePlatforms = @('windows'); excludePlatforms = @() })) `
    -GrantControls (New-Grant -BuiltInControls @('compliantDevice'))

$policies += New-Policy -DisplayName 'MSP-CA303-macOS-Require-CompliantDevice' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeCompliance)) `
        -Applications (New-ApplicationsScope -ExcludeApplications $intuneExclusions) `
        -ClientAppTypes @('mobileAppsAndDesktopClients') `
        -Platforms ([ordered]@{ includePlatforms = @('macOS'); excludePlatforms = @() })) `
    -GrantControls (New-Grant -BuiltInControls @('compliantDevice'))

$policies += New-Policy -DisplayName 'MSP-CA304-Managed-iOS-Require-CompliantDevice' `
    -Conditions (New-Conditions -Users (New-UserScope ManagedMobile -ExcludeGroups @($allGroup, $ids.ExcludeCompliance)) `
        -Applications (New-ApplicationsScope -ExcludeApplications $intuneExclusions) `
        -ClientAppTypes @('mobileAppsAndDesktopClients') `
        -Platforms ([ordered]@{ includePlatforms = @('iOS'); excludePlatforms = @() })) `
    -GrantControls (New-Grant -BuiltInControls @('compliantDevice'))

$policies += New-Policy -DisplayName 'MSP-CA305-Managed-Android-Require-CompliantDevice' `
    -Conditions (New-Conditions -Users (New-UserScope ManagedMobile -ExcludeGroups @($allGroup, $ids.ExcludeCompliance)) `
        -Applications (New-ApplicationsScope -ExcludeApplications $intuneExclusions) `
        -ClientAppTypes @('mobileAppsAndDesktopClients') `
        -Platforms ([ordered]@{ includePlatforms = @('android'); excludePlatforms = @() })) `
    -GrantControls (New-Grant -BuiltInControls @('compliantDevice'))

$policies += New-Policy -DisplayName 'MSP-CA306-Linux-Require-CompliantDevice' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeCompliance)) `
        -Applications (New-ApplicationsScope -ExcludeApplications $intuneExclusions) `
        -Platforms ([ordered]@{ includePlatforms = @('linux'); excludePlatforms = @() })) `
    -GrantControls (New-Grant -BuiltInControls @('compliantDevice'))

$policies += New-Policy -DisplayName 'MSP-CA307-Windows-Require-TokenProtection' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeTokenProtection, $resourceAccounts)) `
        -Applications (New-ApplicationsScope -IncludeApplications $tokenProtectionResources) `
        -ClientAppTypes @('mobileAppsAndDesktopClients') `
        -Platforms ([ordered]@{ includePlatforms = @('windows'); excludePlatforms = @() })) `
    -SessionControls ([ordered]@{
        secureSignInSession = [ordered]@{ '@odata.type' = '#microsoft.graph.secureSignInSessionControl'; isEnabled = $true }
    })

$policies += New-Policy -DisplayName 'MSP-CA309-M365-Browser-Monitor-With-DefenderAppControl' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeCloudAppSecurity)) `
        -Applications (New-ApplicationsScope -IncludeApplications @('Office365')) `
        -ClientAppTypes @('browser')) `
    -SessionControls ([ordered]@{
        cloudAppSecurity = [ordered]@{ cloudAppSecurityType = 'monitorOnly'; isEnabled = $true }
    })

$everyTime = [ordered]@{
    value = $null
    type = $null
    authenticationType = 'primaryAndSecondaryAuthentication'
    frequencyInterval = 'everyTime'
    isEnabled = $true
}

$policies += New-Policy -DisplayName 'MSP-CA400-Risk-SignIn-MediumHigh-Require-MFA' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeRisk, $ids.ExcludeMfa, $resourceAccounts)) `
        -SignInRiskLevels @('medium', 'high')) `
    -GrantControls (New-Grant -Operator AND -AuthenticationStrength $mfaStrength) `
    -SessionControls ([ordered]@{ signInFrequency = $everyTime })

$policies += New-Policy -DisplayName 'MSP-CA401-Risk-User-High-Require-Remediation' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeRisk, $ids.ExcludeMfa, $resourceAccounts)) `
        -UserRiskLevels @('high')) `
    -GrantControls (New-Grant -BuiltInControls @('riskRemediation') -Operator AND -AuthenticationStrength $mfaStrength) `
    -SessionControls ([ordered]@{ signInFrequency = $everyTime })

$policies += New-Policy -DisplayName 'MSP-CA402-InsiderRisk-Elevated-Block' `
    -Conditions (New-Conditions -Users (New-UserScope Internal -ExcludeGroups @($allGroup, $ids.ExcludeMfa, $resourceAccounts, $ids.ExcludeInsiderRisk)) `
        -InsiderRiskLevels 'elevated') `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$allWorkloadIdentities = [ordered]@{
    includeServicePrincipals = @('ServicePrincipalsInMyTenant')
    excludeServicePrincipals = @()
}

$policies += New-Policy -DisplayName 'MSP-CA500-Workloads-HighRisk-Block' `
    -Conditions (New-Conditions -Applications (New-ApplicationsScope) `
        -ClientApplications $allWorkloadIdentities `
        -ServicePrincipalRiskLevels @('high')) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA501-Workloads-Block-Outside-TrustedLocations' `
    -Conditions (New-Conditions -Applications (New-ApplicationsScope) `
        -ClientApplications $allWorkloadIdentities `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @('AllTrusted') })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$policies += New-Policy -DisplayName 'MSP-CA600-MFAExceptionAccounts-Block-Outside-TrustedLocations' `
    -Conditions (New-Conditions -Users (New-UserScope MfaExceptionAccounts -ExcludeGroups @($allGroup)) `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @('AllTrusted') })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

# Permanent counterpart to CA600 for device-bound resource accounts (Teams Rooms and similar),
# which Microsoft documents as unable to use sign-in frequency or persistent browser controls.
$policies += New-Policy -DisplayName 'MSP-CA601-ResourceAccounts-Block-Outside-TrustedLocations' `
    -Conditions (New-Conditions -Users (New-UserScope ResourceAccounts -ExcludeGroups @($allGroup)) `
        -Locations ([ordered]@{ includeLocations = @('All'); excludeLocations = @('AllTrusted') })) `
    -GrantControls (New-Grant -BuiltInControls @('block'))

$expectedPolicyFileNames = @($policies | ForEach-Object {
    '{0}.json' -f ($_.displayName -replace '[\\/:*?"<>|]', '-')
})
if ($PruneStaleGeneratedFiles) {
    foreach ($staleFile in Get-ChildItem -LiteralPath $policyRoot -Filter 'MSP-CA*.json' -File |
        Where-Object Name -notin $expectedPolicyFileNames) {
        Remove-Item -LiteralPath $staleFile.FullName -Force
    }
}

foreach ($policy in $policies) {
    $fileName = '{0}.json' -f ($policy.displayName -replace '[\\/:*?"<>|]', '-')
    Write-JsonFile -InputObject $policy -Path (Join-Path $policyRoot $fileName)
}

# CIPP discovers companion named-location metadata by the words "ALLOWED COUNTRIES"
# in the filename while importing CA templates. The country list is deliberately omitted:
# operators must precreate it, and Standards must never overwrite tenant-approved countries.
Write-JsonFile -InputObject $countryRestrictionLocation `
    -Path (Join-Path $namedLocationRoot 'SHOOTHILL-CA-ALLOWED COUNTRIES-Operator-Defined.json') -Depth 10
# The filename must also contain "ALLOWED COUNTRIES" or CIPP's repository importer ignores it.
Write-JsonFile -InputObject $travelCountriesLocation `
    -Path (Join-Path $namedLocationRoot 'SHOOTHILL-CA-ALLOWED COUNTRIES-Travel-Operator-Defined.json') -Depth 10

$expectedGroupFileNames = @($groupNames.Values | ForEach-Object { "$_.json" })
if ($PruneStaleGeneratedFiles) {
    foreach ($staleFile in Get-ChildItem -LiteralPath $groupRoot -Filter 'MSP-CA*.json' -File |
        Where-Object Name -notin $expectedGroupFileNames) {
        Remove-Item -LiteralPath $staleFile.FullName -Force
    }
}

foreach ($key in $ids.Keys) {
    $group = [ordered]@{
        id             = $ids[$key]
        organizationId = '%OrganizationId%'
        description    = $groupDescriptions[$key]
        displayName    = $groupNames[$key]
        groupTypes     = @()
        mail           = $null
        mailEnabled    = $false
        mailNickname   = ('mspca-{0}' -f $key.ToLowerInvariant())
        securityEnabled = $true
        visibility     = $null
    }
    Write-JsonFile -InputObject $group -Path (Join-Path $groupRoot "$($groupNames[$key]).json") -Depth 10
}

$migrationObjects = foreach ($key in $ids.Keys) {
    [ordered]@{
        DisplayName = $groupNames[$key]
        Id          = $ids[$key]
        Type        = 'Group'
    }
}

$migrationTable = [ordered]@{
    TenantId    = '11111111-1111-4111-8111-111111111111'
    Objects     = @($migrationObjects)
    Organization = 'MSP CIPP Conditional Access Blueprint'
}
Write-JsonFile -InputObject $migrationTable -Path (Join-Path $configRoot 'MigrationTable.json') -Depth 10

Write-Output "Generated $($policies.Count) Conditional Access policies and $($ids.Count) supporting groups in $RepositoryRoot"
