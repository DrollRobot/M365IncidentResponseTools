#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

<#
.SYNOPSIS
    Live tests for Get-IRTEntraUserSignInLog.

.DESCRIPTION
    These tests require an active Microsoft Graph session established by
    Connect-IRT. The Graph SDK cmdlets (Get-MgBetaAuditLogSignIn,
    Get-MgAuditLogSignIn) are NOT mocked; every query goes to the real Graph
    sign-in logs endpoint. The internal helpers the function relies on
    (Update-IRTToken, Import-IRTModule, Get-DefaultDomain, Resolve-DateRange)
    also run for real, so the full query / chunk / merge / sort pipeline is
    exercised end-to-end against live data.

    Only two things are mocked:
      - Show-IRTEntraUserSignInLog captures the -Logs argument so the test can
        inspect the records without writing an Excel workbook or invoking the
        ip_info enrichment tool.
      - Write-IRT prints every message, and Error-level messages fail the test.

    Prerequisites:
      - Connect-IRT must have completed (Graph session active). Tests.ps1 runs
        Connect-IRT.Tests.ps1 first and only proceeds here on success.
      - IRT_TEST_USER_ID must be set to a valid user GUID (see Tests/.env.ps1).
        That account is the one used to authenticate, so it always has recent
        interactive and non-interactive sign-in activity.

    Each Context issues exactly one (or, for chunking, a small fixed number of)
    live query in its BeforeAll and caches the result in $script: variables so
    every It block in that Context shares the same data, keeping live Graph
    calls to a minimum. Sign-in records are captured with Excel = $true (the
    only path that calls Show-IRTEntraUserSignInLog) and Xml = $false. The first
    captured object is the metadata header inserted by the function; it is
    filtered out via -not $_.Metadata before assertions.

-- -UserObject, interactive, 30-day query ---------------------------------

    Queries the test user's interactive sign-ins over the default 30-day
    window, split into 3-day chunks (ChunkDelaySeconds = 0) so each request
    stays well under the Graph 300-second per-request HttpClient timeout.

    'returns at least 1 interactive sign-in for the test user'
        The test user authenticates via Connect-IRT, so an interactive sign-in
        always exists in the last 30 days. Zero means the UserId filter or the
        query pipeline broke.

    'every record belongs to the test user'
        Each record's UserId must equal the test user's Id, confirming the
        "UserId eq '<guid>'" filter reached Graph rather than being dropped.

    'all records fall within the 30-day window'
        Verifies the createdDateTime bounds were applied. A record outside the
        window means the date filter was not propagated.

-- -AllUsers, 7-day query (beta) ------------------------------------------

    A tenant-wide pull over 7 days, split into 3-day chunks to stay under the
    Graph 300-second per-request timeout. Also captures a representative source
    IP for the -IpAddress context that follows.

    'returns at least 1 sign-in record'
        Any active M365 tenant has continuous sign-in activity.

    'all records fall within the 7-day window'
        Confirms the date bounds constrain tenant-wide results.

-- -IpAddress (derived from a live sign-in) -------------------------------

    Reuses an IP address observed in the -AllUsers result and queries by it.
    Because that exact sign-in falls inside the window, the query must return
    at least the originating record. Skipped if the AllUsers query produced no
    usable IP.

    'returns at least 1 sign-in for the derived IP'
        The originating record guarantees a non-empty result.

    'every record matches the queried IP'
        Each record's IpAddress must equal the queried address, confirming the
        "ipAddress eq '<ip>'" filter reached Graph.

-- -UserAgent (derived from a live sign-in) -------------------------------

    Takes a user agent observed in the -AllUsers result and queries all users by its
    first 20 characters. A second value that matches no real user agent is passed too,
    so Graph has to accept two startsWith tests joined with 'or'. Because the
    originating sign-in falls inside the window, the query must return at least that
    record. Skipped if the AllUsers query produced no usable user agent.

    'returns at least 1 sign-in for the derived user agent'
        The originating record guarantees a non-empty result.

    'every record starts with the queried user agent text'
        Each record's UserAgent must start with the queried text, confirming the
        startsWith(userAgent, ...) filter reached Graph rather than being dropped.

