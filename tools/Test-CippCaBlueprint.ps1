#Requires -Version 7.0
[CmdletBinding()]
param(
    [string]$RepositoryRoot = (Split-Path -Parent $PSScriptRoot)
)

$ErrorActionPreference = 'Stop'

# Resolve to an absolute path: the repository-layout check below compares these paths with the
# absolute paths returned by Get-ChildItem, so a relative root would report false failures.
$RepositoryRoot = (Resolve-Path -LiteralPath $RepositoryRoot).ProviderPath

$policyRoot = Join-Path $RepositoryRoot 'Config\ConditionalAccess'
$groupRoot = Join-Path $RepositoryRoot 'Config\Groups'
$namedLocationPath = Join-Path $RepositoryRoot 'Config\NamedLocations\SHOOTHILL-CA-ALLOWED COUNTRIES-Operator-Defined.json'
$travelLocationPath = Join-Path $RepositoryRoot 'Config\NamedLocations\SHOOTHILL-CA-ALLOWED COUNTRIES-Travel-Operator-Defined.json'
$migrationPath = Join-Path $RepositoryRoot 'Config\MigrationTable.json'
$packagePath = Join-Path $RepositoryRoot 'Config\PolicyPackages.psd1'
$extensionPath = Join-Path $RepositoryRoot 'Config\PolicyExtensions.psd1'

$errors = [System.Collections.Generic.List[string]]::new()
$policies = @()

# If a later check throws (for example because a policy file is missing), still report
# every error collected so far instead of only the exception.
trap {
    foreach ($message in $errors) {
        [Console]::Error.WriteLine("FAIL: $message")
    }
    [Console]::Error.WriteLine("FAIL: Validation stopped early at line $($_.InvocationInfo.ScriptLineNumber): $($_.Exception.Message)")
    exit 1
}

foreach ($file in Get-ChildItem -LiteralPath $policyRoot -Filter '*.json') {
    try {
        $policy = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -Depth 50
        $policies += $policy
    }
    catch {
        $errors.Add("Invalid policy JSON: $($file.Name): $($_.Exception.Message)")
        continue
    }

    if (-not $policy.displayName -or -not $policy.conditions -or (-not $policy.grantControls -and -not $policy.sessionControls)) {
        $errors.Add("Policy is missing a required field: $($file.Name)")
    }
    $expectedFileName = '{0}.json' -f ($policy.displayName -replace '[\\/:*?"<>|]', '-')
    if ($file.Name -cne $expectedFileName) {
        $errors.Add("Policy filename does not match its display name: $($file.Name) should be $expectedFileName")
    }
    if ($policy.displayName -notmatch '^MSP-CA(?<PolicyNumber>\d{3})-') {
        $errors.Add("Policy does not use the MSP-CA### numbering convention: $($policy.displayName)")
    }
    $expectedTopLevelOrder = @('@odata.type', 'displayName', 'state', 'conditions', 'grantControls', 'sessionControls')
    $actualTopLevelOrder = @($policy.PSObject.Properties.Name)
    if ((($actualTopLevelOrder | Select-Object -First $expectedTopLevelOrder.Count) -join '|') -cne ($expectedTopLevelOrder -join '|')) {
        $errors.Add("Policy top-level JSON key ordering is inconsistent: $($file.Name)")
    }
    $expectedConditionOrder = @('clientAppTypes', 'platforms', 'locations', 'devices', 'authenticationFlows', 'applications', 'users')
    $actualConditionOrder = @($policy.conditions.PSObject.Properties.Name)
    if ((($actualConditionOrder | Select-Object -First $expectedConditionOrder.Count) -join '|') -cne ($expectedConditionOrder -join '|')) {
        $errors.Add("Policy condition JSON key ordering is inconsistent: $($file.Name)")
    }
    if ($policy.'@odata.type' -notlike '*conditionalAccessPolicy*') {
        $errors.Add("CIPP cannot identify this as a Conditional Access template: $($file.Name)")
    }
    if ($policy.state -ne 'enabledForReportingButNotEnforced') {
        $errors.Add("Every deployable template must start Report-only: $($file.Name) is $($policy.state)")
    }
    if ($policy.grantControls.builtInControls -contains 'approvedApplication') {
        $errors.Add("Retired approvedApplication control found in $($file.Name)")
    }
    foreach ($previewProperty in 'agents', 'agentContext', 'agentIdRiskLevels') {
        if ($policy.conditions.PSObject.Properties.Name -contains $previewProperty) {
            $errors.Add("Preview condition $previewProperty found in production template $($file.Name)")
        }
    }
}

foreach ($duplicate in $policies | Group-Object displayName | Where-Object Count -gt 1) {
    $errors.Add("Duplicate policy display name: $($duplicate.Name)")
}
foreach ($duplicate in $policies | ForEach-Object {
    if ($_.displayName -match '^MSP-CA(?<PolicyNumber>\d{3})-') {
        $Matches.PolicyNumber
    }
} | Group-Object | Where-Object Count -gt 1) {
    $errors.Add("Duplicate policy number: CA$($duplicate.Name)")
}

if ($policies.Count -ne 39) {
    $errors.Add("Expected 39 Conditional Access policies but found $($policies.Count)")
}

$migration = Get-Content -LiteralPath $migrationPath -Raw | ConvertFrom-Json -Depth 20
$migrationIds = @($migration.Objects.Id)
$groups = @()
$groupIds = foreach ($file in Get-ChildItem -LiteralPath $groupRoot -Filter '*.json') {
    try {
        $group = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
        $groups += $group
        if (-not $group.id -or -not $group.displayName -or -not $group.mailNickname) {
            $errors.Add("CIPP group template is missing id, displayName, or mailNickname: $($file.Name)")
        }
        $group.id
    }
    catch {
        $errors.Add("Invalid group JSON: $($file.Name): $($_.Exception.Message)")
    }
}

foreach ($property in 'id', 'displayName', 'mailNickname') {
    foreach ($duplicate in $groups | Group-Object $property | Where-Object Count -gt 1) {
        $errors.Add("Duplicate group $property value: $($duplicate.Name)")
    }
}

$allowedJsonPaths = @(
    (Get-ChildItem -LiteralPath $policyRoot -Filter '*.json').FullName
    (Get-ChildItem -LiteralPath $groupRoot -Filter '*.json').FullName
    $namedLocationPath
    $travelLocationPath
    $migrationPath
)
foreach ($jsonFile in Get-ChildItem -LiteralPath $RepositoryRoot -Filter '*.json' -Recurse) {
    if ($jsonFile.FullName -notin $allowedJsonPaths) {
        $errors.Add("Non-template JSON may appear in CIPP's repository importer: $($jsonFile.FullName)")
    }
}

