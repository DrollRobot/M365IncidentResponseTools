#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Offline tests for Remove-IRTServicePrincipal.

.DESCRIPTION
    All tests are offline. The Graph cmdlets (Get-MgServicePrincipal, Get-MgApplication,
    Remove-MgServicePrincipal, Remove-MgApplication) are replaced by global stubs and
    mocked inside the module. Update-IRTToken, Import-IRTModule,
    Get-GlobalServicePrincipalObject, Write-IRT, and Read-Host are mocked. By default
    Read-Host types the name at the name prompt and DELETE MICROSOFT APP at the Microsoft
    prompt.

    Calls pass -Confirm:$false. The function has ConfirmImpact High, so without it
    ShouldProcess would stop at a confirmation prompt.

    The Microsoft-owned tests use f8cdef31-a31e-4b4a-93e4-5f571e91255a, a Microsoft tenant
    ID read from Data\AppOwnerOrganizationId.csv.

    'deletes the service principal, then its app registration, after the name is typed'
    'deletes only the service principal when no app registration is in this tenant'
        The app registration is found by app ID. It is deleted after the service
        principal, and only when Graph returns one.

    'skips the service principal when the typed name does not match'
    '-Force skips the name prompt'
        The name prompt guards each deletion unless -Force is passed.

    'asks for the name and the phrase for a Microsoft app, even with -Force'
    'skips a Microsoft app when the phrase does not match exactly'
        The owner tenant comes from Graph, not from the object passed in. A Microsoft app
        needs both prompts, and the phrase must match case.

    '-WhatIf deletes nothing'
        The SupportsShouldProcess gate still applies after the prompts.

    'falls back to the selected service principals when none are passed'
    'throws when no service principal is passed or selected'
    'skips an object with no ID'
        Mirrors Set-ServicePrincipalEnabled.

    'deletes nothing for a service principal whose app registration lookup fails'
    'keeps the app registration when the service principal delete fails, and moves on'
        A Graph error stops work on that service principal only.
#>

BeforeAll {
    # params exist only so Mock can bind them
    function global:Get-MgServicePrincipal {
        [CmdletBinding()]
        param([string] $ServicePrincipalId, [string[]] $Property)
        $null = $ServicePrincipalId, $Property
    }
    function global:Get-MgApplication {
        [CmdletBinding()]
        param([string] $Filter, [string[]] $Property)
        $null = $Filter, $Property
    }
    function global:Remove-MgServicePrincipal {
        [CmdletBinding()]
        param([string] $ServicePrincipalId)
        $null = $ServicePrincipalId
    }
    function global:Remove-MgApplication {
        [CmdletBinding()]
        param([string] $ApplicationId)
        $null = $ApplicationId
    }
}

AfterAll {
    $Stubs = @(
        'Get-MgServicePrincipal'
        'Get-MgApplication'
        'Remove-MgServicePrincipal'
        'Remove-MgApplication'
    )
    $Stubs | ForEach-Object { Remove-Item -Path "Function:\$_" -ErrorAction Ignore }
}

