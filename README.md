# TNC-Automator (v9.2)

A PowerShell 5.1+ network validation and triage script that runs sequential, OSI-aligned connectivity checks and writes UTF-8 forensic reports to disk. It replaces ad-hoc manual commands with repeatable output for server builds, firewall audits, and incident handoffs.

## Technical Summary

Following an OSI-style flow, `TNC-Automator_v9dot2.ps1` baselines local interfaces via `Get-NetIPConfiguration -Detailed`, skips forward `Resolve-DnsName` when given an IP address, checks ICMP reachability and TCP port availability via `Test-NetConnection`, and conditionally runs `-TraceRoute` when `TcpTestSucceeded` is `$false` or indeterminate. Warning and Error streams (`3>&1 2>&1`) are merged into UTF-8 logs alongside script execution timing from `[System.Diagnostics.Stopwatch]`.

## Features

- **Repeatable OSI checks:** Baseline IP config, conditional DNS lookup, ICMP, TCP port test, and conditional TraceRoute.
- **Zero external dependencies:** Uses native Windows PowerShell 5.1+ cmdlets.
- **Stream & timing capture:** Redirects `3>&1 2>&1` into UTF-8 reports and appends elapsed milliseconds/seconds.
- **Pre-flight guards:** Validates PS 5.1+, port range (`1–65535`), non-blank trimmed inputs, folder creation, and NTFS/share write access.

## Prerequisites

- **PowerShell:** Windows PowerShell 5.1 or newer (`#Requires -Version 5.1`).
- **OS:** Windows 10/11 or Windows Server 2016+.
- **Permissions:** Sufficient rights to read network state and write to the target log folder (Administrator may be required for certain tests/paths).

## Installation & Configuration

1. Place `TNC-Automator_v9dot2.ps1` in your tools folder (for example, `D:\tools`).
2. Edit the 4 variables in the script under **ADJUSTABLE SETTINGS** section:
   - `$SourceServerName` — Defaults to `$env:computername`.
   - `$TargetServerName` — FQDN, short name, or IPv4 address (replace placeholder `10.0.0.10`).
   - `[int]$TargetServerPort` — Integer TCP port `1–65535` (e.g., `80`, `443`).
   - `[string]$Dir` — Log output folder (e.g., `D:\tools\logs`; trailing backslash not required).
3. Run: `.\TNC-Automator_v9dot2.ps1`

## Output & Failure Logs

- **Success / network diagnostic report:** The script outputs a network diagnostic report with a filename similar to "*_tnctest_report.txt". Specifically, `<FileDateTime>_<SourceServerName>_tnctest_report.txt` (UTF-8) containing header metadata, `[0]`–`[4]` sections, and execution time.
- example1_tnctest_report.txt shows a successful network test output.
- example2_tcp-failure-and-traceroute_tnctest_report.txt shows that a TCP Port Test to port 8080 FAILED.
- **Guard failure log:** The guards check for invalid parameters. When a guard trips, it throws an error to PowerShell console and creates a "*_tnctest_FAILED.txt" file. The latter assuming `$Dir` is available, `Write-GuardFailureLog` writes `<FileDateTime>_<SourceServerName>_tnctest_FAILED.txt` (UTF-8) before re-throwing. If `$Dir` cannot be created or written to, the script still throws without masking the error.
- For example, if an impossible port number is entered in the `[int]$TargetServerPort` variable, then a script error gets thrown and logged. See the file "example3_20261226T1633136319_WORKSTATION-01_tnctest_FAILED.txt" for an example.

## Companion Documentation

- **Runbook:** See `TNC-Automator_Runbook_v2.docx` in this repository for step-by-step operational procedures, a triage decision matrix, and escalation guidance.
- **Note on sample logs:** The three `example*` files use anonymized hostnames and RFC 5737 documentation IP addresses (`192.0.2.x`).

## Author

Matthew Hinton