foreach ($groupId in $groupIds) {
    if ($groupId -notin $migrationIds) {
        $errors.Add("Group ID is missing from MigrationTable.json: $groupId")
    }
}
foreach ($migrationId in $migrationIds) {
    if ($migrationId -notin $groupIds) {
        $errors.Add("MigrationTable.json contains a retired group ID: $migrationId")
    }
}

if ($groupIds.Count -ne 23) {
    $errors.Add("Expected 23 supporting groups but found $($groupIds.Count)")
}
if (@($groups.displayName) -contains 'MSP-CA-Exclude-LocationPolicies') {
    $errors.Add('Retired shared location exception group is still present.')
}

foreach ($policy in $policies) {
    foreach ($groupId in @($policy.conditions.users.includeGroups) + @($policy.conditions.users.excludeGroups)) {
        if ($groupId -and $groupId -notin $groupIds) {
            $errors.Add("Unmapped group ID $groupId in $($policy.displayName)")
        }
    }

    $declaredLocationIds = @($policy.LocationInfo.id)
    foreach ($locationId in @($policy.conditions.locations.includeLocations) + @($policy.conditions.locations.excludeLocations)) {
        if ($locationId -and $locationId -notin @('All', 'AllTrusted') -and $locationId -notin $declaredLocationIds) {
            $errors.Add("Unresolved named-location reference $locationId in $($policy.displayName)")
        }
    }
    foreach ($location in @($policy.LocationInfo)) {
        if ($null -eq $location) {
            continue
        }
        if (-not $location.id -or -not $location.displayName) {
            $errors.Add("LocationInfo requires a stable id and displayName in $($policy.displayName)")
        }
    }
}

# Emergency access: every policy with a user scope must exclude the emergency-access group.
# The workload-identity policies (CA500/CA501) target service principals and have no user
# scope, so they are the only policies that may omit it.
$emergencyGroupId = '10000000-0000-4000-8000-000000000001'
if (($groups | Where-Object displayName -eq 'MSP-CA-Exclude-All-EmergencyAccess').id -ne $emergencyGroupId) {
    $errors.Add("MSP-CA-Exclude-All-EmergencyAccess is missing or no longer uses its stable template ID $emergencyGroupId.")
}
foreach ($policy in $policies) {
    if ($null -eq $policy.conditions.users) {
        if (-not $policy.conditions.clientApplications.includeServicePrincipals) {
            $errors.Add("$($policy.displayName) has neither a user scope nor a workload-identity scope.")
        }
        continue
    }
    if ($emergencyGroupId -notin @($policy.conditions.users.excludeGroups)) {
        $errors.Add("$($policy.displayName) targets users without excluding MSP-CA-Exclude-All-EmergencyAccess.")
    }
}

$directorySyncRole = 'd29b2b05-8046-44ba-8758-1e26182fcf32'
foreach ($policy in $policies | Where-Object { $_.conditions.users.includeUsers -contains 'All' }) {
    if ($directorySyncRole -notin @($policy.conditions.users.excludeRoles)) {
        $errors.Add("$($policy.displayName) targets all users without excluding Directory Synchronization Accounts.")
    }
}

# CIPP/GDAP: service-provider identities must stay outside every all-user scope, for every
# external tenant, so no all-user policy can interrupt delegated administration.
foreach ($policy in $policies | Where-Object { $_.conditions.users.includeUsers -contains 'All' }) {
    $excludedExternalUsers = $policy.conditions.users.excludeGuestsOrExternalUsers
    $excludedExternalTypes = @(([string]$excludedExternalUsers.guestOrExternalUserTypes -split ',').Trim())
    if ('serviceProvider' -notin $excludedExternalTypes -or
        $excludedExternalUsers.externalTenants.membershipKind -ne 'all') {
        $errors.Add("$($policy.displayName) targets all users without excluding CIPP/GDAP serviceProvider identities.")
    }
}

$mfaInternal = $policies | Where-Object displayName -eq 'MSP-CA002-Global-Require-MFA'
if ($mfaInternal.conditions.users.excludeGuestsOrExternalUsers -eq $null) {
    $errors.Add('Internal MFA policy does not exclude guest/external identities; guest policy overlap would result.')
}

$securityInfoPolicy = $policies | Where-Object displayName -eq 'MSP-CA003-Global-Protect-SecurityInfoRegistration'
if ('All' -notin @($securityInfoPolicy.conditions.locations.includeLocations) -or
    'AllTrusted' -notin @($securityInfoPolicy.conditions.locations.excludeLocations)) {
    $errors.Add('CA003 must exempt trusted locations so on-site staff can register security info without a TAP.')
}
# The generator gives CA003 the built-in "Multifactor authentication" strength on its own.
# requirementsSatisfied is 'mfa' for every built-in strength, so the strength ID is what is asserted.
if ($securityInfoPolicy.conditions.applications.includeUserActions -notcontains 'urn:user:registersecurityinfo' -or
    $securityInfoPolicy.grantControls.operator -ne 'AND' -or
    @($securityInfoPolicy.grantControls.builtInControls).Count -ne 0 -or
    $securityInfoPolicy.grantControls.authenticationStrength.id -ne '00000000-0000-0000-0000-000000000002') {
    $errors.Add('CA003 must require exactly the built-in Multifactor authentication strength for the security-info registration user action.')
}

$guestMfa = $policies | Where-Object displayName -eq 'MSP-CA200-Guests-Require-MFA'
$guestTypes = [string]$guestMfa.conditions.users.includeGuestsOrExternalUsers.guestOrExternalUserTypes
if ($guestTypes -match 'serviceProvider') {
    $errors.Add('Guest MFA includes serviceProvider identities and can interfere with CIPP/GDAP.')
}
foreach ($policy in $policies | Where-Object { $_.conditions.users.includeGuestsOrExternalUsers }) {
    if ([string]$policy.conditions.users.includeGuestsOrExternalUsers.guestOrExternalUserTypes -match 'serviceProvider') {
        $errors.Add("$($policy.displayName) includes serviceProvider identities in a guest scope and can interfere with CIPP/GDAP.")
    }
}
if ($guestMfa.grantControls.builtInControls -notcontains 'mfa' -or $guestMfa.grantControls.authenticationStrength) {
    $errors.Add('Guest MFA must use the MFA grant so email OTP, SAML/WS-Fed, and Google-federated guests remain supported.')
}

