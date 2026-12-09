# Changelog

All notable changes to this project will be documented in this file.
Format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [2.14.0] - 2026-12-08 - Delete service principals, filter sign-in logs by user agent

### Added

- `Get-IRTEntraUserSignInLog -UserAgent` downloads only sign-ins whose user agent starts
  with the given text.
- `Remove-IRTServicePrincipal` deletes an enterprise app, and its app registration when the
  app is registered in this tenant.
- `Get-IRTEmailConnector` exports the tenant's inbound and outbound mail connectors to a
  spreadsheet.

## [2.13.1] - 2026-12-07 - Find-IRTAdUser fix, Copy-IRTFunction command list

### Changed

- The script from `Copy-IRTFunction` prints the commands it made available when pasted.

### Fixed

- `Find-IRTAdUser` with several searches stored no user when each search found one
  user. It now stores all of them.

## [2.13.0] - 2026-10-29 - Disable and enable service principals

### Added

- `Disable-IRTServicePrincipal` and `Enable-IRTServicePrincipal` block and unblock
  sign-ins to an enterprise app selected with `Find-IRTServicePrincipal`.

### Changed

- `Connect-IRT` requests the Graph permissions the new commands need. Each tenant asks
  for admin consent again on the next connect.

## [2.12.3] - 2026-10-20 - Saved AD sync server, on-prem AD fixes

### Added

- `Push-IRTAdSync` remembers the sync server and goes straight to it next time.

### Fixed

- On-prem AD sync may not load the sync module correctly. Added function to
  load module directly when this happens.
- Some on-prem AD function were missing from `Copy-IRTFunction` in 2.12.2. Fixed
  and added test.

## [2.12.2] - 2026-10-19 - Automatic replies, fewer Graph permissions

### Added

- `Show-IRTMailbox` shows the mailbox's automatic replies: whether they're on, the
  schedule, who gets the external reply, and both messages.

### Changed

- `Connect-IRT` asks for fewer Graph permissions, and read-only ones where the module
  only reads. Each tenant is asked for admin consent again on the next connect.
- User details load faster: optional user properties come back in one Graph request
  instead of one per property.

### Fixed

- `Show-IRTServicePrincipal` stopped with an error before showing anything, because a
  Graph module it needs was never installed.
- `Show-IRTServicePrincipal` reported "No OAuth2 permission grants found" when the grant
  or directory role lookup failed.
- `Show-IRTMailbox` showed the previous user's mailbox when a user's mailbox lookup
  failed.
- A failed Graph fetch was cached as empty, so later lookups of users, groups, devices,
  grants, roles, or the default domain returned nothing, without an error.
- Device lookups hid Intune read failures, such as a missing permission, in tenants that
  have Intune.
- `Find-IRTDirectoryObject` did not report failed lookups, such as access denied, as
  errors.
- Sign-in log searches that found nothing printed an error instead of a warning.
- User details always had an empty leave date.

## [2.12.1] - 2026-10-17 - IPv6 addresses no longer exported as links

### Fixed

- Exported workbooks saved IPv6 addresses that start with a letter, such as
  `fd00::...`, as links.

### Changed

- Entra user and service principal sign-in log exports no longer wrap the IpAddress
  column. Rows are a fixed height, so a wrapped address showed only one line.

## [2.12.0] - 2026-10-15 - Linux and macOS support, Graph audit log search

### Added

- Linux and macOS support. Settings and caches live in the platform's per-user folder
  (such as `~/.config/M365IncidentResponseTools`), links open in the chosen browser,
  `Open-IRTTab` opens a tmux window, and the persistent token cache is kept in the
  macOS Keychain or the Linux Secret Service keyring.
- `Start-IRTGraphUAL`, `Wait-IRTGraphUAL`, and `Receive-IRTGraphUAL`: search the
  unified audit log through Graph audit log query jobs, which return each record once
  and are not capped at 50,000 records. A search takes about 35 minutes.
