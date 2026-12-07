function Get-AdGlobalUserObject {
    <#
    .SYNOPSIS
    Gets user objects from global variables. Designed to be used by other scripts.

    .DESCRIPTION
    Internal helper. Returns $Global:IRT_UserObject as a list. Used by onprem_ad functions
    as the fallback user-resolution mechanism when no -UserObject parameter is supplied
    directly. $Global:IRT_UserObject holds a single user object, or an array when
    Find-IRTAdUser found more than one user. Each user becomes one item in the list.

    .EXAMPLE
    $Users = Get-AdGlobalUserObject
    Returns the AD user objects stored by Find-IRTAdUser.

    .OUTPUTS
    System.Collections.Generic.List[PSObject]

    .NOTES
    Version: 1.0.1
    1.0.1 - Fixed bug where an array of users was returned as one item.
    #>
    [OutputType([System.Collections.Generic.List[System.Management.Automation.PSObject]])]
    [CmdletBinding()]
    param (
    )

    begin {

        # variables
        $ScriptUserObjects = [System.Collections.Generic.List[PsObject]]::new()
    }

    process {

        if ($Global:IRT_UserObject) {
            foreach ($UserObject in @($Global:IRT_UserObject)) {
                $ScriptUserObjects.Add($UserObject)
            }
        }

        return $ScriptUserObjects
    }
}