$guestSessionPolicy = $policies | Where-Object displayName -eq 'MSP-CA201-Guests-Session-Hardening'
if ($null -eq $guestSessionPolicy -or
    $guestSessionPolicy.sessionControls.signInFrequency.value -ne 7 -or
    $guestSessionPolicy.sessionControls.signInFrequency.type -ne 'days' -or
    $guestSessionPolicy.sessionControls.signInFrequency.frequencyInterval -ne 'timeBased' -or
    $guestSessionPolicy.sessionControls.signInFrequency.authenticationType -ne 'primaryAndSecondaryAuthentication' -or
    -not $guestSessionPolicy.sessionControls.signInFrequency.isEnabled -or
    $guestSessionPolicy.sessionControls.persistentBrowser.mode -ne 'never' -or
    -not $guestSessionPolicy.sessionControls.persistentBrowser.isEnabled) {
    $errors.Add('CA201 must apply a 7-day sign-in frequency and non-persistent browser sessions to guests.')
}

$expectedAdminRoles = @(
    '62e90394-69f5-4237-9190-012177145e10'
    '194ae4cb-b126-40b2-bd5b-6091b380977d'
    'f28a1f50-f6e7-4571-818b-6a12f2af6b6c'
    '29232cdf-9323-42fd-ade2-1d097af3e4de'
    'b1be1c3e-b65d-4f19-8427-f6fa0d97feb9'
    '729827e3-9c14-49f7-bb1b-9608f156bbb8'
    'b0f54661-2d74-4c50-afa3-1ec803f12efe'
    'fe930be7-5e62-47db-91af-98c3a49a38b1'
    'c4e39bd9-1100-46d3-8c65-fb160da0071f'
    '9b895d92-2cd3-44c7-9d02-a6ac2d5ea5c3'
    '158c047a-c907-4556-b7ef-446551a6b5f7'
    '966707d0-3269-4727-9be2-8c3a10f19b9d'
    '7be44c8a-adaf-4e2a-84d6-ab2649e08a13'
    'e8611ab8-c189-46e8-94e1-60213ab1f814'
)
foreach ($policyName in 'MSP-CA100-Admins-Require-PhishingResistantMFA', 'MSP-CA101-Admins-Session-Hardening', 'MSP-CA102-Admins-Require-CompliantDevice', 'MSP-CA103-Admins-Block-Outside-TrustedLocations') {
    $adminPolicy = $policies | Where-Object displayName -eq $policyName
    $actualRoles = @($adminPolicy.conditions.users.includeRoles)
    $privilegedUsersGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Include-PrivilegedUsers').id
    if ($actualRoles.Count -ne $expectedAdminRoles.Count -or
        @($expectedAdminRoles | Where-Object { $_ -notin $actualRoles }).Count -gt 0) {
        $errors.Add("$policyName does not target the current Microsoft-recommended administrator role set.")
    }
    if ($privilegedUsersGroupId -notin @($adminPolicy.conditions.users.includeGroups)) {
        $errors.Add("$policyName does not include the explicit privileged-user extension group.")
    }
}

$highValueUsersGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Include-HighValueUsers').id
$highValueMfaPolicy = $policies | Where-Object displayName -eq 'MSP-CA110-HighValueUsers-Require-PhishingResistantMFA'
$highValueBrowserPolicy = $policies | Where-Object displayName -eq 'MSP-CA111-HighValueUsers-Browser-Require-CompliantDevice'
foreach ($highValuePolicy in @($highValueMfaPolicy, $highValueBrowserPolicy)) {
    if ($null -eq $highValuePolicy -or
        @($highValuePolicy.conditions.users.includeGroups).Count -ne 1 -or
        $highValuePolicy.conditions.users.includeGroups -notcontains $highValueUsersGroupId -or
        @($highValuePolicy.conditions.users.excludeGroups).Count -ne 1 -or
        $highValuePolicy.conditions.users.excludeGroups -notcontains ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-All-EmergencyAccess').id) {
        $errors.Add('CA110 and CA111 must target only the declared high-value-user group and exclude emergency access.')
    }
}
if ($highValueMfaPolicy.conditions.applications.includeApplications -notcontains 'All' -or
    $highValueMfaPolicy.conditions.clientAppTypes -notcontains 'all' -or
    $highValueMfaPolicy.grantControls.operator -ne 'AND' -or
    $highValueMfaPolicy.grantControls.authenticationStrength.id -ne '00000000-0000-0000-0000-000000000004') {
    $errors.Add('CA110 must require phishing-resistant MFA for high-value users across all resources and clients.')
}
if ($highValueBrowserPolicy.conditions.applications.includeApplications -notcontains 'All' -or
    $highValueBrowserPolicy.conditions.clientAppTypes -notcontains 'browser' -or
    $highValueBrowserPolicy.grantControls.builtInControls -notcontains 'compliantDevice') {
    $errors.Add('CA111 must require a compliant device for all high-value-user browser access.')
}

$adminCompliancePolicy = $policies | Where-Object displayName -eq 'MSP-CA102-Admins-Require-CompliantDevice'
$expectedAdminCompliancePlatforms = @('windows', 'macOS', 'iOS', 'android', 'linux')
$actualAdminCompliancePlatforms = @($adminCompliancePolicy.conditions.platforms.includePlatforms)
if ($actualAdminCompliancePlatforms.Count -ne $expectedAdminCompliancePlatforms.Count -or
    @($expectedAdminCompliancePlatforms | Where-Object { $_ -notin $actualAdminCompliancePlatforms }).Count -gt 0 -or
    $adminCompliancePolicy.grantControls.builtInControls -notcontains 'compliantDevice') {
    $errors.Add('CA102 must require device compliance across every supported administrator platform.')
}

$deviceCodePolicy = $policies | Where-Object displayName -eq 'MSP-CA005-Global-Block-DeviceCodeFlow'
$deviceRegistrationServiceAppId = '01cb2876-7ebd-4aa4-9cc9-d28bd4d359a9'
if ($deviceRegistrationServiceAppId -notin @($deviceCodePolicy.conditions.applications.excludeApplications)) {
    $errors.Add('Device-code blocking does not exclude Microsoft Entra Device Registration Service.')
}

