---
document type: cmdlet
external help file: M365IncidentResponseTools-Help.xml
HelpUri: ''
Locale: en-US
Module Name: M365IncidentResponseTools
ms.date: 12/08/2026
PlatyPS schema version: 2024-05-01
title: Get-IRTEmailConnector
---

# Get-IRTEmailConnector

## SYNOPSIS

Exports the tenant's inbound and outbound mail connectors to a spreadsheet.

## SYNTAX

```
Get-IRTEmailConnector [[-Open] <bool>] [[-Xml] <bool>] [[-TableStyle] <string>] [[-Font] <string>]
 [<CommonParameters>]
```

## ALIASES

EmailConnector, EmailConnectors

## DESCRIPTION

Gets every inbound and outbound mail connector in the tenant from Exchange Online
(Get-InboundConnector and Get-OutboundConnector) and writes them to an Excel
workbook, with one worksheet for each direction.
Connectors are set for the whole
tenant, so this function takes no user.

Inbound connectors control mail that partners or on-premises servers send into the
tenant.
Outbound connectors control where the tenant sends mail.
An attacker with
admin access can add a connector to send spam through the tenant, or to send the
tenant's mail through their own server.

Each worksheet lists the most recently changed connector first.
The first column,
Raw, holds the full connector as JSON.
The other columns are the connector properties
most useful in an investigation.
Created and changed dates are in local time.
Properties with several values, such as domains, are written as one comma-separated
cell.
Sender domains are written as plain domains (contoso.com), without the address
type and routing cost Exchange stores with them (smtp:contoso.com;1).

A direction with no connectors gets an Info message and no worksheet, because many
tenants have none.
When neither direction has connectors, no workbook is written.
A
failed lookup is reported as an error, and the other direction is still exported.

The workbook is written to the current directory as
EmailConnectors_<domain>_<date>.xlsx.
Requires an active Exchange Online connection.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-IRTEmailConnector
```
Exports the tenant's mail connectors to a spreadsheet. The workbook opens if the
OpenSpreadsheets setting is on.

### EXAMPLE 2

```powershell
Get-IRTEmailConnector -Open $false -Xml $true
```
Writes the spreadsheet and a raw XML file without opening the workbook.

## PARAMETERS

### -Font

Worksheet font.
Defaults to IRT_Config.ExcelFont.

```yaml
Type: System.String
DefaultValue: $Global:IRT_Config.ExcelFont
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 3
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Open

Open the Excel file immediately after export.
Defaults to IRT_Config.OpenSpreadsheets.

```yaml
Type: System.Boolean
DefaultValue: '[bool]$Global:IRT_Config.OpenSpreadsheets'
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -TableStyle

Excel table style.
Defaults to IRT_Config.ExcelTableStyle.

```yaml
Type: System.String
DefaultValue: $Global:IRT_Config.ExcelTableStyle
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 2
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Xml

Export the raw connector objects to a .xml file alongside the workbook.
Defaults to IRT_Config.ExportXml.

```yaml
Type: System.Boolean
DefaultValue: $Global:IRT_Config.ExportXml
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### None. Results are exported to an Excel workbook.

## NOTES

Version: 1.0.0


## RELATED LINKS

{{ Fill in the related links here }}
