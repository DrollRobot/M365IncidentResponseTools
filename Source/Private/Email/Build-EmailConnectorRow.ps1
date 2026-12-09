function Build-EmailConnectorRow {
    <#
    .SYNOPSIS
    Converts Exchange Online mail connectors into rows for the Get-IRTEmailConnector
    spreadsheet.

    .DESCRIPTION
    Pure transformation (no I/O, no Exchange calls). Sorts the connectors by when they
    last changed, newest first. Each row starts with a Raw column that holds the full
    connector as JSON, followed by the properties named in -Property, in that order. The
    property order of the returned objects is the spreadsheet column order.

    Values are changed for the spreadsheet as follows:
        WhenCreated, WhenChanged - taken from the UTC copies (WhenCreatedUTC,
                                   WhenChangedUTC) and converted to local time
        SenderDomains            - Exchange returns each domain as an address space:
                                   'smtp:contoso.com;1' is the address type, the domain,
                                   and a routing cost. Only the domain is kept. A value
                                   in any other form is kept unchanged.
        Lists                    - joined into one comma-separated cell, because a
                                   spreadsheet cell holds one value

    .PARAMETER Connector
    The connectors, as returned by Get-InboundConnector or Get-OutboundConnector.

    .PARAMETER Property
    The connector properties to put in the row, in column order.

    .EXAMPLE
    ```powershell
    $Rows = Build-EmailConnectorRow -Connector (Get-InboundConnector) -Property 'Name'
    ```
    Builds one row per inbound connector, with a Raw column and a Name column.

    .OUTPUTS
    System.Collections.Generic.List[PSCustomObject]
    #>
    [OutputType([System.Collections.Generic.List[PSCustomObject]])]
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [psobject[]] $Connector,

        [Parameter(Mandatory)]
        [string[]] $Property
    )

    $DateProperties = @( 'WhenCreated', 'WhenChanged' )

    # most recently changed first
    $Sorted = $Connector | Sort-Object -Property 'WhenChangedUTC' -Descending

    $Rows = [System.Collections.Generic.List[PSCustomObject]]::new()
    foreach ( $Item in $Sorted ) {

        $Row = [ordered]@{
            Raw = $Item | ConvertTo-Json -Depth 10
        }
        foreach ( $Name in $Property ) {

            if ( $Name -in $DateProperties ) {
                # the UTC copy converts to local time correctly
                $Utc = $Item."${Name}UTC"
                $Value = if ( $Utc ) { ( [datetime]$Utc ).ToLocalTime() } else { $Item.$Name }
            }
            else {
                $Value = $Item.$Name
            }

            if ( $Name -eq 'SenderDomains' -and $null -ne $Value ) {
                $Value = @( $Value | ForEach-Object { "$_" -replace '^smtp:(.+);\d+$', '$1' } )
            }

            $IsList = $Value -is [System.Collections.IEnumerable] -and $Value -isnot [string]
            if ( $IsList ) {
                $Value = @( $Value ) -join ', '
            }

            $Row[$Name] = $Value
        }
        $Rows.Add( [pscustomobject]$Row )
    }

    Write-PSFMessage -Level 8 -Message (
        "$($MyInvocation.MyCommand.Name): Built $($Rows.Count) row(s) with " +
        "$($Property.Count + 1) column(s)")
    return $Rows
}