-- -AllUsers, -NonInteractive, 7-day query --------------------------------

    Exercises the non-interactive path, which now returns BOTH interactive and
    non-interactive sign-ins via the
    "(signInEventTypes/any(t: t eq 'interactiveUser') or
      signInEventTypes/any(t: t eq 'nonInteractiveUser'))" clause.

    'returns at least 1 sign-in'
        Background token refreshes generate non-interactive activity
        continuously in any active tenant.

    'includes non-interactive sign-ins'
        At least one record must have IsInteractive = $false, confirming the
        non-interactive event type reached Graph alongside interactive ones.

-- -Beta $false (v1.0 endpoint), AllUsers, 7-day query --------------------

    Forces the v1.0 endpoint (Get-MgAuditLogSignIn) instead of the default
    beta endpoint, exercising the non-beta branch live.

    'returns at least 1 record from the v1.0 endpoint'
        Confirms the v1.0 query path returns data.

    'all records fall within the 7-day window'
        Confirms the date filter works on the v1.0 path too.

-- date chunking: 7-day query split into 1-day chunks ---------------------

    Days = 7 with ChunkDays = 1 splits the range into 7 contiguous 1-day
    sub-queries (ChunkDelaySeconds = 0 keeps it fast). Specifically exercises
    the multi-chunk query / accumulate / merge / sort code path against live
    data.

    'returns at least 1 record merged across chunks'
        A zero count means chunking or the per-chunk date bounds broke the
        query; the single-chunk context proves data exists.

    'all records fall within the 7-day window'
        Verifies every chunk used correct bounds; a record outside the window
        means a chunk boundary was miscomputed.

    'merged records are sorted newest first'
        The function sorts the accumulated results descending by
        CreatedDateTime; verifies that final sort survived the merge.

-- single chunk: 1-day non-interactive query (default ChunkDays) ----------

    Days = 1 sits well under the default ChunkDays (30), so the range is queried
    as a single chunk. Exercises the no-split path live and guards the chunk-
    boundary fix: a range smaller than ChunkDays must never emit a second
    (degenerate, zero-width) chunk. Non-interactive is used because the auth
    account generates background token refreshes continuously, so a 1-day window
    reliably has data without risking the per-request timeout of a wide pull.

    'returns at least 1 non-interactive sign-in for the test user'
        The auth account is used throughout the run, so recent non-interactive
        sign-ins always exist; zero means the single-chunk path returned nothing.

    'every record belongs to the test user'
        Confirms the UserId filter reached Graph on the single-chunk path.

    'includes non-interactive sign-ins'
        At least one record must have IsInteractive = $false, confirming the
        non-interactive event type survived on the no-split path.

-- date range: -Start / -End absolute -------------------------------------

    An absolute window from 14 days ago to 7 days ago -- fully in the past so
    the boundary is stable for the duration of the run.

    'returns at least 1 record in the absolute range'
        The window is wide enough that an active tenant has activity in it.

    'every record falls within the specified absolute range'
        Records (with a 1-day tolerance for UTC/local conversion) must lie in
        the window, confirming -Start and -End were parsed and forwarded.
#>