- `Get-IRTTeamsExternalDomain`: pull the Teams audit records that name outside
  organizations, one file per week, resuming an interrupted pull.
- `Show-IRTTeamsExternalDomain`: summarize those files as one worksheet of external
  domains for review.
- `Get-IRTUnifiedAuditLog`: `-PassThru` returns the records to the pipeline,
  `-HighCompleteness` asks the service for a complete result set, and
  `-ExhaustedPageQueries` sets how many pages of repeated records end a query.
- `OpenSpreadsheets` setting to stop exported workbooks from opening automatically, and
  `Open-IRTSpreadsheet` to open every workbook in a folder.
- `LogFolderPath` setting writes the module's debug output to a daily log file.
- `Get-IRTTenantOwner` accepts a domain as well as a tenant ID.
- Aliases `IRTConnect`, `TenantIRT`, `TestIRTConnection`, and `IRTConnection`.

### Changed

- **Breaking:** `Get-IRTEntraSignInLog` is now `Get-IRTEntraUserSignInLog`, and
  `Get-IRTServicePrincipalSignInLog` is now `Get-IRTEntraSPSignInLog`. Their `Show-`
  commands are renamed to match. Short aliases such as `GetSILog` still work.
- **Breaking:** the `irt` alias now runs `Connect-IRTTenant` instead of `Import-IRT`.
- Entra sign-in logs: `-NonInteractive` returns interactive and non-interactive
  sign-ins, `-DeviceCode` also matches sign-ins that reuse a device code token, and
  service principal pulls gain date chunking and throttle retries. New columns:
  OriginalTransferMethod and SignInEventTypes.
- Sign-in requests 22 Graph permissions instead of 38, read-only wherever the module
  never writes.
- Message trace IP lookups are now opt-in with `-IpInfo` on `Get-IRTMessageTrace` and
  `Show-IRTMessageTrace`.
- The `EmailSearchNamePrefix` setting is renamed `JobNamePrefix`. Saved configs keep
  working.
- `Get-IRTUnifiedAuditLog`: a pull cut short by `-ResultLimit` is marked DATA MISSING
  in the export, and the default retry wait is 30 seconds instead of 60.
- `Push-IRTAdSync` runs on a sync server without RSAT, reports each server's session
  error, and no longer waits on a slow server. `Reset-IRTAdUserPassword`,
  `Disable-IRTAdUser`, and `Enable-IRTAdUser` work from any domain device, not only a
  domain controller.
- Getting Started covers Linux and macOS, and four commands gained full help.

### Removed

- **Breaking:** `Get-IRTNonInteractiveSignIn`. Use
  `Get-IRTEntraUserSignInLog -NonInteractive`.
- The Huntress RogueApps feed from `Find-IRTRiskyServicePrincipal`, since Huntress
  took the project down. The PSToml module is no longer required.

### Fixed

- `Get-IRTTenantOwner -Cached` threw on every cache hit.
- `Get-IRTUnifiedAuditLog` kept paging repeated records after a large search ran out,
  until it reached `-ResultLimit` or the session timed out.
- `-DeviceCode` on the Entra sign-in log commands was ignored.
- Rebuilding a workbook with `-XmlPath` failed in the `Show-` log commands.
- IP enrichment failed after `Set-IRTConfig` in the same session.
- `Push-IRTAdSync` merged every server name into one host name in a domain with one
  domain controller.
- On Windows, links did not open when the default browser was not Edge, Chrome,
  Firefox, or Brave.
- Sign-in failed with "Could not load file or assembly
  'Microsoft.IdentityModel.Abstractions'" under Microsoft.Graph.Authentication 2.41.

## [v2.11.0] - 2026-09-08

### Added

- `Get-IRTUnifiedAuditLog`: new `-RecordType` filter restricts a search to one or more
  UAL record types (for example `ExchangeItem`, `AzureActiveDirectoryStsLogon`).

### Changed

- Command help now renders EXAMPLE blocks as fenced PowerShell code on the
  documentation site.