$authTransferPolicy = $policies | Where-Object displayName -eq 'MSP-CA006-Global-Block-AuthenticationTransfer'
$authTransferExclusionId = ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-AuthenticationTransfer').id
if ($authTransferPolicy.conditions.authenticationFlows.transferMethods -ne 'authenticationTransfer' -or
    $authTransferPolicy.grantControls.builtInControls -notcontains 'block' -or
    $authTransferExclusionId -notin @($authTransferPolicy.conditions.users.excludeGroups)) {
    $errors.Add('Authentication-transfer blocking is missing, incorrectly scoped, or lacks its dedicated exception group.')
}

$trustedSessionPolicy = $policies | Where-Object displayName -eq 'MSP-CA010-InternalUsers-TrustedLocation-Session-Hardening'
$untrustedSessionPolicy = $policies | Where-Object displayName -eq 'MSP-CA012-InternalUsers-UntrustedLocation-Session-Hardening'
$mfaExceptionGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-MFA-Temporary').id
$resourceAccountsGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Include-ResourceAccounts').id
$travellersGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Include-Travellers').id
foreach ($sessionPolicy in @($trustedSessionPolicy, $untrustedSessionPolicy)) {
    if ($null -eq $sessionPolicy -or
        $sessionPolicy.conditions.users.includeUsers -notcontains 'All' -or
        @($sessionPolicy.conditions.users.excludeGroups).Count -ne 3 -or
        $sessionPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
        $sessionPolicy.conditions.users.excludeGroups -notcontains $mfaExceptionGroupId -or
        $sessionPolicy.conditions.users.excludeGroups -notcontains $resourceAccountsGroupId -or
        $sessionPolicy.conditions.users.excludeGuestsOrExternalUsers -eq $null -or
        $sessionPolicy.sessionControls.signInFrequency.authenticationType -ne 'primaryAndSecondaryAuthentication' -or
        $sessionPolicy.sessionControls.signInFrequency.frequencyInterval -ne 'timeBased' -or
        -not $sessionPolicy.sessionControls.signInFrequency.isEnabled -or
        $sessionPolicy.sessionControls.persistentBrowser.mode -ne 'never' -or
        -not $sessionPolicy.sessionControls.persistentBrowser.isEnabled) {
        $errors.Add('CA010 and CA012 must apply the expected session controls and exclusions to internal users.')
    }
}
if ($trustedSessionPolicy.conditions.locations.includeLocations -notcontains 'AllTrusted' -or
    @($trustedSessionPolicy.conditions.locations.excludeLocations).Count -ne 0 -or
    $trustedSessionPolicy.sessionControls.signInFrequency.value -ne 14 -or
    $trustedSessionPolicy.sessionControls.signInFrequency.type -ne 'days') {
    $errors.Add('CA010 must apply a 14-day sign-in frequency at trusted locations.')
}
if ($untrustedSessionPolicy.conditions.locations.includeLocations -notcontains 'All' -or
    $untrustedSessionPolicy.conditions.locations.excludeLocations -notcontains 'AllTrusted' -or
    $untrustedSessionPolicy.sessionControls.signInFrequency.value -ne 1 -or
    $untrustedSessionPolicy.sessionControls.signInFrequency.type -ne 'days') {
    $errors.Add('CA012 must apply a 24-hour sign-in frequency outside trusted locations.')
}

$countryPolicy = $policies | Where-Object displayName -eq 'MSP-CA011-Global-Block-Outside-AllowedCountries'
$countryExceptionId = ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-CountryRestriction').id
$countryLocationId = '20000000-0000-4000-8000-000000000001'
$countryLocationName = 'SHOOTHILL-CA-Allowed-Countries-Operator-Defined'
if ($countryPolicy.conditions.users.includeUsers -notcontains 'All' -or
    @($countryPolicy.conditions.users.excludeGroups).Count -ne 5 -or
    $countryPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
    $countryPolicy.conditions.users.excludeGroups -notcontains $mfaExceptionGroupId -or
    $countryPolicy.conditions.users.excludeGroups -notcontains $resourceAccountsGroupId -or
    $countryPolicy.conditions.users.excludeGroups -notcontains $countryExceptionId -or
    $countryPolicy.conditions.users.excludeGroups -notcontains $travellersGroupId -or
    $countryPolicy.conditions.users.excludeGuestsOrExternalUsers -eq $null -or
    $countryPolicy.conditions.locations.includeLocations -notcontains 'All' -or
    $countryPolicy.conditions.locations.excludeLocations -notcontains $countryLocationId -or
    $countryPolicy.conditions.locations.excludeLocations -contains 'AllTrusted' -or
    $countryPolicy.grantControls.builtInControls -notcontains 'block' -or
    @($countryPolicy.LocationInfo).Count -ne 1 -or
    $countryPolicy.LocationInfo[0].id -ne $countryLocationId -or
    $countryPolicy.LocationInfo[0].displayName -ne $countryLocationName -or
    $countryPolicy.LocationInfo[0].'@odata.type' -ne '#microsoft.graph.countryNamedLocation' -or
    $countryPolicy.LocationInfo[0].countryLookupMethod -ne 'clientIpAddress' -or
    $countryPolicy.LocationInfo[0].includeUnknownCountriesAndRegions -ne $false) {
    $errors.Add('CA011 must block internal users outside its dedicated operator-defined allowed-country location.')
}
if (-not (Test-Path -LiteralPath $namedLocationPath)) {
    $errors.Add('The CIPP ALLOWED COUNTRIES companion metadata file is missing.')
} else {
    try {
        $namedLocation = Get-Content -LiteralPath $namedLocationPath -Raw | ConvertFrom-Json -Depth 20
        if ($namedLocation.id -ne $countryLocationId -or
            $namedLocation.displayName -ne $countryLocationName -or
            $namedLocation.'@odata.type' -ne '#microsoft.graph.countryNamedLocation' -or
            $namedLocation.countryLookupMethod -ne 'clientIpAddress' -or
            $namedLocation.includeUnknownCountriesAndRegions -ne $false -or
            $namedLocation.PSObject.Properties.Name -contains 'countriesAndRegions') {
            $errors.Add('Allowed-country companion metadata must resolve the tenant location without defining or overwriting its country list.')
        }
    } catch {
        $errors.Add("Invalid allowed-country companion metadata: $($_.Exception.Message)")
    }
}

