#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Live tests for Remove-IRTServicePrincipal.

.DESCRIPTION
    'Remove-IRTServicePrincipal Microsoft app check (live)'
        Reads the real Microsoft Graph service principal from the test tenant and passes
        it to Remove-IRTServicePrincipal with -Force and -WhatIf. Read-Host types the name
        at the name prompt and nothing at the Microsoft prompt, so the function skips the
        app. Remove-MgServicePrincipal and Remove-MgApplication are mocked to throw, so
        nothing can be deleted even if the function misbehaves. The test checks that the
        Microsoft tenant IDs in Data\AppOwnerOrganizationId.csv match a real Microsoft app,
        so the second prompt appears.

    'Remove-IRTServicePrincipal (live)'
        Changes the test tenant: registers a throwaway application with a service
        principal, then deletes both with Remove-IRTServicePrincipal. Runs only through
        '.\Tests.ps1 Destructive', after Tests\Confirm-RemoteDisposable.ps1 confirms the
        tenant is marked disposable. Read-Host types the application's name. AfterAll
        deletes the application if it is still there, then purges the application and
        the service principal from deleted items.

    Write-IRT is mocked to print every message, and Error-level messages fail the test.

    Prerequisites:
      - An active Graph session to the test tenant. PreTests.ps1 opens one. Registering
        and deleting the application need Application.ReadWrite.All, which Connect-IRT
        requests, and the Application Administrator or Cloud Application Administrator
        role.
#>

