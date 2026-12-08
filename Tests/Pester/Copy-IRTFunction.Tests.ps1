#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Offline tests for Copy-IRTFunction.

.DESCRIPTION
    The copied functions are pasted onto servers that do not have the module, and
    usually do not have PSFramework. Copy-IRTFunction is run once with Set-Clipboard,
    Format-Powershell, and Write-IRT mocked, and the copied script is parsed.

    'finds every function in its list'
        A renamed or deleted function is left out with only a warning.

    'copies every module function the copied functions call'
        Get-LocalAdSyncService and Get-IRTClipboardSearch were left out, so a pasted
        Disable-IRTAdUser failed with CommandNotFoundException.

    'copies no function that uses PSFramework'
        Get-LocalAdSyncService and Get-IRTClipboardSearch imported PSFramework, which
        fails on servers without it.

    'lists every public function it copies, and no private helper'
        The copied script ends by printing the commands it made available. Private
        helpers are copied so the public functions work, but users do not call them.

    'Copy-IRTFunction pasted script' (integration)
        The copied script, with the real Format-Powershell, is run in a new
        PowerShell session that does not have the module. It must run without
        errors and print the list of commands.
#>

InModuleScope M365IncidentResponseTools {

    Describe 'Copy-IRTFunction' -Tag 'unit' {

        BeforeAll {
            Mock Format-Powershell { $Content }
            Mock Set-Clipboard { $script:CopiedScript = $Value }
            Mock Write-IRT { }

            Copy-IRTFunction

            $Ast = [System.Management.Automation.Language.Parser]::ParseInput(
                $script:CopiedScript, [ref] $null, [ref] $null)
            $script:Defined = $Ast.FindAll({
                    param($Node)
                    $Node -is [System.Management.Automation.Language.FunctionDefinitionAst]
                }, $true).Name
            $script:Commands = $Ast.FindAll({
                    param($Node)
                    $Node -is [System.Management.Automation.Language.CommandAst]
                }, $true)
            $script:TopLevel = $Ast.EndBlock.Statements
        }

        AfterAll {
            Remove-Variable -Name 'CopiedScript' -Scope 'Script' -ErrorAction Ignore
        }

        It 'finds every function in its list' {
            $InvokeParams = @{
                CommandName     = 'Write-IRT'
                ParameterFilter = { $Level -eq 'Warn' }
                Times           = 0
                Exactly         = $true
                Scope           = 'Describe'
            }
            Should -Invoke @InvokeParams
        }

        It 'copies every module function the copied functions call' -Tag 'regression' {
            $ModuleFunctions = (Get-ChildItem -Path 'Function:' |
                    Where-Object ModuleName -EQ 'M365IncidentResponseTools').Name
            $ModuleAliases = @{}
            foreach ($Alias in Get-Alias) {
                if ($ModuleFunctions -contains $Alias.Definition) {
                    $ModuleAliases[$Alias.Name] = $Alias.Definition
                }
            }

            $Missing = foreach ($Cmd in $script:Commands) {
                $Name = $Cmd.GetCommandName()
                if (-not $Name) { continue }
                if ($ModuleAliases[$Name]) { $Name = $ModuleAliases[$Name] }
                if ($ModuleFunctions -contains $Name -and $script:Defined -notcontains $Name) {
                    $Name
                }
            }
            $Missing | Select-Object -Unique | Should -BeNullOrEmpty
        }

        It 'copies no function that uses PSFramework' -Tag 'regression' {
            $PsfCommands = (Get-Command -Module 'PSFramework').Name
            $Found = foreach ($Cmd in $script:Commands) {
                $Name = $Cmd.GetCommandName()
                if ($PsfCommands -contains $Name) {
                    $Name
                    continue
                }
                $PsfArgs = $Cmd.CommandElements | Select-Object -Skip 1 | Where-Object {
                    $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] -and
                    $_.Value -eq 'PSFramework'
                }
                if ($PsfArgs) { "$Name PSFramework" }
            }
            $Found | Select-Object -Unique | Should -BeNullOrEmpty
        }

        It 'lists every public function it copies, and no private helper' {
            $Exported = (Get-Module -Name 'M365IncidentResponseTools').ExportedFunctions.Keys
            $Public = $script:Defined | Where-Object { $Exported -contains $_ } | Sort-Object
            $Expected = @('Commands available:') + @($Public | ForEach-Object { "  $_" })

            # the text of each top-level Write-IRT call, which runs when the script is pasted
            $Printed = foreach ($Statement in $script:TopLevel) {
                if ($Statement -isnot [System.Management.Automation.Language.PipelineAst]) {
                    continue
                }
                $Cmd = $Statement.PipelineElements[0]
                if ($Cmd -isnot [System.Management.Automation.Language.CommandAst]) {
                    continue
                }
                if ($Cmd.GetCommandName() -eq 'Write-IRT') {
                    $Cmd.CommandElements[1].Value
                }
            }
            $Printed | Should -Be $Expected
        }
    }

    Describe 'Copy-IRTFunction pasted script' -Tag 'integration' {

        BeforeAll {
            Mock Set-Clipboard { $script:PastedScript = $Value }
            Mock Write-IRT { }

            Copy-IRTFunction

            # a new session, so the module and its functions are not loaded
            $PowerShell = [powershell]::Create()
            try {
                $null = $PowerShell.AddScript($script:PastedScript).Invoke()
                $script:PasteErrors = @($PowerShell.Streams.Error)
                $script:Printed = @(
                    $PowerShell.Streams.Information | ForEach-Object { $_.MessageData.Message }
                )
            }
            finally {
                $PowerShell.Dispose()
            }
        }

        AfterAll {
            $Names = 'PastedScript', 'PasteErrors', 'Printed'
            Remove-Variable -Name $Names -Scope 'Script' -ErrorAction Ignore
        }

        It 'runs without errors in a session without the module' {
            $script:PasteErrors | Should -BeNullOrEmpty
        }

        It 'prints every public function it defined' {
            $Ast = [System.Management.Automation.Language.Parser]::ParseInput(
                $script:PastedScript, [ref] $null, [ref] $null)
            $Defined = $Ast.FindAll({
                    param($Node)
                    $Node -is [System.Management.Automation.Language.FunctionDefinitionAst]
                }, $true).Name
            $Exported = (Get-Module -Name 'M365IncidentResponseTools').ExportedFunctions.Keys
            $Public = $Defined | Where-Object { $Exported -contains $_ } | Sort-Object
            $Expected = @('Commands available:') + @($Public | ForEach-Object { "  $_" })

            $script:Printed | Should -Be $Expected
        }
    }
}
