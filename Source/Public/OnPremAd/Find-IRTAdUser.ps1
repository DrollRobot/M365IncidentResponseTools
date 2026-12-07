function Find-IRTAdUser {
    <#
    .SYNOPSIS
    Finds local AD user by DisplayName, Name, UserPrincipalName, ProxyAddresses,
    SamAccountName, or ObjectGUID.

    .DESCRIPTION
    Searches Active Directory for users matching one or more search strings. The search is
    applied across DisplayName, Name, UserPrincipalName, ProxyAddresses (email extracted
    by regex), SamAccountName, and ObjectGUID.

    For each search that matches exactly one user, the full AD object is retrieved. A search
    that matches more than one user is displayed with an error and adds no user. The users
    found are stored in $Global:IRT_UserObject: a single object when one user is found, an
    array when more than one is found. A user found by more than one search is stored once.
    Use -VarPrefix to change the variable name
    (e.g. 'Admin' > $Global:IRT_AdminUserObject). Use -Script to suppress global side effects
    and return objects directly.

    .PARAMETER Search
    One or more search strings. Each string is independently searched across all supported
    fields.

    .PARAMETER FromClipboard
    Read one search query per line from the clipboard instead of supplying -Search. Each
    non-empty line is treated as a separate search string. Mutually exclusive with -Search.

    .PARAMETER VarPrefix
    Optional prefix inserted after 'IRT_' in the global variable name
    (e.g. 'Admin' > $Global:IRT_AdminUserObject). Useful when working with multiple users
    simultaneously.

    .PARAMETER Script
    Return objects directly and suppress global variable assignment. Use when calling from
    scripts or the playbook.

    .EXAMPLE
    ```powershell
    Find-IRTAdUser flast
    ```
    Finds users matching 'flast' and sets the global user object if exactly one match.

    .EXAMPLE
    ```powershell
    Find-IRTAdUser flast,jsmith
    ```
    Stores both users in $Global:IRT_UserObject if each search matches exactly one user.

    .EXAMPLE
    ```powershell
    Find-IRTAdUser flast@contoso.com
    ```
    Searches by email address.

    .EXAMPLE
    ```powershell
    $Users = Find-IRTAdUser -Search 'flast','jsmith' -Script
    ```
    Returns matching user objects for two search strings without setting globals.

    .EXAMPLE
    ```powershell
    Find-IRTAdUser -FromClipboard
    ```
    Reads the clipboard and searches for each line as a separate query.

    .OUTPUTS
    None by default (sets global variables).
    Microsoft.ActiveDirectory.Management.ADUser[] when -Script is used.

    .NOTES
    Version: 1.3.1
    1.3.1 - Fixed bug where several searches that each found one user stored no user.
    1.3.0 - Added -FromClipboard to read one search query per clipboard line.
    1.2.1 - Fixed bug where script was passing collections of user objects rather than user objects.
    1.2.0 - Major rewrite.
    #>
    [Alias(
        'Find-IRTAdUsers',
        'Find-AdUser', 'Find-AdUsers',
        'FindIRTAdUser', 'FindIRTAdUsers',
        'FindAdUser', 'FindAdUsers'
    )]
    [OutputType([System.Collections.Generic.List[psobject]])]
    [CmdletBinding( DefaultParameterSetName = 'Search' )]
    param (
        [Parameter( ParameterSetName = 'Search', Position = 0, Mandatory )]
        [string[]] $Search,
        [Parameter( ParameterSetName = 'Clipboard', Mandatory )]
        [switch] $FromClipboard,
        [string] $VarPrefix,
        [switch] $Script
    )

    begin {

        if ( $FromClipboard ) {
            $Search = Get-IRTClipboardSearch
        }

        if (-not (Test-AdAvailable)) {
            Write-Error 'ActiveDirectory RSAT module not available.'
            return
        }

        # variables
        $ScriptUserObjects = [System.Collections.Generic.List[PsObject]]::new()
        $SeenGuids = [System.Collections.Generic.HashSet[string]]::new()
        $GetProperties = @(
            'DisplayName'
            'Enabled'
            'Name'
            'ObjectGUID'
            'ProxyAddresses'
            'SamAccountName'
            'UserPrincipalName'
        )
        $DisplayProperties = @(
            'Enabled'
            'DisplayName'
            'Name'
            'SamAccountName'
            'UserPrincipalName'
            'ObjectGUID'
        )
        $EmailPattern = "[A-Za-z0-9._%+-]{1,63}@(?:[A-Za-z0-9.-]+\.)+[A-Za-z]{2,6}"

        # find users whos displayname or email matches search
        $Users = Get-AdUser -Filter * -Property $GetProperties
    }

    process {

        foreach ($SearchString in $Search) {

            $MatchingUsers = [System.Collections.Generic.List[PsObject]]::new()

            # find matching users
            foreach ($User in $Users) {

                # extract emails from proxy addresses
                $ProxyEmails = $User.ProxyAddresses |
                    Select-String -Pattern $EmailPattern -AllMatches |
                    ForEach-Object { $_.Matches.Value }

                # if matching, add to list
                if ( $User.DisplayName -match $SearchString -or
                    $User.Name -match $SearchString -or
                    $User.UserPrincipalName -match $SearchString -or
                    $ProxyEmails -match $SearchString -or
                    $User.SamAccountName -match $SearchString -or
                    $User.ObjectGUID -match $SearchString
                ) {
                    $MatchingUsers.Add( $User )
                }
            }

            if (($MatchingUsers | Measure-Object).Count -eq 1) {

                if (-not $Script) {

                    # show user info
                    Write-IRT "Showing results for search: ${SearchString}"
                    $MatchingUsers | Format-Table $DisplayProperties
                }

                # skip a user an earlier search already found
                $Guid = [string] $MatchingUsers[0].ObjectGUID
                if (-not $SeenGuids.Add($Guid)) {
                    continue
                }

                # get full user object
                $FullUserObject = Get-AdUser -Identity $MatchingUsers[0] -Property *

                # add user to array
                $ScriptUserObjects.Add( ( $FullUserObject | Select-Object -First 1 ) )
            }
            elseif (($MatchingUsers | Measure-Object).Count -gt 1) {

                if (-not $Script) {

                    # show user info
                    Write-IRT "Showing results for search: ${SearchString}"
                    $MatchingUsers | Format-Table $DisplayProperties
                    Write-IRT 'Multiple users found. Refine search.' -Level Error
                }
            }
            # if no users found
            else {
                if (-not $Script) {
                    Write-IRT "$SearchString not found. Try a different search." -Level Error
                }
            }
        }

        # if script, just return objects
        if ($Script) {
            return $ScriptUserObjects
        }

        if ($ScriptUserObjects.Count -gt 0) {

            # one user is stored as a single object, so AD cmdlets can take it as -Identity
            if ($ScriptUserObjects.Count -eq 1) {
                $Value = $ScriptUserObjects[0]
            }
            else {
                $Value = @($ScriptUserObjects)
            }

            # set objects
            $VariableParams = @{
                Name  = "IRT_${VarPrefix}UserObject"
                Value = $Value
                Scope = 'Global'
                Force = $true
            }
            New-Variable @VariableParams
            Write-IRT "Created `$Global:IRT_${VarPrefix}UserObject"

            if ($ScriptUserObjects.Count -gt 1) {
                $ScriptUserObjects | Format-Table $DisplayProperties
            }
        }
    }
}