InModuleScope M365IncidentResponseTools {

    Describe 'Get-IRTEntraUserSignInLog (live)' -Tag 'live', 'integration' {

        BeforeAll {
            if (-not ($Global:IRT_Session -and $Global:IRT_Session.Graph)) {
                throw ('Get-IRTEntraUserSignInLog online tests require an active Graph ' +
                    'session. Ensure Connect-IRT ran successfully first.')
            }
            if (-not $env:IRT_TEST_USER_ID) {
                throw 'IRT_TEST_USER_ID not set. Run Tests/.env.ps1 first.'
            }

            $script:TestUser = Get-MgUser -UserId $env:IRT_TEST_USER_ID

            # captured across contexts: an IP and a user agent observed in the
            # AllUsers result, reused by the -IpAddress and -UserAgent contexts to
            # query known-good values.
            $script:LiveIp = $null
            $script:LiveUserAgent = $null
        }

        # -------------------------------------------------------------------
        Context '-UserObject, interactive, 30-day query' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedUser = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedUser = $Logs }

                $Params = @{
                    UserObject        = $script:TestUser
                    Days              = 30
                    ChunkDays         = 3
                    ChunkDelaySeconds = 0
                    Excel             = $true
                    Xml               = $false
                }
                Get-IRTEntraUserSignInLog @Params
                $script:UserLogs = @(
                    $script:CapturedUser | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 interactive sign-in for the test user' {
                if ($script:UserLogs.Count -eq 0) {
                    throw ('No interactive sign-ins for the test user in 30 days; ' +
                        'the auth account should always have recent activity')
                }
                $script:UserLogs.Count | Should -BeGreaterThan 0
            }

            It 'every record belongs to the test user' {
                foreach ($Entry in $script:UserLogs) {
                    $Entry.UserId | Should -Be $script:TestUser.Id
                }
            }

            It 'all records fall within the 30-day window' {
                $WindowStart = [datetime]::UtcNow.AddDays(-31)
                $WindowEnd = [datetime]::UtcNow.AddDays(1)
                foreach ($Entry in $script:UserLogs) {
                    $Entry.CreatedDateTime | Should -BeGreaterOrEqual $WindowStart
                    $Entry.CreatedDateTime | Should -BeLessOrEqual $WindowEnd
                }
            }
        }

        # -------------------------------------------------------------------
        Context '-AllUsers, 7-day query (beta)' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedAll = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedAll = $Logs }

                $Params = @{
                    AllUsers          = $true
                    Days              = 7
                    ChunkDays         = 3
                    ChunkDelaySeconds = 0
                    Excel             = $true
                    Xml               = $false
                }
                Get-IRTEntraUserSignInLog @Params
                $script:AllLogs = @(
                    $script:CapturedAll | Where-Object { $_ -and -not $_.Metadata }
                )

                # capture a usable source IP for the -IpAddress context
                $script:LiveIp = (
                    $script:AllLogs |
                        Where-Object { $_.IpAddress } |
                        Select-Object -First 1
                ).IpAddress

                # capture a user agent for the -UserAgent context. -UserAgent refuses
                # the wildcards * and ?, so skip any user agent that contains one.
                $script:LiveUserAgent = (
                    $script:AllLogs |
                        Where-Object { $_.UserAgent -and $_.UserAgent -notmatch '[*?]' } |
                        Select-Object -First 1
                ).UserAgent
            }

            It 'returns at least 1 sign-in record' {
                if ($script:AllLogs.Count -eq 0) {
                    throw 'No sign-in records found; active M365 tenants always have activity'
                }
                $script:AllLogs.Count | Should -BeGreaterThan 0
            }

            It 'all records fall within the 7-day window' {
                $WindowStart = [datetime]::UtcNow.AddDays(-8)
                $WindowEnd = [datetime]::UtcNow.AddDays(1)
                foreach ($Entry in $script:AllLogs) {
                    $Entry.CreatedDateTime | Should -BeGreaterOrEqual $WindowStart
                    $Entry.CreatedDateTime | Should -BeLessOrEqual $WindowEnd
                }
            }
        }

        # -------------------------------------------------------------------
        Context '-IpAddress (derived from a live sign-in)' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedIp = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedIp = $Logs }

                if ($script:LiveIp) {
                    $Params = @{
                        IpAddress         = $script:LiveIp
                        Days              = 7
                        ChunkDays         = 3
                        ChunkDelaySeconds = 0
                        Excel             = $true
                        Xml               = $false
                    }
                    Get-IRTEntraUserSignInLog @Params
                }
                $script:IpLogs = @(
                    $script:CapturedIp | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 sign-in for the derived IP' {
                if (-not $script:LiveIp) {
                    Set-ItResult -Skipped -Because 'no source IP from the AllUsers query'
                    return
                }
                $script:IpLogs.Count | Should -BeGreaterThan 0
            }

            It 'every record matches the queried IP' {
                if (-not $script:LiveIp) {
                    Set-ItResult -Skipped -Because 'no source IP from the AllUsers query'
                    return
                }
                foreach ($Entry in $script:IpLogs) {
                    $Entry.IpAddress | Should -Be $script:LiveIp
                }
            }
        }

        # -------------------------------------------------------------------
        Context '-UserAgent (derived from a live sign-in)' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedUa = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedUa = $Logs }

                $script:UaPrefix = $null
                if ($script:LiveUserAgent) {
                    $PrefixLength = [Math]::Min(20, $script:LiveUserAgent.Length)
                    $script:UaPrefix = $script:LiveUserAgent.Substring(0, $PrefixLength)

                    # the second value matches no real user agent. It makes Graph accept
                    # two startsWith tests joined with 'or'.
                    $Params = @{
                        AllUsers          = $true
                        UserAgent         = $script:UaPrefix, 'IRT-live-test-no-match'
                        Days              = 7
                        ChunkDays         = 3
                        ChunkDelaySeconds = 0
                        Excel             = $true
                        Xml               = $false
                    }
                    Get-IRTEntraUserSignInLog @Params
                }
                $script:UaLogs = @(
                    $script:CapturedUa | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 sign-in for the derived user agent' {
                if (-not $script:LiveUserAgent) {
                    Set-ItResult -Skipped -Because 'no user agent from the AllUsers query'
                    return
                }
                $script:UaLogs.Count | Should -BeGreaterThan 0
            }

            It 'every record starts with the queried user agent text' {
                if (-not $script:LiveUserAgent) {
                    Set-ItResult -Skipped -Because 'no user agent from the AllUsers query'
                    return
                }
                $Comparison = [System.StringComparison]::OrdinalIgnoreCase
                foreach ($Entry in $script:UaLogs) {
                    $Entry.UserAgent.StartsWith($script:UaPrefix, $Comparison) |
                        Should -BeTrue
                }
            }
        }

        # -------------------------------------------------------------------
        Context '-AllUsers, -NonInteractive, 7-day query' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedNI = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedNI = $Logs }

                $Params = @{
                    AllUsers          = $true
                    NonInteractive    = $true
                    Days              = 7
                    ChunkDays         = 3
                    ChunkDelaySeconds = 0
                    Excel             = $true
                    Xml               = $false
                }
                Get-IRTEntraUserSignInLog @Params
                $script:NILogs = @(
                    $script:CapturedNI | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 sign-in' {
                if ($script:NILogs.Count -eq 0) {
                    throw ('No sign-ins found; background token refreshes generate ' +
                        'non-interactive activity continuously')
                }
                $script:NILogs.Count | Should -BeGreaterThan 0
            }

            It 'includes non-interactive sign-ins' {
                # -NonInteractive now returns BOTH interactive and non-interactive;
                # confirm the non-interactive event type is present in the pull.
                $NonInteractiveOnly = @(
                    $script:NILogs | Where-Object { -not $_.IsInteractive }
                )
                $NonInteractiveOnly.Count | Should -BeGreaterThan 0
            }
        }

        # -------------------------------------------------------------------
        Context '-Beta $false (v1.0 endpoint), AllUsers, 7-day query' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedV1 = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedV1 = $Logs }

                $Params = @{
                    AllUsers          = $true
                    Beta              = $false
                    Days              = 7
                    ChunkDays         = 3
                    ChunkDelaySeconds = 0
                    Excel             = $true
                    Xml               = $false
                }
                Get-IRTEntraUserSignInLog @Params
                $script:V1Logs = @(
                    $script:CapturedV1 | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 record from the v1.0 endpoint' {
                if ($script:V1Logs.Count -eq 0) {
                    throw 'No sign-in records from the v1.0 endpoint; tenant always has activity'
                }
                $script:V1Logs.Count | Should -BeGreaterThan 0
            }

            It 'all records fall within the 7-day window' {
                $WindowStart = [datetime]::UtcNow.AddDays(-8)
                $WindowEnd = [datetime]::UtcNow.AddDays(1)
                foreach ($Entry in $script:V1Logs) {
                    $Entry.CreatedDateTime | Should -BeGreaterOrEqual $WindowStart
                    $Entry.CreatedDateTime | Should -BeLessOrEqual $WindowEnd
                }
            }
        }

        # -------------------------------------------------------------------
        Context 'date chunking: 7-day query split into 1-day chunks' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedChunked = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedChunked = $Logs }

                $Params = @{
                    AllUsers          = $true
                    Days              = 7
                    ChunkDays         = 1
                    ChunkDelaySeconds = 0
                    Excel             = $true
                    Xml               = $false
                }
                Get-IRTEntraUserSignInLog @Params
                $script:ChunkedLogs = @(
                    $script:CapturedChunked | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 record merged across chunks' {
                if ($script:ChunkedLogs.Count -eq 0) {
                    throw ('No records across the 1-day chunks; likely a chunking ' +
                        'or merge error -- the single-chunk query found data')
                }
                $script:ChunkedLogs.Count | Should -BeGreaterThan 0
            }

            It 'all records fall within the 7-day window' {
                $WindowStart = [datetime]::UtcNow.AddDays(-8)
                $WindowEnd = [datetime]::UtcNow.AddDays(1)
                foreach ($Entry in $script:ChunkedLogs) {
                    $Entry.CreatedDateTime | Should -BeGreaterOrEqual $WindowStart
                    $Entry.CreatedDateTime | Should -BeLessOrEqual $WindowEnd
                }
            }

            It 'merged records are sorted newest first' {
                $Dates = $script:ChunkedLogs.CreatedDateTime
                $SortedDates = $Dates | Sort-Object -Descending
                $Dates | Should -Be $SortedDates
            }
        }

        # -------------------------------------------------------------------
        Context 'single chunk: 1-day non-interactive query (default ChunkDays)' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedSingle = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedSingle = $Logs }

                # Days (1) is well under the default ChunkDays (30), so the range is
                # queried as a single chunk. Non-interactive guarantees data in a 1-day
                # window (continuous token refreshes) without a wide, timeout-prone pull.
                $Params = @{
                    UserObject     = $script:TestUser
                    NonInteractive = $true
                    Days           = 1
                    Excel          = $true
                    Xml            = $false
                }
                Get-IRTEntraUserSignInLog @Params
                $script:SingleLogs = @(
                    $script:CapturedSingle | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 non-interactive sign-in for the test user' {
                if ($script:SingleLogs.Count -eq 0) {
                    throw ('No non-interactive sign-ins for the test user in the last ' +
                        'day; the auth account is used throughout the run')
                }
                $script:SingleLogs.Count | Should -BeGreaterThan 0
            }

            It 'every record belongs to the test user' {
                foreach ($Entry in $script:SingleLogs) {
                    $Entry.UserId | Should -Be $script:TestUser.Id
                }
            }

            It 'includes non-interactive sign-ins' {
                $NonInteractiveOnly = @(
                    $script:SingleLogs | Where-Object { -not $_.IsInteractive }
                )
                $NonInteractiveOnly.Count | Should -BeGreaterThan 0
            }
        }

        # -------------------------------------------------------------------
        Context 'date range: -Start and -End absolute' {

            BeforeAll {
                # Print every message rather than hiding it, and fail on Error-level ones.
                Mock Write-IRT { Write-Host "[$Level] $Message" }
                Mock Write-IRT -ParameterFilter { $Level -eq 'Error' } {
                    throw "Write-IRT error: $Message"
                }

                $script:CapturedAbs = $null
                Mock Show-IRTEntraUserSignInLog { param($Logs) $script:CapturedAbs = $Logs }

                # 14 days ago to 7 days ago -- fully in the past, stable boundary
                $script:AbsStart = [datetime]::UtcNow.AddDays(-14).ToString('yyyy-MM-dd')
                $script:AbsEnd = [datetime]::UtcNow.AddDays(-7).ToString('yyyy-MM-dd')

                $Params = @{
                    AllUsers          = $true
                    Start             = $script:AbsStart
                    End               = $script:AbsEnd
                    ChunkDays         = 3
                    ChunkDelaySeconds = 0
                    Excel             = $true
                    Xml               = $false
                }
                Get-IRTEntraUserSignInLog @Params
                $script:AbsLogs = @(
                    $script:CapturedAbs | Where-Object { $_ -and -not $_.Metadata }
                )
            }

            It 'returns at least 1 record in the absolute range' {
                if ($script:AbsLogs.Count -eq 0) {
                    throw 'No records in the absolute 7-day window; likely a script error'
                }
                $script:AbsLogs.Count | Should -BeGreaterThan 0
            }

            It 'every record falls within the specified absolute range' {
                $LowerBound = ([datetime]$script:AbsStart).AddDays(-1)
                $UpperBound = ([datetime]$script:AbsEnd).AddDays(1)
                foreach ($Entry in $script:AbsLogs) {
                    $Entry.CreatedDateTime | Should -BeGreaterOrEqual $LowerBound
                    $Entry.CreatedDateTime | Should -BeLessOrEqual $UpperBound
                }
            }
        }
    }
}
