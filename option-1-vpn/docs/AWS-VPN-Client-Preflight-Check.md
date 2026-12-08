# AWS VPN Client (AWS Client VPN) - Windows Pre-flight Check

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

[Back to the option 1 README](../README.md)

| Item | Value |
| --- | --- |
| Document version | 2.1 |
| Script | `Test-AWSVPNClient.ps1` |
| Script version | 2.1.0 (full script in section 8) |
| Drive test | `Test-S3DriveClientVPN.ps1` (section 10). It connects the drive, so run it only after the pre-flight check passes. |
| Client covered | AWS VPN Client (the AWS provided client for AWS Client VPN), version 6.x |
| Changes the machine? | No. It only reads, then writes its own two report files. |
| Runs as | Admin (all checks) or standard user (admin-only checks skipped). It asks when it starts. |
| Security review | Section 6. **IT admin must read before running.** |

## 1. Purpose

The script checks a Windows 11 laptop for the known reasons the AWS VPN Client can fail to install, start, or connect, plus the laptop side of an S3 drive. It runs 10 numbered steps. Each step and sub-step number in this guide matches a `STEP n.n` comment in the script.

**Goal:** attach Amazon S3 as a drive on Windows 11 laptops through an Amazon S3 File Gateway SMB share, reached over the VPN. Steps 2 to 8 confirm the VPN client can work. Step 9 checks the laptop side of the SMB drive. The script doesn't map the drive or sign in to the gateway.

In option 1's proof of concept, every user opens the drive with one shared guest password, and Windows signs in to the gateway with NTLM, an older Windows sign-in method. Step 9.5 checks that NTLM is not blocked, and step 9.6 checks that the laptop's own networks don't overlap the VPN's address ranges. The separate drive test in section 10 then proves that the drive works.

## 2. Flow at a glance

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Arial','fontSize':'14px','primaryColor':'#FFFFFF','primaryBorderColor':'#0B2A4A','primaryTextColor':'#0B2A4A','lineColor':'#5B6B7B','clusterBkg':'#F2F5F8','clusterBorder':'#B8C4D0'}}}%%
flowchart TB
    S1["<b>1 Start-up</b><br/>Reminder, admin or standard mode"]
    subgraph LAPTOP["Laptop checks (steps 2 to 7)"]
        direction LR
        S2["<b>2 Windows, CPU, .NET</b><br/>Windows 11, x64 or Arm64"]
        S3["<b>3 Client install</b><br/>Version, files, signed, service"]
        S4["<b>4 TAP adapter</b><br/>Exact name, enabled, healthy"]
        S5["<b>5 Conflicts</b><br/>Other VPN, Dell files"]
        S6["<b>6 SAML ports</b><br/>TCP 8096-8115 free"]
        S7["<b>7 Firewall</b><br/>443 and 1194 not blocked"]
        S2 --> S3 --> S4
        S5 --> S6 --> S7
    end
    S8["<b>8 Config file and endpoint</b><br/>Only with -OvpnFile"]
    S9["<b>9 S3 File Gateway drive</b><br/>SMB, NTLM, TCP 445, ranges"]
    S10["<b>10 Results</b><br/>Screen, .txt and .csv, exit code"]
    S1 --> LAPTOP --> S8 --> S9 --> S10
    classDef step fill:#FFFFFF,stroke:#0B2A4A,stroke-width:1.25px,color:#0B2A4A
    classDef optional fill:#FFFFFF,stroke:#5B6B7B,stroke-width:1.25px,stroke-dasharray:5 4,color:#0B2A4A
    classDef goal fill:#E6EEF6,stroke:#0B2A4A,stroke-width:2px,color:#0B2A4A
    classDef result fill:#0B2A4A,stroke:#0B2A4A,stroke-width:2px,color:#FFFFFF
    class S1,S2,S3,S4,S5,S6,S7 step
    class S8 optional
    class S9 goal
    class S10 result