- User investigation documentation gained a `-RecordType` example, corrected the note
  implying a bare `Get-IRTUnifiedAuditLog` covers 30 days (it defaults to 1 day), and
  synced the sign-in log examples with current behavior.

### Fixed

- Unified audit log searches that Exchange Online refused are no longer reported as
  "Retrieved 0 logs". Exchange returns some failures, such as `Unauthorized` from the
  sync-search path, as a warning with an empty result rather than as an error, which
  was indistinguishable from a tenant with no matching activity. These searches are
  now retried, and if they keep failing the results carry a DATA MISSING marker.
- MSAL assembly load failures now report the real cause. A failed cache-extension
  load surfaces the underlying error instead of a misleading "Unable to find type"
  message, and a missing Microsoft.Graph.Authentication import names the dependency
  instead of reporting an empty file path.

## [v2.10.1] - 2026-08-02

### Changed

- The import banner now shows the installed module version and a link to the
  documentation site.
- Added documentation for user investigations, service principal investigations,
  remediation in active directory.

### Fixed

- On-prem commands run against a remote session no longer fail on module import.
  PSFramework is not available in those sessions, and the module no longer tries
  to load it there.
- Fixed many broken links in documentation site.

## [v2.10.0] - 2026-06-30

### Added

- `Get-IRTAccessToken`: new public command that returns a fresh access token for Graph,
  Exchange, or IPPS, minted on demand from the MSAL cache (silent when possible, browser
  sign-in otherwise). Useful for manual REST calls and custom scripts.
- `Connect-IRTRunspaceExchange`: new public command that establishes a runspace-local
  Exchange connection with a silently-minted token. Used by playbook steps.
- `Get-IRTAllEntraDevice`: new public command that exports every Entra ID device to a
  spreadsheet, newest registration first.
- `Get-IRTEmailSearch`: new public command; an interactive manager for existing
  compliance email searches that can start, wait on, view results for, purge matched
  email from, or delete a search.
- `Find-IRT*` search commands: new `-FromClipboard` switch reads each non-empty
  clipboard line as a separate search term.
- `Get-IRTEntraSignInLog`: new `-DeviceCode` switch filters results to device-code
  authentications.
- The MSAL cache extension assembly is now bundled with the module instead of being
  downloaded from nuget.org during the first Connect, so the persistent token cache
  works offline and can no longer silently degrade.

### Changed

- Sign-in prompts are now deterministic. Cached accounts are matched to the target
  tenant (with per-tenant account memory), and every candidate account is tried before
  falling back to an interactive prompt. With `EnableTokenCache` enabled, connecting to
  a previously-used tenant requires no prompts, including in new PowerShell sessions.
- Exchange and IPPS now always share one MSAL app, so IPPS sign-in is always silent
  after an Exchange sign-in.
- Token refresh now re-binds only the service whose token is stale, and reconnects are
  scoped by ConnectionId, instead of force-reconnecting every service at once.
- Playbook runspace workers now mint their own Exchange tokens from the shared cache
  per step, so playbooks running longer than an hour no longer fail with expired
  tokens. The parent keeps the shared Graph context fresh while the playbook runs.
- Persistent token cache registration failures are now loud errors with remediation
  guidance instead of easily-missed warnings.
- `Get-IRTLicenseReport`: output is now a plain table. This removes the dependency on
  the external Write-PSObject script, which produced corrupted output and errors when
  run inside playbook runspaces. `-Runspace` is retained as a no-op for compatibility.
- `Get-IRTLicenseReport`: E5 SKUs are now highlighted in the output so high-value
  licenses stand out at a glance.
- `Get-IRTEntraSignInLog`: large date-range queries are now split into chunks to avoid
  the Graph 300-second timeout that caused big sign-in log pulls to fail.
- `Get-IRTUnifiedAuditLog`: queries are chunked and retried, and the command now flags
  when a chunk could not be fully retrieved so partial results are not mistaken for
  complete ones.

### Fixed

- Spurious interactive sign-in prompts when the token cache held accounts from multiple
  customer tenants.