$travelPolicy = $policies | Where-Object displayName -eq 'MSP-CA013-Travellers-Block-Outside-AllowedAndTravelCountries'
$travelLocationId = '20000000-0000-4000-8000-000000000002'
$travelLocationName = 'SHOOTHILL-CA-Travel-Countries-Operator-Defined'
if ($null -eq $travelPolicy -or
    @($travelPolicy.conditions.users.includeUsers).Count -ne 0 -or
    @($travelPolicy.conditions.users.includeGroups).Count -ne 1 -or
    $travelPolicy.conditions.users.includeGroups -notcontains $travellersGroupId -or
    @($travelPolicy.conditions.users.excludeGroups).Count -ne 2 -or
    $travelPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
    $travelPolicy.conditions.users.excludeGroups -notcontains $countryExceptionId -or
    $travelPolicy.conditions.locations.includeLocations -notcontains 'All' -or
    @($travelPolicy.conditions.locations.excludeLocations).Count -ne 2 -or
    $travelPolicy.conditions.locations.excludeLocations -notcontains $countryLocationId -or
    $travelPolicy.conditions.locations.excludeLocations -notcontains $travelLocationId -or
    $travelPolicy.grantControls.builtInControls -notcontains 'block' -or
    @($travelPolicy.LocationInfo).Count -ne 2 -or
    @($travelPolicy.LocationInfo | Where-Object { $_.id -eq $travelLocationId -and $_.displayName -eq $travelLocationName -and $_.'@odata.type' -eq '#microsoft.graph.countryNamedLocation' -and $_.countryLookupMethod -eq 'clientIpAddress' -and $_.includeUnknownCountriesAndRegions -eq $false }).Count -ne 1 -or
    @($travelPolicy.LocationInfo | Where-Object { $_.id -eq $countryLocationId -and $_.displayName -eq $countryLocationName }).Count -ne 1) {
    $errors.Add('CA013 must keep travellers inside the allowed-country and travel-country locations, with only the emergency and country-restriction bypasses.')
}
foreach ($policy in $policies) {
    if ($travellersGroupId -in @($policy.conditions.users.excludeGroups) -and
        $policy.displayName -ne 'MSP-CA011-Global-Block-Outside-AllowedCountries') {
        $errors.Add("$($policy.displayName) excludes travellers; only CA011 may, because CA013 replaces it for them.")
    }
    if ($travellersGroupId -in @($policy.conditions.users.includeGroups) -and
        $policy.displayName -ne 'MSP-CA013-Travellers-Block-Outside-AllowedAndTravelCountries') {
        $errors.Add("$($policy.displayName) targets the travellers group; only CA013 may.")
    }
}
if (-not (Test-Path -LiteralPath $travelLocationPath)) {
    $errors.Add('The CIPP travel-countries companion metadata file is missing (its name must contain ALLOWED COUNTRIES).')
} else {
    try {
        $travelLocation = Get-Content -LiteralPath $travelLocationPath -Raw | ConvertFrom-Json -Depth 20
        if ($travelLocation.id -ne $travelLocationId -or
            $travelLocation.displayName -ne $travelLocationName -or
            $travelLocation.'@odata.type' -ne '#microsoft.graph.countryNamedLocation' -or
            $travelLocation.countryLookupMethod -ne 'clientIpAddress' -or
            $travelLocation.includeUnknownCountriesAndRegions -ne $false -or
            $travelLocation.PSObject.Properties.Name -contains 'countriesAndRegions') {
            $errors.Add('Travel-country companion metadata must resolve the tenant location without defining or overwriting its country list.')
        }
    } catch {
        $errors.Add("Invalid travel-country companion metadata: $($_.Exception.Message)")
    }
}

# Resource accounts must be excluded exactly where temporary MFA-exception accounts are,
# so they are never asked for MFA or sign-in frequency, and CA601 must constrain them.
# CA300 and CA307 are the only two additions: Microsoft lists app protection and token
# protection as not supported for Teams Rooms and Teams Android devices.
$resourceAccountOnlyExclusions = @(
    'MSP-CA300-Mobile-Require-AppProtection'
    'MSP-CA307-Windows-Require-TokenProtection'
)
foreach ($policy in $policies) {
    $excludesMfaException = $mfaExceptionGroupId -in @($policy.conditions.users.excludeGroups)
    $excludesResourceAccounts = $resourceAccountsGroupId -in @($policy.conditions.users.excludeGroups)
    $mustExcludeResourceAccounts = $excludesMfaException -or $policy.displayName -in $resourceAccountOnlyExclusions
    if ($excludesResourceAccounts -ne $mustExcludeResourceAccounts) {
        $errors.Add("$($policy.displayName) must exclude MSP-CA-Include-ResourceAccounts wherever it excludes MSP-CA-Exclude-MFA-Temporary, plus CA300 and CA307, and only there.")
    }
    if ($resourceAccountsGroupId -in @($policy.conditions.users.includeGroups) -and
        $policy.displayName -ne 'MSP-CA601-ResourceAccounts-Block-Outside-TrustedLocations') {
        $errors.Add("$($policy.displayName) targets resource accounts; only CA601 may.")
    }
}
$resourceAccountPolicy = $policies | Where-Object displayName -eq 'MSP-CA601-ResourceAccounts-Block-Outside-TrustedLocations'
if ($null -eq $resourceAccountPolicy -or
    @($resourceAccountPolicy.conditions.users.includeGroups).Count -ne 1 -or
    $resourceAccountPolicy.conditions.users.includeGroups -notcontains $resourceAccountsGroupId -or
    @($resourceAccountPolicy.conditions.users.excludeGroups).Count -ne 1 -or
    $resourceAccountPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
    $resourceAccountPolicy.conditions.applications.includeApplications -notcontains 'All' -or
    $resourceAccountPolicy.conditions.locations.includeLocations -notcontains 'All' -or
    $resourceAccountPolicy.conditions.locations.excludeLocations -notcontains 'AllTrusted' -or
    $resourceAccountPolicy.grantControls.builtInControls -notcontains 'block') {
    $errors.Add('CA601 must block resource accounts outside trusted locations with no bypass other than emergency access.')
}

