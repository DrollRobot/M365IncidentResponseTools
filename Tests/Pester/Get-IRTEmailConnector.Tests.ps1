#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Offline tests for Get-IRTEmailConnector.

.DESCRIPTION
    Get-IRTEmailConnector gets the tenant's inbound and outbound mail connectors and
    writes them to one workbook, with a worksheet for each direction. A direction with
    no connectors is normal: it gets an Info message and no worksheet. With no
    connectors at all, no workbook is written. A failed lookup is reported as an error,
    and the other direction is still exported.

    How each connector becomes a row is covered by the Build-EmailConnectorRow tests.
    These tests cover which worksheets are written, with which connectors, and the
    messages around them.

    The Exchange cmdlets are replaced by global stubs and mocked inside the module. The
    ImportExcel cmdlets are mocked too, so nothing is written to disk. ImportExcel must
    be available; it is loaded when Tests.ps1 imports the module manifest, and the mocks
    take its real parameters. Export-Excel is mocked to record each row
    and the worksheet it was written to. Write-IRT is mocked to print every message.
    Error-level messages fail the test, except where a test expects one and captures it
    instead.
#>

BeforeAll {
    # stubs exist only so Mock has a command to replace
    function global:Get-InboundConnector {
        [CmdletBinding()] param()
    }
    function global:Get-OutboundConnector {
        [CmdletBinding()] param()
    }
    function global:Get-AcceptedDomain {
        [CmdletBinding()] param()
    }
}

AfterAll {
    'Get-InboundConnector', 'Get-OutboundConnector', 'Get-AcceptedDomain' |
        ForEach-Object { Remove-Item -Path "Function:\$_" -ErrorAction Ignore }
}

InModuleScope M365IncidentResponseTools {

    Describe 'Get-IRTEmailConnector' -Tag 'unit' {

        BeforeAll {
            # mocks every context needs; each context calls this in its own BeforeAll
            function Initialize-ConnectorMock {
                Mock Update-IRTToken { }
                Mock Import-IRTModule { }
                Mock Write-PSFMessage { }
                Mock Export-Clixml { }
                Mock Get-AcceptedDomain {
                    [pscustomobject]@{ DomainName = 'contoso.com'; Default = $true }
                }
                # An empty package in memory, never saved. The mocked Export-Excel adds
                # no worksheets to it, so the formatting step is skipped. Mocks take the
                # real ImportExcel parameter types, so this must be a real package.
                Mock Open-ExcelPackage { [OfficeOpenXml.ExcelPackage]::new() }
                Mock Close-ExcelPackage { }

                $script:Exported = [System.Collections.Generic.List[object]]::new()
                Mock Export-Excel {
                    $script:Exported.Add([pscustomobject]@{
                            Sheet = $WorksheetName
                            Name  = $InputObject.Name
                        })
                }
            }
        }

        Context 'with inbound and outbound connectors' {

            BeforeAll {
                Initialize-ConnectorMock

                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                Mock Get-InboundConnector {
                    [pscustomobject]@{ Name = 'Inbound One' }
                    [pscustomobject]@{ Name = 'Inbound Two' }
                }
                Mock Get-OutboundConnector { [pscustomobject]@{ Name = 'Outbound One' } }

                Get-IRTEmailConnector -Open $false -Xml $false

                $script:InboundRows = @(
                    $script:Exported | Where-Object { $_.Sheet -eq 'InboundConnectors' } |
                        ForEach-Object { $_.Name } | Sort-Object
                )
                $script:OutboundRows = @(
                    $script:Exported | Where-Object { $_.Sheet -eq 'OutboundConnectors' } |
                        ForEach-Object { $_.Name }
                )
            }

            It 'writes every inbound connector to the inbound worksheet' {
                $script:InboundRows | Should -Be @('Inbound One', 'Inbound Two')
            }

            It 'writes every outbound connector to the outbound worksheet' {
                $script:OutboundRows | Should -Be @('Outbound One')
            }

            It 'writes both worksheets to one workbook, named after the tenant domain' {
                $InvokeParams = @{
                    CommandName     = 'Open-ExcelPackage'
                    ParameterFilter = {
                        (Split-Path -Path $Path -Leaf) -like 'EmailConnectors_contoso_*.xlsx'
                    }
                    Times           = 1
                    Exactly         = $true
                    Scope           = 'Context'
                }
                Should -Invoke @InvokeParams
            }

            It 'saves the workbook' {
                Should -Invoke Close-ExcelPackage -Times 1 -Exactly -Scope Context
            }

            It 'does not write raw XML when -Xml is off' {
                Should -Invoke Export-Clixml -Times 0 -Exactly -Scope Context
            }
        }

        Context 'with -Xml' {

            BeforeAll {
                Initialize-ConnectorMock
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Get-InboundConnector { [pscustomobject]@{ Name = 'Inbound One' } }
                Mock Get-OutboundConnector { [pscustomobject]@{ Name = 'Outbound One' } }

                Get-IRTEmailConnector -Open $false -Xml $true
            }

            It 'writes the raw connectors to XML' {
                $InvokeParams = @{
                    CommandName     = 'Export-Clixml'
                    ParameterFilter = {
                        (Split-Path -Path $Path -Leaf) -like 'EmailConnectors_Raw_contoso_*.xml'
                    }
                    Scope           = 'Context'
                }
                Should -Invoke @InvokeParams
            }
        }

        Context 'with no connectors' {

            BeforeAll {
                Initialize-ConnectorMock
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Get-InboundConnector { }
                Mock Get-OutboundConnector { }

                Get-IRTEmailConnector -Open $false -Xml $false
            }

            # the mock sees no -Level when the caller relies on the Info default
            It 'reports each direction with an Info message' {
                foreach ($Label in 'inbound', 'outbound') {
                    $InvokeParams = @{
                        CommandName     = 'Write-IRT'
                        ParameterFilter = {
                            $Message -eq "No ${Label} connectors found." -and
                            $Level -notin 'Warn', 'Error'
                        }
                        Times           = 1
                        Exactly         = $true
                        Scope           = 'Context'
                    }
                    Should -Invoke @InvokeParams
                }
            }

            It 'does not warn or report an error' {
                $InvokeParams = @{
                    CommandName     = 'Write-IRT'
                    ParameterFilter = { $Level -in 'Warn', 'Error' }
                    Times           = 0
                    Exactly         = $true
                    Scope           = 'Context'
                }
                Should -Invoke @InvokeParams
            }

            It 'writes no workbook' {
                Should -Invoke Open-ExcelPackage -Times 0 -Exactly -Scope Context
                Should -Invoke Export-Excel -Times 0 -Exactly -Scope Context
            }
        }

        Context 'when one lookup fails' {

            BeforeAll {
                Initialize-ConnectorMock
                Mock Get-InboundConnector { throw 'Access denied' }
                Mock Get-OutboundConnector { [pscustomobject]@{ Name = 'Outbound One' } }

                # print every message; collect Error-level ones for the tests to check
                $script:Errors = [System.Collections.Generic.List[string]]::new()
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    $script:Errors.Add($Message)
                }

                Get-IRTEmailConnector -Open $false -Xml $false
            }

            It 'reports the failed lookup as an error' {
                $script:Errors.Count | Should -Be 1
                $script:Errors[0] | Should -Be 'Failed to get inbound connectors: Access denied'
            }

            It 'still exports the other direction' {
                @($script:Exported | ForEach-Object { $_.Sheet } | Sort-Object -Unique) |
                    Should -Be @('OutboundConnectors')
            }
        }
    }
}