- Reconnecting or refreshing Exchange/IPPS no longer tears down the other service's
  connection.
- `Connect-IRT -Refresh` no longer drops Graph scopes that were added with
  `-AdditionalScope`.
- After granting tenant-wide admin consent, the session now re-acquires and re-binds
  the Graph token instead of keeping the pre-consent token (which lacked the newly
  granted scopes) for the rest of its lifetime. Fixes Graph calls failing for up to an
  hour after first contact with a new tenant (e.g. the missing domain in the terminal
  title).
- `Get-IRTUnifiedAuditLog`: long multi-page and multi-chunk searches now refresh the
  token mid-search instead of failing after about an hour.
- Playbook steps no longer intermittently fail with "Collection was modified;
  enumeration operation may not execute": concurrent module imports across worker
  runspaces raced on PowerShell's process-wide module-analysis caches. Imports are
  now serialized with a mutex.
- `Start-IRTPlaybook`: worker runspaces no longer reset the parent terminal's title to
  plain `[IRT]`, dropping the tenant domain Connect-IRT had set.
- `Start-IRTPlaybook`: worker runspaces now import the same module version the parent
  session is running, instead of whatever version is installed system-wide. Previously
  a version mismatch could make most playbook steps fail silently.
- Module import now runs the dependency scan once per session: a successful check
  records the module root in `$Global:ModuleDependenciesChecked` (a module-agnostic
  table, since the dependency scripts are portable), and re-imports plus all playbook
  runspace workers skip the scan. Speeds up module re-import and playbook startup.
- Dependency check no longer crashes with "The property 'InstalledMax' cannot be found
  on this object" when more than one required module is missing, so the install
  prompt is shown correctly instead of aborting.
- `Connect-IRT`: the session now reports the account it is actually bound to, and the
  Graph connected-state check is evaluated correctly.
- `Get-IRTEntraSignInLog`: fixed a degenerate trailing chunk produced when splitting a
  sign-in log query by date range.
- ip_info enrichment no longer fails on large sign-in log pulls.

### Security

- `Connect-IRT` / `Get-IRTAccessToken`: access tokens minted for a different tenant are
  now rejected, and the session refuses to bind to a mismatched account. Previously a
  silently-acquired token from an account's home tenant could bind a session to a tenant
  with no relationship to the intended target.


## [v2.9.2] - 2026-06-10

### Fixed

- `Show-IRTEntraAuditLog`: Fixed bug that prevented importing from xml.
- `Show-IRTEntraAuditLog`, `Show-IRTEntraSignInLog`, `Show-IRTServicePrincipalSignIn`,
  `Show-IRTUnifiedAuditLog`, `Show-IRTMessageTrace`: supplying neither a log-object list
  nor `-XmlPath` now raises a clear `InvalidArgument` error instead of crashing with a
  null-index error or halting with a mandatory-parameter prompt.
- `Show-IRTServicePrincipal`: Fixed crash when there were no results.


## [v2.9.1] - 2026-06-07

### Added

- `New-IRTEmailSearch`: new function that builds and launches a compliance content search
  for email activity using an interactive criteria builder. (partially complete)
- `Get-TenantOidc`: now a public command; accepts a domain name or tenant GUID and
  returns the tenant display name, tenant ID, and cloud environment.
- `Start-IRTPlaybook`: new `-NewTab` parameter opens the investigation folder in a new
  Windows Terminal tab so you can keep working while the playbook runs.
- `Get-IRTUnifiedAuditLog`: new `-ResultLimit` parameter stops the query once the
  specified number of records is reached. Queries spanning more than 6 months are now
  automatically split into chunks to work around API limits.
- Module dependencies are now detected and loaded dynamically instead of using
  `RequiredModules`, reducing module startup time.
- Added Confirm-Dependencies/Install-Dependencies rather than using RequiredModules
  to speed up module load time and make it easier to install dependencies.
- IP address conditional formatting rules are now read from a spreadsheet at a configurable
  path, allowing users to create their own conditional formatting rules.