$enrollmentPolicy = $policies | Where-Object displayName -eq 'MSP-CA014-Global-IntuneEnrollment-Require-MFA-EveryTime'
if ($null -eq $enrollmentPolicy -or
    @($enrollmentPolicy.conditions.applications.includeApplications).Count -ne 1 -or
    $enrollmentPolicy.conditions.applications.includeApplications -notcontains 'd4ebce55-015a-49b5-a083-c84d1797ae8c' -or
    $enrollmentPolicy.conditions.users.includeUsers -notcontains 'All' -or
    $enrollmentPolicy.conditions.users.excludeGuestsOrExternalUsers -eq $null -or
    $enrollmentPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
    $enrollmentPolicy.conditions.users.excludeGroups -notcontains ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-Registration').id -or
    $enrollmentPolicy.grantControls.operator -ne 'AND' -or
    $enrollmentPolicy.grantControls.authenticationStrength.id -ne '00000000-0000-0000-0000-000000000002' -or
    @($enrollmentPolicy.grantControls.builtInControls).Count -ne 0 -or
    $enrollmentPolicy.sessionControls.signInFrequency.frequencyInterval -ne 'everyTime' -or
    $enrollmentPolicy.sessionControls.signInFrequency.authenticationType -ne 'primaryAndSecondaryAuthentication' -or
    -not $enrollmentPolicy.sessionControls.signInFrequency.isEnabled -or
    $null -ne $enrollmentPolicy.conditions.devices) {
    $errors.Add('CA014 must require MFA every time for Microsoft Intune Enrollment, without device-based conditions.')
}

$guestAppPolicy = $policies | Where-Object displayName -eq 'MSP-CA203-Guests-Block-NonOffice365-Apps'
$guestAllAppsGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Allow-GuestAllApps').id
if ($null -eq $guestAppPolicy -or
    $guestAppPolicy.conditions.users.includeGuestsOrExternalUsers -eq $null -or
    [string]$guestAppPolicy.conditions.users.includeGuestsOrExternalUsers.guestOrExternalUserTypes -match 'serviceProvider' -or
    @($guestAppPolicy.conditions.users.includeUsers).Count -ne 0 -or
    $guestAppPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
    $guestAppPolicy.conditions.users.excludeGroups -notcontains $guestAllAppsGroupId -or
    $guestAppPolicy.conditions.applications.includeApplications -notcontains 'All' -or
    $guestAppPolicy.conditions.applications.excludeApplications -notcontains 'Office365' -or
    $guestAppPolicy.conditions.applications.excludeApplications -notcontains '4660504c-45b3-4674-a709-71951a6b0763' -or
    $guestAppPolicy.grantControls.builtInControls -notcontains 'block') {
    $errors.Add('CA203 must block ordinary guests outside Office 365 while keeping invitation redemption and CIPP/GDAP service providers unaffected.')
}
foreach ($policy in $policies) {
    if ($guestAllAppsGroupId -in @($policy.conditions.users.excludeGroups) -and
        $policy.displayName -ne 'MSP-CA203-Guests-Block-NonOffice365-Apps') {
        $errors.Add("$($policy.displayName) reuses the CA203 guest all-apps allowance.")
    }
}

$extensionMamResourceIds = @()
$extensionTokenResourceIds = @()
if (-not (Test-Path -LiteralPath $extensionPath)) {
    $errors.Add('Config\PolicyExtensions.psd1 is missing.')
}
else {
    try {
        $extensionConfig = Import-PowerShellDataFile -LiteralPath $extensionPath
        if ($extensionConfig.SchemaVersion -ne '3.0') {
            $errors.Add("Unsupported PolicyExtensions.psd1 SchemaVersion: $($extensionConfig.SchemaVersion)")
        }
        if (-not $extensionConfig.ContainsKey('AdditionalMamProtectedResources')) {
            $errors.Add('PolicyExtensions.psd1 must declare AdditionalMamProtectedResources.')
        }
        if (-not $extensionConfig.ContainsKey('AdditionalWindowsTokenProtectionResources')) {
            $errors.Add('PolicyExtensions.psd1 must declare AdditionalWindowsTokenProtectionResources.')
        }
        if ($extensionConfig.ContainsKey('AdditionalMamApplicationIds')) {
            $errors.Add('Retired AdditionalMamApplicationIds setting found; use AdditionalMamProtectedResources.')
        }
        $extensionMamResources = @($extensionConfig.AdditionalMamProtectedResources)
        foreach ($resource in $extensionMamResources) {
            if (-not $resource.ApplicationId -or -not $resource.DisplayName) {
                $errors.Add('Every AdditionalMamProtectedResources entry requires ApplicationId and DisplayName.')
                continue
            }
            $parsedApplicationId = [guid]::Empty
            if (-not [guid]::TryParse([string]$resource.ApplicationId, [ref]$parsedApplicationId)) {
                $errors.Add("AdditionalMamProtectedResources contains a non-GUID ApplicationId: $($resource.ApplicationId)")
            }
            $extensionMamResourceIds += [string]$resource.ApplicationId
        }
        foreach ($duplicate in $extensionMamResourceIds | Group-Object | Where-Object Count -gt 1) {
            $errors.Add("Duplicate AdditionalMamProtectedResources ApplicationId: $($duplicate.Name)")
        }
        $supportedOptionalTokenResources = @{
            '9cdead84-a844-4324-93f2-b2e6bb768d07' = 'Azure Virtual Desktop'
            '0af06dc6-e4b5-4f28-818e-e78e62d137a5' = 'Windows 365'
            '270efc09-cd0d-444b-a71f-39af4910ec45' = 'Windows Cloud Login'
        }
        foreach ($resource in @($extensionConfig.AdditionalWindowsTokenProtectionResources)) {
            $applicationId = [string]$resource.ApplicationId
            if (-not $resource.ApplicationId -or -not $resource.DisplayName -or
                -not $supportedOptionalTokenResources.ContainsKey($applicationId) -or
                [string]$resource.DisplayName -ne $supportedOptionalTokenResources[$applicationId]) {
                $errors.Add("Invalid optional Windows token-protection resource: $applicationId")
                continue
            }
            $extensionTokenResourceIds += $applicationId
        }
        foreach ($duplicate in $extensionTokenResourceIds | Group-Object | Where-Object Count -gt 1) {
            $errors.Add("Duplicate AdditionalWindowsTokenProtectionResources ApplicationId: $($duplicate.Name)")
        }
    }
    catch {
        $errors.Add("Invalid policy extension configuration: $($_.Exception.Message)")
    }
}

