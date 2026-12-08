function Remove-IRTServicePrincipal {
    <#
    .SYNOPSIS
    Deletes service principals (enterprise apps), and their app registrations when the app
    is registered in this tenant. Requires the user to type each name to confirm.

    .DESCRIPTION
    For each service principal, reads its current properties from Graph, then looks for an
    app registration with the same app ID in this tenant. The service principal is deleted
    first (Remove-MgServicePrincipal), then the app registration if one was found
    (Remove-MgApplication). Deleting an app registration stops the app from working in
    every other tenant that uses it.

    Entra keeps deleted service principals and app registrations in deleted items for 30
    days. They can be restored during that time.

    Before any deletion, the function shows the service principal's name, object ID, app
    ID, type, owner tenant, and app registration. The user must then type the name exactly
    to proceed. Use -Force to skip this prompt, for example in automated remediation
    scripts. -WhatIf and -Confirm are also supported.

    A service principal owned by a Microsoft tenant (listed in
    Data\AppOwnerOrganizationId.csv) belongs to one of Microsoft's own apps. Deleting one
    can break Microsoft 365 services for the whole tenant. For these, the function shows
    extra warnings, asks for the name, then asks the user to type DELETE MICROSOFT APP.
    -Force does not skip either prompt for a Microsoft-owned app.

    Falls back to the service principals selected with Find-IRTServicePrincipal, in
    $Global:IRT_ServicePrincipalObjects, when no -ServicePrincipalObject is passed.

    Needs the Application.ReadWrite.All Graph permission, which Connect-IRT requests, and
    the Application Administrator or Cloud Application Administrator role.

    .PARAMETER ServicePrincipalObject
    One or more service principal objects, as returned by Find-IRTServicePrincipal. Only
    the Id is used; every other property is read again from Graph. Falls back to
    $Global:IRT_ServicePrincipalObjects if omitted.

    .PARAMETER Force
    Skip the name confirmation prompt. Does not apply to Microsoft-owned apps. The
    SupportsShouldProcess gate (-WhatIf / -Confirm) still applies.

    .EXAMPLE
    ```powershell
    Find-IRTServicePrincipal MyApp
    Remove-IRTServicePrincipal
    ```
    Find a service principal by name, then delete it. Prompts for the name before deleting.

    .EXAMPLE
    ```powershell
    Remove-IRTServicePrincipal -ServicePrincipalObject $SP
    ```
    Delete a specific service principal object passed directly.

    .EXAMPLE
    ```powershell
    Remove-IRTServicePrincipal -Force -WhatIf
    ```
    Show what would be deleted, without the name prompt and without deleting anything.

    .OUTPUTS
    None. Output is written to the console.

    .NOTES
    Version: 1.0.0
    #>
    [Alias(
        # ServicePrincipal
        'Remove-IRTServicePrincipals',
        'Remove-ServicePrincipal', 'Remove-ServicePrincipals',
        'RemoveIRTServicePrincipal', 'RemoveIRTServicePrincipals',
        'RemoveServicePrincipal', 'RemoveServicePrincipals',
        'DeleteServicePrincipal', 'DeleteServicePrincipals',
        # SP
        'Remove-IRTSP', 'Remove-IRTSPs',
        'Remove-SP', 'Remove-SPs',
        'RemoveIRTSP', 'RemoveIRTSPs',
        'RemoveSP', 'RemoveSPs',
        'DeleteSP', 'DeleteSPs',
        # EnterpriseApplication
        'Remove-IRTEnterpriseApplication', 'Remove-IRTEnterpriseApplications',
        'Remove-EnterpriseApplication', 'Remove-EnterpriseApplications',
        'RemoveIRTEnterpriseApplication', 'RemoveIRTEnterpriseApplications',
        'RemoveEnterpriseApplication', 'RemoveEnterpriseApplications',
        'DeleteEnterpriseApplication', 'DeleteEnterpriseApplications'
    )]
    [CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
    param(
        [Parameter( Position = 0 )]
        [Alias('ServicePrincipalObjects')]
        [psobject[]] $ServicePrincipalObject,

        [switch] $Force
    )

    begin {
        Update-IRTToken -Service 'Graph'
        Import-IRTModule -Name 'Microsoft.Graph.Applications', 'PSFramework'
        $FunctionName = $MyInvocation.MyCommand.Name

        # if not passed directly, find global
        if ( -not $ServicePrincipalObject -or $ServicePrincipalObject.Count -eq 0 ) {
            $ScriptSPObjects = @( Get-GlobalServicePrincipalObject )
            if ( -not $ScriptSPObjects -or $ScriptSPObjects.Count -eq 0 ) {
                throw "No service principal objects passed or found in global variables."
            }
        }
        else {
            $ScriptSPObjects = $ServicePrincipalObject
        }

        # tenant IDs that own Microsoft's own apps
        $ModuleRoot = $MyInvocation.MyCommand.Module.ModuleBase
        $OwnerCsvParams = @{
            Path      = $ModuleRoot
            ChildPath = 'Data\AppOwnerOrganizationId.csv'
        }
        $OwnerCsvPath = Join-Path @OwnerCsvParams
        $MicrosoftTenantIds = @(
            Import-Csv -Path $OwnerCsvPath -ErrorAction Stop |
                Where-Object { $_.DisplayName -eq 'Microsoft' } |
                ForEach-Object { $_.AppOwnerOrganizationId }
        )
        # without this list, a Microsoft-owned app would get no extra warning
        if ( $MicrosoftTenantIds.Count -eq 0 ) {
            throw "No Microsoft tenant IDs found in $OwnerCsvPath."
        }

        # variables
        $GetProperties = @(
            'appDisplayName'
            'appId'
            'appOwnerOrganizationId'
            'displayName'
            'id'
            'servicePrincipalType'
        )
        $MicrosoftPhrase = 'DELETE MICROSOFT APP'

        Write-PSFMessage -Level 8 -Message (
            "${FunctionName}: Delete $($ScriptSPObjects.Count) service principal(s). " +
            "Microsoft tenant IDs: $($MicrosoftTenantIds -join ', ')")
    }

    process {

        foreach ( $ScriptSPObject in $ScriptSPObjects ) {

            $SpId = $ScriptSPObject.Id
            if ( -not $SpId ) {
                $InputName = if ( $ScriptSPObject.AppDisplayName ) {
                    $ScriptSPObject.AppDisplayName
                }
                else {
                    $ScriptSPObject.DisplayName
                }
                Write-IRT "No object ID for: $InputName. Skipping." -Level Warn
                continue
            }

            # read the service principal again, so the checks below use current values
            Write-PSFMessage -Level 8 -Message "${FunctionName}: Get-MgServicePrincipal $SpId"
            $GetParams = @{
                ServicePrincipalId = $SpId
                Property           = $GetProperties
                ErrorAction        = 'Stop'
            }
            try {
                $Sp = Get-MgServicePrincipal @GetParams
            }
            catch {
                $Msg = "Failed to get service principal ${SpId}: $($_.Exception.Message)"
                Write-IRT $Msg -Level Error
                continue
            }

            $SpName = @( $Sp.AppDisplayName, $Sp.DisplayName, $Sp.Id ) |
                Where-Object { $_ } |
                Select-Object -First 1
            $IsMicrosoftApp = $Sp.AppOwnerOrganizationId -in $MicrosoftTenantIds

            # find the app registration; Graph returns one only if it is in this tenant
            $App = $null
            if ( $Sp.AppId ) {
                Write-PSFMessage -Level 8 -Message (
                    "${FunctionName}: Get-MgApplication appId eq '$($Sp.AppId)'")
                $AppParams = @{
                    Filter      = "appId eq '$($Sp.AppId)'"
                    Property    = 'id', 'appId', 'displayName'
                    ErrorAction = 'Stop'
                }
                try {
                    $App = Get-MgApplication @AppParams | Select-Object -First 1
                }
                catch {
                    $Msg = "Failed to look up the app registration for ${SpName}: " +
                    "$($_.Exception.Message) Skipping."
                    Write-IRT $Msg -Level Error
                    continue
                }
            }
            Write-PSFMessage -Level 8 -Message (
                "${FunctionName}: ${SpId} Microsoft=${IsMicrosoftApp} " +
                "AppRegistration=$($App.Id)")

            $OwnerText = if ( $IsMicrosoftApp ) {
                "$($Sp.AppOwnerOrganizationId) (Microsoft)"
            }
            else {
                $Sp.AppOwnerOrganizationId
            }
            $AppText = if ( $App ) {
                "$($App.DisplayName) ($($App.Id))"
            }
            else {
                '(not registered in this tenant)'
            }

            Write-IRT ''
            Write-IRT 'Service principal to delete:' -Level Warn
            Write-IRT "  Display Name     : $SpName"
            Write-IRT "  Object ID        : $($Sp.Id)"
            Write-IRT "  App ID           : $($Sp.AppId)"
            Write-IRT "  Type             : $($Sp.ServicePrincipalType)"
            Write-IRT "  Owner Tenant     : $OwnerText"
            Write-IRT "  App Registration : $AppText"
            Write-IRT ''

            if ( $App ) {
                Write-IRT 'The app registration will also be deleted.' -Level Warn
                $Msg = 'If other tenants use this app, it stops working in those tenants.'
                Write-IRT $Msg -Level Warn
                Write-IRT ''
            }

            if ( $IsMicrosoftApp ) {
                Write-IRT '!!! THIS SERVICE PRINCIPAL BELONGS TO A MICROSOFT APP !!!' -Level Warn
                Write-IRT ('Deleting it can break sign-in, mail, or other Microsoft 365 ' +
                    'services for every user in the tenant.') -Level Warn
                $Msg = 'Do not delete it unless you know the tenant does not need it.'
                Write-IRT $Msg -Level Warn
                Write-IRT ''
            }

            # --- manual name confirmation (unless -Force; always for Microsoft apps) ---
            if ( -not $Force -or $IsMicrosoftApp ) {

                $Confirmation = Read-Host ('Type the service principal name exactly to ' +
                    'confirm deletion (or press Enter to skip)')
                if ( $Confirmation -ne $SpName ) {
                    Write-IRT "Confirmation did not match '$SpName'. Skipping." -Level Warn
                    continue
                }
            }

            # --- second confirmation for Microsoft apps (never skipped) ---
            if ( $IsMicrosoftApp ) {

                Write-IRT ''
                Write-IRT "LAST WARNING: $SpName is a Microsoft app." -Level Warn
                Write-IRT ('Deleting it can break Microsoft 365 services for every user in ' +
                    'the tenant.') -Level Warn
                $Confirmation = Read-Host ("Type $MicrosoftPhrase to delete this Microsoft " +
                    'app (or press Enter to skip)')
                if ( $Confirmation -cne $MicrosoftPhrase ) {
                    $Msg = "Confirmation did not match '$MicrosoftPhrase'. Skipping."
                    Write-IRT $Msg -Level Warn
                    continue
                }
            }

            # --- SupportsShouldProcess gate (-WhatIf / -Confirm) ---
            $Action = if ( $App ) {
                'Delete service principal and app registration'
            }
            else {
                'Delete service principal'
            }
            if ( -not $PSCmdlet.ShouldProcess($SpName, $Action) ) {
                continue
            }

            # delete the service principal first, then its app registration
            Write-IRT "Deleting service principal: $SpName"
            Write-PSFMessage -Level 8 -Message (
                "${FunctionName}: Remove-MgServicePrincipal $($Sp.Id)")
            $RemoveSpParams = @{
                ServicePrincipalId = $Sp.Id
                ErrorAction        = 'Stop'
            }
            try {
                Remove-MgServicePrincipal @RemoveSpParams
            }
            catch {
                $Msg = "Failed to delete service principal ${SpName}: $($_.Exception.Message)"
                Write-IRT $Msg -Level Error
                continue
            }
            Write-IRT 'Service principal deleted.'

            if ( $App ) {
                Write-IRT "Deleting app registration: $($App.DisplayName)"
                Write-PSFMessage -Level 8 -Message (
                    "${FunctionName}: Remove-MgApplication $($App.Id)")
                $RemoveAppParams = @{
                    ApplicationId = $App.Id
                    ErrorAction   = 'Stop'
                }
                try {
                    Remove-MgApplication @RemoveAppParams
                }
                catch {
                    $Msg = "Failed to delete app registration $($App.DisplayName): " +
                    "$($_.Exception.Message)"
                    Write-IRT $Msg -Level Error
                    continue
                }
                Write-IRT 'App registration deleted.'
            }

            Write-IRT 'Deleted objects can be restored from Entra deleted items for 30 days.'
        }

        Write-IRT ''
    }
}
