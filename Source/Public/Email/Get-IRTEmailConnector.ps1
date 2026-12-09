function Get-IRTEmailConnector {
    <#
    .SYNOPSIS
    Exports the tenant's inbound and outbound mail connectors to a spreadsheet.

    .DESCRIPTION
    Gets every inbound and outbound mail connector in the tenant from Exchange Online
    (Get-InboundConnector and Get-OutboundConnector) and writes them to an Excel
    workbook, with one worksheet for each direction. Connectors are set for the whole
    tenant, so this function takes no user.

    Inbound connectors control mail that partners or on-premises servers send into the
    tenant. Outbound connectors control where the tenant sends mail. An attacker with
    admin access can add a connector to send spam through the tenant, or to send the
    tenant's mail through their own server.

    Each worksheet lists the most recently changed connector first. The first column,
    Raw, holds the full connector as JSON. The other columns are the connector properties
    most useful in an investigation. Created and changed dates are in local time.
    Properties with several values, such as domains, are written as one comma-separated
    cell. Sender domains are written as plain domains (contoso.com), without the address
    type and routing cost Exchange stores with them (smtp:contoso.com;1).

    A direction with no connectors gets an Info message and no worksheet, because many
    tenants have none. When neither direction has connectors, no workbook is written. A
    failed lookup is reported as an error, and the other direction is still exported.

    The workbook is written to the current directory as
    EmailConnectors_<domain>_<date>.xlsx. Requires an active Exchange Online connection.

    .PARAMETER Open
    Open the Excel file immediately after export. Defaults to IRT_Config.OpenSpreadsheets.

    .PARAMETER Xml
    Export the raw connector objects to a .xml file alongside the workbook.
    Defaults to IRT_Config.ExportXml.

    .PARAMETER TableStyle
    Excel table style. Defaults to IRT_Config.ExcelTableStyle.

    .PARAMETER Font
    Worksheet font. Defaults to IRT_Config.ExcelFont.

    .EXAMPLE
    ```powershell
    Get-IRTEmailConnector
    ```
    Exports the tenant's mail connectors to a spreadsheet. The workbook opens if the
    OpenSpreadsheets setting is on.

    .EXAMPLE
    ```powershell
    Get-IRTEmailConnector -Open $false -Xml $true
    ```
    Writes the spreadsheet and a raw XML file without opening the workbook.

    .OUTPUTS
    None. Results are exported to an Excel workbook.

    .NOTES
    Version: 1.0.0
    #>
    [Alias('EmailConnector', 'EmailConnectors')]
    [CmdletBinding()]
    param (
        [boolean] $Open = [bool]$Global:IRT_Config.OpenSpreadsheets,
        [boolean] $Xml = $Global:IRT_Config.ExportXml,
        [string] $TableStyle = $Global:IRT_Config.ExcelTableStyle,
        [string] $Font = $Global:IRT_Config.ExcelFont
    )

    begin {
        Update-IRTToken -Service 'Exchange'
        Import-IRTModule -Name 'ExchangeOnlineManagement', 'ImportExcel', 'PSFramework'

        $FunctionName = $MyInvocation.MyCommand.Name
        $Stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
        $CurrentPath = (Get-Location).Path

        # file names and titles
        $FileNamePrefix = 'EmailConnectors'
        $FileNameDate = (Get-Date).ToString('yy-MM-dd_HH-mm')
        $TitleDate = (Get-Date).ToString('M/d/yy h:mmtt').ToLower()

        # columns
        $DateHeaders = @( 'WhenCreated', 'WhenChanged' )
        $DateNumberFormat = 'm/d/yyyy h:mm:ss AM/PM'
        $RawColumnWidth = 8
        $DateColumnWidth = 22
        # long columns, such as comments and domain lists, are capped and wrapped
        $MaxColumnWidth = 60

        # first columns on both worksheets
        $CommonProperties = @(
            'Name'
            'Enabled'
            'WhenCreated'
            'WhenChanged'
            'ConnectorType'
            'ConnectorSource'
            'Comment'
        )
        $InboundProperties = @(
            # which senders the connector applies to
            'SenderDomains'
            'SenderIPAddresses'
            'AssociatedAcceptedDomains'
            # how strictly the connector checks that mail comes from those senders
            'RestrictDomainsToIPAddresses'
            'RestrictDomainsToCertificate'
            'RequireTls'
            'TlsSenderCertificateName'
            # mail treated as coming from inside the organization
            'TreatMessagesAsInternal'
            'CloudServicesMailEnabled'
            # IP addresses spam filtering skips when it looks for a message's real source
            'EFSkipIPs'
            'EFSkipLastIP'
            'EFUsers'
            'TrustedOrganizations'
        )
        $OutboundProperties = @(
            # which mail uses the connector
            'RecipientDomains'
            'AllAcceptedDomains'
            'IsTransportRuleScoped'
            # where the mail is sent
            'UseMXRecord'
            'SmartHosts'
            # whether the connection is encrypted and the receiving server is checked
            'TlsSettings'
            'TlsDomain'
            'RouteAllMessagesViaOnPremises'
            'SenderRewritingEnabled'
            'CloudServicesMailEnabled'
            'IsValidated'
            'LastValidationTimestamp'
        )
        $Directions = @(
            @{
                Label         = 'inbound'
                Command       = 'Get-InboundConnector'
                WorksheetName = 'InboundConnectors'
                Title         = 'Inbound connectors'
                Properties    = $CommonProperties + $InboundProperties
            }
            @{
                Label         = 'outbound'
                Command       = 'Get-OutboundConnector'
                WorksheetName = 'OutboundConnectors'
                Title         = 'Outbound connectors'
                Properties    = $CommonProperties + $OutboundProperties
            }
        )
    }

    process {

        #region GET CONNECTORS
        $Sheets = [System.Collections.Generic.List[hashtable]]::new()
        $AllConnectors = [System.Collections.Generic.List[object]]::new()
        foreach ( $Direction in $Directions ) {

            $Label = $Direction.Label
            $Command = $Direction.Command

            $Elapsed = $Stopwatch.Elapsed.ToString('mm\:ss\.fff')
            Write-PSFMessage -Level 8 -Message "${FunctionName}: ${Command} [${Elapsed}]"
            try {
                $Connectors = @( & $Command -ErrorAction Stop )
            }
            catch {
                $Msg = "Failed to get ${Label} connectors: $($_.Exception.Message)"
                Write-IRT $Msg -Level Error
                continue
            }

            # many tenants have no connectors, so this is not a warning
            if ( $Connectors.Count -eq 0 ) {
                Write-IRT "No ${Label} connectors found."
                continue
            }
            Write-IRT "Retrieved $($Connectors.Count) ${Label} connector(s)."

            $AllConnectors.AddRange( $Connectors )
            $RowParams = @{
                Connector = $Connectors
                Property  = $Direction.Properties
            }
            $Sheets.Add(@{
                    WorksheetName = $Direction.WorksheetName
                    Title         = $Direction.Title
                    Rows          = @( Build-EmailConnectorRow @RowParams )
                })
        }

        # the messages above say why there is nothing to export
        if ( $Sheets.Count -eq 0 ) {
            Write-PSFMessage -Level 8 -Message "${FunctionName}: No connectors to export"
            return
        }

        #region FILE NAMES
        $Elapsed = $Stopwatch.Elapsed.ToString('mm\:ss\.fff')
        Write-PSFMessage -Level 8 -Message "${FunctionName}: Get-AcceptedDomain [${Elapsed}]"
        $DefaultDomain = Get-AcceptedDomain | Where-Object { $_.Default -eq $true }
        $DomainName = $DefaultDomain.DomainName -split '\.' | Select-Object -First 1
        $ExcelFileName = "${FileNamePrefix}_${DomainName}_${FileNameDate}.xlsx"
        $ExcelOutputPath = Join-Path -Path $CurrentPath -ChildPath $ExcelFileName

        #region XML
        if ( $Xml ) {
            $XmlFileName = "${FileNamePrefix}_Raw_${DomainName}_${FileNameDate}.xml"
            $XmlOutputPath = Join-Path -Path $CurrentPath -ChildPath $XmlFileName
            Write-IRT "Saving raw connectors to: ${XmlFileName}"
            $AllConnectors | Export-Clixml -Depth 10 -Path $XmlOutputPath
        }

        #region EXPORT EXCEL
        $Package = Open-ExcelPackage -Path $ExcelOutputPath -Create
        foreach ( $Sheet in $Sheets ) {

            $WorksheetName = $Sheet.WorksheetName
            $Elapsed = $Stopwatch.Elapsed.ToString('mm\:ss\.fff')
            Write-PSFMessage -Level 8 -Message (
                "${FunctionName}: Export-Excel -> '${WorksheetName}', " +
                "$($Sheet.Rows.Count) row(s) [${Elapsed}]")

            # PassThru keeps the package open, so later worksheets go into the same file
            $ExcelParams = @{
                ExcelPackage          = $Package
                WorksheetName         = $WorksheetName
                Title                 = "$($Sheet.Title) for ${DomainName} as of ${TitleDate}."
                TableStyle            = $TableStyle
                AutoSize              = $true
                FreezeTopRow          = $true
                PassThru              = $true
                NoHyperLinkConversion = '*'
            }
            $null = $Sheet.Rows | Export-Excel @ExcelParams

            # formatting only runs when the worksheet was written
            $Worksheet = $Package.Workbook.Worksheets[$WorksheetName]
            if ( -not $Worksheet ) { continue }

            # table ranges
            $SheetStartColumn = $Worksheet.Dimension.Start.Column | Convert-DecimalToExcelColumn
            $SheetStartRow = $Worksheet.Dimension.Start.Row
            $TableStartColumn = (
                $Worksheet.Tables.Address | Select-Object -First 1
            ).Start.Column | Convert-DecimalToExcelColumn
            $TableStartRow = ( $Worksheet.Tables | Select-Object -First 1 ).Address.Start.Row + 1
            $EndColumn = $Worksheet.Dimension.End.Column | Convert-DecimalToExcelColumn
            $EndRow = $Worksheet.Dimension.End.Row
            $TableRange = "${TableStartColumn}${TableStartRow}:${EndColumn}${EndRow}"

            # column widths and date format
            foreach ( $TableColumn in $Worksheet.Tables[0].Columns ) {

                $ColumnId = $TableColumn.Id
                $ColumnLetter = $ColumnId | Convert-DecimalToExcelColumn
                if ( $TableColumn.Name -eq 'Raw' ) {
                    $Worksheet.Column($ColumnId).Width = $RawColumnWidth
                }
                elseif ( $TableColumn.Name -in $DateHeaders ) {
                    $Worksheet.Column($ColumnId).Width = $DateColumnWidth
                    $FmtParams = @{
                        Worksheet    = $Worksheet
                        Range        = "${ColumnLetter}:${ColumnLetter}"
                        NumberFormat = $DateNumberFormat
                    }
                    Set-ExcelRange @FmtParams
                }
                elseif ( $Worksheet.Column($ColumnId).Width -gt $MaxColumnWidth ) {
                    $Worksheet.Column($ColumnId).Width = $MaxColumnWidth
                    $WrapParams = @{
                        Worksheet = $Worksheet
                        Range     = "${ColumnLetter}${TableStartRow}:${ColumnLetter}${EndRow}"
                        WrapText  = $true
                    }
                    Set-ExcelRange @WrapParams
                }
            }

            # font
            $FontParams = @{
                Worksheet = $Worksheet
                Range     = "${SheetStartColumn}${SheetStartRow}:${EndColumn}${EndRow}"
                FontName  = $Font
            }
            Set-ExcelRange @FontParams

            # left border
            $BorderParams = @{
                Worksheet   = $Worksheet
                Range       = $TableRange
                BorderLeft  = 'Thin'
                BorderColor = 'Black'
            }
            Set-ExcelRange @BorderParams
        }

        #region SAVE
        $Elapsed = $Stopwatch.Elapsed.ToString('mm\:ss\.fff')
        Write-PSFMessage -Level 8 -Message "${FunctionName}: Close-ExcelPackage [${Elapsed}]"
        Write-IRT "Exporting to: ${ExcelFileName}"
        try {
            if ( $Open ) {
                Write-IRT "Opening Excel."
                Close-ExcelPackage -ExcelPackage $Package -Show
            }
            else {
                Close-ExcelPackage -ExcelPackage $Package
            }
        }
        catch {
            $Msg = "Could not save ${ExcelFileName}: $($_.Exception.Message) " +
            "The file may be open in Excel."
            Write-IRT $Msg -Level Error
        }
    }
}