$mobileAppProtection = $policies | Where-Object displayName -eq 'MSP-CA300-Mobile-Require-AppProtection'
$expectedMamApplications = @('Office365') + @($extensionMamResourceIds)
$actualMamApplications = @($mobileAppProtection.conditions.applications.includeApplications)
if ($actualMamApplications.Count -ne $expectedMamApplications.Count -or
    @($expectedMamApplications | Where-Object { $_ -notin $actualMamApplications }).Count -gt 0 -or
    $mobileAppProtection.grantControls.builtInControls -notcontains 'compliantApplication') {
    $errors.Add('CA300 target-resource scope does not match Office 365 plus the declared protected resource IDs.')
}

$insiderRiskPolicy = $policies | Where-Object displayName -eq 'MSP-CA402-InsiderRisk-Elevated-Block'
if (@($insiderRiskPolicy.conditions.users.excludeGroups).Count -ne 4 -or
    $insiderRiskPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
    $insiderRiskPolicy.conditions.users.excludeGroups -notcontains $mfaExceptionGroupId -or
    $insiderRiskPolicy.conditions.users.excludeGroups -notcontains $resourceAccountsGroupId -or
    $insiderRiskPolicy.conditions.users.excludeGroups -notcontains ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-InsiderRisk').id) {
    $errors.Add('CA402 must exclude temporary user-based service accounts from user-scoped insider-risk enforcement.')
}

$registrationLocationGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-RegistrationLocation').id
$adminLocationGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-AdminLocation').id
$registrationLocationPolicy = $policies | Where-Object displayName -eq 'MSP-CA009-Registration-Block-Outside-TrustedLocations'
$adminLocationPolicy = $policies | Where-Object displayName -eq 'MSP-CA103-Admins-Block-Outside-TrustedLocations'
$mfaExceptionLocationPolicy = $policies | Where-Object displayName -eq 'MSP-CA600-MFAExceptionAccounts-Block-Outside-TrustedLocations'
if ($registrationLocationGroupId -notin @($registrationLocationPolicy.conditions.users.excludeGroups) -or
    $registrationLocationGroupId -in @($adminLocationPolicy.conditions.users.excludeGroups) -or
    $registrationLocationGroupId -in @($mfaExceptionLocationPolicy.conditions.users.excludeGroups)) {
    $errors.Add('The CA009 registration-location exception must be dedicated to CA009.')
}
if ($adminLocationGroupId -notin @($adminLocationPolicy.conditions.users.excludeGroups) -or
    $adminLocationGroupId -in @($registrationLocationPolicy.conditions.users.excludeGroups) -or
    $adminLocationGroupId -in @($mfaExceptionLocationPolicy.conditions.users.excludeGroups)) {
    $errors.Add('The CA103 administrator-location exception must be dedicated to CA103.')
}
foreach ($policy in $policies) {
    if ($registrationLocationGroupId -in @($policy.conditions.users.excludeGroups) -and
        $policy.displayName -ne 'MSP-CA009-Registration-Block-Outside-TrustedLocations') {
        $errors.Add("$($policy.displayName) reuses the CA009 registration-location exception.")
    }
    if ($adminLocationGroupId -in @($policy.conditions.users.excludeGroups) -and
        $policy.displayName -ne 'MSP-CA103-Admins-Block-Outside-TrustedLocations') {
        $errors.Add("$($policy.displayName) reuses the CA103 administrator-location exception.")
    }
}
if (@($mfaExceptionLocationPolicy.conditions.users.excludeGroups).Count -ne 1 -or
    $mfaExceptionLocationPolicy.conditions.users.excludeGroups -notcontains $emergencyGroupId -or
    $mfaExceptionLocationPolicy.conditions.users.includeGroups -notcontains $mfaExceptionGroupId) {
    $errors.Add('CA600 must constrain MFA-exception accounts without a bypass group other than emergency access.')
}

$deviceComplianceGroupId = ($groups | Where-Object displayName -eq 'MSP-CA-Exclude-DeviceCompliance').id
$deviceComplianceOwners = @(
    'MSP-CA102-Admins-Require-CompliantDevice'
    'MSP-CA302-Windows-Require-CompliantDevice'
    'MSP-CA303-macOS-Require-CompliantDevice'
    'MSP-CA304-Managed-iOS-Require-CompliantDevice'
    'MSP-CA305-Managed-Android-Require-CompliantDevice'
    'MSP-CA306-Linux-Require-CompliantDevice'
)
foreach ($policy in $policies) {
    if ($deviceComplianceGroupId -in @($policy.conditions.users.excludeGroups) -and $policy.displayName -notin $deviceComplianceOwners) {
        $errors.Add("$($policy.displayName) reuses the device-compliance exception outside its intended scope.")
    }
}

$tokenPolicy = $policies | Where-Object displayName -eq 'MSP-CA307-Windows-Require-TokenProtection'
$requiredTokenResources = @(
    '00000002-0000-0ff1-ce00-000000000000'
    '00000003-0000-0ff1-ce00-000000000000'
    'cc15fd57-2c6c-4117-a88c-83b1d56b4bbe'
)
$expectedTokenResources = @($requiredTokenResources) + @($extensionTokenResourceIds)
foreach ($resource in $expectedTokenResources) {
    if ($resource -notin @($tokenPolicy.conditions.applications.includeApplications)) {
        $errors.Add("Windows token protection is missing supported resource $resource.")
    }
}
if (@($tokenPolicy.conditions.applications.includeApplications).Count -ne $expectedTokenResources.Count -or
    @($tokenPolicy.conditions.applications.includeApplications | Where-Object { $_ -notin $expectedTokenResources }).Count -gt 0 -or
    $tokenPolicy.conditions.applications.includeApplications -contains 'Office365' -or
    $tokenPolicy.conditions.clientAppTypes -contains 'browser' -or
    -not $tokenPolicy.sessionControls.secureSignInSession.isEnabled) {
    $errors.Add('Windows token-protection scope is unsafe or incomplete.')
}

