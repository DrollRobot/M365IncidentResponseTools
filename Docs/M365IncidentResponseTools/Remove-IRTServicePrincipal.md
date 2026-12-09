---
document type: cmdlet
external help file: M365IncidentResponseTools-Help.xml
HelpUri: ''
Locale: en-US
Module Name: M365IncidentResponseTools
ms.date: 12/08/2026
PlatyPS schema version: 2024-05-01
title: Remove-IRTServicePrincipal
---

# Remove-IRTServicePrincipal

## SYNOPSIS

Deletes service principals (enterprise apps), and their app registrations when the app
is registered in this tenant. Requires the user to type each name to confirm.

## SYNTAX

```
Remove-IRTServicePrincipal [[-ServicePrincipalObject] <psobject[]>] [-Force] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## ALIASES

Remove-IRTServicePrincipals, Remove-ServicePrincipal, Remove-ServicePrincipals, RemoveIRTServicePrincipal, RemoveIRTServicePrincipals, RemoveServicePrincipal, RemoveServicePrincipals, DeleteServicePrincipal, DeleteServicePrincipals, Remove-IRTSP, Remove-IRTSPs, Remove-SP, Remove-SPs, RemoveIRTSP, RemoveIRTSPs, RemoveSP, RemoveSPs, DeleteSP, DeleteSPs, Remove-IRTEnterpriseApplication, Remove-IRTEnterpriseApplications, Remove-EnterpriseApplication, Remove-EnterpriseApplications, RemoveIRTEnterpriseApplication, RemoveIRTEnterpriseApplications, RemoveEnterpriseApplication, RemoveEnterpriseApplications, DeleteEnterpriseApplication, DeleteEnterpriseApplications

## DESCRIPTION

For each service principal, reads its current properties from Graph, then looks for an
app registration with the same app ID in this tenant.
The service principal is deleted
first (Remove-MgServicePrincipal), then the app registration if one was found
(Remove-MgApplication).
Deleting an app registration stops the app from working in
every other tenant that uses it.

Entra keeps deleted service principals and app registrations in deleted items for 30
days.
They can be restored during that time.

Before any deletion, the function shows the service principal's name, object ID, app
ID, type, owner tenant, and app registration.
The user must then type the name exactly
to proceed.
Use -Force to skip this prompt, for example in automated remediation
scripts.
-WhatIf and -Confirm are also supported.

A service principal owned by a Microsoft tenant (listed in
Data\AppOwnerOrganizationId.csv) belongs to one of Microsoft's own apps.
Deleting one
can break Microsoft 365 services for the whole tenant.
For these, the function shows
extra warnings, asks for the name, then asks the user to type DELETE MICROSOFT APP.
-Force does not skip either prompt for a Microsoft-owned app.

Falls back to the service principals selected with Find-IRTServicePrincipal, in
$Global:IRT_ServicePrincipalObjects, when no -ServicePrincipalObject is passed.

Needs the Application.ReadWrite.All Graph permission, which Connect-IRT requests, and
the Application Administrator or Cloud Application Administrator role.

## EXAMPLES

### EXAMPLE 1

```powershell
Find-IRTServicePrincipal MyApp
Remove-IRTServicePrincipal
```
Find a service principal by name, then delete it. Prompts for the name before deleting.

### EXAMPLE 2

```powershell
Remove-IRTServicePrincipal -ServicePrincipalObject $SP
```
Delete a specific service principal object passed directly.

### EXAMPLE 3

```powershell
Remove-IRTServicePrincipal -Force -WhatIf
```
Show what would be deleted, without the name prompt and without deleting anything.

## PARAMETERS

### -Confirm

Prompts you for confirmation before running the cmdlet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- cf
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Force

Skip the name confirmation prompt.
Does not apply to Microsoft-owned apps.
The
SupportsShouldProcess gate (-WhatIf / -Confirm) still applies.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -ServicePrincipalObject

One or more service principal objects, as returned by Find-IRTServicePrincipal.
Only
the Id is used; every other property is read again from Graph.
Falls back to
$Global:IRT_ServicePrincipalObjects if omitted.

```yaml
Type: System.Management.Automation.PSObject[]
DefaultValue: ''
SupportsWildcards: false
Aliases:
- ServicePrincipalObjects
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

### -WhatIf

Runs the command in a mode that only reports what would happen without performing the actions.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- wi
ParameterSets:
- Name: (All)
  Position: Named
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

### None. Output is written to the console.

## NOTES

Version: 1.0.0


## RELATED LINKS

{{ Fill in the related links here }}
