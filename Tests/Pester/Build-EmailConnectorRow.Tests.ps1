#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Offline tests for Build-EmailConnectorRow.

.DESCRIPTION
    Build-EmailConnectorRow turns mail connectors into spreadsheet rows for
    Get-IRTEmailConnector. Rows are sorted most recently changed first. Each row starts
    with the full connector as JSON, followed by the requested properties in order.
    Dates come from the UTC copies and are converted to local time. Lists are joined
    into one cell. Sender domains, which Exchange returns as 'smtp:contoso.com;1', are
    reduced to the domain.

    The function makes no calls outside the module, so only Write-PSFMessage is mocked.
#>

InModuleScope M365IncidentResponseTools {

    Describe 'Build-EmailConnectorRow' -Tag 'unit' {

        BeforeAll {
            Mock Write-PSFMessage { }

            $script:OldChange = [datetime]::new(2026, 1, 5, 9, 0, 0, [DateTimeKind]::Utc)
            $script:NewChange = [datetime]::new(2026, 11, 20, 14, 30, 0, [DateTimeKind]::Utc)
            $script:Domains = @(
                'one.example.com', 'two.example.com', 'three.example.com'
                'four.example.com', 'five.example.com', 'six.example.com'
            )

            # oldest change first, so the test can see them reordered
            $Connectors = @(
                [pscustomobject]@{
                    Name             = 'Old'
                    WhenCreatedUTC   = $script:OldChange
                    WhenChangedUTC   = $script:OldChange
                    RecipientDomains = $script:Domains
                }
                [pscustomobject]@{
                    Name           = 'New'
                    WhenCreatedUTC = $script:OldChange
                    WhenChangedUTC = $script:NewChange
                    # Exchange returns sender domains as 'type:domain;cost' text
                    SenderDomains  = @('smtp:example.com;1', 'smtp:*.example.net;1', 'other')
                }
            )
            $script:Property = @(
                'Name', 'WhenChanged', 'SenderDomains', 'RecipientDomains'
            )
            $script:Rows = @(
                Build-EmailConnectorRow -Connector $Connectors -Property $script:Property
            )
            $script:Old = $script:Rows | Where-Object { $_.Name -eq 'Old' }
            $script:New = $script:Rows | Where-Object { $_.Name -eq 'New' }
        }

        It 'returns one row per connector, most recently changed first' {
            @($script:Rows | ForEach-Object { $_.Name }) | Should -Be @('New', 'Old')
        }

        It 'puts Raw first, then the requested properties in order' {
            $script:Rows[0].PSObject.Properties.Name | Should -Be (@('Raw') + $script:Property)
        }

        It 'holds the full connector as JSON in Raw' {
            ($script:Old.Raw | ConvertFrom-Json).Name | Should -Be 'Old'
        }

        It 'converts dates from UTC to local time' {
            $script:Old.WhenChanged | Should -Be $script:OldChange.ToLocalTime()
        }

        It 'joins every value of a list into one cell' {
            $script:Old.RecipientDomains | Should -Be ($script:Domains -join ', ')
        }

        It 'reduces sender domains to the domain and keeps other forms unchanged' {
            $script:New.SenderDomains | Should -Be 'example.com, *.example.net, other'
        }

        It 'returns no rows for no connectors' {
            @(Build-EmailConnectorRow -Connector @() -Property 'Name') | Should -HaveCount 0
        }
    }
}