```

The laptop checks run first, then the optional config file and endpoint checks (dashed). Step 9 checks the laptop side of the S3 drive (SMB), and step 10 writes the reports.

## 3. The steps

### Before you start

The script shows this reminder when it starts. At the end, it lists any VPN it found connected.

1. **Disconnect and quit other VPN or tunnel apps**, for example Cisco AnyConnect / Secure Client, GlobalProtect, FortiClient, OpenVPN, Zscaler, Cloudflare WARP, Tailscale, WireGuard, and the AWS Verified Access Connectivity Client. AWS says other VPNs must be disconnected.
2. **Leave the AWS VPN Client disconnected**, unless you're running the gateway test (`-GatewayHost`), which needs it connected.
3. **Don't turn off antivirus, EDR, or the firewall.** The script never needs them off. If one gets in the way, IT handles exclusions.

### Admin or standard user

When the script starts, it shows whether the window is admin (elevated) or a standard user, lists which checks need admin, and asks how to run:

- **Admin mode:** runs every check. The window must be elevated (Run as administrator). If it isn't, the script stops and says how to reopen it. It never elevates itself.
- **Standard mode:** skips the admin-only checks and marks them **SKIP**, so a standard-user run never shows a result it can't back up.
- **Unattended runs (Intune, SCCM):** pass `-Mode Admin` or `-Mode Standard`. With no one to ask, the script picks Admin if the window is elevated, otherwise Standard.

**Checks that need admin.** A check is listed if it needs admin, or if it isn't confirmed to work without it.

| Step | Check | Why it needs admin |
| --- | --- | --- |
| 7.1 | Outbound rules blocking 443 or 1194 | Reading active firewall rules is not confirmed to work without admin |
| 7.2 | Default outbound action | Reading active firewall profiles is not confirmed to work without admin |
| 9.2 | SMB signing and guest logon settings | Not confirmed to work without admin |
| 9.3 | Outbound rules blocking TCP 445 | Reading active firewall rules is not confirmed to work without admin |
| 9.5 | NTLM sign-in not blocked | Reading the SMB client's NTLM setting is not confirmed to work without admin |

**Checks that don't need admin** (they run the same in both modes): 2.1, 2.2, 3.1, 3.2, 3.3, 3.4, 4.1, 4.2, 5.1, 5.2, 6.1, 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 9.1, 9.4, 9.6.

Step 1 (start-up) and step 10 (results) run in both modes.

### Step 1 - Start-up

- **1.1** Reads the options: mode, optional .ovpn file, expected and minimum supported versions (6.3.1 and 6.1.1), gateway, the VPN's address ranges, skip network tests, and report folder.
- **1.2** Shows the "before you start" reminder, detects whether the window is admin or standard user, lists which checks need admin, and asks which mode to run.
- **1.3** Sets up the report file names and helper functions.
- **1.4** Stops if the report folder doesn't exist, and warns if it looks cloud-synced (OneDrive, Dropbox and similar).

### Step 2 - Windows, CPU and .NET

- **2.1** Confirms an x64 or Arm64 CPU. AWS ships a separate installer for each.
- **2.2** Confirms Windows 11 and the .NET Framework AWS requires: 4.7.2 or newer on x64, 4.8.1 or newer on Arm64. Windows 11 22H2 and later already include 4.8.1, so this normally passes.

### Step 3 - Client install

- **3.1** Confirms the AWS VPN Client is installed, only once, and at a supported version. AWS marks versions before 6.1.1 as no longer supported. Anything older than 6.3.1 gets a warning.
- **3.2** Confirms the main program files are where AWS documents them (the app, the command-line tool, and the `aws-client-vpn-daemon.exe` service).
- **3.3** Confirms the program files have valid digital signatures from Amazon.
- **3.4** Confirms the client's Windows service is running.

### Step 4 - TAP-Windows adapter

The client uses a virtual network adapter for the tunnel.

- **4.1** Confirms an adapter named exactly `AWS VPN Client TAP-Windows Adapter V9` exists. AWS says a different name causes the "address space ... has changed" disconnect pop-up, and no adapter at all stops the connection.
- **4.2** Confirms the adapter isn't disabled and its driver shows no errors. "Disconnected" is normal while the VPN is off.

### Step 5 - Conflicts

- **5.1** Checks that no other VPN or tunnel adapter is connected and no other OpenVPN tunnel (`openvpn.exe`) is running. AWS lists another OpenVPN process as a cause of "cannot connect".
- **5.2** Looks for three Dell Backup and Recovery shell files that AWS says can crash the client when you browse for a config file.

### Step 6 - SAML sign-in ports

- **6.1** Confirms no other app is listening on TCP ports 8096-8115. AWS reserves these for sign-in on SAML/SSO endpoints.

### Step 7 - Firewall

AWS Client VPN uses port 443 or 1194, over TCP or UDP.

- **7.1** *(needs admin)* Finds enabled Windows Firewall outbound rules that block 443 or 1194 for all programs or for the client.
- **7.2** *(needs admin)* Flags any firewall profile that blocks outbound traffic by default.

### Step 8 - Config file and endpoint (only with -OvpnFile)

- **8.1** Confirms the .ovpn file exists and isn't empty.
- **8.2** Reads the endpoint host, port, and protocol from the file, and warns if the port isn't 443 or 1194.
- **8.3** Confirms the file has sign-in material: a client certificate and key, a username/password line, or SAML. AWS says a missing certificate and key causes the error "The config should have either cert and key or auth-user-pass specified."
- **8.4** Confirms the `remote-random-hostname` line is present. Without it, AWS says DNS lookups of the endpoint can fail.
- **8.5** Looks up the endpoint name with a random prefix, the same way the client does. Skipped with `-SkipNetworkTests`.
- **8.6** For TCP endpoints, tests a connection on the endpoint's port. UDP can't be tested without a real VPN handshake, so it's reported as info. Skipped with `-SkipNetworkTests`.

The file's contents (which can include a private key) are cleared from memory after 8.4 and are never printed or saved.

### Step 9 - S3 File Gateway drive (SMB)

The goal is to map an Amazon S3 File Gateway SMB share as a drive. The gateway takes SMB on TCP port 445.

- **9.1** Confirms the Windows Workstation service, which maps network drives, is running.
- **9.2** *(needs admin)* Reads (never changes) the SMB client's signing and insecure guest logon settings. Windows 11 24H2 requires SMB signing by default, so the gateway's SMB security level must support signing. Warns if insecure guest logons are on.
- **9.3** *(needs admin)* Finds enabled Windows Firewall outbound rules that block TCP 445.
- **9.4** Only with `-GatewayHost`: tests a TCP connection to the gateway on port 445. Connect the AWS VPN Client first.
- **9.5** *(needs admin)* Checks that Windows may use NTLM, an older Windows sign-in method, to sign in to other computers. The shared guest account signs in with NTLM, so a policy that blocks NTLM stops the drive. Only IT can decide on an exception for the gateway.
- **9.6** Checks that no route on the laptop overlaps the VPN's address ranges: the gateway's network (default `10.40.0.0/16`) and the range for VPN users (default `10.50.0.0/22`). An overlap, for example with a home or office network, can send the drive's traffic to the wrong place. Leave the VPN disconnected for this check. Give other ranges with `-NetworkRanges` if Terraform uses other values. The ranges can be changed in Terraform without a Windows administrator.

### Step 10 - Results

- **10.1** Prints every check with its step number, color-coded, with a fix under each WARN, FAIL or SKIP. Checks that need admin are tagged "(needs admin)". The summary lists any skipped checks and reminds you to disconnect any VPN it found.
- **10.2** Saves a .txt report and a .csv to the report folder (Desktop by default). Both record the script version, run time, mode, and which checks need admin, and are marked internal/sensitive. The CSV has a guard against formula injection.
- **10.3** Sets the exit code (see section 4) so tools like Intune can spot problem laptops.

## 4. Reading the results

| Status | Color | Meaning |
| --- | --- | --- |
| FAIL | Red | Will stop the client or drive from working. Fix before going further. |
| WARN | Yellow | Might cause problems. Read the detail line. |
| PASS | Green | Check passed. |
| INFO | Gray | Background info, no action needed. |
| SKIP | Dark gray | Needs admin, so it was skipped in standard mode. Run in Admin mode to include it. |
| ERROR | Magenta | The check itself couldn't run. Usually fixed by running in Admin mode. |

**Exit codes:** 0 = no FAIL (or you chose Quit), 1 = at least one FAIL, 2 = report folder not found, 3 = Admin mode chosen in a window that isn't elevated.

## 5. Change log

| Version | Date | Change |
| --- | --- | --- |
| 2.1 | 2026-12-08 | Added the NTLM block check (9.5), the address range check (9.6, with `-NetworkRanges`), and the separate drive test in section 10. Script 2.1.0. |
| 2.0 | 2026-12-08 | Full review. Fixed a bug where reading a missing registry value (.NET) could show ERROR, and one where finding no firewall block rules could show ERROR. The SAML port check now recognizes the AWS client by process name, so it no longer needs admin. Removed checks that added no value: separate .NET check (folded into 2.2), pre-6.0 file paths, separate TAP driver check (merged into 4.2), running VPN apps (a VPN app can run while disconnected, so only a connected VPN is checked now), antivirus product list, third-party firewall list, general HTTPS test, clock check, log folder and log scans, proxy info, and the other-AWS-client note. Steps renumbered (now 10). Script 2.0.0. |
| 1.3 | 2026-12-08 | Admin or standard mode at start; "before you start" reminder. Script 1.2.0. |
| 1.2 | 2026-12-08 | Removed the Framework column from the security review. Script 1.1.1. |
| 1.1 | 2026-12-08 | Added S3 File Gateway SMB checks. Script 1.1.0. |
| 1.0 | 2026-12-08 | First version, with security review. Script 1.0.0. |

## 6. Security review for IT admins

> [!IMPORTANT]
> **IT admin: please read before running this script.** A line-by-line review found no code that changes settings, installs or downloads anything, runs encoded or hidden commands, or sends data off the laptop. Everything below is either expected behavior that security tools may flag, or data the script reads or saves that needs care. Items marked **HIGH** are the most likely to raise an alert or a policy question.

| # | What the script does | Why it could be flagged | Built-in safeguard / IT action |
| --- | --- | --- | --- |
| S1 | Can run with admin rights (Admin mode) | Admin scripts are high-trust and can change anything. | Admin is optional. Standard mode skips the admin-only checks. The script never elevates itself and changes nothing in either mode. Run only a copy IT has reviewed. |
| S2 | **HIGH** Run steps use `ExecutionPolicy Bypass` and `Unblock-File` | Both turn off the script-signing safety check for this run. | Bypass only lasts for the open window and isn't saved. Better: sign the script with your org code-signing certificate and run it under AllSigned or RemoteSigned. Record the approved file's SHA-256 hash (`Get-FileHash`). |
| S3 | Reads network adapters, listening ports (8096-8115), the client's Windows service, firewall rules and SMB client settings | Can look like discovery activity to EDR tools. | Read-only. Results only go to the local report. Tell the SOC before a fleet run, or allowlist the approved script hash. |
| S4 | **HIGH** With `-OvpnFile`, reads the .ovpn file, which can contain the user's VPN private key | Anything that reads a private key needs care. | Only the host, port and protocol are reported. The key is never printed or saved, and the file text is cleared from memory after step 8.4. Keep the .ovpn file itself protected, since it can log a user into the VPN. |
| S5 | With `-OvpnFile`, looks up the VPN endpoint and (for TCP endpoints) opens a TCP connection to it | PowerShell making network connections is often flagged. | Handshake only; no data is sent. Skip with `-SkipNetworkTests`. |
| S6 | **HIGH** Reports list software, network adapters, firewall rules and host names | An attacker could use this inventory. | Each report is marked internal/sensitive. Step 1.4 warns if the report folder syncs to OneDrive or similar. Use `-ReportFolder` for a local folder, and delete reports when done. Handle them per your agency rules (for example as CUI if that applies). |
| S7 | Writes a CSV built from system values | A name starting with `=` could run as a formula in Excel (CSV injection). | Built-in guard: any value starting with `= + - @` gets a leading `'` so Excel treats it as text. |
| S8 | Signature check accepts any valid signature whose signer name contains "Amazon" | A name match is weaker than checking the exact certificate. | Good enough to catch unsigned or tampered files. For stronger proof, IT can compare the signer certificate thumbprint with a known-good install. |
| S9 | **HIGH** Common online fixes for Windows 11 SMB drive problems turn off SMB signing or turn on insecure guest logons | Both weaken protection against tampering and credential theft. Microsoft recommends against them. | The script never changes these and warns if guest logons are on. Fix it on the gateway side: pick an SMB security level that supports signing (or encryption for sensitive data), and use Active Directory sign-in where possible. |
| S10 | With `-GatewayHost`, opens a TCP connection to the gateway on port 445 (SMB) | Outbound SMB is watched because attackers use it to move between machines. | Only runs when you give `-GatewayHost`. Handshake only; no sign-in, no file access. IT should allow 445 only to the gateway address. |
| S12 | Reads the laptop's network routes (step 9.6) | It can reveal home or office network ranges. | Read-only. Only the overlapping ranges go in the report. |
| S13 | **HIGH** The drive test in section 10 connects the drive with `net use`, and writes, reads and deletes one test file | Connecting a share with a user name can look like an attacker moving to another computer, and data loss prevention may react to the file. | It is a separate script that runs only after IT agrees. Windows asks for the password, and the script never reads or stores it. It disconnects the drive at the end, even when a step fails. |
| S11 | Fix suggestions sometimes involve security controls | Some fixes loosen security if applied without review. | The script never applies a fix, and it tells testers not to turn off antivirus, EDR or the firewall. Fixes that change firewall rules, IPv6 settings, file ownership or services are marked for IT. |

**What the script doesn't do:** it doesn't change settings, install or delete anything, download anything, use `Invoke-Expression` or encoded commands, list antivirus or EDR products, store passwords or keys, map drives, sign in to the gateway, or send results anywhere. The only files it writes are its own .txt and .csv reports. The separate drive test in section 10 is the only part that connects the drive and writes a file, and it saves no report.

## 7. Sources