- Added automatic cloud detection using OIDC data. You no longer have to specify `-GCCHigh`
  with Connect-IRT. (though, you can still specify a cloud with `-Cloud UsGov/Commercial`
  to bypass OIDC lookup)

### Fixed

- `Get-IRTTenantOwner`: failed cross-cloud queries are now correctly identified and
  reported instead of being silently treated as successful.
- `Install-IRTDependencies`: a failure installing one module no longer causes all
  subsequent install attempts to fail in the same session.
- `Install-IRTDependencies`: added `-SkipPublisherCheck` and `-AllowClobber` to prevent
  errors when a module conflicts with an existing publisher or version.


## [v2.9.0] - 2026-05-30

### Added

- `-AllMatches` option on `Find-` functions to return all matching objects instead of
  failing when there are multiple matches.
- Added option for MSAL on-disk token cache so re-authentication is not required in every session.
- `Import-IRT` (alias: irt) to pre-load the module in the background while working in the terminal,
  reducing the wait on first use.

### Changed

- Many commands renamed to follow the `Verb-IRTNoun` naming convention.
- Updated the prompt function to be more brief.

### Removed

- Device-code auth is no longer available as a sign-in option.

### Fixed

- Commands no longer fail after token expiration; tokens are refreshed automatically.

### Security

- On-disk MSAL token cache is a security risk. Option is disabled by default.


## [v2.8.3] - 2026-05-27

### Fixed

- ip_info information was not being applied to some Unified Audit Log Excel sheets.


## [v2.8.2] - 2026-05-27

### Added

- `Find-AdDevice` and `Show-AdDevice` for on-premises Active Directory device investigation.
- Tree-view output added to `Show-AdUser` and `Show-AdDevice`.

### Fixed

- ip_info presence not being detected correctly at module startup.


## [v2.8.1] - 2026-05-26

### Added

- `Connect-IRT`: OIDC-based automatic cloud detection so the module selects the correct national cloud
  without having to use -Cloud parameter. -Cloud is optional and will skip OIDC detection.


## [v2.8.0] - 2026-05-25

### Added

- `Get-IRTServicePrincipalSignInLog` and `Show-IRTServicePrincipalSignInLog` for
  investigating service principal sign-in activity.
- `Set-IRTDeviceEnabled` for enabling or disabling Entra / Intune device records.
- `Remove-IRTDevice` for deleting a device record from Entra / Intune.
- Entra error code descriptions displayed alongside sign-in log results.
- `-ClearForceChangePasswordNextSignIn` option on `Reset-UserPassword`.
- Conditional formatting for datacenter IP addresses in Excel output.

### Changed

- `Find-Device` renamed to `Find-IRTDevice`.

### Fixed

- Bug in `Reset-ADUserPassword`.
- `Copy-IRTFunction` aliases not working correctly.


## [v2.7.0] - 2026-05-19

Initial tagged release. Core feature set:

- **Connections** -- `Connect-IRT` session manager for Graph, Exchange Online, and IPPS
  with tenant-aware prompting.
- **Sign-in logs** -- `Get-SignInLog`, `Get-NonInteractiveLog`, `Get-EntraAuditLog` with
  Excel export and IP enrichment.
- **Service principals** -- `Find-IRTServicePrincipal`, `Show-IRTServicePrincipal`.
- **Mailbox** -- inbox rule investigation, permission reporting, `Open-MailboxInOWA`.
- **Message trace** -- `Get-IRTMessageTrace`, `Request-IRTMessageTrace`.
- **Unified Audit Log** -- search and Excel reporting.
- **Users** -- `Get-IRTUser`, `Show-IRTUser`, `Reset-UserPassword` and related helpers.
- **Devices** -- `Find-IRTDevice`, `Show-DeviceInfo`.
- **Module config** -- `Import-IRTConfig` / `Set-IRTConfig` persistent configuration system.
- `Copy-IRTFunction` for exporting individual functions to ad-hoc scripts.