$riskRemediation = $policies | Where-Object displayName -eq 'MSP-CA401-Risk-User-High-Require-Remediation'
if ($riskRemediation.conditions.userRiskLevels -notcontains 'high' -or
    @($riskRemediation.grantControls.builtInControls).Count -ne 1 -or
    $riskRemediation.grantControls.builtInControls -notcontains 'riskRemediation' -or
    $riskRemediation.grantControls.operator -ne 'AND' -or
    $riskRemediation.grantControls.authenticationStrength.id -ne '00000000-0000-0000-0000-000000000002' -or
    $riskRemediation.conditions.applications.includeApplications -notcontains 'All' -or
    @($riskRemediation.conditions.applications.excludeApplications).Count -ne 0 -or
    $null -ne $riskRemediation.conditions.platforms -or
    $null -ne $riskRemediation.conditions.locations -or
    $null -ne $riskRemediation.conditions.devices -or
    $null -ne $riskRemediation.conditions.authenticationFlows -or
    $riskRemediation.sessionControls.signInFrequency.frequencyInterval -ne 'everyTime' -or
    $riskRemediation.conditions.PSObject.Properties.Name -contains 'signInRiskLevels') {
    $errors.Add('High user-risk policy must use a separate high-risk remediation control.')
}

foreach ($workloadPolicy in $policies | Where-Object displayName -Like 'MSP-CA5*') {
    if ($workloadPolicy.conditions.clientApplications.includeServicePrincipals -notcontains 'ServicePrincipalsInMyTenant') {
        $errors.Add("Workload policy lacks the portable tenant-owned service-principal selector: $($workloadPolicy.displayName)")
    }
}

if (-not (Test-Path -LiteralPath $packagePath)) {
    $errors.Add('Config\PolicyPackages.psd1 is missing.')
}
else {
    $packageManifest = Import-PowerShellDataFile -LiteralPath $packagePath
    if ($packageManifest.SchemaVersion -ne '5.2') {
        $errors.Add("Unsupported PolicyPackages.psd1 SchemaVersion: $($packageManifest.SchemaVersion)")
    }
    $packages = @($packageManifest.Packages)
    if ($packages.Count -ne 6) {
        $errors.Add("Expected six activation packages but found $($packages.Count).")
    }
    $expectedPackageNames = @(
        'SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1'
        'SHOOTHILL-CA-02-Privileged-Endpoint-and-App-Protection'
        'SHOOTHILL-CA-03-Identity-Protection-P2'
        'SHOOTHILL-CA-04-Workload-Identity-Premium'
        'SHOOTHILL-CA-05-Defender-and-Purview-Advanced'
        'SHOOTHILL-CA-06-Restricted-Guest-Access'
    )
    foreach ($expectedName in $expectedPackageNames) {
        if ($expectedName -notin @($packages.Name)) {
            $errors.Add("Required activation package is missing or renamed: $expectedName")
        }
    }

    $corePackage = $packages | Where-Object Name -eq 'SHOOTHILL-CA-01-Core-Identity-and-External-Access-P1'
    foreach ($requiredCorePolicy in @(
        'MSP-CA006-Global-Block-AuthenticationTransfer'
        'MSP-CA009-Registration-Block-Outside-TrustedLocations'
        'MSP-CA010-InternalUsers-TrustedLocation-Session-Hardening'
        'MSP-CA011-Global-Block-Outside-AllowedCountries'
        'MSP-CA012-InternalUsers-UntrustedLocation-Session-Hardening'
        'MSP-CA013-Travellers-Block-Outside-AllowedAndTravelCountries'
        'MSP-CA103-Admins-Block-Outside-TrustedLocations'
        'MSP-CA600-MFAExceptionAccounts-Block-Outside-TrustedLocations'
        'MSP-CA601-ResourceAccounts-Block-Outside-TrustedLocations'
    )) {
        if ($requiredCorePolicy -notin @($corePackage.Policies)) {
            $errors.Add("Core package is missing foundational policy: $requiredCorePolicy")
        }
    }

    $protectionPackage = $packages | Where-Object Name -eq 'SHOOTHILL-CA-02-Privileged-Endpoint-and-App-Protection'
    foreach ($requiredProtectionPolicy in @(
        'MSP-CA110-HighValueUsers-Require-PhishingResistantMFA'
        'MSP-CA111-HighValueUsers-Browser-Require-CompliantDevice'
    )) {
        if ($requiredProtectionPolicy -notin @($protectionPackage.Policies)) {
            $errors.Add("Protection package is missing high-value-user policy: $requiredProtectionPolicy")
        }
    }

    $standardPackages = @($packages | Where-Object PromotionTrack -eq 'Standard')
    $guestPackage = $packages | Where-Object Name -eq 'SHOOTHILL-CA-06-Restricted-Guest-Access'
    if (@($guestPackage.Policies).Count -ne 1 -or $guestPackage.Policies -notcontains 'MSP-CA203-Guests-Block-NonOffice365-Apps') {
        $errors.Add('CA203 must sit alone in the optional Restricted Guest Access package so Core never confines guests by default.')
    }

    if ($standardPackages.Count -ne 6 -or
        @($corePackage.Policies) -notcontains 'MSP-CA011-Global-Block-Outside-AllowedCountries') {
        $errors.Add('CA011 must be included in the standard Core P1 package.')
    }

    foreach ($package in $packages) {
        if (-not $package.Name -or -not $package.PromotionTrack -or -not $package.Purpose -or -not $package.ReadinessGate -or @($package.Policies).Count -eq 0) {
            $errors.Add('Each package needs a descriptive name, promotion track, purpose, readiness gate, and at least one policy.')
        }
        if ($package.PromotionTrack -ne 'Standard') {
            $errors.Add("Unsupported package promotion track '$($package.PromotionTrack)' in $($package.Name)")
        }
    }

    $packagedPolicies = @($packages | ForEach-Object { @($_.Policies) })
    foreach ($duplicate in $packagedPolicies | Group-Object | Where-Object Count -gt 1) {
        $errors.Add("Policy is assigned to more than one package: $($duplicate.Name)")
    }
    foreach ($policy in $policies) {
        if ($policy.displayName -notin $packagedPolicies) {
            $errors.Add("Policy is not assigned to a package: $($policy.displayName)")
        }
    }
    foreach ($policyName in $packagedPolicies) {
        if ($policyName -notin @($policies.displayName)) {
            $errors.Add("Package contains a missing or retired policy: $policyName")
        }
    }
}

if ($errors.Count -gt 0) {
    # Not Write-Error: under $ErrorActionPreference = 'Stop' it terminates on the first message.
    foreach ($message in $errors) {
        [Console]::Error.WriteLine("FAIL: $message")
    }
    [Console]::Error.WriteLine("$($errors.Count) validation error(s).")
    exit 1
}

Write-Output "PASS: 39 production policies (all Report-only), 23 groups, six standard packages with Core country and travel restriction, emergency-access exclusion on every user-scoped policy, resource-account parity, safe CIPP layout, and validated Microsoft dependencies."