- [AWS Client VPN for Windows: requirements and ports (AWS)](https://docs.aws.amazon.com/vpn/latest/clientvpn-user/client-vpn-connect-windows.html)
- [Troubleshooting Windows clients (AWS)](https://docs.aws.amazon.com/vpn/latest/clientvpn-user/windows-troubleshooting.html)
- [Endpoint security compatibility: program paths (AWS)](https://docs.aws.amazon.com/vpn/latest/clientvpn-user/client-vpn-connect-windows-endpoint-security.html)
- [Windows client release notes (AWS)](https://docs.aws.amazon.com/vpn/latest/clientvpn-user/client-vpn-connect-windows-release-notes.html)
- [What is AWS Client VPN: ports 443 and 1194 (AWS)](https://docs.aws.amazon.com/vpn/latest/clientvpn-admin/what-is.html)
- [AWS VPN Client download (AWS)](https://aws.amazon.com/vpn/client-vpn-download/)
- [.NET Framework on Windows 11 (Microsoft)](https://learn.microsoft.com/dotnet/framework/install/on-windows-11)
- [S3 File Gateway setup requirements, including port 445 (AWS)](https://docs.aws.amazon.com/filegateway/latest/files3/Requirements.html)
- [Set a security level for your gateway: SMB signing and encryption (AWS)](https://docs.aws.amazon.com/filegateway/latest/files3/security-strategy.html)
- [Create an SMB file share: Active Directory or guest access (AWS)](https://docs.aws.amazon.com/filegateway/latest/files3/smb-fileshare-quickstart-settings.html)
- [SMB security hardening in Windows 11 24H2 (Microsoft)](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-security-hardening)
- [Insecure guest logons in SMB2 and SMB3 (Microsoft)](https://learn.microsoft.com/windows-server/storage/file-server/enable-insecure-guest-logons-smb2-and-smb3)
- [OWASP: CSV Injection](https://owasp.org/www-community/attacks/CSV_Injection)
- [Restrict NTLM: outgoing NTLM traffic to remote servers (Microsoft)](https://learn.microsoft.com/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-outgoing-ntlm-traffic-to-remote-servers)

## 8. Full script

Save everything inside the block below as `Test-AWSVPNClient.ps1`.

```powershell
<#
.SYNOPSIS
    Pre-flight check for the AWS VPN Client (AWS Client VPN) on Windows 11,
    for mapping an Amazon S3 File Gateway SMB share as a drive over the VPN.

.DESCRIPTION
    Read-only. Checks what AWS documents as a requirement or a known failure cause for
    the AWS provided client on Windows, plus the laptop side of an S3 File Gateway SMB
    drive. Makes no changes. The only files it writes are its own two reports.

    Runs as admin (all checks) or a standard user (admin-only checks are skipped and
    marked SKIP). It asks which when it starts, unless -Mode is given.

    SECURITY NOTE FOR IT ADMINS: see the "Security review" section of the guide.
    In short: can run as admin, lists network adapters and listening ports, reads
    firewall rules and SMB client settings, and (only with -OvpnFile) reads the .ovpn
    file, which can contain a private key; the key is never printed or saved. With
    -OvpnFile it also looks up and (for TCP endpoints) opens a TCP handshake to the VPN
    endpoint; with -GatewayHost it opens a TCP handshake to the gateway on port 445.
    No data is sent and nothing is signed in to. EDR tools may flag this as discovery
    activity. Reports contain internal details and should be handled as internal/sensitive.

    Results: PASS, WARN, FAIL, INFO, SKIP (needs admin), ERROR (check could not run).
    Exit codes: 0 = no FAIL (or Quit chosen), 1 = at least one FAIL,
    2 = report folder not found, 3 = Admin mode chosen in a window that isn't elevated.

.NOTES
    Script version : 2.1.0
    Guide          : 'AWS VPN Client - Windows Pre-flight Check' v2.1.
                     Every 'STEP n.n' comment below matches the same number in the guide.
    Date           : 2026-12-08
    Target         : Windows 11 (x64 or Arm64), Windows PowerShell 5.1 or PowerShell 7+
    Sources        : AWS Client VPN User Guide - Windows requirements, troubleshooting,
                       endpoint security compatibility, release notes (6.3.1, 2026-11-18)
                     AWS Client VPN Administrator Guide - ports 443 and 1194, TCP and UDP
                     AWS Storage Gateway - S3 File Gateway port requirements (SMB on TCP 445)
                     Microsoft Learn - .NET Framework on Windows 11; SMB security hardening

.PARAMETER Mode
    Ask (default), Admin, or Standard. Ask shows the choice when the script starts.
    Admin runs every check and needs an elevated window. Standard skips the checks
    that need admin and marks them SKIP. Use Admin or Standard for unattended runs.

.PARAMETER OvpnFile
    Optional. Path to the Client VPN endpoint configuration file (.ovpn) from your
    admin. Turns on step 8.

.PARAMETER LatestKnownVersion
    Newest client version you expect. Default 6.3.1 (AWS release of 2026-11-18).

.PARAMETER MinSupportedVersion
    Oldest version AWS still supports. Default 6.1.1 (AWS release notes mark 6.1.0
    and older as no longer supported).

.PARAMETER GatewayHost
    Optional. IP address or DNS name of the S3 File Gateway. Enables step 9.4.
    Connect the VPN first. Only a TCP handshake is made; no sign-in is attempted.

.PARAMETER NetworkRanges
    The VPN's address ranges for step 9.6: the gateway's network and the range for VPN
    users. Defaults to the Terraform defaults, 10.40.0.0/16 and 10.50.0.0/22.

.PARAMETER SkipNetworkTests
    Skip the endpoint lookups and connection tests in steps 8.5 and 8.6.

.PARAMETER ReportFolder
    Where to write the .txt and .csv reports. Default: the Desktop. Use a local,
    non-synced folder if your policy requires it.

.EXAMPLE
    .\Test-AWSVPNClient.ps1

.EXAMPLE
    .\Test-AWSVPNClient.ps1 -Mode Standard -OvpnFile "C:\<path>\<config>.ovpn"
#>

# ===========================================================================
# STEP 1 - START-UP
# ===========================================================================
# STEP 1.1 - Read the options
[CmdletBinding()]
param(
    [ValidateSet('Ask','Admin','Standard')][string]$Mode = 'Ask',
    [string]$OvpnFile            = '',
    [string]$LatestKnownVersion  = '6.3.1',
    [string]$MinSupportedVersion = '6.1.1',
    [string]$GatewayHost         = '',
    [string[]]$NetworkRanges     = @('10.40.0.0/16', '10.50.0.0/22'),
    [switch]$SkipNetworkTests,
    [string]$ReportFolder        = [Environment]::GetFolderPath('Desktop')
)

# STEP 1.2 - Remind the tester what to close, detect admin or standard user,
#            list which checks need admin, and ask which mode to run
$ScriptVersion = '2.1.0'
$ScriptDate    = '2026-12-08'
$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# Checks that need admin. A check is listed if it needs admin OR it isn't confirmed to
# work without admin, so a standard-user run never shows a result it can't back up.
$AdminChecks = [ordered]@{
    '7.1' = 'Outbound rules blocking 443 or 1194 - reading active firewall rules is not confirmed to work without admin'
    '7.2' = 'Default outbound action - reading active firewall profiles is not confirmed to work without admin'
    '9.2' = 'SMB signing and guest logon settings - not confirmed to work without admin'
    '9.3' = 'Outbound rules blocking TCP 445 - reading active firewall rules is not confirmed to work without admin'
    '9.5' = 'NTLM sign-in not blocked - reading the SMB client NTLM setting is not confirmed to work without admin'
}

$NonInteractive = (-not [Environment]::UserInteractive) -or (@([Environment]::GetCommandLineArgs() | Where-Object { $_ -like '-NonI*' }).Count -gt 0)

Write-Host ""
Write-Host "AWS VPN Client - Windows pre-flight check v$ScriptVersion ($ScriptDate)" -ForegroundColor Cyan
Write-Host "Read-only. Nothing on this machine is changed." -ForegroundColor Cyan
Write-Host ""
Write-Host "BEFORE YOU START" -ForegroundColor Yellow
Write-Host "  1. Disconnect and quit other VPN or tunnel apps, for example Cisco AnyConnect /" -ForegroundColor Yellow
Write-Host "     Secure Client, GlobalProtect, FortiClient, OpenVPN, Zscaler, Cloudflare WARP," -ForegroundColor Yellow
Write-Host "     Tailscale, WireGuard, and the AWS Verified Access Connectivity Client." -ForegroundColor Yellow
Write-Host "  2. Leave the AWS VPN Client disconnected, unless you are running the" -ForegroundColor Yellow
Write-Host "     gateway test (-GatewayHost), which needs it connected." -ForegroundColor Yellow
Write-Host "  3. Do NOT turn off antivirus, EDR, or the firewall. The script never needs" -ForegroundColor Yellow
Write-Host "     them off. If one gets in the way, IT handles exclusions." -ForegroundColor Yellow
Write-Host ""
$who = if ($IsAdmin) { 'ADMIN (elevated window)' } else { 'STANDARD USER (not elevated)' }
Write-Host "This window is running as: $who" -ForegroundColor Cyan
Write-Host ("Checks that NEED admin ({0}):" -f $AdminChecks.Count) -ForegroundColor Cyan
foreach ($k in $AdminChecks.Keys) { Write-Host ("  {0,-5} {1}" -f $k, $AdminChecks[$k]) }
Write-Host "Checks that DO NOT need admin: every other check. They run in both modes." -ForegroundColor Cyan
Write-Host ""

if ($Mode -eq 'Ask') {
    if ($NonInteractive) {
        $Mode = if ($IsAdmin) { 'Admin' } else { 'Standard' }
        Write-Host "Non-interactive run, so no question asked. Using $Mode mode." -ForegroundColor Cyan
    } else {
        Write-Host "How do you want to run the checks?"
        Write-Host "  [A] Admin mode    - all checks (this window must be elevated)"
        Write-Host "  [S] Standard mode - skips the admin-only checks above and marks them SKIP"
        Write-Host "  [Q] Quit          - nothing is checked"
        do { $answer = ([string](Read-Host 'Type A, S, or Q')).Trim().ToUpper() } while (@('A','S','Q') -notcontains $answer)
        if ($answer -eq 'Q') { Write-Host 'Stopped. Nothing was checked.'; exit 0 }
        $Mode = if ($answer -eq 'A') { 'Admin' } else { 'Standard' }
    }
}
if ($Mode -eq 'Admin' -and -not $IsAdmin) {
    Write-Host "Admin mode needs an elevated window, and this one is not elevated." -ForegroundColor Red
    Write-Host "Close it, right-click PowerShell, choose 'Run as administrator', and run the script again." -ForegroundColor Red
    Write-Host "Or run it in this window with -Mode Standard. (The script never elevates itself.)" -ForegroundColor Red
    exit 3
}
Write-Host "Running in $Mode mode." -ForegroundColor Cyan
Write-Host ""

# STEP 1.3 - Set up report paths and helper functions
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Continue'

$RunStamp    = Get-Date -Format 'yyyyMMdd-HHmmss'
$ReportTxt   = Join-Path $ReportFolder ("AWSVPNClient-Check-{0}-{1}.txt" -f $env:COMPUTERNAME, $RunStamp)
$ReportCsv   = Join-Path $ReportFolder ("AWSVPNClient-Check-{0}-{1}.csv" -f $env:COMPUTERNAME, $RunStamp)
$InstallRoot = Join-Path $env:ProgramFiles 'Amazon\AWS VPN Client'
$TapDesc     = 'AWS VPN Client TAP-Windows Adapter V9'
# AWS VPN Client 6.x program files (AWS endpoint security page)
$AwsExes     = @('AWS VPN Client.exe','aws-vpn-client.exe','aws-client-vpn-daemon.exe')
$AwsProcs    = @('AWS VPN Client','aws-vpn-client','aws-client-vpn-daemon','aws-vpn-client-agent')

$Results = New-Object System.Collections.Generic.List[object]
$script:CurrentStep       = ''
$script:CurrentNeedsAdmin = ''

function Add-Result {
    param(
        [string]$Area,
        [string]$Check,
        [ValidateSet('PASS','WARN','FAIL','INFO','ERROR','SKIP')][string]$Status,
        [string]$Detail,
        [string]$Fix = ''
    )
    $Results.Add([pscustomobject]@{
        Step       = $script:CurrentStep
        NeedsAdmin = $script:CurrentNeedsAdmin
        Area       = $Area
        Check      = $Check
        Status     = $Status
        Detail     = $Detail
        Fix        = $Fix
    })
}

function Invoke-Check {
    # Runs one check. If it throws, records ERROR instead of stopping the script.
    # In Standard mode, checks listed in $AdminChecks are recorded as SKIP and not run.
    param([string]$Area, [string]$Check, [scriptblock]$Body, [string]$Step = '')
    $script:CurrentStep = $Step
    $needs = [bool]($Step -and $AdminChecks.Contains($Step))
    $script:CurrentNeedsAdmin = if ($needs) { 'Yes' } else { 'No' }
    try {
        if ($needs -and $Mode -eq 'Standard') {
            Add-Result $Area $Check 'SKIP' 'Needs admin rights. Skipped in standard-user mode.' 'Run again in Admin mode (elevated window) to include this check.'
        } else {
            & $Body
        }
    }
    catch { Add-Result $Area $Check 'ERROR' ("Check could not run: {0}" -f $_.Exception.Message) 'Re-run in Admin mode from an elevated PowerShell window.' }
    finally { $script:CurrentStep = ''; $script:CurrentNeedsAdmin = '' }
}

function Get-RegValue {
    # Reads one registry value; returns $null if the key or value doesn't exist (safe under strict mode).
    param([string]$Path, [string]$Name)
    $item = Get-ItemProperty -LiteralPath $Path -ErrorAction SilentlyContinue
    if ($item -and $item.PSObject.Properties[$Name]) { return $item.$Name }
    return $null
}

function Get-Prop {
    # Reads one property of an object; returns '' if it doesn't exist or can't be read (safe under strict mode).
    param($Object, [string]$Name)
    try { if ($Object -and $Object.PSObject.Properties[$Name]) { return [string]$Object.$Name } } catch { }
    return ''
}

function Get-OutboundBlockRules {
    # Enabled outbound Windows Firewall block rules that cover any of $Ports on $Protocols.
    param([int[]]$Ports, [string[]]$Protocols)
    $hits = @()
    # "No objects found" just means no matching rules; any other error (e.g. access denied) is real.
    $rules = @(Get-NetFirewallRule -Direction Outbound -Action Block -Enabled True -PolicyStore ActiveStore -ErrorAction SilentlyContinue -ErrorVariable fwErr)
    $realErr = @($fwErr | Where-Object { [string]$_.CategoryInfo.Category -ne 'ObjectNotFound' })
    if ($realErr.Count -gt 0) { throw $realErr[0] }
    foreach ($r in $rules) {
        $pf = $r | Get-NetFirewallPortFilter
        if (-not ($Protocols -contains [string]$pf.Protocol)) { continue }
        $match = $false
        foreach ($p in $Ports) { if (Test-PortMatch -PortSpec $pf.RemotePort -Port $p) { $match = $true } }
        if (-not $match) { continue }
        $af = $r | Get-NetFirewallApplicationFilter
        $hits += [pscustomobject]@{
            Program = [string]$af.Program
            Text    = "'{0}' ({1}, program: {2}, ports: {3}, source: {4})" -f $r.DisplayName, $pf.Protocol, $af.Program, ($pf.RemotePort -join ','), $r.PolicyStoreSourceType
        }
    }
    return ,$hits
}

function Test-PortMatch {
    # True if a firewall port spec (Any, 443, 400-500, "443,1194") includes $Port.
    param([object[]]$PortSpec, [int]$Port)
    foreach ($p in @($PortSpec)) {
        if ($null -eq $p) { continue }
        foreach ($part in ([string]$p -split ',')) {
            $part = $part.Trim()
            if ($part -eq 'Any') { return $true }
            if ($part -match '^(\d+)-(\d+)$') {
                if ($Port -ge [int]$Matches[1] -and $Port -le [int]$Matches[2]) { return $true }
            }
            elseif ($part -match '^\d+$') {
                if ([int]$part -eq $Port) { return $true }
            }
        }
    }
    return $false
}

function Test-Tcp {
    # TCP handshake to every resolved address (IPv4 and IPv6). Sends no data.
    param([string]$HostName, [int]$Port, [int]$TimeoutMs = 5000)
    try { $addrs = [System.Net.Dns]::GetHostAddresses($HostName) }
    catch { return [pscustomobject]@{ Ok = $false; Text = "DNS lookup failed: $($_.Exception.Message)" } }
    $ok = @(); $bad = @()
    foreach ($a in $addrs) {
        $client = New-Object System.Net.Sockets.TcpClient($a.AddressFamily)
        try {
            $iar = $client.BeginConnect($a, $Port, $null, $null)
            if ($iar.AsyncWaitHandle.WaitOne($TimeoutMs, $false) -and $client.Connected) {
                $client.EndConnect($iar); $ok += $a.IPAddressToString
            } else { $bad += $a.IPAddressToString }
        }
        catch { $bad += $a.IPAddressToString }
        finally { $client.Close() }
    }
    $text = "reachable: [{0}]  not reachable: [{1}]" -f ($ok -join ', '), ($bad -join ', ')
    return [pscustomobject]@{ Ok = ($ok.Count -gt 0); Text = $text }
}

function New-RandomLabel {
    # Random DNS label, the way the client prefixes the endpoint name (remote-random-hostname).
    -join ((48..57) + (97..122) | Get-Random -Count 12 | ForEach-Object { [char]$_ })
}

# STEP 1.4 - Check the report folder exists, and warn if it syncs to the cloud
$ReportSyncWarning = ''
if (-not (Test-Path -LiteralPath $ReportFolder)) {
    Write-Host "Report folder not found: $ReportFolder. Use -ReportFolder with an existing folder." -ForegroundColor Red
    exit 2
}
if ($ReportFolder -match 'OneDrive|Dropbox|Google Drive|iCloud|Box') {
    $ReportSyncWarning = "Report folder '$ReportFolder' looks cloud-synced. The report lists software, network and security settings. Use -ReportFolder with a local folder if that is not allowed."
    Write-Host "WARNING: $ReportSyncWarning" -ForegroundColor Yellow
}

# ===========================================================================
# STEP 2 - WINDOWS VERSION, CPU AND .NET
# ===========================================================================
$OsArch = ''

# STEP 2.1 - x64 or Arm64 CPU (AWS ships both builds)
Invoke-Check -Step '2.1' 'OS' 'CPU architecture' {
    $script:OsArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
    if (@('X64','Arm64') -contains $script:OsArch) {
        Add-Result 'OS' 'CPU architecture' 'PASS' "OS architecture: $($script:OsArch). Use the matching AWS installer."
    } else {
        Add-Result 'OS' 'CPU architecture' 'FAIL' "OS architecture: $($script:OsArch). AWS only ships x64 and Arm64 Windows builds." 'Use a 64-bit Windows 11 device.'
    }
}

# STEP 2.2 - Windows 11 with the .NET Framework AWS requires (4.7.2+ on x64, 4.8.1+ on Arm64)
Invoke-Check -Step '2.2' 'OS' 'Windows 11 and .NET Framework' {
    $os  = Get-CimInstance Win32_OperatingSystem
    $rel = Get-RegValue -Path 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' -Name 'Release'
    # Microsoft "Release" values: 461808 = 4.7.2, 533320 = 4.8.1
    if ($script:OsArch -eq 'Arm64') { $need = 533320; $needText = '4.8.1' } else { $need = 461808; $needText = '4.7.2' }
    $osText = "{0} build {1}" -f $os.Caption, $os.BuildNumber
    if ([int]$os.BuildNumber -lt 22000) {
        Add-Result 'OS' 'Windows 11 and .NET Framework' 'WARN' "$osText is not Windows 11." 'AWS lists Windows 11 (64-bit) for the current client.'
    } elseif ($null -eq $rel -or [int]$rel -lt $need) {
        Add-Result 'OS' 'Windows 11 and .NET Framework' 'FAIL' "$osText; .NET Framework release value: $rel (needs $needText or newer)." "Install .NET Framework $needText or newer (AWS requirement). Windows 11 22H2 and later already include 4.8.1."
    } else {
        Add-Result 'OS' 'Windows 11 and .NET Framework' 'PASS' "$osText; .NET Framework meets $needText or newer."
    }
}

# ===========================================================================
# STEP 3 - CLIENT INSTALL
# ===========================================================================
# STEP 3.1 - Installed once, at a supported and current version
Invoke-Check -Step '3.1' 'Client' 'AWS VPN Client installed and supported' {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $apps = @(Get-ItemProperty $paths -ErrorAction SilentlyContinue | Where-Object { (Get-Prop $_ 'DisplayName') -like 'AWS VPN Client*' })
    if ($apps.Count -eq 0) {
        Add-Result 'Client' 'AWS VPN Client installed and supported' 'FAIL' 'AWS VPN Client not found in installed programs.' 'Install from https://aws.amazon.com/vpn/client-vpn-download/'
        return
    }
    if ($apps.Count -gt 1) {
        Add-Result 'Client' 'AWS VPN Client installed and supported' 'WARN' ("More than one install found: {0}" -f (($apps | ForEach-Object { "{0} {1}" -f (Get-Prop $_ 'DisplayName'), (Get-Prop $_ 'DisplayVersion') }) -join '; ')) 'Uninstall all copies, then install the latest from AWS.'
        return
    }
    $ver = Get-Prop $apps[0] 'DisplayVersion'
    $v = $null
    try { $v = [version]$ver } catch { }
    if ($null -eq $v) {
        Add-Result 'Client' 'AWS VPN Client installed and supported' 'WARN' "Installed version '$ver' couldn't be read as a version number." 'Check the version in the client.'
    } elseif ($v -lt [version]$MinSupportedVersion) {
        Add-Result 'Client' 'AWS VPN Client installed and supported' 'FAIL' "Installed $ver. AWS release notes mark versions before $MinSupportedVersion as no longer supported." 'Install the latest version from AWS.'
    } elseif ($v -lt [version]$LatestKnownVersion) {
        Add-Result 'Client' 'AWS VPN Client installed and supported' 'WARN' "Installed $ver; latest known $LatestKnownVersion." 'Update to the latest version.'
    } else {
        Add-Result 'Client' 'AWS VPN Client installed and supported' 'PASS' "Installed version $ver"
    }
}

# STEP 3.2 - Main program files are where AWS documents them (6.x)
Invoke-Check -Step '3.2' 'Client' 'Main program files present' {
    $missing = @($AwsExes | Where-Object { -not (Test-Path -LiteralPath (Join-Path $InstallRoot $_)) })
    if ($missing.Count -eq 0) {
        Add-Result 'Client' 'Main program files present' 'PASS' ("All present under {0}" -f $InstallRoot)
    } else {
        Add-Result 'Client' 'Main program files present' 'FAIL' ("Missing from {0}: {1}" -f $InstallRoot, ($missing -join ', ')) 'Rerun the AWS VPN Client installer. If files keep disappearing, IT should check whether endpoint security quarantined them.'
    }
}

# STEP 3.3 - Program files have valid Amazon signatures
Invoke-Check -Step '3.3' 'Client' 'Program files validly signed' {
    $exes = @(Get-ChildItem -LiteralPath $InstallRoot -Filter *.exe -Recurse -ErrorAction SilentlyContinue)
    if ($exes.Count -eq 0) {
        Add-Result 'Client' 'Program files validly signed' 'WARN' "No .exe files found under $InstallRoot" 'Reinstall the client.'
        return
    }
    $badSig = @(); $signers = @()
    foreach ($e in $exes) {
        $s = Get-AuthenticodeSignature -FilePath $e.FullName
        if ([string]$s.Status -ne 'Valid') { $badSig += "{0} ({1})" -f $e.Name, $s.Status }
        elseif ($s.SignerCertificate) { $signers += $s.SignerCertificate.Subject }
    }
    $signerText = ($signers | Sort-Object -Unique) -join ' | '
    if ($badSig.Count -gt 0) {
        Add-Result 'Client' 'Program files validly signed' 'FAIL' ("Unsigned or invalid: {0}" -f ($badSig -join '; ')) 'Reinstall from the AWS download page.'
    } elseif ($signerText -notmatch 'Amazon') {
        Add-Result 'Client' 'Program files validly signed' 'WARN' "Valid signatures, but the signer isn't obviously Amazon: $signerText" 'Confirm the signer with IT before trusting this install.'
    } else {
        Add-Result 'Client' 'Program files validly signed' 'PASS' ("{0} file(s) valid. Signer: {1}" -f $exes.Count, $signerText)
    }
}

# STEP 3.4 - Client Windows service is running
Invoke-Check -Step '3.4' 'Client' 'Client service running' {
    $svc = @(Get-CimInstance Win32_Service | Where-Object { [string]$_.PathName -match 'aws-client-vpn-daemon\.exe' })
    if ($svc.Count -eq 0) {
        Add-Result 'Client' 'Client service running' 'FAIL' 'No AWS VPN Client service found.' 'AWS says the client uses a Windows service. Rerun the installer.'
        return
    }
    $desc = ($svc | ForEach-Object { "{0} [{1}, start={2}]" -f $_.DisplayName, $_.State, $_.StartMode }) -join '; '
    if (@($svc | Where-Object { $_.State -ne 'Running' }).Count -gt 0) {
        Add-Result 'Client' 'Client service running' 'FAIL' $desc 'Restart the laptop. If the service is still stopped, rerun the installer.'
    } else {
        Add-Result 'Client' 'Client service running' 'PASS' $desc
    }
}

# ===========================================================================
# STEP 4 - TAP-WINDOWS ADAPTER
# ===========================================================================
# STEP 4.1 - An adapter named exactly "AWS VPN Client TAP-Windows Adapter V9" exists
Invoke-Check -Step '4.1' 'TAP' 'AWS TAP adapter present with exact name' {
    $all   = @(Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue)
    $exact = @($all | Where-Object { [string]$_.InterfaceDescription -eq $TapDesc })
    $near  = @($all | Where-Object { [string]$_.InterfaceDescription -like "$TapDesc*" -and [string]$_.InterfaceDescription -ne $TapDesc })
    if ($exact.Count -ge 1) {
        Add-Result 'TAP' 'AWS TAP adapter present with exact name' 'PASS' ("Found: {0} [{1}]" -f $exact[0].Name, $exact[0].InterfaceDescription)
    } elseif ($near.Count -ge 1) {
        Add-Result 'TAP' 'AWS TAP adapter present with exact name' 'FAIL' ("Found with a different name: {0}" -f (($near | ForEach-Object { $_.InterfaceDescription }) -join '; ')) "AWS: the name must be exactly '$TapDesc', or the VPN drops with an 'address space ... has changed' pop-up. Ask IT to remove the TAP adapter, then rerun the installer."
    } else {
        Add-Result 'TAP' 'AWS TAP adapter present with exact name' 'FAIL' 'The AWS TAP adapter was not found.' "AWS: with no TAP-Windows adapter the client can't connect. Rerun the AWS VPN Client installer."
    }
}

# STEP 4.2 - The AWS TAP adapter is enabled and its driver has no errors
Invoke-Check -Step '4.2' 'TAP' 'AWS TAP adapter enabled and healthy' {
    $tap = @(Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue | Where-Object { [string]$_.InterfaceDescription -like "$TapDesc*" })
    if ($tap.Count -eq 0) {
        Add-Result 'TAP' 'AWS TAP adapter enabled and healthy' 'INFO' 'Skipped: no AWS TAP adapter (see step 4.1).'
        return
    }
    $dev = @(Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { [string]$_.FriendlyName -like "$TapDesc*" })
    $disabled = @($tap | Where-Object { [string]$_.Status -eq 'Disabled' })
    $badDrv   = @($dev | Where-Object { [string]$_.Status -ne 'OK' })
    $desc = "Adapter: " + (($tap | ForEach-Object { "{0} [{1}]" -f $_.Name, $_.Status }) -join '; ') + " | Driver: " + (($dev | ForEach-Object { "[{0}]" -f $_.Status }) -join '; ')
    if ($disabled.Count -gt 0) {
        Add-Result 'TAP' 'AWS TAP adapter enabled and healthy' 'FAIL' $desc 'The adapter is disabled. Turn it on in ncpa.cpl (right-click > Enable), or ask IT.'
    } elseif ($badDrv.Count -gt 0) {
        Add-Result 'TAP' 'AWS TAP adapter enabled and healthy' 'FAIL' $desc 'AWS: reinstall the TAP-Windows driver by rerunning the AWS VPN Client installer.'
    } else {
        Add-Result 'TAP' 'AWS TAP adapter enabled and healthy' 'PASS' "$desc ('Disconnected' is normal while the VPN is off)"
    }
}

# ===========================================================================
# STEP 5 - CONFLICTS
# ===========================================================================
# STEP 5.1 - No other VPN connected, and no other OpenVPN tunnel running (AWS: a known cause of "cannot connect")
Invoke-Check -Step '5.1' 'Conflicts' 'Other VPN connected' {
    $adPattern = 'TAP-Windows|Wintun|WireGuard|AnyConnect|Cisco|PANGP|Fortinet|Juniper|Pulse|Ivanti|Zscaler|OpenVPN|Tailscale|Cloudflare|Check Point|SonicWall|Data Channel Offload'
    $found = @()
    foreach ($a in @(Get-NetAdapter | Where-Object { [string]$_.Status -eq 'Up' })) {
        $text = "{0} {1}" -f $a.Name, $a.InterfaceDescription
        if (($text -match $adPattern) -and ([string]$a.InterfaceDescription -notlike "$TapDesc*")) { $found += "adapter $($a.Name) [$($a.InterfaceDescription)]" }
    }
    # openvpn.exe is the OpenVPN tunnel process; it only runs while another OpenVPN app is connected.
    foreach ($p in @(Get-Process -Name 'openvpn' -ErrorAction SilentlyContinue)) { $found += "process openvpn (PID $($p.Id))" }
    if ($found.Count -eq 0) {
        Add-Result 'Conflicts' 'Other VPN connected' 'PASS' 'No other VPN or OpenVPN tunnel is connected.'
    } else {
        Add-Result 'Conflicts' 'Other VPN connected' 'FAIL' ("Connected: {0}" -f ($found -join '; ')) 'Disconnect and quit this VPN app first. AWS lists another OpenVPN process as a cause of "cannot connect".'
    }
}

# STEP 5.2 - Dell Backup and Recovery files (AWS: crash when browsing for a config file)
Invoke-Check -Step '5.2' 'Conflicts' 'Dell Backup and Recovery shell files' {
    $dir   = 'C:\Program Files (x86)\Dell Backup and Recovery\Components\Shell'
    $dlls  = @('DBRShellExtension.dll','DBROverlayIconBackuped.dll','DBROverlayIconNotBackuped.dll')
    $found = @($dlls | Where-Object { Test-Path -LiteralPath (Join-Path $dir $_) })
    if ($found.Count -eq 0) {
        Add-Result 'Conflicts' 'Dell Backup and Recovery shell files' 'PASS' 'Not present.'
    } else {
        Add-Result 'Conflicts' 'Dell Backup and Recovery shell files' 'WARN' ("Present in {0}: {1}" -f $dir, ($found -join ', ')) 'AWS: these can crash the client when you browse for a config file. Update the AWS client and Dell Backup and Recovery. IT decides on any further fix.'
    }
}

# ===========================================================================
# STEP 6 - SAML SIGN-IN PORTS
# ===========================================================================
# STEP 6.1 - TCP 8096-8115 free for the client (AWS: reserved for SAML/SSO endpoints)
Invoke-Check -Step '6.1' 'Ports' 'TCP 8096-8115 free' {
    $others = @()
    foreach ($l in @(Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object { $_.LocalPort -ge 8096 -and $_.LocalPort -le 8115 })) {
        $proc  = Get-Process -Id $l.OwningProcess -ErrorAction SilentlyContinue
        $pname = if ($proc) { $proc.Name } else { "PID $($l.OwningProcess)" }
        if ($AwsProcs -notcontains $pname) { $others += "{0} on port {1}" -f $pname, $l.LocalPort }
    }
    if ($others.Count -eq 0) {
        Add-Result 'Ports' 'TCP 8096-8115 free' 'PASS' 'No other app is listening on TCP 8096-8115.'
    } else {
        Add-Result 'Ports' 'TCP 8096-8115 free' 'WARN' (($others | Sort-Object -Unique) -join '; ') 'AWS reserves these ports for SAML sign-in. If SAML sign-in fails, close the other app or ask IT.'
    }
}

# ===========================================================================
# STEP 7 - FIREWALL (AWS Client VPN uses port 443 or 1194, TCP or UDP)
# ===========================================================================
# STEP 7.1 - Outbound Windows Firewall rules blocking 443 or 1194
Invoke-Check -Step '7.1' 'Firewall' 'No outbound rule blocks 443 or 1194' {
    $rules = Get-OutboundBlockRules -Ports @(443, 1194) -Protocols @('TCP','UDP','Any','6','17')
    $isAws = { param($prog) $prog -eq 'Any' -or $prog -match 'AWS VPN Client|aws-client-vpn-daemon' }
    $hard = @($rules | Where-Object { & $isAws $_.Program })
    if ($hard.Count -gt 0) {
        Add-Result 'Firewall' 'No outbound rule blocks 443 or 1194' 'FAIL' (($hard | ForEach-Object { $_.Text }) -join '; ') 'AWS: firewall rules must not block the endpoint port (443 or 1194). Ask IT to scope or remove these rules; if the source is GroupPolicy, IT must change the policy.'
    } elseif ($rules.Count -gt 0) {
        Add-Result 'Firewall' 'No outbound rule blocks 443 or 1194' 'PASS' ("Only rules for other programs block these ports: " + (($rules | ForEach-Object { $_.Text }) -join '; '))
    } else {
        Add-Result 'Firewall' 'No outbound rule blocks 443 or 1194' 'PASS' 'No enabled outbound rule blocks TCP/UDP 443 or 1194.'
    }
}

# STEP 7.2 - Firewall profiles that block outbound traffic by default
Invoke-Check -Step '7.2' 'Firewall' 'Default outbound action' {
    $blocked = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop | Where-Object { [string]$_.Enabled -eq 'True' -and [string]$_.DefaultOutboundAction -eq 'Block' })
    if ($blocked.Count -gt 0) {
        Add-Result 'Firewall' 'Default outbound action' 'WARN' ("Outbound traffic blocked by default on: {0}" -f (($blocked | ForEach-Object { $_.Name }) -join ', ')) 'Ask IT to confirm an allow rule exists for aws-client-vpn-daemon.exe on the endpoint port.'
    } else {
        Add-Result 'Firewall' 'Default outbound action' 'PASS' 'Outbound traffic is allowed by default on all enabled profiles.'
    }
}

# ===========================================================================
# STEP 8 - CONFIG FILE AND ENDPOINT (only with -OvpnFile)
# ===========================================================================
$OvpnText = $null   # filled in step 8.1, cleared after step 8.4 (it can hold a private key)
$Remote   = $null   # filled in step 8.2: host, port, protocol

if ($OvpnFile) {
    # STEP 8.1 - File exists and isn't empty
    Invoke-Check -Step '8.1' 'Config' '.ovpn file readable' {
        if (-not (Test-Path -LiteralPath $OvpnFile)) {
            Add-Result 'Config' '.ovpn file readable' 'FAIL' "Not found: $OvpnFile" 'Check the path, or ask your admin for the file.'
            return
        }
        $text = Get-Content -LiteralPath $OvpnFile -Raw
        if ([string]::IsNullOrWhiteSpace($text)) {
            Add-Result 'Config' '.ovpn file readable' 'FAIL' 'File is empty.' 'Ask your admin for a fresh export.'
        } else {
            $script:OvpnText = $text
            Add-Result 'Config' '.ovpn file readable' 'PASS' $OvpnFile
        }
    }

    if ($OvpnText) {
        # STEP 8.2 - remote, port, and protocol lines
        Invoke-Check -Step '8.2' 'Config' 'Endpoint, port and protocol' {
            $m = [regex]::Match($OvpnText, '(?m)^\s*remote\s+(\S+)(?:\s+(\d+))?(?:\s+(\S+))?')
            if (-not $m.Success) {
                Add-Result 'Config' 'Endpoint, port and protocol' 'FAIL' "No 'remote' line found." 'AWS: an invalid .ovpn stops the connection. Ask your admin for a fresh export.'
                return
            }
            $hostName = $m.Groups[1].Value -replace '^\*\.', ''
            $port  = if ($m.Groups[2].Success) { [int]$m.Groups[2].Value } else { 443 }
            $pm    = [regex]::Match($OvpnText, '(?m)^\s*proto\s+(\S+)')
            $proto = if ($pm.Success) { $pm.Groups[1].Value.ToLower() } elseif ($m.Groups[3].Success) { $m.Groups[3].Value.ToLower() } else { 'udp' }
            $script:Remote = [pscustomobject]@{ Host = $hostName; Port = $port; Proto = $proto }
            if (@(443, 1194) -contains $port) {
                Add-Result 'Config' 'Endpoint, port and protocol' 'PASS' "Host: $hostName  Port: $port  Protocol: $proto"
            } else {
                Add-Result 'Config' 'Endpoint, port and protocol' 'WARN' "Host: $hostName  Port: $port  Protocol: $proto" 'AWS Client VPN uses port 443 or 1194. Check the file with your admin.'
            }
        }

        # STEP 8.3 - Sign-in material present (cert + key, auth-user-pass, or SAML)
        Invoke-Check -Step '8.3' 'Config' 'Sign-in material in file' {
            $kinds = @()
            if (($OvpnText -match '<cert>') -and ($OvpnText -match '<key>')) { $kinds += 'client certificate and key' }
            if ($OvpnText -match '(?m)^\s*auth-user-pass') { $kinds += 'auth-user-pass' }
            if ($OvpnText -match '(?m)^\s*auth-federate')  { $kinds += 'auth-federate (SAML)' }
            if ($kinds.Count -gt 0) {
                Add-Result 'Config' 'Sign-in material in file' 'PASS' ("Found: {0}" -f ($kinds -join ', '))
            } else {
                Add-Result 'Config' 'Sign-in material in file' 'FAIL' 'No client certificate and key, auth-user-pass, or auth-federate line found.' "AWS error: 'The config should have either cert and key or auth-user-pass specified.' Ask your admin to add the client certificate and key."
            }
        }

        # STEP 8.4 - remote-random-hostname present (AWS DNS caching workaround)
        Invoke-Check -Step '8.4' 'Config' 'remote-random-hostname line' {
            if ($OvpnText -match '(?m)^\s*remote-random-hostname') {
                Add-Result 'Config' 'remote-random-hostname line' 'PASS' 'Present.'
            } else {
                Add-Result 'Config' 'remote-random-hostname line' 'WARN' 'Not present.' "AWS: the client must add a random prefix to the endpoint name, or you get 'DNS resolve error ... No such host is known'. Ask your admin for a fresh export."
            }
        }
    }
    # Clear the .ovpn text (it can hold a private key) as soon as the file checks are done.
    $OvpnText = $null; $script:OvpnText = $null

    if ($Remote -and -not $SkipNetworkTests) {
        # STEP 8.5 - Endpoint name resolves with a random prefix, the way the client looks it up
        Invoke-Check -Step '8.5' 'Config' 'Endpoint DNS lookup' {
            $name = "{0}.{1}" -f (New-RandomLabel), $Remote.Host
            $ips = @()
            try { $ips = @([System.Net.Dns]::GetHostAddresses($name) | ForEach-Object { $_.IPAddressToString }) } catch { }
            if ($ips.Count -gt 0) {
                Add-Result 'Config' 'Endpoint DNS lookup' 'PASS' ("{0} -> {1}" -f $name, ($ips -join ', '))
            } else {
                Add-Result 'Config' 'Endpoint DNS lookup' 'FAIL' "$name did not resolve." 'Check internet and DNS. AWS: have the admin confirm the remote name is valid.'
            }
        }

        # STEP 8.6 - Reach the endpoint on its port (TCP endpoints only; UDP can't be tested without a VPN handshake)
        Invoke-Check -Step '8.6' 'Config' 'Endpoint reachable' {
            if ($Remote.Proto -like 'tcp*') {
                $r = Test-Tcp -HostName ("{0}.{1}" -f (New-RandomLabel), $Remote.Host) -Port $Remote.Port
                $st = if ($r.Ok) { 'PASS' } else { 'FAIL' }
                Add-Result 'Config' 'Endpoint reachable' $st ("TCP {0}: {1}" -f $Remote.Port, $r.Text) 'A firewall or proxy is likely blocking the port. Ask IT to check local and network firewalls.'
            } else {
                Add-Result 'Config' 'Endpoint reachable' 'INFO' ("Endpoint uses UDP {0}. UDP can't be tested without a VPN handshake." -f $Remote.Port) "If the client log shows 'TLS key negotiation failed', a firewall is likely blocking UDP $($Remote.Port)."
            }
        }
    }
}
else {
    Add-Result 'Config' '.ovpn checks' 'INFO' 'Skipped: no -OvpnFile given (step 8 needs it).'
}

# ===========================================================================
# STEP 9 - S3 FILE GATEWAY DRIVE (SMB)
# ===========================================================================
# The gateway takes SMB on TCP 445 (AWS port requirements). 9.1-9.3 always run;
# 9.4 runs only with -GatewayHost, with the VPN connected.

# STEP 9.1 - Workstation service (the Windows SMB client) is running
Invoke-Check -Step '9.1' 'SMB' 'Workstation service running' {
    $svc = Get-Service -Name LanmanWorkstation -ErrorAction Stop
    if ([string]$svc.Status -eq 'Running') {
        Add-Result 'SMB' 'Workstation service running' 'PASS' "Workstation (LanmanWorkstation): $($svc.Status)"
    } else {
        Add-Result 'SMB' 'Workstation service running' 'FAIL' "Workstation (LanmanWorkstation): $($svc.Status)" 'Windows needs this service to map network drives. Ask IT why it is stopped.'
    }
}

# STEP 9.2 - SMB client signing and insecure guest logon settings (read only)
Invoke-Check -Step '9.2' 'SMB' 'SMB client security settings' {
    $c = Get-SmbClientConfiguration -ErrorAction Stop
    $detail = "RequireSecuritySignature=$($c.RequireSecuritySignature); EnableInsecureGuestLogons=$($c.EnableInsecureGuestLogons)"
    if ($c.EnableInsecureGuestLogons) {
        Add-Result 'SMB' 'SMB client security settings' 'WARN' $detail 'Insecure guest logons are ON. Microsoft recommends leaving them off. Ask IT to review; File Gateway guest access uses a password, so test the drive with this setting off.'
    } else {
        Add-Result 'SMB' 'SMB client security settings' 'PASS' "$detail (secure defaults). If signing is required, the gateway's SMB security level must support signing; don't turn signing off on the laptop."
    }
}

# STEP 9.3 - Outbound Windows Firewall rules blocking TCP 445
Invoke-Check -Step '9.3' 'SMB' 'No outbound rule blocks TCP 445' {
    $rules = Get-OutboundBlockRules -Ports @(445) -Protocols @('TCP','Any','6')
    if ($rules.Count -gt 0) {
        Add-Result 'SMB' 'No outbound rule blocks TCP 445' 'WARN' (($rules | ForEach-Object { $_.Text }) -join '; ') 'These may block the drive. Many agencies block outbound 445 on purpose; IT should allow it only to the gateway address.'
    } else {
        Add-Result 'SMB' 'No outbound rule blocks TCP 445' 'PASS' 'No enabled outbound Windows Firewall rule blocks TCP 445.'
    }
}

# STEP 9.4 - Gateway reachable on TCP 445 (only with -GatewayHost; VPN connected)
if ($GatewayHost) {
    Invoke-Check -Step '9.4' 'SMB' "Gateway $GatewayHost on TCP 445" {
        $r = Test-Tcp -HostName $GatewayHost -Port 445
        $st = if ($r.Ok) { 'PASS' } else { 'FAIL' }
        Add-Result 'SMB' "Gateway $GatewayHost on TCP 445" $st $r.Text 'Connect the AWS VPN Client first. Then ask IT to check that the gateway security group allows 445 from the VPN client range and that the VPN routes reach the gateway.'
    }
}
else {
    Add-Result 'SMB' 'Gateway on TCP 445' 'INFO' 'Skipped: no -GatewayHost given.'
}

# STEP 9.5 - NTLM sign-in not blocked (read only)
# The shared guest account signs in with NTLM.
# RestrictSendingNTLMTraffic = 2 means Windows may not use NTLM to sign in to other computers.
# BlockNTLM is the same kind of rule for the SMB client only (Windows 11 24H2 and later).
Invoke-Check -Step '9.5' 'SMB' 'NTLM sign-in not blocked' {
    $restrict = Get-RegValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0' -Name 'RestrictSendingNTLMTraffic'
    $c = Get-SmbClientConfiguration -ErrorAction Stop
    $block = Get-Prop $c 'BlockNTLM'
    $detail = "RestrictSendingNTLMTraffic=$(if ($null -eq $restrict) { 'not set' } else { $restrict }); BlockNTLM=$(if ($block) { $block } else { 'not shown' })"
    if ($restrict -eq 2 -or $block -eq 'True') {
        Add-Result 'SMB' 'NTLM sign-in not blocked' 'FAIL' $detail 'NTLM is blocked, so the guest account cannot sign in to the drive. Only IT can allow the gateway as an exception. Do not change it yourself.'
    } else {
        Add-Result 'SMB' 'NTLM sign-in not blocked' 'PASS' "$detail (no block found)"
    }
}

# STEP 9.6 - No laptop route overlaps the VPN's address ranges
# Two ranges overlap when they share their first N bits, where N is the shorter prefix of the two.
# The default route (0.0.0.0/0) and single-host routes (/32) are ignored.
Invoke-Check -Step '9.6' 'SMB' 'No overlap with the VPN address ranges' {
    function ConvertTo-IpNumber([string]$Ip) {
        $p = $Ip -split '\.'
        ([long]$p[0] * 16777216) + ([long]$p[1] * 65536) + ([long]$p[2] * 256) + [long]$p[3]
    }
    function Test-RangeOverlap([string]$A, [string]$B) {
        $x = $A -split '/'; $y = $B -split '/'
        $bits = [Math]::Min([int]$x[1], [int]$y[1])
        if ($bits -eq 0) { return $false }
        $size = [long]1 -shl (32 - $bits)
        $m = ConvertTo-IpNumber $x[0]; $n = ConvertTo-IpNumber $y[0]
        ($m - ($m % $size)) -eq ($n - ($n % $size))
    }
    $bad = @($NetworkRanges | Where-Object { $_ -notmatch '^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$' })
    if ($bad.Count -gt 0) { throw "Not a valid range: $($bad -join ', '). Use the form 10.40.0.0/16." }
    $routes = @(Get-NetRoute -AddressFamily IPv4 -ErrorAction Stop | Where-Object { $_.DestinationPrefix -notmatch '/(0|32)$' })
    $clash = @()
    foreach ($r in $routes) {
        foreach ($n in $NetworkRanges) {
            if (Test-RangeOverlap $r.DestinationPrefix $n) { $clash += "{0} (adapter {1}) overlaps {2}" -f $r.DestinationPrefix, $r.InterfaceAlias, $n }
        }
    }
    if ($clash.Count -gt 0) {
        Add-Result 'SMB' 'No overlap with the VPN address ranges' 'WARN' (($clash | Sort-Object -Unique) -join '; ') 'If the AWS VPN Client is connected, disconnect it and run the check again. Otherwise the drive traffic may go to the wrong network: ask the person who deployed option 1 to choose other ranges in Terraform.'
    } else {
        Add-Result 'SMB' 'No overlap with the VPN address ranges' 'PASS' ("No route overlaps {0}." -f ($NetworkRanges -join ', '))
    }
}

# ===========================================================================
# STEP 10 - RESULTS
# ===========================================================================
# STEP 10.1 - Print each check, color-coded, then the summary and reminders
$colors = @{ PASS = 'Green'; WARN = 'Yellow'; FAIL = 'Red'; INFO = 'Gray'; ERROR = 'Magenta'; SKIP = 'DarkGray' }
foreach ($r in $Results) {
    $adminTag = if ($r.NeedsAdmin -eq 'Yes') { ' (needs admin)' } else { '' }
    Write-Host ("[{0,-5}] {1,-5} {2,-9} {3}{4}" -f $r.Status, $r.Step, $r.Area, $r.Check, $adminTag) -ForegroundColor $colors[$r.Status]
    Write-Host ("          {0}" -f $r.Detail)
    if (@('FAIL','WARN','ERROR','SKIP') -contains $r.Status -and $r.Fix) {
        Write-Host ("          Fix: {0}" -f $r.Fix) -ForegroundColor $colors[$r.Status]
    }
}

$counts = @($Results | Group-Object Status | ForEach-Object { "{0}={1}" -f $_.Name, $_.Count })
Write-Host ""
Write-Host ("Summary: {0}" -f ($counts -join '  ')) -ForegroundColor Cyan
Write-Host ("Mode: {0}. Window: {1}." -f $Mode, $(if ($IsAdmin) { 'admin' } else { 'standard user' })) -ForegroundColor Cyan
$skipped = @($Results | Where-Object { $_.Status -eq 'SKIP' })
if ($skipped.Count -gt 0) {
    Write-Host ("Skipped because they need admin: {0}. Run in Admin mode to include them." -f (($skipped | ForEach-Object { $_.Step }) -join ', ')) -ForegroundColor DarkGray
}
$conflicts = @($Results | Where-Object { $_.Step -eq '5.1' -and @('WARN','FAIL') -contains $_.Status })
if ($conflicts.Count -gt 0) {
    Write-Host ""
    Write-Host "REMINDER: disconnect and quit these before you connect, then run the check again:" -ForegroundColor Yellow
    foreach ($c in $conflicts) { Write-Host ("  - {0}" -f $c.Detail) -ForegroundColor Yellow }
    Write-Host "  Do NOT turn off antivirus, EDR, or the firewall. IT handles any exclusions." -ForegroundColor Yellow
}

# STEP 10.2 - Save the .txt report and .csv to the report folder
$header = @(
    "AWS VPN Client - Windows pre-flight check"
    "Script version : $ScriptVersion ($ScriptDate)"
    "Run at         : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')"
    "Computer       : $env:COMPUTERNAME"
    "Run as         : $env:USERDOMAIN\$env:USERNAME"
    "Window         : $(if ($IsAdmin) { 'Admin (elevated)' } else { 'Standard user (not elevated)' })"
    "Mode           : $Mode$(if ($Mode -eq 'Standard') { ' (admin-only checks skipped)' } else { '' })"
    "Need admin     : $(@($AdminChecks.Keys) -join ', ')"
    "No admin       : all other checks"
    "Config file    : $(if ($OvpnFile) { $OvpnFile } else { '(not given)' })"
    "S3 gateway     : $(if ($GatewayHost) { $GatewayHost } else { '(not given)' })"
    "Handling       : Internal/sensitive. Lists software, security and network settings of this computer."
    "Sync warning   : $(if ($ReportSyncWarning) { $ReportSyncWarning } else { 'none' })"
    "Summary        : $($counts -join '  ')"
    ""
)
$body = $Results | Format-List Step, NeedsAdmin, Area, Check, Status, Detail, Fix | Out-String -Width 300
($header -join [Environment]::NewLine) + $body | Out-File -FilePath $ReportTxt -Encoding UTF8
# CSV formula-injection guard (OWASP): values from the system that start with = + - @
# could run as formulas when the CSV is opened in Excel, so they get a leading quote.
$Results | ForEach-Object {
    $o = [ordered]@{}
    foreach ($prop in $_.PSObject.Properties) {
        $v = [string]$prop.Value
        if ($v -match '^[=+\-@\t\r]') { $v = "'" + $v }
        $o[$prop.Name] = $v
    }
    [pscustomobject]$o
} | Export-Csv -Path $ReportCsv -NoTypeInformation -Encoding UTF8
Write-Host "Report: $ReportTxt" -ForegroundColor Cyan
Write-Host "CSV   : $ReportCsv" -ForegroundColor Cyan

# STEP 10.3 - Exit code 1 if any check failed (for Intune/SCCM)
if (@($Results | Where-Object { $_.Status -eq 'FAIL' }).Count -gt 0) { exit 1 } else { exit 0 }
```

## 9. How to run it

Close the apps listed in "Before you start" (section 3) and leave the VPN disconnected. IT should review section 6 first and, ideally, sign the script.

For all checks, open PowerShell as administrator. For standard mode, open it normally. Go to the folder with the script and run the lines below. The script asks which mode to use.

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
Unblock-File .\Test-AWSVPNClient.ps1
.\Test-AWSVPNClient.ps1
```

Optional extras (add to the last line as needed):

```powershell
# Unattended (Intune, SCCM): skip the question
.\Test-AWSVPNClient.ps1 -Mode Admin
.\Test-AWSVPNClient.ps1 -Mode Standard

# Include the config file and endpoint checks (step 8):
.\Test-AWSVPNClient.ps1 -OvpnFile "C:\<path>\<your-config>.ovpn"

# Save reports to a local, non-synced folder:
.\Test-AWSVPNClient.ps1 -ReportFolder C:\<local-folder>

# S3 File Gateway test on TCP 445 (connect the VPN first):
.\Test-AWSVPNClient.ps1 -GatewayHost <gateway-ip-or-dns-name>

# Address ranges other than the Terraform defaults:
.\Test-AWSVPNClient.ps1 -NetworkRanges 10.40.0.0/16,10.50.0.0/22
```

## 10. Drive test

The pre-flight check never connects the drive. This separate script does, so it proves that a user can open the drive. Run it only after the pre-flight check shows no FAIL, after IT agrees, and after option 1 is deployed. The AWS VPN Client must show **Connected**. Use sample files only.

The script asks for three things: the gateway's private IP address and the gateway ID from the person who deployed option 1, and a free drive letter. The user name is the gateway ID, a backslash and `smbguest`, for example `sgw-0123ABCD\smbguest`. Windows then asks for the shared guest password. The script never reads or stores the password, and it saves no report.

It runs 6 steps. Steps 1 and 2 check the path to the gateway, step 3 connects the drive, steps 4 and 5 write, read and delete one test file, and step 6 disconnects the drive. Step 6 runs even when an earlier step fails.

Save everything inside the block below as `Test-S3DriveClientVPN.ps1`. Open PowerShell as the normal user, **not** as administrator, and run it the same way as the pre-flight check in section 9.

```powershell
<#
.SYNOPSIS
    Drive test for curs3drive option 1. Connects the S3 File Gateway share through the
    AWS VPN Client, writes, reads and deletes one test file, and disconnects the drive.

.NOTES
    Script version : 1.0.0
    Guide          : 'AWS VPN Client - Windows Pre-flight Check' v2.1, section 10.
    Run as         : the normal user, not as administrator.
    Windows asks for the guest password. The script never reads or stores it, and it saves no report.
#>

# Hide the progress bars of Windows commands. The script shows its own steps.
$ProgressPreference = 'SilentlyContinue'

# Ask shows a question and returns the answer without spaces around it.
function Ask($Question) { "$(Read-Host $Question)".Trim() }
# Yes shows a question until the answer is Y or N. It returns true for Y.
function Yes($Question) {
    do { $reply = Ask "$Question (Y/N)" } until ($reply -match '^[YyNn]$')
    $reply -match '^[Yy]$'
}
# Step shows the step number and what the step does.
function Step($Number, $Text) { Write-Host "Step $Number of 6 - $Text" -ForegroundColor Cyan }
# Status shows the result of a step: green is good, red stops the test, yellow needs action.
function Status($Result, $Check, $Detail) {
    $color = 'Gray'
    if ($Result -eq 'PASS' -or $Result -eq 'DONE') { $color = 'Green' }
    if ($Result -eq 'STOP') { $color = 'Red' }
    if ($Result -eq 'TO DO') { $color = 'Yellow' }
    Write-Host "    $Result - ${Check}: $Detail" -ForegroundColor $color
}
# PrivateIp tells whether the text is an IP address that is used only inside private networks.
function PrivateIp($Ip) {
    if ($Ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return $false }
    foreach ($part in ($Ip -split '\.')) { if ([int]$part -gt 255) { return $false } }
    $Ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)'
}

Write-Host 'This test connects the gateway share, uses one small test file, and disconnects the share.'
if (-not (Yes 'Has IT agreed to this test, and does the AWS VPN Client show Connected?')) { Write-Host 'Nothing was changed.'; exit 0 }

# THE VALUES OF THE GATEWAY
# The person who deployed option 1 knows both values. The script holds no old values,
# so the laptop never signs in to a computer that only has the address of a deleted gateway.
do { $address = Ask 'Private IP address of the gateway, or Q to quit' } until ($address -eq 'Q' -or (PrivateIp $address))
if ($address -eq 'Q') { Write-Host 'Nothing was changed.'; exit 0 }
do { $gateway = Ask 'Gateway ID, which starts with sgw-, or Q to quit' } until ($gateway -eq 'Q' -or $gateway -match '^sgw-[0-9A-Fa-f]{8,17}$')
if ($gateway -eq 'Q') { Write-Host 'Nothing was changed.'; exit 0 }
do {
    $letter = Ask 'Free drive letter, or Enter for S'
    if ($letter -eq '') { $letter = 'S' }
    $free = ($letter -match '^[D-Zd-z]$') -and -not (Get-PSDrive -Name $letter -ErrorAction SilentlyContinue)
    if (-not $free) { Write-Host 'That letter is taken or not valid.' }
} until ($free)

$mapped = $false
$passed = $false
$file = ''
try {
    # STEP 1: does the traffic go through the VPN?
    # Windows shows the network adapter that it uses for the address.
    # A route shorter than /8 means the default route, so the VPN is not connected.
    Step 1 'Route to the gateway'
    $route = @(Find-NetRoute -RemoteIPAddress $address -ErrorAction SilentlyContinue | Where-Object { $_.DestinationPrefix })[0]
    $bits = 0
    if ($route) { $bits = [int](($route.DestinationPrefix -split '/')[1]) }
    if ($bits -lt 8) { Status 'STOP' 'Route' 'The address is not reached through the VPN. Connect the AWS VPN Client.'; return }
    $adapter = "$($route.InterfaceAlias)"
    $card = Get-NetAdapter -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue
    if ($card) { $adapter = "$adapter, $($card.InterfaceDescription)" }
    if (-not (Yes "Windows will use this network adapter: $adapter. Is it the AWS VPN Client?")) { Status 'STOP' 'Route' 'The traffic would not go through the AWS VPN Client.'; return }
    Status 'PASS' 'Route' 'You confirmed the AWS VPN Client adapter.'

    # STEP 2: can the laptop reach the gateway?
    # TCP port 445 is the Windows file-sharing port.
    Step 2 'TCP port 445, up to 30 seconds'
    if (-not (Test-NetConnection $address -Port 445 -InformationLevel Quiet -WarningAction SilentlyContinue)) { Status 'STOP' 'Port 445' 'It did not open.'; return }
    Status 'PASS' 'Port 445' 'It opened.'

    # STEP 3: connect the drive
    # /requireprivacy makes Windows refuse a connection that is not encrypted.
    # /persistent:no stops Windows from connecting the drive again after a restart.
    # LASTEXITCODE is 0 when net use worked. On an error, Windows shows a number such as 53 or 1326.
    Step 3 'Connect the drive'
    Write-Host '    Type the guest password when Windows asks. Nothing shows while you type.'
    net use "${letter}:" "\\$address\cur" "/user:$gateway\smbguest" /requireprivacy /persistent:no
    if ($LASTEXITCODE -ne 0) { Status 'STOP' 'Drive' 'It was not connected. Look up the error number in section 11.'; return }
    $mapped = $true
    Status 'PASS' 'Drive' "${letter}: is connected, and Windows requires encryption."

    # STEPS 4 AND 5: can the user write, read and delete a file?
    # The test file holds only the word test. Its name has the date and time, so it replaces no other file.
    # S3 keeps an old version of the deleted file until the bucket's version rules remove it.
    $file = "${letter}:\curs3drive-check-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt"
    try {
        Step 4 'Write and read a test file'
        'test' | Set-Content $file -ErrorAction Stop
        if ((Get-Content $file -ErrorAction Stop) -ne 'test') { Status 'STOP' 'Test file' 'The text that was read is different.'; return }
        Status 'PASS' 'Test file' 'It was written and read.'
        Step 5 'Delete the test file'
        Remove-Item $file -ErrorAction Stop
        Status 'PASS' 'Test file' 'It was deleted.'
        $passed = $true
    } catch { Status 'STOP' 'Test file' "$($_.Exception.Message)" }
    $null = Read-Host "Open ${letter}: in File Explorer if you want to see it, then close it. Press Enter here to disconnect"
} finally {
    # STEP 6: disconnect the drive
    # This runs even if an earlier step stopped, but only if this script connected the drive.
    # If the test file is still there, the script first tries to delete it once more.
    Step 6 'Disconnect the drive'
    if ($mapped) {
        if ($file -and (Test-Path $file)) { Remove-Item $file -ErrorAction SilentlyContinue }
        if ($file -and (Test-Path $file)) { Status 'TO DO' 'Test file' "Ask the person who deployed option 1 to delete $file." }
        net use "${letter}:" /delete
        if ($LASTEXITCODE -eq 0) { Status 'DONE' 'Drive' "${letter}: is disconnected." }
        else { Status 'TO DO' 'Drive' "It is still connected. Run: net use ${letter}: /delete" }
    } else { Status 'DONE' 'Drive' 'It was not connected.' }
    if ($passed) { Write-Host 'RESULT: the drive works from this laptop.' -ForegroundColor Green }
    else { Write-Host 'RESULT: the test stopped. Copy the STOP line and any error number.' -ForegroundColor Red }
}
```

The script uses `/persistent:no`, which Windows then remembers as this user's default for `net use`. If the test stopped and Windows still remembers the guest password, remove it in **Credential Manager** under **Windows Credentials**.

## 11. Errors in the drive test

| What you see | Likely cause | Who acts |
| --- | --- | --- |
| The address is not reached through the VPN | The AWS VPN Client is not connected, or another VPN takes the traffic | User checks the client and disconnects other VPNs |
| Port 445 did not open | The gateway's security group, a firewall, or the VPN's routes | Person who deployed option 1, then IT |
| Error 5 | Access was denied | Person who deployed option 1 |
| Error 53 | The share was not found, or something blocked it | User checks the client, then IT |
| Error 85 | The drive letter is taken | User picks another letter |
| Error 1219 | The laptop is already connected to the gateway as another user | User runs `net use` to find the connection, removes it, and tries again |
| Error 1272 | Windows blocked the sign-in as a guest | Stop and record it. Do not weaken the laptop's security. |
| Error 1326 | Wrong guest password, or NTLM is blocked (see step 9.5) | User, then IT |
| Any other error | Unknown. The connection may not be encrypted. | Record the number and message |

## 12. Ask IT

1. Will you install the AWS VPN Client? AWS offers installers for x64 and Arm64 processors.
2. May the laptop connect to the VPN endpoint on port 443 or 1194? Does the network inspect encrypted traffic, or require a proxy?
3. May other VPNs be disconnected while the share is used, as AWS requires?
4. May the laptop use TCP port 445 through the VPN, with NTLM sign-in?
5. Does data loss prevention block saving to this share?

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
