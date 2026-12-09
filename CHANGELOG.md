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

- `Get-IRTUnifiedAuditLog -RecordType` limits a search to one or more record types.

### Fixed

- `Get-IRTUnifiedAuditLog` reported 0 logs when Exchange refused a search, so a failed
  search looked like a tenant with no matching activity. It now retries, then marks the
  results DATA MISSING.
- The user investigation guide said `Get-IRTUnifiedAuditLog` searches 30 days by
  default. The guide now gives the real default, 1 day.
- Token cache and Graph module load failures showed misleading errors instead of the
  real cause. The error now includes the underlying load error, or names
  Microsoft.Graph.Authentication when it is not imported.

## [v2.10.1] - 2026-08-02

### Changed

- The import banner shows the module version and a link to the docs site.
- New guides for user investigations, service principal investigations, and on-prem AD
  remediation.

### Fixed

- On-prem commands failed in remote sessions while importing the module. They no longer
  load PSFramework, which is not installed in those sessions.
- Broken links on the docs site. The command reference was regenerated so page names
  match the current command names.

## [v2.10.0] - 2026-06-30

### Added

- `Get-IRTAccessToken` returns an access token for Graph, Exchange, or IPPS, for manual
  REST calls and scripts.
- `Connect-IRTRunspaceExchange` connects to Exchange inside a PowerShell runspace without
  a sign-in prompt.
- `Get-IRTAllEntraDevice` exports every Entra ID device to a spreadsheet.
- `Get-IRTEmailSearch` manages existing compliance email searches: start, wait, view
  results, purge matched email, or delete.
- `Find-IRT*` commands: `-FromClipboard` searches for each line on the clipboard.
- `Get-IRTEntraSignInLog -DeviceCode` shows only device code sign-ins.

### Changed

- Fewer sign-in prompts when the token cache holds accounts from several tenants. With
  `EnableTokenCache` on, a tenant you used before needs no prompt, even in a new
  PowerShell session.
- IPPS no longer prompts for sign-in after Exchange signs in.
- The persistent token cache works offline. Its library ships with the module instead of
  downloading on first connect.
- Token cache setup failures show as errors instead of warnings.
- `Get-IRTLicenseReport` prints a plain table, which fixes broken output in playbooks,
  and highlights E5 licenses.
- `Get-IRTEntraSignInLog` no longer times out on large date ranges.
- `Get-IRTUnifiedAuditLog` retries failed chunks and marks results it could not fully
  retrieve.
- Module re-import and playbook startup are faster.

### Fixed

- Reconnecting or refreshing Exchange or IPPS dropped the other service's connection.
  Only the service being refreshed is reconnected now.
- `Connect-IRT -Refresh` dropped scopes added with `-AdditionalScope`. It now includes
  them when it gets the new token.
- Graph calls failed for up to an hour after granting admin consent in a new tenant. The
  session now gets a new Graph token with the granted permissions.
- Long `Get-IRTUnifiedAuditLog` searches and playbooks failed after about an hour, when
  tokens expired. They now refresh tokens as they run.
- Playbook steps sometimes failed when several started at the same time. Steps now load
  the module one at a time.
- `Start-IRTPlaybook` removed the tenant domain from the terminal title. Steps no longer
  change the title.
- Most `Start-IRTPlaybook` steps could fail silently when the installed module version
  differed from the one the session was running. Steps now load the session's version.
- The dependency check crashed when more than one required module was missing. It now
  handles required modules that have no installed version.
- `Connect-IRT` could report the wrong account or Graph connection state. The account now
  comes from the live connection, and the Graph state from a live Graph call.
- IP enrichment failed on large sign-in log pulls. IPs are now sent to ip_info in
  batches.

### Security

- `Connect-IRT` and `Get-IRTAccessToken` reject tokens issued for a different tenant.
  Before, a token from the account's home tenant could connect the session to the wrong
  tenant.


## [v2.9.2] - 2026-06-10

### Fixed

- `Show-IRTEntraAuditLog` failed to import from XML.
- The `Show-` log commands crashed or prompted when given neither log objects nor
  `-XmlPath`. They now show a clear error.
- `Show-IRTServicePrincipal` crashed when there were no results. It now counts results
  in a way that works when there are none.


## [v2.9.1] - 2026-06-07

### Added

- `New-IRTEmailSearch` builds and starts a compliance email search from interactive
  prompts. (partially complete)
- `Get-TenantOidc` is now public. It returns a tenant's name, ID, and cloud from a domain
  or tenant ID.
- `Start-IRTPlaybook -NewTab` opens the investigation folder in a new Windows Terminal
  tab, so you can keep working while the playbook runs.
- `Get-IRTUnifiedAuditLog -ResultLimit` stops a search after that many records. Searches
  longer than 6 months are split automatically.
- The module loads faster. `Install-IRTDependencies` installs missing dependencies.
- IP address highlighting rules in exports come from a spreadsheet you can edit.

### Fixed

- `Get-IRTTenantOwner` treated failed cross-cloud lookups as successful. It now checks the
  tenant's cloud first, and skips the Graph lookup with a warning when the tenant is in a
  different cloud.
- `Install-IRTDependencies` failed on publisher or version conflicts, and one failed
  install made later installs in the session fail. It now installs with
  `-SkipPublisherCheck` and `-AllowClobber`, and reports a failure with an error instead
  of an exit code that stayed set for the rest of the session.


## [v2.9.0] - 2026-05-30

### Added

- `-AllMatches` option on `Find-` functions to return all matching objects instead of
  failing when there are multiple matches.
- Optional on-disk token cache, so you don't have to sign in again in every session. It is
  off by default, because tokens stored on disk are a security risk.
- `Import-IRT` (alias: irt) to pre-load the module in the background while working in the terminal,
  reducing the wait on first use.

### Changed

- Many commands renamed to follow the `Verb-IRTNoun` naming convention.
- Updated the prompt function to be more brief.

### Removed

- Device-code auth is no longer available as a sign-in option.

### Fixed

- Commands no longer fail after token expiration; tokens are refreshed automatically.


## [v2.8.3] - 2026-05-27

### Fixed

- ip_info information was not being applied to some Unified Audit Log Excel sheets. All
  sheets now use the IpAddress column name that enrichment looks for.


## [v2.8.2] - 2026-05-27

### Added

- `Find-AdDevice` and `Show-AdDevice` for on-premises Active Directory device investigation.
- Tree-view output added to `Show-AdUser` and `Show-AdDevice`.

### Fixed

- ip_info presence not being detected correctly at module startup. Startup now saves
  the result of the ip_info check to the config.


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

- Bug in `Reset-ADUserPassword`. It now requires a mode switch, such as
  `-RandomCharacters`, because without one it set no random password.
- `Copy-IRTFunction` aliases not working correctly. The module now exports them all, and
  `CopyIRTFunction` replaces `CopyIRT`.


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
