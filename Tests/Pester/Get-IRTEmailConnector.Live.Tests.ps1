#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Live tests for Get-IRTEmailConnector.

.DESCRIPTION
    These tests require an active Exchange Online session established by Connect-IRT.
    Get-IRTEmailConnector gets the tenant's inbound and outbound mail connectors and
    writes them to a workbook, with one worksheet for each direction. Nothing is mocked
    except Write-IRT: the workbook is really written, into a folder under TestDrive,
    and read back.

    The test compares each worksheet with what Get-InboundConnector and
    Get-OutboundConnector return when called directly. A direction with no connectors
    has no worksheet, and the comparison then expects no rows. It also checks that
    sender domains, which Exchange returns as 'smtp:contoso.com;1', are written as
    plain domains.

    The test tenant has one disabled inbound and one disabled outbound connector that
    use only reserved test domains (example.com, example.net, example.org).

    Write-IRT is mocked to print every message, and Error-level messages fail the test.

    Prerequisites:
      - Connect-IRT must have completed (Exchange session active). Tests.ps1 runs
        Connect-IRT.Tests.ps1 first and only proceeds here on success.
#>

InModuleScope M365IncidentResponseTools {

    Describe 'Get-IRTEmailConnector (live)' -Tag 'live', 'integration' {

        BeforeAll {
            if (-not ($Global:IRT_Session -and $Global:IRT_Session.Exchange)) {
                throw ('Get-IRTEmailConnector online tests require an active Exchange ' +
                    'Online session. Ensure Connect-IRT ran successfully first.')
            }

            # Print every message rather than hiding it, and fail on Error-level ones.
            Mock Write-IRT { Write-Host "[$Level] $Message" }
            Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                throw "Write-IRT error: $Message"
            }

            $script:Inbound = @(Get-InboundConnector -ErrorAction Stop)
            $script:Outbound = @(Get-OutboundConnector -ErrorAction Stop)

            # Get-IRTEmailConnector writes into the current folder
            $script:OutDir = Join-Path -Path $TestDrive -ChildPath 'EmailConnectors'
            $null = New-Item -ItemType Directory -Path $script:OutDir
            Push-Location -Path $script:OutDir
            try {
                Get-IRTEmailConnector -Open $false -Xml $false
            }
            finally {
                Pop-Location
            }

            $script:Workbook = Get-ChildItem -Path $script:OutDir -Filter '*.xlsx'
            $script:SheetNames = @()
            if ($script:Workbook) {
                $script:SheetNames = @(
                    Get-ExcelSheetInfo -Path $script:Workbook.FullName |
                        ForEach-Object { $_.Name }
                )
            }

            # rows of one worksheet; none when the worksheet was not written
            function Get-SheetRow {
                param([string] $WorksheetName)
                if ($WorksheetName -notin $script:SheetNames) { return }
                # row 1 is the title
                $ImportParams = @{
                    Path          = $script:Workbook.FullName
                    WorksheetName = $WorksheetName
                    StartRow      = 2
                }
                Import-Excel @ImportParams
            }
            $script:InboundRows = @(Get-SheetRow -WorksheetName 'InboundConnectors')
            $script:OutboundRows = @(Get-SheetRow -WorksheetName 'OutboundConnectors')
        }

        It 'writes a workbook only when the tenant has connectors' {
            $HasConnectors = ($script:Inbound.Count + $script:Outbound.Count) -gt 0
            [bool]$script:Workbook | Should -Be $HasConnectors
        }

        # joined, so a direction with no connectors compares '' with ''
        It 'writes every inbound connector' {
            $Written = @($script:InboundRows | ForEach-Object { "$($_.Name)" } | Sort-Object)
            $Expected = @($script:Inbound | ForEach-Object { "$($_.Name)" } | Sort-Object)
            ($Written -join ' | ') | Should -Be ($Expected -join ' | ')
        }

        It 'writes every outbound connector' {
            $Written = @($script:OutboundRows | ForEach-Object { "$($_.Name)" } | Sort-Object)
            $Expected = @($script:Outbound | ForEach-Object { "$($_.Name)" } | Sort-Object)
            ($Written -join ' | ') | Should -Be ($Expected -join ' | ')
        }

        # Exchange returns sender domains as 'smtp:contoso.com;1'. This fails if it
        # changes to a form the function does not turn into a plain domain.
        It 'writes sender domains as plain domains' {
            $Raw = @($script:InboundRows | Where-Object { $_.SenderDomains -match 'smtp:|;\d' })
            $Raw | Should -BeNullOrEmpty
        }
    }
}