InModuleScope M365IncidentResponseTools {

    Describe 'Remove-IRTServicePrincipal' -Tag 'unit' {

        BeforeEach {
            $script:Sp = [pscustomobject]@{ Id = 'sp-1'; AppDisplayName = 'App One' }
            $script:Owner = 'tenant-other'
            $script:MicrosoftTenant = 'f8cdef31-a31e-4b4a-93e4-5f571e91255a'
            $script:Phrase = 'DELETE MICROSOFT APP'
            $script:Warnings = [System.Collections.Generic.List[string]]::new()
            $script:Errors = [System.Collections.Generic.List[string]]::new()
            $script:Deleted = [System.Collections.Generic.List[string]]::new()

            Mock Update-IRTToken { }
            Mock Import-IRTModule { }
            Mock Get-GlobalServicePrincipalObject { }
            Mock Get-MgServicePrincipal {
                [pscustomobject]@{
                    Id                     = $ServicePrincipalId
                    AppId                  = "app-$ServicePrincipalId"
                    AppDisplayName         = 'App One'
                    DisplayName            = 'App One'
                    AppOwnerOrganizationId = $script:Owner
                    ServicePrincipalType   = 'Application'
                }
            }
            Mock Get-MgApplication {
                $AppId = ($Filter -split "'")[1]
                [pscustomobject]@{ Id = "obj-$AppId"; AppId = $AppId; DisplayName = 'App One' }
            }
            # record deletions in order
            Mock Remove-MgServicePrincipal { $script:Deleted.Add("sp:$ServicePrincipalId") }
            Mock Remove-MgApplication { $script:Deleted.Add("app:$ApplicationId") }

            Mock Read-Host { 'App One' }
            Mock Read-Host -ParameterFilter { $Prompt -like "*$script:Phrase*" } {
                $script:Phrase
            }

            # print every message; collect Warn and Error-level ones for the tests to check
            Mock Write-IRT { Write-Host "[$Level] $Message" }
            Mock Write-IRT -ParameterFilter { $Level -eq 'Warn' } {
                $script:Warnings.Add($Message)
            }
            Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                $script:Errors.Add($Message)
            }
        }

        It 'deletes the service principal, then its app registration, after the name is typed' {
            Remove-IRTServicePrincipal -ServicePrincipalObject $script:Sp -Confirm:$false

            $script:Deleted | Should -Be @('sp:sp-1', 'app:obj-app-sp-1')
            $F = { $Filter -eq "appId eq 'app-sp-1'" }
            Should -Invoke Get-MgApplication -Times 1 -Exactly -ParameterFilter $F
            Should -Invoke Read-Host -Times 1 -Exactly
            $script:Errors | Should -HaveCount 0
        }

        It 'deletes only the service principal when no app registration is in this tenant' {
            Mock Get-MgApplication { }

            Remove-IRTServicePrincipal -ServicePrincipalObject $script:Sp -Confirm:$false

            $script:Deleted | Should -Be @('sp:sp-1')
            Should -Invoke Remove-MgApplication -Times 0 -Exactly
        }

        It 'skips the service principal when the typed name does not match' {
            Mock Read-Host { 'App Two' }

            Remove-IRTServicePrincipal -ServicePrincipalObject $script:Sp -Confirm:$false

            $script:Deleted | Should -HaveCount 0
            $script:Warnings | Should -Contain "Confirmation did not match 'App One'. Skipping."
        }

        It '-Force skips the name prompt' {
            Remove-IRTServicePrincipal -ServicePrincipalObject $script:Sp -Force -Confirm:$false

            Should -Invoke Read-Host -Times 0 -Exactly
            $script:Deleted | Should -Be @('sp:sp-1', 'app:obj-app-sp-1')
        }

        It 'asks for the name and the phrase for a Microsoft app, even with -Force' {
            $script:Owner = $script:MicrosoftTenant
            # the object passed in names another owner; the function must use Graph's value
            $Passed = [pscustomobject]@{
                Id                     = 'sp-1'
                AppDisplayName         = 'App One'
                AppOwnerOrganizationId = 'tenant-other'
            }
            Mock Get-MgApplication { }

            Remove-IRTServicePrincipal -ServicePrincipalObject $Passed -Force -Confirm:$false

            $PhraseFilter = { $Prompt -like "*$script:Phrase*" }
            $NameFilter = { $Prompt -like '*name*' }
            Should -Invoke Read-Host -Times 1 -Exactly -ParameterFilter $NameFilter
            Should -Invoke Read-Host -Times 1 -Exactly -ParameterFilter $PhraseFilter
            $script:Deleted | Should -Be @('sp:sp-1')
        }

        It 'skips a Microsoft app when the phrase does not match exactly' {
            $script:Owner = $script:MicrosoftTenant
            Mock Read-Host -ParameterFilter { $Prompt -like "*$script:Phrase*" } {
                $script:Phrase.ToLower()
            }

            Remove-IRTServicePrincipal -ServicePrincipalObject $script:Sp -Confirm:$false

            $script:Deleted | Should -HaveCount 0
            $Expected = "Confirmation did not match '$script:Phrase'. Skipping."
            $script:Warnings | Should -Contain $Expected
        }

        It '-WhatIf deletes nothing' {
            Remove-IRTServicePrincipal -ServicePrincipalObject $script:Sp -WhatIf

            $script:Deleted | Should -HaveCount 0
        }

        It 'falls back to the selected service principals when none are passed' {
            Mock Get-GlobalServicePrincipalObject {
                [pscustomobject]@{ Id = 'sp-2'; DisplayName = 'App Two' }
            }

            Remove-IRTServicePrincipal -Confirm:$false

            $script:Deleted | Should -Be @('sp:sp-2', 'app:obj-app-sp-2')
        }

        It 'throws when no service principal is passed or selected' {
            { Remove-IRTServicePrincipal -Confirm:$false } |
                Should -Throw '*No service principal objects*'
            $script:Deleted | Should -HaveCount 0
        }

        It 'skips an object with no ID' {
            $NoId = [pscustomobject]@{ Id = $null; DisplayName = 'Broken' }

            Remove-IRTServicePrincipal -ServicePrincipalObject $NoId -Confirm:$false

            Should -Invoke Get-MgServicePrincipal -Times 0 -Exactly
            $script:Deleted | Should -HaveCount 0
            $script:Warnings | Should -HaveCount 1
            $script:Warnings[0] | Should -BeLike '*Broken*'
        }

        It 'deletes nothing for a service principal whose app registration lookup fails' {
            Mock Get-MgApplication { throw 'Insufficient privileges' }

            Remove-IRTServicePrincipal -ServicePrincipalObject $script:Sp -Confirm:$false

            $script:Deleted | Should -HaveCount 0
            $script:Errors | Should -HaveCount 1
            $script:Errors[0] | Should -BeLike '*App One*Insufficient privileges*'
        }

        It 'keeps the app registration when the service principal delete fails, and moves on' {
            Mock Remove-MgServicePrincipal { throw 'Insufficient privileges' } -ParameterFilter {
                $ServicePrincipalId -eq 'sp-1'
            }
            $Second = [pscustomobject]@{ Id = 'sp-2'; AppDisplayName = 'App Two' }

            $RemoveParams = @{
                ServicePrincipalObject = $script:Sp, $Second
                Force                  = $true
                Confirm                = $false
            }
            Remove-IRTServicePrincipal @RemoveParams

            $script:Errors | Should -HaveCount 1
            $script:Errors[0] | Should -BeLike '*App One*Insufficient privileges*'
            $script:Deleted | Should -Be @('sp:sp-2', 'app:obj-app-sp-2')
        }
    }
}
