#Requires -Version 5.1

# Purpose: Testing network connection from source computer/server to target computer/server
# Logic: Sequential testing of local config, DNS, ICMP, and TCP Port status with conditional TraceRoute.
<#
.DESCRIPTION
This script is a modular diagnostic tool designed for automated network validation and troubleshooting within enterprise environments. It follows a structured execution flow that mirrors the OSI model, beginning with local environment baselining via Get-NetIPConfiguration followed by an application-layer name resolution check using Resolve-DnsName (skipped cleanly if an IP address is provided). The script then validates Layer 3 reachability using ICMP and Layer 4 availability through a targeted TCP port test via Test-NetConnection. If the TCP port test fails, it conditionally initiates a -TraceRoute to isolate routing hops and potential blockages. To ensure consistent audit logging in Windows PowerShell 5.1+, all sections write in UTF-8 encoding and capture Warning and Error streams (3>&1 2>&1) into a dynamically named, timestamped text file.
#>
# Author: Matthew Hinton
# Script version: 9.2
# ==============================================================================
# ADJUSTABLE SETTINGS: Edit the 4 values below as needed
# ==============================================================================

# 1. The name of this computer (Leave as $env:computername for automatic detection)
$SourceServerName = $env:computername

# 2. The hostname (FQDN/short name) or IP address of the server you want to test.
#    Example (FQDN):     $TargetServerName = "app01.contoso.internal"
#    Example (short):    $TargetServerName = "app01"
#    Example (IPv4):     $TargetServerName = "10.0.0.10"
# Replace with a real target in the below line before running.
$TargetServerName = "10.0.0.10"

# 3. The TCP port number you want to test (e.g., 53 for DNS, 80 for HTTP, 443 for HTTPS)
[int]$TargetServerPort = 80

# 4. Where the log files will be saved on this computer
[string]$Dir = "D:\tools\logs"

# ==============================================================================
# END OF ADJUSTABLE SETTINGS (Do not edit below this line unless you know code)
# ==============================================================================

#Variable to help measure script execution time
$StopWatch = [System.Diagnostics.stopwatch]::StartNew()

# Date and Time variables
# This to format unique timestamped filename (FileDateTime example: 20260504T2039402559)
$CurrentDate       = Get-Date -Format "yyyy.MM.dd"
$CurrentTime       = Get-Date -UFormat "%R"
$CurrentDateTime   = Get-Date -Format FileDateTime

# Error log setup
function Write-GuardFailureLog {
    param(
        [string]$Directory,
        [string]$SourceHost,
        [string]$GuardName,
        [string]$Message,
        [string]$Stamp = $script:CurrentDateTime
    )

    if ([string]::IsNullOrWhiteSpace($Directory)) { return }
    $cleanDir = $Directory.Trim()
    if (-not (Test-Path -Path $cleanDir)) { return }

    if ([string]::IsNullOrWhiteSpace($Stamp)) { $Stamp = Get-Date -Format FileDateTime }
    $safeHost = if ([string]::IsNullOrWhiteSpace($SourceHost)) { $env:computername } else { $SourceHost }
    $failPath = Join-Path -Path $cleanDir -ChildPath "${Stamp}_${safeHost}_tnctest_FAILED.txt"

    $body = @"
GUARD FAILURE REPORT
Timestamp:  $CurrentDate $CurrentTime
Source:     $safeHost
Guard:      $GuardName
Message:    $Message
"@

    try {
        $body | Out-File -FilePath $failPath -Encoding utf8 -ErrorAction Stop
    } catch {
        # Best-effort failure log; do not mask the original terminating error.
    }
}

# ERROR CHECKING
# --- PowerShell version compatibility check ---
$SourceServerPowershellVersion = $PSVersionTable.PSVersion
if (($PSVersionTable.PSVersion.Major -lt 5) -or ($PSVersionTable.PSVersion.Major -eq 5 -and $PSVersionTable.PSVersion.Minor -lt 1)) {
    $msg = "This script requires PowerShell 5.1 or newer. Please execute from Windows 10/11 or Windows Server 2016+."
    Write-GuardFailureLog -Directory $Dir -SourceHost $SourceServerName -GuardName "PowerShellVersion" -Message $msg
    Throw $msg
}

# --- Input validation ---
# Purpose: Check if port number is valid
if ($TargetServerPort -lt 1 -or $TargetServerPort -gt 65535) {
    $msg = "Invalid port '$TargetServerPort'. Specify a TCP port number between 1 and 65535."
    Write-GuardFailureLog -Directory $Dir -SourceHost $SourceServerName -GuardName "TargetPortRange" -Message $msg
    Throw $msg
}
# Purpose: Remove leading/trailing spaces from target server name. Also, make sure it's not blank.
$TargetServerName = $TargetServerName.Trim()
if ([string]::IsNullOrWhiteSpace($TargetServerName)) {
    $msg = "Target server name or IP address cannot be blank."
    Write-GuardFailureLog -Directory $Dir -SourceHost $SourceServerName -GuardName "TargetServerName" -Message $msg
    Throw $msg
}
# Purpose: Remove leading/trailing spaces from directory name.
$Dir = $Dir.Trim()
if ([string]::IsNullOrWhiteSpace($Dir)) {
    Throw "Log directory path cannot be blank."
}