InModuleScope M365IncidentResponseTools {

    Describe 'Remove-IRTServicePrincipal Microsoft app check (live)' -Tag @(
        'live', 'integration'
    ) {

        BeforeAll {
            if (-not ($Global:IRT_Session -and $Global:IRT_Session.Graph)) {
                throw ('Service principal online tests require an active Graph ' +
                    'session. Ensure Connect-IRT ran successfully first.')
            }

            Import-IRTModule -Name 'Microsoft.Graph.Applications'

            $script:Phrase = 'DELETE MICROSOFT APP'
            $GraphAppId = '00000003-0000-0000-c000-000000000000'
            $GetParams = @{
                Filter      = "appId eq '$GraphAppId'"
                Property    = 'id', 'appDisplayName', 'displayName'
                ErrorAction = 'Stop'
            }
            $GraphSp = Get-MgServicePrincipal @GetParams | Select-Object -First 1
            if (-not $GraphSp) {
                throw 'The Microsoft Graph service principal was not found in the test tenant.'
            }
            $script:GraphSpName = if ($GraphSp.AppDisplayName) {
                $GraphSp.AppDisplayName
            } else {
                $GraphSp.DisplayName
            }

            # nothing may be deleted by this test
            Mock Remove-MgServicePrincipal { throw 'Remove-MgServicePrincipal must not run.' }
            Mock Remove-MgApplication { throw 'Remove-MgApplication must not run.' }

            Mock Read-Host { $script:GraphSpName }
            Mock Read-Host -ParameterFilter { $Prompt -like "*$script:Phrase*" } { '' }

            $script:Warnings = [System.Collections.Generic.List[string]]::new()
            Mock Write-IRT { Write-Host "[$Level] $Message" }
            Mock Write-IRT -ParameterFilter { $Level -eq 'Warn' } {
                Write-Host "[$Level] $Message"
                $script:Warnings.Add($Message)
            }
            Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                throw "Write-IRT error: $Message"
            }

            $SpObject = [pscustomobject]@{ Id = $GraphSp.Id }
            Remove-IRTServicePrincipal -ServicePrincipalObject $SpObject -Force -WhatIf
        }

        # the function ran in BeforeAll, so count calls across the Describe block
        It 'asks for the Microsoft phrase after the name' {
            $F = { $Prompt -like "*$script:Phrase*" }
            Should -Invoke Read-Host -Times 1 -Exactly -ParameterFilter $F -Scope Describe
        }

        It 'skips the app when the phrase is not typed' {
            $Expected = "Confirmation did not match '$script:Phrase'. Skipping."
            $script:Warnings | Should -Contain $Expected
            Should -Invoke Remove-MgServicePrincipal -Times 0 -Exactly -Scope Describe
            Should -Invoke Remove-MgApplication -Times 0 -Exactly -Scope Describe
        }
    }

    Describe 'Remove-IRTServicePrincipal (live)' -Tag @(
        'live', 'integration', 'destructive', 'remote'
    ) {

        BeforeAll {
            # InModuleScope makes $script: the module's scope, shared with other test
            # files. Clear these first, so AfterAll never deletes an object left over from
            # another file.
            $script:AppObjectId = $null
            $script:SpId = $null

            if (-not ($Global:IRT_Session -and $Global:IRT_Session.Graph)) {
                throw ('Service principal online tests require an active Graph ' +
                    'session. Ensure Connect-IRT ran successfully first.')
            }

            Import-IRTModule -Name 'Microsoft.Graph.Applications'

            # Returns the service principal with this object ID, or nothing once it is gone.
            function Get-TestServicePrincipal {
                param([Parameter(Mandatory)][string] $Id)
                $GetParams = @{
                    ServicePrincipalId = $Id
                    Property           = 'id'
                    ErrorAction        = 'Stop'
                }
                try {
                    Get-MgServicePrincipal @GetParams
                }
                catch {
                    if ("$_" -notmatch 'Request_ResourceNotFound') { throw }
                }
            }

            # Returns the application with this object ID, or nothing once it is gone.
            function Get-TestApplication {
                param([Parameter(Mandatory)][string] $Id)
                $GetParams = @{
                    ApplicationId = $Id
                    Property      = 'id'
                    ErrorAction   = 'Stop'
                }
                try {
                    Get-MgApplication @GetParams
                }
                catch {
                    if ("$_" -notmatch 'Request_ResourceNotFound') { throw }
                }
            }

            $script:TestName = "IRT-LIVE-TEST-$((New-Guid).Guid.Substring(0, 8))"
            $NewAppRequest = @{
                Method      = 'POST'
                Uri         = 'v1.0/applications'
                Body        = @{ displayName = $script:TestName } | ConvertTo-Json
                ContentType = 'application/json'
                ErrorAction = 'Stop'
            }
            $App = Invoke-MgGraphRequest @NewAppRequest
            $script:AppObjectId = $App.id
            Write-Host "Registered test application $($script:TestName) ($($script:AppObjectId))."

            $NewSpRequest = @{
                Method      = 'POST'
                Uri         = 'v1.0/servicePrincipals'
                Body        = @{ appId = $App.appId } | ConvertTo-Json
                ContentType = 'application/json'
                ErrorAction = 'Stop'
            }
            $script:SpId = (Invoke-MgGraphRequest @NewSpRequest).id

            # new objects can take a few seconds to show up; the function finds the
            # application by app ID, so wait for that lookup too
            $FindAppParams = @{
                Filter      = "appId eq '$($App.appId)'"
                Property    = 'id'
                ErrorAction = 'Stop'
            }
            $Sp = $null
            $FoundApp = $null
            for ($i = 0; $i -lt 12 -and -not ($Sp -and $FoundApp); $i++) {
                $Sp = Get-TestServicePrincipal -Id $script:SpId
                $FoundApp = Get-MgApplication @FindAppParams
                if (-not ($Sp -and $FoundApp)) { Start-Sleep -Seconds 5 }
            }
            if (-not ($Sp -and $FoundApp)) {
                throw "Test application $($script:AppObjectId) never became readable."
            }

            $SpObject = [pscustomobject]@{
                Id             = $script:SpId
                AppId          = $App.appId
                AppDisplayName = $script:TestName
                DisplayName    = $script:TestName
            }

            # Print every message rather than hiding it, and fail on Error-level ones.
            Mock Write-IRT { Write-Host "[$Level] $Message" }
            Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                throw "Write-IRT error: $Message"
            }
            Mock Read-Host { $script:TestName }

            Remove-IRTServicePrincipal -ServicePrincipalObject $SpObject -Confirm:$false

            # a deletion can take a few seconds to show up
            for ($i = 0; $i -lt 12; $i++) {
                $script:SpAfter = Get-TestServicePrincipal -Id $script:SpId
                $script:AppAfter = Get-TestApplication -Id $script:AppObjectId
                if (-not ($script:SpAfter -or $script:AppAfter)) { break }
                Start-Sleep -Seconds 5
            }
        }

        AfterAll {
            # Invoke-MgGraphRequest throws on a 404 even with -ErrorAction
            # SilentlyContinue. Each step catches its own error, so one missing object
            # does not stop the rest of the cleanup.
            function Remove-TestObject {
                [Diagnostics.CodeAnalysis.SuppressMessageAttribute(
                    'PSUseShouldProcessForStateChangingFunctions', '',
                    Justification = 'Test-only cleanup helper; ShouldProcess is not applicable.')]
                param([Parameter(Mandatory)][string] $Uri)
                $DeleteParams = @{
                    Method      = 'DELETE'
                    Uri         = $Uri
                    ErrorAction = 'Stop'
                }
                try {
                    $null = Invoke-MgGraphRequest @DeleteParams
                }
                catch {
                    # NotFound means the object is already gone
                    if ("$_" -notmatch 'NotFound') {
                        Write-Host "Cleanup of $Uri failed: $_"
                    }
                }
            }

            # the function under test normally deletes the application already
            if ($script:AppObjectId) {
                Remove-TestObject -Uri "v1.0/applications/$($script:AppObjectId)"
            }
            # deleted objects are kept for 30 days; purge them so the tenant stays clean
            foreach ($Id in @($script:AppObjectId, $script:SpId)) {
                if (-not $Id) { continue }
                Remove-TestObject -Uri "v1.0/directory/deletedItems/$Id"
            }
        }

        It 'deletes the service principal' {
            $script:SpAfter | Should -BeNullOrEmpty
        }

        It 'deletes the app registration' {
            $script:AppAfter | Should -BeNullOrEmpty
        }
    }
}
