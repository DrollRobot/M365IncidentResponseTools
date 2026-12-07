#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Offline tests for Find-IRTAdUser and Get-AdGlobalUserObject.

.DESCRIPTION
    All tests are offline. Get-ADUser only exists on hosts with the ActiveDirectory module,
    so a thin global stub is created in BeforeAll and mocked. Test-AdAvailable, Write-IRT,
    and Format-Table are mocked. $Global:IRT_UserObject is saved before the tests and
    restored after them.

    Find-IRTAdUser used to report 'Multiple users found' and store no user when several
    searches each found one user. That error now applies only to a single search that
    finds more than one user. Every user found by a single-match search is stored.

    'stores every user when each search finds one user'
        Three searches, one user each: $Global:IRT_UserObject holds all three, and no
        error is written.

    'stores a single object when one search finds one user'
        One user is stored as a single object, not an array, so AD cmdlets can take it
        as -Identity.

    'reports a search that finds several users and keeps the other users'
        One search finds one user, another finds three: the first user is stored, and
        one error is written.

    'stores a user found by two searches once'
        Two searches match the same user: it is stored once and fetched once.

    'returns every user with -Script and sets no global'
        -Script returns the users and leaves $Global:IRT_UserObject unset.

    'returns each user in an array as one item'
    'returns a single user object as one item'
        Get-AdGlobalUserObject returns one list item per user.

    'Get-AdGlobalUserObject returns each user Find-IRTAdUser stored'
        Integration: the users Find-IRTAdUser stores are the users the on-prem AD
        functions get back from Get-AdGlobalUserObject.
#>

BeforeAll {
    # params exist only so Mock can bind/inspect them; reference them to satisfy
    # PSReviewUnusedParameter
    function global:Get-ADUser {
        param($Identity, $Filter, $Properties, $Server)
        $null = $Identity, $Filter, $Properties, $Server
    }

    $GetVariableParams = @{
        Name        = 'IRT_UserObject'
        Scope       = 'Global'
        ValueOnly   = $true
        ErrorAction = 'Ignore'
    }
    $script:OrigUserObject = Get-Variable @GetVariableParams
}

AfterAll {
    Remove-Item -Path 'Function:\Get-ADUser' -ErrorAction SilentlyContinue
    $Global:IRT_UserObject = $script:OrigUserObject
}

InModuleScope M365IncidentResponseTools {

    Describe 'Find-IRTAdUser and Get-AdGlobalUserObject' {

        BeforeAll {
            # searches that each match exactly one of the users below
            $script:SingleSearches = @('trubot', 'groversa', 'contosoadmin')
        }

        BeforeEach {
            $Global:IRT_UserObject = $null

            $script:Users = @(
                [pscustomobject]@{
                    DisplayName       = 'TruBot'
                    Enabled           = $true
                    Name              = 'TruBot'
                    ObjectGUID        = [guid] '11111111-1111-1111-1111-111111111111'
                    ProxyAddresses    = @('SMTP:TruBot@contoso.com')
                    SamAccountName    = 'TruBot'
                    UserPrincipalName = 'TruBot@contoso.com'
                }
                [pscustomobject]@{
                    DisplayName       = 'Savannah Grover'
                    Enabled           = $true
                    Name              = 'Savannah Grover'
                    ObjectGUID        = [guid] '22222222-2222-2222-2222-222222222222'
                    ProxyAddresses    = @('SMTP:Savannah.Grover@contoso.com')
                    SamAccountName    = 'Groversa'
                    UserPrincipalName = 'Savannah.Grover@contoso.com'
                }
                [pscustomobject]@{
                    DisplayName       = 'Contoso Domain Administrator'
                    Enabled           = $true
                    Name              = 'contosoadmin'
                    ObjectGUID        = [guid] '33333333-3333-3333-3333-333333333333'
                    ProxyAddresses    = @()
                    SamAccountName    = 'contosoadmin'
                    UserPrincipalName = 'contosoadmin@contoso.local'
                }
            )

            Mock Test-AdAvailable { $true }
            Mock Write-IRT { }
            Mock Format-Table { }

            # the user list Find-IRTAdUser searches
            Mock Get-ADUser { $script:Users } -ParameterFilter { $Filter }

            # the full object for one user; FullObject marks that this call returned it
            Mock Get-ADUser {
                [pscustomobject]@{
                    SamAccountName = $Identity.SamAccountName
                    ObjectGUID     = $Identity.ObjectGUID
                    FullObject     = $true
                }
            } -ParameterFilter { $Identity }
        }

        Context 'Find-IRTAdUser' -Tag 'unit' {

            It 'stores every user when each search finds one user' {
                Find-IRTAdUser -Search $script:SingleSearches

                $Stored = @($Global:IRT_UserObject)
                $Stored.Count | Should -Be 3
                $Stored.SamAccountName | Should -Be $script:Users.SamAccountName
                @($Stored | Where-Object FullObject).Count | Should -Be 3
                Should -Invoke Write-IRT -Times 0 -Exactly -ParameterFilter { $Level -eq 'Error' }
            }

            It 'stores a single object when one search finds one user' {
                Find-IRTAdUser -Search 'groversa'

                ($Global:IRT_UserObject -is [array]) | Should -BeFalse
                $Global:IRT_UserObject.SamAccountName | Should -Be 'Groversa'
            }

            It 'reports a search that finds several users and keeps the other users' {
                # 'contoso' is in every user's UserPrincipalName
                Find-IRTAdUser -Search 'groversa', 'contoso'

                @($Global:IRT_UserObject).SamAccountName | Should -Be 'Groversa'
                Should -Invoke Write-IRT -Times 1 -Exactly -ParameterFilter { $Level -eq 'Error' }
            }

            It 'stores a user found by two searches once' {
                Find-IRTAdUser -Search 'trubot', 'TruBot@contoso'

                @($Global:IRT_UserObject).SamAccountName | Should -Be 'TruBot'
                Should -Invoke Get-ADUser -Times 1 -Exactly -ParameterFilter { $Identity }
            }

            It 'returns every user with -Script and sets no global' {
                $Result = @(Find-IRTAdUser -Search $script:SingleSearches -Script)

                $Result.SamAccountName | Should -Be $script:Users.SamAccountName
                $Global:IRT_UserObject | Should -BeNullOrEmpty
            }
        }

        Context 'Get-AdGlobalUserObject' -Tag 'unit' {

            It 'returns each user in an array as one item' {
                $Global:IRT_UserObject = $script:Users

                $Result = @(Get-AdGlobalUserObject)

                $Result.Count | Should -Be 3
                $Result.SamAccountName | Should -Be $script:Users.SamAccountName
            }

            It 'returns a single user object as one item' {
                $Global:IRT_UserObject = $script:Users[0]

                $Result = @(Get-AdGlobalUserObject)

                $Result.Count | Should -Be 1
                $Result[0].SamAccountName | Should -Be 'TruBot'
            }
        }

        Context 'Find-IRTAdUser with Get-AdGlobalUserObject' -Tag 'integration' {

            It 'Get-AdGlobalUserObject returns each user Find-IRTAdUser stored' {
                Find-IRTAdUser -Search $script:SingleSearches

                $Result = @(Get-AdGlobalUserObject)

                $Result.Count | Should -Be 3
                $Result.SamAccountName | Should -Be $script:Users.SamAccountName
            }
        }
    }
}
