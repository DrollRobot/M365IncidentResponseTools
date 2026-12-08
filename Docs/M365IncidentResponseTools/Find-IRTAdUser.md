---
document type: cmdlet
external help file: M365IncidentResponseTools-Help.xml
HelpUri: ''
Locale: en-US
Module Name: M365IncidentResponseTools
ms.date: 12/07/2026
PlatyPS schema version: 2024-05-01
title: Find-IRTAdUser
---

# Find-IRTAdUser

## SYNOPSIS

Finds local AD user by DisplayName, Name, UserPrincipalName, ProxyAddresses,
SamAccountName, or ObjectGUID.

## SYNTAX

### Search (Default)

```
Find-IRTAdUser [-Search] <string[]> [-VarPrefix <string>] [-Script] [<CommonParameters>]
```

### Clipboard

```
Find-IRTAdUser -FromClipboard [-VarPrefix <string>] [-Script] [<CommonParameters>]
```

## ALIASES

Find-IRTAdUsers, Find-AdUser, Find-AdUsers, FindIRTAdUser, FindIRTAdUsers, FindAdUser, FindAdUsers

## DESCRIPTION

Searches Active Directory for users matching one or more search strings.
The search is
applied across DisplayName, Name, UserPrincipalName, ProxyAddresses (email extracted
by regex), SamAccountName, and ObjectGUID.

For each search that matches exactly one user, the full AD object is retrieved.
A search
that matches more than one user is displayed with an error and adds no user.
The users
found are stored in $Global:IRT_UserObject: a single object when one user is found, an
array when more than one is found.
A user found by more than one search is stored once.
Use -VarPrefix to change the variable name
(e.g.
'Admin' > $Global:IRT_AdminUserObject).
Use -Script to suppress global side effects
and return objects directly.

## EXAMPLES

### EXAMPLE 1

```powershell
Find-IRTAdUser flast
```
Finds users matching 'flast' and sets the global user object if exactly one match.

### EXAMPLE 2

```powershell
Find-IRTAdUser flast,jsmith
```
Stores both users in $Global:IRT_UserObject if each search matches exactly one user.

### EXAMPLE 3

```powershell
Find-IRTAdUser flast@contoso.com
```
Searches by email address.

### EXAMPLE 4

```powershell
$Users = Find-IRTAdUser -Search 'flast','jsmith' -Script
```
Returns matching user objects for two search strings without setting globals.

### EXAMPLE 5

```powershell
Find-IRTAdUser -FromClipboard
```
Reads the clipboard and searches for each line as a separate query.

## PARAMETERS

### -FromClipboard

Read one search query per line from the clipboard instead of supplying -Search.
Each
non-empty line is treated as a separate search string.
Mutually exclusive with -Search.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Clipboard
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Script

Return objects directly and suppress global variable assignment.
Use when calling from
scripts or the playbook.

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

### -Search

One or more search strings.
Each string is independently searched across all supported
fields.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Search
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -VarPrefix

Optional prefix inserted after 'IRT_' in the global variable name
(e.g.
'Admin' > $Global:IRT_AdminUserObject).
Useful when working with multiple users
simultaneously.

```yaml
Type: System.String
DefaultValue: ''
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

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### None by default (sets global variables).
Microsoft.ActiveDirectory.Management.ADUser[] when -Script is used.

### System.Collections.Generic.List`1[[System.Management.Automation.PSObject, System.Management.Automation, Version=7.7.0.500, Culture=neutral, PublicKeyToken=31bf3856ad364e35]]

## NOTES

Version: 1.3.1
1.3.1 - Fixed bug where several searches that each found one user stored no user.
1.3.0 - Added -FromClipboard to read one search query per clipboard line.
1.2.1 - Fixed bug where script was passing collections of user objects rather than user objects.
1.2.0 - Major rewrite.


## RELATED LINKS

{{ Fill in the related links here }}
