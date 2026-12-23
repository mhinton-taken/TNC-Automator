# TNC-Automator

# Use Case
In enterprise environments with complex firewall requirements, manual port validation is prone to human error. This tool provides a standardized, repeatable way to test or audit connectivity during server builds or application deployments.

# Purpose
The TNC-Automator is a specialized diagnostic tool designed to streamline network validation between source and target systems. By automating the native Test-NetConnection (tnc) cmdlet, it replaces manual connectivity checks with a standardized, repeatable process. All findings are aggregated into a timestamped log file, providing IT professionals with a comprehensive audit trail for enterprise troubleshooting and change management.

# Non-technical summary
This script acts as a digital automated "health check" for network connections between your server and a target destination. Instead of just checking if a server is "on" or "off," it systematically investigates the connection in four logical steps: 
1) it confirms if the server’s name can be found (DNS)
2) it checks if the server is reachable at all (Ping)
3) it tests if the specific application service is open for business (Port)
4) Finally, if the connection fails, it automatically maps out the entire network path to pinpoint exactly where the signal is getting blocked.
All of these findings are automatically saved into a timestamped text report, allowing you to provide clear evidence to network or security teams without having to manually run multiple complex commands.

# Technical summary
This script is a modular diagnostic tool designed for automated network validation and troubleshooting within enterprise environments. It follows a structured execution flow that mirrors the OSI model, beginning with local environment baselining via Get-NetIPConfiguration followed by a Layer 7 name resolution check using Resolve-DnsName. The script then validates Layer 3 reachability using ICMP and Layer 4 availability through a targeted TCP port test via Test-NetConnection. A key technical feature is the conditional diagnostic escalation: the script evaluates the TcpTestSucceeded boolean property and only initiates a -TraceRoute if the port test fails, optimizing execution time. To ensure comprehensive audit logging, it utilizes stream redirection (3>&1 2>&1) to capture the Warning and Error streams into a dynamically named, timestamped text file, providing a complete forensic record of connectivity failures and routing hops.

# Features
* **Accuracy:** Eliminates manual data entry errors in log files.
* **Automation:** Replaces 5+ manual commands with one execution.
* **Baseline Capture:** Records local IP and DNS configurations at the start of every test to provide context for the results.  
* **Conditional Escalation:** Automatically initiates a -TraceRoute only if the specific port test fails, saving time during successful checks.
* **Layered Diagnostics:** Progressively tests DNS (Layer 7), ICMP Reachability (Layer 3), and TCP Port Availability (Layer 4).
* **Logging:** Utilizes stream redirection to capture warnings and errors into a timestamped, UTF-8 encoded text file for audit trails.    
* **Security:** Script is designed for use in restricted environments. It requires no external modules. It utilizes native Windows PowerShell cmdlets to maintain security compliance.
* **Standardization:** Every team member who uses the script produces the same report format.

# Prerequisites
* **PowerShell Version:** PowerShell 5.x or later. (Tested on 5.1+; Script has safeguards against PS 4.0 and older)
* **Operating System:** Compatible with Windows 10/11 and Windows Server 2016 or newer.  
* **Permissions:** May require Administrator privileges to create log directories or perform certain network tests.  

# Installation
* Download the TNC-Automator_versionnumber_ps1.txt file.
* Then rename it to TNC-Automator.ps1
* Place it in your desired tools directory (e.g., D:\tools\).  D:\tools\ is the default in the script.  It can be changed before running.

# How to Use
* Before running, open TNC-Automator.ps1 in any text editor.
* Update the variables listed inside the **Adjustable Settings** section at the top of the script:
```
# 1. The name of this computer (Leave as $env:computername for automatic detection)
$SourceServerName = $env:computername

# 2. The name or IP address of the server you want to test. The default value is an example/placeholder rather than a literal target.
$TargetServerName = "10.0.0.x"

# 3. The port number you want to test (e.g., '53' for DNS, '80' for HTTP or '443' for HTTPS)
$TargetServerPort = '80'

# 4. Where the log files will be saved on this computer. 
# IMPORTANT: Ensure the path ends with a backslash \
$Dir = "D:\tools\logs\"
```
* Run the script from a PowerShell terminal:
```powershell
.\TNC-Automator.ps1
```
# Output
The script generates a report named with the format: `YYYYMMDDTHHMMSS_SourceComputer_tnctest_report.txt`.
The report includes:
1.  **Header:** Source/Target details and timestamps.
2.  **Local Config:** Current IP configuration of the source machine.
3.  **DNS Check:** Results from `Resolve-DnsName`.
4.  **Connectivity:** Detailed ICMP and TCP port results.
5.  **Route Analysis:** (Conditional) Full TraceRoute if the port is unreachable.

## Safety Features
The script includes a built-in compatibility check that will `Throw` a terminating error if executed on PowerShell versions 4.0 or older to prevent inaccurate results or command failures.

---
**Author:** Matthew Hinton
