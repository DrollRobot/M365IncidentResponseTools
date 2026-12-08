function Copy-IRTFunction {
    <#
    .SYNOPSIS
    Copies IRT helper functions to the clipboard for use on remote machines.

    .DESCRIPTION
    Retrieves function definitions from the loaded module in memory and
    concatenates them into a single pasteable script, then sends the result
    to the clipboard via Set-Clipboard.

    A bootstrap block that initialises $Global:IRT_Config (using the current
    session's color preferences as defaults) is prepended automatically.

    The default set includes:
      - Write-IRT, Get-RandomPassword, Get-YesNo
      - All On-Prem AD functions

    Use -FunctionName to include additional functions beyond the default set.

    When pasted, the script ends by printing the commands it made available: the
    module's public functions, and any functions from outside the module.
    The module's private helpers are copied, but not listed.

    .PARAMETER FunctionName
    One or more additional function names to include beyond the default set.
    Accepts pipeline input.

    .EXAMPLE
    ```powershell
    Copy-IRTFunction
    ```

    Copies the default set of IRT helper functions to the clipboard.

    .EXAMPLE
    ```powershell
    Copy-IRTFunction -FunctionName 'Get-IRTMessageTrace'
    ```

    Copies the default set plus Get-IRTMessageTrace.

    .EXAMPLE
    ```powershell
    'Get-IRTInboxRule', 'Get-IRTMessageTrace' | Copy-IRTFunction
    ```

    Copies the default set plus both named functions via the pipeline.

    .OUTPUTS
    None. Output is sent to the clipboard.

    .NOTES
    Version: 2.0.4
    2.0.4 - The pasted script lists the commands it made available.

    #>
    [Alias(
        'Copy-IRTFunctions', 'CopyIRTFunctions', 'CopyIRTFunction', 'IRTFunction', 'IRTFunctions')]
    [CmdletBinding()]
    param (
        [Parameter(Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('Name')]
        [string[]] $FunctionName
    )

    begin {
        $DefaultFunctions = @(
            # Core helpers
            'Write-IRT'
            'Get-RandomPassword'
            'Format-Tree'
            'Get-YesNo'
            'Get-IRTClipboardSearch'
            # On-prem AD functions
            'Disable-IRTAdUser'
            'Enable-IRTAdUser'
            'Find-IRTAdDevice'
            'Find-IRTAdOu'
            'Find-IRTAdUser'
            'Find-IRTDomainController'
            'Get-IRTAdAdminUser'
            'Get-AdGlobalUserObject'
            'Get-LocalAdSyncService'
            'Get-TargetDomainController'
            'Import-AdSyncModule'
            'Import-IRTModule'
            'Push-AdReplication'
            'Push-IRTAdSync'
            'Push-RemoteAdSync'
            'Reset-IRTAdUserPassword'
            'Set-AdUserEnabled'
            'Show-IRTAdDevice'
            'Show-IRTAdOus'
            'Show-IRTAdUser'
            'Test-AdAvailable'
        )

        $Queue = [System.Collections.Generic.List[string]]::new()
        foreach ($F in $DefaultFunctions) { $Queue.Add($F) }
    }

    process {
        foreach ($F in $FunctionName) {
            if ($Queue -notcontains $F) { $Queue.Add($F) }
        }
    }

    end {
        # Resolve current color values (or fallbacks) at copy-time so the pasted
        # code carries the user's preferences onto the remote machine.
        $infoColor = if ($Global:IRT_Config?.InfoColor) {
            $Global:IRT_Config.InfoColor
        } else { 'DarkCyan' }
        $warnColor = if ($Global:IRT_Config?.WarnColor) {
            $Global:IRT_Config.WarnColor
        } else { 'Yellow' }
        $errorColor = if ($Global:IRT_Config?.ErrorColor) {
            $Global:IRT_Config.ErrorColor
        } else { 'Red' }

        $Bootstrap = @"
if (-not `$Global:IRT_Config) {
    `$Global:IRT_Config = [PSCustomObject]@{
        InfoColor  = '$infoColor'
        WarnColor  = '$warnColor'
        ErrorColor = '$errorColor'
    }
}
"@

        $Builder = [System.Text.StringBuilder]::new()
        $null = $Builder.AppendLine($Bootstrap)

        $Resolved = 0
        $ListedCommands = [System.Collections.Generic.List[string]]::new()
        foreach ($Name in $Queue) {
            $GcParams = @{
                Name        = $Name
                CommandType = 'Function'
                ErrorAction = 'SilentlyContinue'
            }
            $Cmd = Get-Command @GcParams
            if (-not $Cmd) {
                Write-IRT "Function not found in session: $Name" -Level Warn
                continue
            }
            $null = $Builder.AppendLine("function $Name {")
            $null = $Builder.AppendLine($Cmd.Definition)
            $null = $Builder.AppendLine('}')
            $null = $Builder.AppendLine()
            $Resolved++

            # list the commands users call: functions from outside the module, and the
            # module's public functions. Leave out the module's private helpers.
            $IsPublic = -not $Cmd.Module -or $Cmd.Module.ExportedFunctions.ContainsKey($Cmd.Name)
            if ($IsPublic) { $ListedCommands.Add($Cmd.Name) }
        }

        if ($Resolved -eq 0) {
            Write-IRT 'No functions could be resolved.' -Level Warn
            return
        }

        $M365ToAdMap = [ordered]@{
            'Find-IRTUser'          = 'Find-IRTAdUser'
            'Show-IRTUser'          = 'Show-IRTAdUser'
            'Enable-IRTUser'        = 'Enable-IRTAdUser'
            'Disable-IRTUser'       = 'Disable-IRTAdUser'
            'Reset-IRTUserPassword' = 'Reset-IRTAdUserPassword'
            'Find-IRTDevice'        = 'Find-IRTAdDevice'
            'Show-IRTDevice'        = 'Show-IRTAdDevice'
        }

        $AliasLines = [System.Collections.Generic.List[string]]::new()
        foreach ($M365Func in $M365ToAdMap.Keys) {
            $AdFunc = $M365ToAdMap[$M365Func]
            if ($Queue -notcontains $AdFunc) { continue }
            $M365Aliases = Get-Alias -Definition $M365Func -ErrorAction SilentlyContinue
            foreach ($A in $M365Aliases) {
                $AliasLines.Add(
                    "Set-Alias -Name '$($A.Name)' -Value '$AdFunc' -Scope Global -Force"
                )
            }
        }

        if ($AliasLines.Count -gt 0) {
            $null = $Builder.AppendLine($AliasLines -join '; ')
        }

        $FmtParams = @{
            Content    = $Builder.ToString()
            Script     = $true
            Comments   = $true
            EmptyLines = $true
            Whitespace = $true
        }
        $Formatted = Format-Powershell @FmtParams

        # Format-Powershell collapses repeated spaces, which would remove the indent
        # before each command name, so the list is added after formatting.
        if ($ListedCommands.Count -gt 0) {
            $Message = "Listing $($ListedCommands.Count) command(s) in the copied script."
            Write-PSFMessage -Level 8 -Message $Message
            $CodeGen = [System.Management.Automation.Language.CodeGeneration]
            $ListLines = [System.Collections.Generic.List[string]]::new()
            $ListLines.Add("Write-IRT 'Commands available:' -NoFunctionName")
            foreach ($CommandName in ($ListedCommands | Sort-Object)) {
                $Escaped = $CodeGen::EscapeSingleQuotedStringContent($CommandName)
                $ListLines.Add("Write-IRT '  $Escaped' -NoFunctionName")
            }
            $Formatted = $Formatted + "`n" + ($ListLines -join "`n")
        }

        Set-Clipboard -Value $Formatted
        Write-IRT "Copied $Resolved function(s) to clipboard."
    }
}