# Ensure the log folder exists; create it automatically if missing.
if (-not (Test-Path -Path $Dir)) {
    try {
        New-Item -ItemType Directory -Path $Dir -Force -ErrorAction Stop | Out-Null
    } catch {
        Throw "Cannot create log directory '$Dir'. Details: $($_.Exception.Message)"
    }
}

# --- Write-permission check ---
$ProbeFile = Join-Path -Path $Dir -ChildPath (".write_test_" + [guid]::NewGuid().ToString("N") + ".tmp")
try {
    [System.IO.File]::WriteAllText($ProbeFile, "")
    Remove-Item -Path $ProbeFile -Force -ErrorAction Stop
} catch {
    $msg = "Cannot write to log directory '$Dir'. Check folder permissions or update `$Dir. Details: $($_.Exception.Message)"
    Write-GuardFailureLog -Directory $Dir -SourceHost $SourceServerName -GuardName "WritePermission" -Message $msg
    Throw $msg
}

# Log file variables
$LogFileName       = "${CurrentDateTime}_${SourceServerName}_tnctest_report.txt"
$PathToLogFileName = Join-Path -Path $Dir -ChildPath $LogFileName

# --- Main Execution ---

$Header = @"
*********************************************************
NETWORK TEST REPORT
Source Server: $SourceServerName
Source PowerShell Version: $SourceServerPowershellVersion
Target Server: $TargetServerName
Target Port:   $TargetServerPort
Report Date:   $CurrentDate
Report Time:   $CurrentTime
*********************************************************
"@

$Header | Out-File -FilePath $PathToLogFileName -Encoding utf8

# 0. Capture local IP and DNS settings to establish the starting configuration of this host.
"`n[0] Source IP configuration:" | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
# Using All and Detailed flags to get the complete property set for every single network interface on the system
# 3>&1 2>&1 merges any warning and error messages into the standard output stream
Get-NetIPConfiguration -All -Detailed 3>&1 2>&1 | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8

# 1. Check DNS name resolution (skip forward lookup cleanly if target is already an IP address).
"`n[1] Checking DNS Resolution..." | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
$ParsedIP = $null
if ([ipaddress]::TryParse($TargetServerName, [ref]$ParsedIP)) {
    "Target '$TargetServerName' is an IP address; skipping forward DNS lookup." | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
} else {
    try {
        Resolve-DnsName -Name $TargetServerName -ErrorAction Stop | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
    } catch {
        "CRITICAL: DNS Resolution failed for '$TargetServerName'. Details: $($_.Exception.Message)" | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
    }
}

# 2. Test general reachability (ICMP / detailed baseline)
"`n[2] Testing General Connectivity (ICMP)..." | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
Test-NetConnection -ComputerName $TargetServerName -InformationLevel "Detailed" 3>&1 2>&1 | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8

# 3. Test if the specific TCP application port is open and accepting traffic.
"`n[3] Testing Connection to TCP Port: $TargetServerPort..." | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
$testResult = Test-NetConnection -ComputerName $TargetServerName -Port $TargetServerPort -InformationLevel "Detailed" 3>&1 2>&1
$testResult | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8

# 4. If the port test fails, run a TraceRoute to identify where traffic is dropping.
$PortTestSucceeded = ($testResult | Where-Object { $_ -is [System.Management.Automation.PSObject] -and $null -ne $_.TcpTestSucceeded } | Select-Object -Last 1).TcpTestSucceeded
if ($PortTestSucceeded -eq $false) {
    "`n[!] TCP Port Test FAILED. Running TraceRoute to locate network blockage..." | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
    Test-NetConnection -ComputerName $TargetServerName -TraceRoute 3>&1 2>&1 | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
} elseif ($PortTestSucceeded -eq $true) {
    "`n[+] TCP Port Test SUCCESSFUL." | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
} else {
    "`n[!] TCP Port Test result could not be evaluated (see warnings/errors above). Running TraceRoute..." | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
    Test-NetConnection -ComputerName $TargetServerName -TraceRoute 3>&1 2>&1 | Out-File -FilePath $PathToLogFileName -Append -Encoding utf8
}

$StopWatch.Stop()

# Final console summary
Write-Output "`nScript run complete."
Write-Output "The report is saved at: $PathToLogFileName"
#Script execution time
"Script execution time (ms) to create report: " + $StopWatch.Elapsed.TotalMilliseconds | Out-File -FilePath $PathToLogFileName -Encoding utf8 -Append
"Script execution time (s) to create report: " + $StopWatch.Elapsed.TotalSeconds | Out-File -FilePath $PathToLogFileName -Encoding utf8 -Append

