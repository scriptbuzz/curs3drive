# AWS Verified Access Connectivity Client - Windows Pre-flight Check

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

[Back to the option 2 README](../README.md)

| Item | Value |
| --- | --- |
| Document version | 2.1 |
| Script | `Test-VerifiedAccessConnectivityClient.ps1` |
| Script version | 2.1.0 (full script in section 8) |
| Drive test | `Test-S3DriveVerifiedAccess.ps1` (section 10). It connects the drive, so run it only after the pre-flight check passes. |
| Changes the machine? | No. It only reads, then writes its own two report files. |
| Runs as | Admin (all checks) or standard user (admin-only checks skipped). It asks when it starts. |
| Security review | Section 6. **IT admin must read before running.** |

## 1. Purpose

The script checks a Windows 11 laptop for the known reasons the AWS Verified Access Connectivity Client can fail, plus the laptop side of an S3 drive. It runs 12 numbered steps. Each step and sub-step number in this guide matches a `STEP n.n` comment in the script.

**Goal:** attach Amazon S3 as a drive on Windows 11 laptops through an Amazon S3 File Gateway SMB share, reached through Verified Access. Steps 2 to 10 confirm the access client can work. Step 11 checks the laptop side of the SMB drive. The script doesn't map the drive or sign in to the gateway.

**In production**, each Biller signs in to the Connectivity Client with their Microsoft Entra ID work account, and opens the drive with the same account through Microsoft Entra Domain Services. Steps 10.3, 11.5 and 11.6 check what that needs: the Entra sign-in page, NTLM sign-in, and the domain controllers of the Billers' domain. The separate drive test in section 10 then proves that the drive works, and shows whether Windows signed in with Kerberos or NTLM.

## 2. Flow at a glance

```mermaid
%%{init: {'theme':'base','themeVariables':{'fontFamily':'Arial','fontSize':'14px','primaryColor':'#FFFFFF','primaryBorderColor':'#0B2A4A','primaryTextColor':'#0B2A4A','lineColor':'#5B6B7B','clusterBkg':'#F2F5F8','clusterBorder':'#B8C4D0'}}}%%
flowchart TB
    S1["<b>1 Start-up</b><br/>Reminder, admin or standard mode"]
    subgraph LAPTOP["Laptop checks (steps 2 to 9)"]
        direction LR
        S2["<b>2 Windows + CPU</b><br/>Windows 11, x64"]
        S3["<b>3 TPM</b><br/>Present and ready"]
        S4["<b>4 WebView2</b><br/>Runtime installed"]
        S5["<b>5 IPv6</b><br/>Turned on locally"]
        S6["<b>6 Other VPN</b><br/>None connected"]
        S7["<b>7 Firewall</b><br/>TCP 80 not blocked"]
        S8["<b>8 Client install</b><br/>Version, signed, service"]
        S9["<b>9 Config file</b><br/>Name, JSON, owner"]
        S2 --> S3 --> S4 --> S5
        S6 --> S7 --> S8 --> S9
    end
    S10["<b>10 Network</b><br/>TCP 80, 443, Entra sign-in"]
    S11["<b>11 S3 File Gateway drive</b><br/>SMB, NTLM, TCP 445, domain"]
    S12["<b>12 Results</b><br/>Screen, .txt and .csv, exit code"]
    S1 --> LAPTOP --> S10 --> S11 --> S12
    classDef step fill:#FFFFFF,stroke:#0B2A4A,stroke-width:1.25px,color:#0B2A4A
    classDef optional fill:#FFFFFF,stroke:#5B6B7B,stroke-width:1.25px,stroke-dasharray:5 4,color:#0B2A4A
    classDef goal fill:#E6EEF6,stroke:#0B2A4A,stroke-width:2px,color:#0B2A4A
    classDef result fill:#0B2A4A,stroke:#0B2A4A,stroke-width:2px,color:#FFFFFF
    class S1,S2,S3,S4,S5,S6,S7,S8,S9,S10 step
    class S11 goal
    class S12 result
```

The laptop checks run first, then the network checks. Step 11 checks the laptop side of the S3 drive (SMB), and step 12 writes the reports.

## 3. The steps

### Before you start

The script shows this reminder when it starts. At the end, it lists any VPN it found connected.

1. **Disconnect and quit other VPN or tunnel apps**, for example Cisco AnyConnect / Secure Client, GlobalProtect, FortiClient, OpenVPN, Zscaler, Cloudflare WARP, Tailscale, WireGuard, and the AWS VPN Client. AWS says other VPNs must be disconnected.
2. **Leave the Connectivity Client disconnected**, unless you're running the gateway test (`-GatewayHost`), which needs it connected.
3. **Don't turn off antivirus, EDR, or the firewall.** The script never needs them off. If one gets in the way, IT handles exclusions.

### Admin or standard user

When the script starts, it shows whether the window is admin (elevated) or a standard user, lists which checks need admin, and asks how to run:

- **Admin mode:** runs every check. The window must be elevated (Run as administrator). If it isn't, the script stops and says how to reopen it. It never elevates itself.
- **Standard mode:** skips the admin-only checks and marks them **SKIP**, so a standard-user run never shows a result it can't back up.
- **Unattended runs (Intune, SCCM):** pass `-Mode Admin` or `-Mode Standard`. With no one to ask, the script picks Admin if the window is elevated, otherwise Standard.

**Checks that need admin.** A check is listed if it needs admin, or if it isn't confirmed to work without it.

| Step | Check | Why it needs admin |
| --- | --- | --- |
| 3.1 | TPM present and ready | Get-Tpm returns access denied without admin |
| 7.1 | Outbound rules blocking TCP 80 | Reading active firewall rules is not confirmed to work without admin |
| 7.2 | Default outbound action | Reading active firewall profiles is not confirmed to work without admin |
| 11.2 | SMB signing and guest logon settings | Not confirmed to work without admin |
| 11.3 | Outbound rules blocking TCP 445 | Reading active firewall rules is not confirmed to work without admin |
| 11.5 | NTLM sign-in not blocked | Reading the SMB client's NTLM setting is not confirmed to work without admin |

**Checks that don't need admin** (they run the same in both modes): 2.1, 2.2, 4.1, 5.1, 5.2, 6.1, 8.1, 8.2, 8.3, 9.1, 9.2, 9.3, 9.4, 10.1, 10.2, 10.3, 11.1, 11.4, 11.6.

Step 1 (start-up) and step 12 (results) run in both modes.

### Step 1 - Start-up

- **1.1** Reads the options: mode, config folder, expected client version (1.1.2), gateway, the Billers' domain, skip network tests, and report folder.
- **1.2** Shows the "before you start" reminder, detects whether the window is admin or standard user, lists which checks need admin, and asks which mode to run.
- **1.3** Sets up the report file names and helper functions.
- **1.4** Stops if the report folder doesn't exist, and warns if it looks cloud-synced (OneDrive, Dropbox and similar).

### Step 2 - Windows version and CPU

- **2.1** Confirms Windows 11 (build 22000 or newer).
- **2.2** Confirms an x64 CPU. AWS only publishes an x64 Windows installer, so Arm laptops fail here.

### Step 3 - TPM

- **3.1** *(needs admin)* Confirms a TPM is present and ready. AWS lists TPM support as a Windows requirement.

### Step 4 - WebView2 runtime

- **4.1** Looks for the WebView2 runtime in the registry locations Microsoft documents. AWS lists it as a Windows requirement.

### Step 5 - IPv6

AWS requires IPv6 turned on locally, even on IPv4-only networks.

- **5.1** Checks the `DisabledComponents` registry value isn't turning IPv6 off.
- **5.2** Checks IPv6 is turned on for each connected network adapter.

### Step 6 - Other VPN

- **6.1** Checks that no other VPN or tunnel adapter is connected. AWS says other VPNs must be disconnected. This is a FAIL, or a WARN when you use `-GatewayHost`, because the Connectivity Client itself is connected then.

### Step 7 - Firewall

AWS says the client uses HTTP on TCP port 80 for control traffic on Windows.

- **7.1** *(needs admin)* Finds enabled Windows Firewall outbound rules that block TCP 80 for all programs or for the client.
- **7.2** *(needs admin)* Flags any firewall profile that blocks outbound traffic by default.

### Step 8 - Client install

- **8.1** Confirms the Connectivity Client is installed, only once, and at the expected version.
- **8.2** Confirms the client's program files have valid digital signatures from Amazon. AWS says never to use an unsigned installer.
- **8.3** Confirms the client's Windows service is running.

### Step 9 - Config file

- **9.1** Confirms the config folder exists and holds a file named `ClientConfig-*.json`, as AWS requires.
- **9.2** Confirms the file isn't empty and is valid JSON. AWS says a bad file stops the sign-in browser from opening.
- **9.3** Confirms the file is owned by the Administrators group, as AWS requires.
- **9.4** Confirms regular users can't edit the file, since a swapped file could send users to a phishing page.

### Step 10 - Network (skip with -SkipNetworkTests)

- **10.1** Tests an outbound connection on TCP 80, which AWS says the client needs for control traffic.
- **10.2** Tests an outbound connection on TCP 443, for sign-in and the tunnel.
- **10.3** Tests an outbound connection on TCP 443 to `login.microsoftonline.com`, the Microsoft Entra ID sign-in page that the client opens in production.

### Step 11 - S3 File Gateway drive (SMB)

The goal is to map an Amazon S3 File Gateway SMB share as a drive. The gateway takes SMB on TCP port 445.

- **11.1** Confirms the Windows Workstation service, which maps network drives, is running.
- **11.2** *(needs admin)* Reads (never changes) the SMB client's signing and insecure guest logon settings. Windows 11 24H2 requires SMB signing by default, so the gateway's SMB security level must support signing. Warns if insecure guest logons are on.
- **11.3** *(needs admin)* Finds enabled Windows Firewall outbound rules that block TCP 445.
- **11.4** Only with `-GatewayHost`: tests a TCP connection to the gateway on port 445. Connect the Connectivity Client first. Use the DNS name Verified Access gives the gateway's TCP 445 endpoint. Whether Active Directory sign-in works through that name should be tested in a pilot.
- **11.5** *(needs admin)* Checks that Windows may use NTLM, an older Windows sign-in method, to sign in to other computers. If the laptop can't reach a domain controller (see 11.6), Windows signs in to the gateway with NTLM, and the gateway checks the password with the domain. A policy that blocks NTLM then stops the drive. Only IT can decide on an exception for the gateway.
- **11.6** Only with `-DomainName`: looks up the domain controllers of the Billers' domain in DNS, the way Windows finds them, and tests TCP port 88 on them. Port 88 is where Windows asks for a Kerberos ticket, the newer sign-in method. The result is INFO: either Kerberos may be possible, or Windows will sign in to the drive with NTLM. The Entra administrator knows the domain's DNS name. Even with a domain controller in reach, Kerberos also needs the share's name registered for the gateway in the domain, which has not been tested.

### Step 12 - Results

- **12.1** Prints every check with its step number, color-coded, with a fix under each WARN, FAIL or SKIP. Checks that need admin are tagged "(needs admin)". The summary lists any skipped checks and reminds you to disconnect any VPN it found.
- **12.2** Saves a .txt report and a .csv to the report folder (Desktop by default). Both record the script version, run time, mode, and which checks need admin, and are marked internal/sensitive. The CSV has a guard against formula injection.
- **12.3** Sets the exit code (see section 4) so tools like Intune can spot problem laptops.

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
| 2.1 | 2026-12-08 | Added the Entra sign-in page test (10.3), the NTLM block check (11.5), the domain controller check (11.6, with `-DomainName`), and the separate drive test in section 10. Script 2.1.0. |
| 2.0 | 2026-12-08 | Full review. Fixed a bug where checks reading missing registry values (IPv6, WebView2) could show ERROR, and one where finding no firewall block rules could show ERROR. Removed checks that added no value: IPv6 loopback ping and link-local address (5.3, 5.4), running VPN apps and services (6.1, 6.2; a VPN app can run while disconnected, so only a connected adapter is checked now), AWS VPN Client installed (6.4), third-party firewall list (7.3), config host test (10.3), clock check (10.4), endpoint test (step 11; the gateway test covers it), proxy and browser info (step 12). Steps renumbered (now 12). Script 2.0.0. |
| 1.4 | 2026-12-08 | Admin or standard mode at start; "before you start" reminder. Script 1.4.0. |
| 1.3 | 2026-12-08 | Removed the Framework column from the security review. Script 1.3.1. |
| 1.2 | 2026-12-08 | Added S3 File Gateway SMB checks. Script 1.3.0. |
| 1.1 | 2026-12-08 | Added security review and report safeguards. Script 1.2.0. |
| 1.0 | 2026-12-08 | First version. Script 1.1.0. |

## 6. Security review for IT admins

> [!IMPORTANT]
> **IT admin: please read before running this script.** A line-by-line review found no code that changes settings, installs or downloads anything, runs encoded or hidden commands, or sends data off the laptop. Everything below is either expected behavior that security tools may flag, or data the script reads or saves that needs care. Items marked **HIGH** are the most likely to raise an alert or a policy question.

| # | What the script does | Why it could be flagged | Built-in safeguard / IT action |
| --- | --- | --- | --- |
| S1 | Can run with admin rights (Admin mode) | Admin scripts are high-trust and can change anything. | Admin is optional. Standard mode skips the admin-only checks. The script never elevates itself and changes nothing in either mode. Run only a copy IT has reviewed. |
| S2 | **HIGH** Run steps use `ExecutionPolicy Bypass` and `Unblock-File` | Both turn off the script-signing safety check for this run. | Bypass only lasts for the open window and isn't saved. Better: sign the script with your org code-signing certificate and run it under AllSigned or RemoteSigned. Record the approved file's SHA-256 hash (`Get-FileHash`). |
| S3 | Reads network adapters, the client's Windows service, firewall rules and SMB client settings | Can look like discovery activity to EDR tools. | Read-only. Results only go to the local report. Tell the SOC before a fleet run, or allowlist the approved script hash. |
| S4 | Opens outbound TCP connections from PowerShell to aws.amazon.com on ports 80 and 443 | PowerShell making network connections is often flagged. | Handshake only; no data is sent. Skip with `-SkipNetworkTests`. |
| S5 | Reads the client config file (`ClientConfig-*.json`) | It names your identity provider and Verified Access hosts. | Only checks that it's valid JSON and who can edit it. Nothing from inside the file goes in the report, and the file is never changed. |
| S6 | **HIGH** Reports list software, network adapters, firewall rules and host names | An attacker could use this inventory. | Each report is marked internal/sensitive. Step 1.4 warns if the report folder syncs to OneDrive or similar. Use `-ReportFolder` for a local folder, and delete reports when done. Handle them per your agency rules (for example as CUI if that applies). |
| S7 | Writes a CSV built from system values | A name starting with `=` could run as a formula in Excel (CSV injection). | Built-in guard: any value starting with `= + - @` gets a leading `'` so Excel treats it as text. |
| S8 | Signature check accepts any valid signature whose signer name contains "Amazon" | A name match is weaker than checking the exact certificate. | Good enough to catch unsigned or tampered files. For stronger proof, IT can compare the signer certificate thumbprint with a known-good install. |
| S9 | **HIGH** Common online fixes for Windows 11 SMB drive problems turn off SMB signing or turn on insecure guest logons | Both weaken protection against tampering and credential theft. Microsoft recommends against them. | The script never changes these and warns if guest logons are on. Fix it on the gateway side: pick an SMB security level that supports signing (or encryption for sensitive data), and use Active Directory sign-in where possible. |
| S10 | With `-GatewayHost`, opens a TCP connection to the gateway on port 445 (SMB) | Outbound SMB is watched because attackers use it to move between machines. | Only runs when you give `-GatewayHost`. Handshake only; no sign-in, no file access. IT should allow 445 only to the gateway address. |
| S12 | Opens an outbound TCP connection from PowerShell to `login.microsoftonline.com` on port 443 (step 10.3) | PowerShell making network connections is often flagged. | Handshake only. No data is sent. Skip with `-SkipNetworkTests`. |
| S13 | With `-DomainName`, looks up the domain's domain controllers in DNS and opens TCP connections to them on port 88 (step 11.6) | It can look like a scan of the domain. | Handshake only. No sign-in and no ticket request. Only runs when you give `-DomainName`. |
| S14 | **HIGH** The drive test in section 10 connects the drive with `net use`, writes, reads and deletes one test file, and lists the user's Kerberos tickets with `klist` | Connecting a share with a user name can look like an attacker moving to another computer, and data loss prevention may react to the file. | It is a separate script that runs only after IT agrees. Windows asks for the password, and the script never reads or stores it. It disconnects the drive at the end, even when a step fails. |
| S11 | Fix suggestions sometimes involve security controls | Some fixes loosen security if applied without review. | The script never applies a fix, and it tells testers not to turn off antivirus, EDR or the firewall. Fixes that change firewall rules, IPv6 settings, file ownership or services are marked for IT. |

**What the script doesn't do:** it doesn't change settings, install or delete anything, download anything, use `Invoke-Expression` or encoded commands, list antivirus or EDR products, store passwords or keys, map drives, sign in to the gateway, or send results anywhere. The only files it writes are its own .txt and .csv reports. The separate drive test in section 10 is the only part that connects the drive and writes a file, and it saves no report.

## 7. Sources

- [Connectivity Client for AWS Verified Access (AWS user guide)](https://docs.aws.amazon.com/verified-access/latest/ug/connectivity-client.html)
- [Connectivity Client download (AWS)](https://aws.amazon.com/verified-access/connectivity-client-download/)
- [WebView2 runtime (Microsoft)](https://developer.microsoft.com/microsoft-edge/webview2/)
- [S3 File Gateway setup requirements, including port 445 (AWS)](https://docs.aws.amazon.com/filegateway/latest/files3/Requirements.html)
- [Set a security level for your gateway: SMB signing and encryption (AWS)](https://docs.aws.amazon.com/filegateway/latest/files3/security-strategy.html)
- [Create an SMB file share: Active Directory or guest access (AWS)](https://docs.aws.amazon.com/filegateway/latest/files3/smb-fileshare-quickstart-settings.html)
- [SMB security hardening in Windows 11 24H2 (Microsoft)](https://learn.microsoft.com/en-us/windows-server/storage/file-server/smb-security-hardening)
- [Insecure guest logons in SMB2 and SMB3 (Microsoft)](https://learn.microsoft.com/windows-server/storage/file-server/enable-insecure-guest-logons-smb2-and-smb3)
- [OWASP: CSV Injection](https://owasp.org/www-community/attacks/CSV_Injection)
- [Restrict NTLM: outgoing NTLM traffic to remote servers (Microsoft)](https://learn.microsoft.com/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/network-security-restrict-ntlm-outgoing-ntlm-traffic-to-remote-servers)
- [How domain controllers are located in Windows (Microsoft)](https://learn.microsoft.com/troubleshoot/windows-server/active-directory/how-domain-controllers-are-located)
- [klist command (Microsoft)](https://learn.microsoft.com/windows-server/administration/windows-commands/klist)

## 8. Full script

Save everything inside the block below as `Test-VerifiedAccessConnectivityClient.ps1`.

```powershell
<#
.SYNOPSIS
    Pre-flight check for the AWS Verified Access Connectivity Client on Windows 11,
    for mapping an Amazon S3 File Gateway SMB share as a drive.

.DESCRIPTION
    Read-only. Checks what AWS documents as a requirement or a known failure cause for
    the Connectivity Client on Windows, plus the laptop side of an S3 File Gateway SMB
    drive. Makes no changes. The only files it writes are its own two reports.

    Runs as admin (all checks) or a standard user (admin-only checks are skipped and
    marked SKIP). It asks which when it starts, unless -Mode is given.

    SECURITY NOTE FOR IT ADMINS: see the "Security review" section of the guide.
    In short: can run as admin, lists running processes and services, reads firewall
    rules and SMB client settings, opens outbound TCP connections to aws.amazon.com
    (ports 80 and 443) and login.microsoftonline.com (port 443), only with -GatewayHost
    to the gateway on port 445, and only with -DomainName to the domain controllers
    on port 88 (handshakes only, no sign-in). EDR tools may flag this as discovery activity.
    Reports contain internal details and should be handled as internal/sensitive.

    Results: PASS, WARN, FAIL, INFO, SKIP (needs admin), ERROR (check could not run).
    Exit codes: 0 = no FAIL (or Quit chosen), 1 = at least one FAIL,
    2 = report folder not found, 3 = Admin mode chosen in a window that isn't elevated.

.NOTES
    Script version : 2.1.0
    Guide          : 'AWS Verified Access Connectivity Client - Windows Pre-flight Check' v2.1.
                     Every 'STEP n.n' comment below matches the same number in the guide.
    Date           : 2026-12-08
    Target         : Windows 11 x64, Windows PowerShell 5.1 or PowerShell 7+
    Sources        : AWS Verified Access User Guide - "Connectivity Client for AWS Verified Access"
                     AWS Storage Gateway - S3 File Gateway port requirements (SMB on TCP 445)
                     Microsoft Learn - WebView2 runtime detection; IPv6 DisabledComponents;
                     SMB security hardening (Windows 11 24H2)

.PARAMETER Mode
    Ask (default), Admin, or Standard. Ask shows the choice when the script starts.
    Admin runs every check and needs an elevated window. Standard skips the checks
    that need admin and marks them SKIP. Use Admin or Standard for unattended runs.

.PARAMETER ConfigFolder
    Where the client config file lives. AWS default: C:\ProgramData\Connectivity Client

.PARAMETER LatestKnownVersion
    Newest client version you expect. Default 1.1.2 (AWS release of 2026-11-09).

.PARAMETER GatewayHost
    Optional. The DNS name Verified Access gives the S3 File Gateway's TCP 445
    endpoint. Enables step 11.4. Connect the Connectivity Client first. Only a TCP
    handshake is made; no sign-in is attempted.

.PARAMETER DomainName
    Optional. The DNS name of the Billers' domain in Microsoft Entra Domain Services,
    for example aadds.example.com. Enables step 11.6, which shows whether the laptop
    can reach a domain controller for Kerberos sign-in. No sign-in is attempted.

.PARAMETER SkipNetworkTests
    Skip the outbound connection tests in step 10.

.PARAMETER ReportFolder
    Where to write the .txt and .csv reports. Default: the Desktop. Use a local,
    non-synced folder if your policy requires it.

.EXAMPLE
    .\Test-VerifiedAccessConnectivityClient.ps1

.EXAMPLE
    .\Test-VerifiedAccessConnectivityClient.ps1 -Mode Standard -GatewayHost <gateway-endpoint-dns-name>
#>

# ===========================================================================
# STEP 1 - START-UP
# ===========================================================================
# STEP 1.1 - Read the options
[CmdletBinding()]
param(
    [ValidateSet('Ask','Admin','Standard')][string]$Mode = 'Ask',
    [string]$ConfigFolder       = (Join-Path $env:ProgramData 'Connectivity Client'),
    [string]$LatestKnownVersion = '1.1.2',
    [string]$GatewayHost        = '',
    [string]$DomainName         = '',
    [switch]$SkipNetworkTests,
    [string]$ReportFolder       = [Environment]::GetFolderPath('Desktop')
)

# STEP 1.2 - Remind the tester what to close, detect admin or standard user,
#            list which checks need admin, and ask which mode to run
$ScriptVersion = '2.1.0'
$ScriptDate    = '2026-12-08'
$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

# Checks that need admin. A check is listed if it needs admin OR it isn't confirmed to
# work without admin, so a standard-user run never shows a result it can't back up.
$AdminChecks = [ordered]@{
    '3.1'  = 'TPM present and ready - Get-Tpm returns access denied without admin'
    '7.1'  = 'Outbound rules blocking TCP 80 - reading active firewall rules is not confirmed to work without admin'
    '7.2'  = 'Default outbound action - reading active firewall profiles is not confirmed to work without admin'
    '11.2' = 'SMB signing and guest logon settings - not confirmed to work without admin'
    '11.3' = 'Outbound rules blocking TCP 445 - reading active firewall rules is not confirmed to work without admin'
    '11.5' = 'NTLM sign-in not blocked - reading the SMB client NTLM setting is not confirmed to work without admin'
}

$NonInteractive = (-not [Environment]::UserInteractive) -or (@([Environment]::GetCommandLineArgs() | Where-Object { $_ -like '-NonI*' }).Count -gt 0)

Write-Host ""
Write-Host "AWS Verified Access Connectivity Client - Windows pre-flight check v$ScriptVersion ($ScriptDate)" -ForegroundColor Cyan
Write-Host "Read-only. Nothing on this machine is changed." -ForegroundColor Cyan
Write-Host ""
Write-Host "BEFORE YOU START" -ForegroundColor Yellow
Write-Host "  1. Disconnect and quit other VPN or tunnel apps, for example Cisco AnyConnect /" -ForegroundColor Yellow
Write-Host "     Secure Client, GlobalProtect, FortiClient, OpenVPN, Zscaler, Cloudflare WARP," -ForegroundColor Yellow
Write-Host "     Tailscale, WireGuard, and the AWS VPN Client." -ForegroundColor Yellow
Write-Host "  2. Leave the Connectivity Client disconnected, unless you are running the" -ForegroundColor Yellow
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

$RunStamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$ReportTxt = Join-Path $ReportFolder ("VerifiedAccess-ClientCheck-{0}-{1}.txt" -f $env:COMPUTERNAME, $RunStamp)
$ReportCsv = Join-Path $ReportFolder ("VerifiedAccess-ClientCheck-{0}-{1}.csv" -f $env:COMPUTERNAME, $RunStamp)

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
    # Enabled outbound Windows Firewall block rules that cover TCP port $Port.
    param([int]$Port)
    $hits = @()
    # "No objects found" just means no matching rules; any other error (e.g. access denied) is real.
    $rules = @(Get-NetFirewallRule -Direction Outbound -Action Block -Enabled True -PolicyStore ActiveStore -ErrorAction SilentlyContinue -ErrorVariable fwErr)
    $realErr = @($fwErr | Where-Object { [string]$_.CategoryInfo.Category -ne 'ObjectNotFound' })
    if ($realErr.Count -gt 0) { throw $realErr[0] }
    foreach ($r in $rules) {
        $pf = $r | Get-NetFirewallPortFilter
        if (-not (@('TCP','Any','6') -contains [string]$pf.Protocol)) { continue }
        if (-not (Test-PortMatch -PortSpec $pf.RemotePort -Port $Port)) { continue }
        $af = $r | Get-NetFirewallApplicationFilter
        $hits += [pscustomobject]@{
            Program = [string]$af.Program
            Text    = "'{0}' (program: {1}, ports: {2}, source: {3})" -f $r.DisplayName, $af.Program, ($pf.RemotePort -join ','), $r.PolicyStoreSourceType
        }
    }
    return ,$hits
}

function Test-PortMatch {
    # True if a firewall RemotePort spec (Any, 80, 70-90, "80,443") includes $Port.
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
# STEP 2 - WINDOWS VERSION AND CPU
# ===========================================================================
# STEP 2.1 - Windows 11 (build 22000 or newer)
Invoke-Check -Step '2.1' 'OS' 'Windows 11' {
    $os = Get-CimInstance Win32_OperatingSystem
    if ([int]$os.BuildNumber -ge 22000) {
        Add-Result 'OS' 'Windows 11' 'PASS' ("{0} build {1}" -f $os.Caption, $os.BuildNumber)
    } else {
        Add-Result 'OS' 'Windows 11' 'WARN' ("{0} build {1} is not Windows 11" -f $os.Caption, $os.BuildNumber) 'This check targets Windows 11 laptops.'
    }
}

# STEP 2.2 - x64 CPU (AWS only ships a Windows x64 installer)
Invoke-Check -Step '2.2' 'OS' 'CPU architecture (x64)' {
    $arch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
    if ($arch -eq 'X64') {
        Add-Result 'OS' 'CPU architecture (x64)' 'PASS' "OS architecture: $arch"
    } else {
        Add-Result 'OS' 'CPU architecture (x64)' 'FAIL' "OS architecture: $arch. AWS only publishes a Windows x64 installer." 'Use an x64 Windows device.'
    }
}

# ===========================================================================
# STEP 3 - TPM (AWS prerequisite on Windows)
# ===========================================================================
# STEP 3.1 - TPM present and ready
Invoke-Check -Step '3.1' 'TPM' 'TPM present and ready' {
    $tpm = Get-Tpm
    if (-not $tpm.TpmPresent) {
        Add-Result 'TPM' 'TPM present and ready' 'FAIL' 'No TPM detected.' 'Ask IT to turn on the TPM (TPM/PTT/fTPM) in the UEFI firmware settings. AWS requires TPM support on Windows.'
    } elseif (-not $tpm.TpmReady) {
        Add-Result 'TPM' 'TPM present and ready' 'WARN' 'TPM present but not ready.' 'Ask IT to check tpm.msc; the TPM may need to be set up.'
    } else {
        Add-Result 'TPM' 'TPM present and ready' 'PASS' 'TPM present and ready.'
    }
}

# ===========================================================================
# STEP 4 - WEBVIEW2 RUNTIME (AWS prerequisite on Windows)
# ===========================================================================
# STEP 4.1 - WebView2 runtime installed
Invoke-Check -Step '4.1' 'WebView2' 'WebView2 runtime installed' {
    $guid = '{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
    $keys = @(
        "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\$guid",
        "HKLM:\SOFTWARE\Microsoft\EdgeUpdate\Clients\$guid",
        "HKCU:\Software\Microsoft\EdgeUpdate\Clients\$guid"
    )
    $found = $null
    foreach ($k in $keys) {
        $pv = Get-RegValue -Path $k -Name 'pv'
        if ($pv -and $pv -ne '0.0.0.0') { $found = "$pv ($k)"; break }
    }
    if ($found) {
        Add-Result 'WebView2' 'WebView2 runtime installed' 'PASS' "Version $found"
    } else {
        Add-Result 'WebView2' 'WebView2 runtime installed' 'FAIL' 'WebView2 runtime not found in the registry locations Microsoft documents.' 'Install the Evergreen WebView2 Runtime: https://developer.microsoft.com/microsoft-edge/webview2/'
    }
}

# ===========================================================================
# STEP 5 - IPV6 (AWS: must be on locally, even on IPv4-only networks)
# ===========================================================================
# STEP 5.1 - DisabledComponents registry value doesn't turn IPv6 off
Invoke-Check -Step '5.1' 'IPv6' 'IPv6 not disabled in registry' {
    $val = Get-RegValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip6\Parameters' -Name 'DisabledComponents'
    if ($null -eq $val) {
        Add-Result 'IPv6' 'IPv6 not disabled in registry' 'PASS' 'DisabledComponents not set (Windows default: IPv6 on).'
    } else {
        $v = [int64]$val -band 0xFFFFFFFF
        $hex = '0x{0:X2}' -f $v
        if ((($v -band 0xFF) -eq 0xFF) -or ($v -band 0x10)) {
            Add-Result 'IPv6' 'IPv6 not disabled in registry' 'FAIL' "DisabledComponents = $hex (IPv6 turned off on regular adapters)" 'Ask IT to set DisabledComponents to 0 (or 0x20 to only prefer IPv4) and reboot. It may come from Group Policy.'
        } else {
            Add-Result 'IPv6' 'IPv6 not disabled in registry' 'PASS' "DisabledComponents = $hex (doesn't turn IPv6 off on regular adapters)"
        }
    }
}

# STEP 5.2 - IPv6 turned on for each active adapter
Invoke-Check -Step '5.2' 'IPv6' 'IPv6 on for active adapters' {
    $up = @(Get-NetAdapter | Where-Object { [string]$_.Status -eq 'Up' })
    if ($up.Count -eq 0) {
        Add-Result 'IPv6' 'IPv6 on for active adapters' 'FAIL' 'No network adapter is connected.' 'Connect to a network.'
        return
    }
    $rows = @(); $on = 0
    foreach ($a in $up) {
        $b = Get-NetAdapterBinding -Name $a.Name -ComponentID ms_tcpip6 -ErrorAction SilentlyContinue
        if ($b -and $b.Enabled) { $on++; $rows += "$($a.Name): on" } else { $rows += "$($a.Name): OFF" }
    }
    $fix = 'Turn on "Internet Protocol Version 6 (TCP/IPv6)" for the adapter (ncpa.cpl > adapter > Properties), or ask IT if it is set by policy.'
    if ($on -eq 0)               { Add-Result 'IPv6' 'IPv6 on for active adapters' 'FAIL' ($rows -join ' | ') $fix }
    elseif ($on -lt $up.Count)   { Add-Result 'IPv6' 'IPv6 on for active adapters' 'WARN' ($rows -join ' | ') $fix }
    else                         { Add-Result 'IPv6' 'IPv6 on for active adapters' 'PASS' ($rows -join ' | ') }
}

# ===========================================================================
# STEP 6 - OTHER VPN CONNECTED (AWS: disconnect other VPN clients)
# ===========================================================================
$selfPattern = 'Connectivity Client'

# STEP 6.1 - No other VPN or tunnel adapter is connected
Invoke-Check -Step '6.1' 'VPN' 'Other VPN connected' {
    $adPattern = 'TAP-Windows|Wintun|WireGuard|AnyConnect|Cisco|PANGP|Fortinet|Juniper|Pulse|Ivanti|Zscaler|OpenVPN|Tailscale|Cloudflare|Check Point|SonicWall|Data Channel Offload'
    $hits = @(Get-NetAdapter | Where-Object { [string]$_.Status -eq 'Up' -and ("{0} {1}" -f $_.Name, $_.InterfaceDescription) -match $adPattern })
    if ($hits.Count -eq 0) {
        Add-Result 'VPN' 'Other VPN connected' 'PASS' 'No VPN or tunnel adapter is connected.'
    } elseif ($GatewayHost) {
        # The Connectivity Client is expected to be connected for the gateway test, so one of these may be its own adapter.
        Add-Result 'VPN' 'Other VPN connected' 'WARN' ("Connected: {0}" -f (($hits | ForEach-Object { "{0} [{1}]" -f $_.Name, $_.InterfaceDescription }) -join '; ')) 'One of these may be the Connectivity Client itself (connected for the gateway test). Disconnect any other VPN.'
    } else {
        Add-Result 'VPN' 'Other VPN connected' 'FAIL' ("Connected: {0}" -f (($hits | ForEach-Object { "{0} [{1}]" -f $_.Name, $_.InterfaceDescription }) -join '; ')) 'Disconnect this VPN first (AWS says other VPNs cause routing problems). If it is the Connectivity Client itself, disconnect it and run the check again.'
    }
}

# ===========================================================================
# STEP 7 - FIREWALL (AWS: client uses HTTP on TCP 80 for control traffic)
# ===========================================================================
# STEP 7.1 - Outbound Windows Firewall rules blocking TCP 80
Invoke-Check -Step '7.1' 'Firewall' 'No outbound rule blocks TCP 80' {
    $rules = Get-OutboundBlockRules -Port 80
    $hard = @($rules | Where-Object { $_.Program -eq 'Any' -or $_.Program -match $selfPattern })
    $soft = @($rules | Where-Object { -not ($_.Program -eq 'Any' -or $_.Program -match $selfPattern) })
    if ($hard.Count -gt 0) {
        Add-Result 'Firewall' 'No outbound rule blocks TCP 80' 'FAIL' (($hard | ForEach-Object { $_.Text }) -join '; ') 'Ask IT to scope or remove these rules. If the source is GroupPolicy, IT must change the policy.'
    } elseif ($soft.Count -gt 0) {
        Add-Result 'Firewall' 'No outbound rule blocks TCP 80' 'PASS' ("Only rules for other programs block port 80: " + (($soft | ForEach-Object { $_.Text }) -join '; '))
    } else {
        Add-Result 'Firewall' 'No outbound rule blocks TCP 80' 'PASS' 'No enabled outbound Windows Firewall rule blocks TCP 80.'
    }
}

# STEP 7.2 - Firewall profiles that block outbound traffic by default
Invoke-Check -Step '7.2' 'Firewall' 'Default outbound action' {
    $blocked = @(Get-NetFirewallProfile -PolicyStore ActiveStore -ErrorAction Stop | Where-Object { [string]$_.Enabled -eq 'True' -and [string]$_.DefaultOutboundAction -eq 'Block' })
    if ($blocked.Count -gt 0) {
        Add-Result 'Firewall' 'Default outbound action' 'WARN' ("Outbound traffic blocked by default on: {0}" -f (($blocked | ForEach-Object { $_.Name }) -join ', ')) 'Ask IT to confirm an allow rule exists for the Connectivity Client (TCP 80 and 443 outbound).'
    } else {
        Add-Result 'Firewall' 'Default outbound action' 'PASS' 'Outbound traffic is allowed by default on all enabled profiles.'
    }
}

# ===========================================================================
# STEP 8 - CLIENT INSTALL
# ===========================================================================
$installDirs = @()

# STEP 8.1 - Installed once, at the expected version
Invoke-Check -Step '8.1' 'Client' 'Connectivity Client installed and current' {
    $paths = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    $apps = @(Get-ItemProperty $paths -ErrorAction SilentlyContinue | Where-Object { (Get-Prop $_ 'DisplayName') -like '*Connectivity Client*' })
    if ($apps.Count -eq 0) {
        Add-Result 'Client' 'Connectivity Client installed and current' 'FAIL' 'Connectivity Client not found in installed programs.' 'Install from https://aws.amazon.com/verified-access/connectivity-client-download/'
        return
    }
    foreach ($a in $apps) { $loc = Get-Prop $a 'InstallLocation'; if ($loc) { $script:installDirs += $loc } }
    if ($apps.Count -gt 1) {
        Add-Result 'Client' 'Connectivity Client installed and current' 'WARN' ("More than one install found: {0}" -f (($apps | ForEach-Object { "{0} {1}" -f (Get-Prop $_ 'DisplayName'), (Get-Prop $_ 'DisplayVersion') }) -join '; ')) 'AWS says to uninstall earlier versions before installing. Remove all, then install the latest.'
        return
    }
    $ver = Get-Prop $apps[0] 'DisplayVersion'
    $v = $null
    try { $v = [version]$ver } catch { }
    if ($null -eq $v) {
        Add-Result 'Client' 'Connectivity Client installed and current' 'WARN' "Installed version '$ver' couldn't be read as a version number." 'Check the version history on the AWS docs page.'
    } elseif ($v -lt [version]$LatestKnownVersion) {
        Add-Result 'Client' 'Connectivity Client installed and current' 'WARN' "Installed $ver; latest known $LatestKnownVersion." 'Uninstall, then install the latest signed version (AWS best practice).'
    } else {
        Add-Result 'Client' 'Connectivity Client installed and current' 'PASS' "Installed version $ver"
    }
}

# STEP 8.2 - Program files have valid Amazon signatures
Invoke-Check -Step '8.2' 'Client' 'Program files validly signed' {
    $dirs = @($installDirs | Where-Object { $_ -and (Test-Path -LiteralPath $_) })
    if ($dirs.Count -eq 0) {
        foreach ($root in @($env:ProgramFiles, ${env:ProgramFiles(x86)})) {
            if ($root -and (Test-Path -LiteralPath $root)) {
                $dirs += @(Get-ChildItem -LiteralPath $root -Directory -Recurse -Depth 2 -ErrorAction SilentlyContinue |
                          Where-Object { $_.Name -like '*Connectivity Client*' } | ForEach-Object { $_.FullName })
            }
        }
    }
    if ($dirs.Count -eq 0) {
        Add-Result 'Client' 'Program files validly signed' 'WARN' 'Install folder not found, so signatures weren''t checked.' 'Check manually: right-click the client .exe > Properties > Digital Signatures.'
        return
    }
    $exes = @($dirs | ForEach-Object { Get-ChildItem -LiteralPath $_ -Filter *.exe -Recurse -ErrorAction SilentlyContinue })
    if ($exes.Count -eq 0) {
        Add-Result 'Client' 'Program files validly signed' 'WARN' ("No .exe files under: {0}" -f ($dirs -join '; ')) 'Reinstall the client.'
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
        Add-Result 'Client' 'Program files validly signed' 'FAIL' ("Unsigned or invalid: {0}" -f ($badSig -join '; ')) 'AWS says never to use an unsigned installer. Uninstall and reinstall from the AWS download page.'
    } elseif ($signerText -notmatch 'Amazon') {
        Add-Result 'Client' 'Program files validly signed' 'WARN' "Valid signatures, but the signer isn't obviously Amazon: $signerText" 'Confirm the signer with IT before trusting this install.'
    } else {
        Add-Result 'Client' 'Program files validly signed' 'PASS' ("{0} file(s) valid. Signer: {1}" -f $exes.Count, $signerText)
    }
}

# STEP 8.3 - Client Windows service is running
Invoke-Check -Step '8.3' 'Client' 'Client service running' {
    $svc = @(Get-CimInstance Win32_Service | Where-Object { ("{0} {1} {2}" -f $_.Name, $_.DisplayName, $_.PathName) -match $selfPattern })
    if ($svc.Count -eq 0) {
        Add-Result 'Client' 'Client service running' 'FAIL' 'No Connectivity Client service found.' 'AWS says the client runs as a system service. Reinstall the client.'
        return
    }
    $desc = ($svc | ForEach-Object { "{0} [{1}, start={2}]" -f $_.DisplayName, $_.State, $_.StartMode }) -join '; '
    if (@($svc | Where-Object { $_.State -ne 'Running' }).Count -gt 0) {
        Add-Result 'Client' 'Client service running' 'FAIL' $desc 'Restart the laptop. If the service is still stopped, reinstall the client.'
    } else {
        Add-Result 'Client' 'Client service running' 'PASS' $desc
    }
}

# ===========================================================================
# STEP 9 - CONFIG FILE
# ===========================================================================
# STEP 9.1 - Config folder exists and holds ClientConfig-*.json
#            (steps 9.2 to 9.4 run inside this block, once per file)
Invoke-Check -Step '9.1' 'Config' 'Config file present' {
    if (-not (Test-Path -LiteralPath $ConfigFolder)) {
        Add-Result 'Config' 'Config file present' 'FAIL' "Folder not found: $ConfigFolder" 'Ask your admin to deploy the client config file to this folder.'
        return
    }
    $files = @(Get-ChildItem -LiteralPath $ConfigFolder -Filter 'ClientConfig-*.json' -File -ErrorAction SilentlyContinue)
    if ($files.Count -eq 0) {
        $other = @(Get-ChildItem -LiteralPath $ConfigFolder -Filter '*.json' -File -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
        $hint  = if ($other.Count) { " Other .json files present: $($other -join ', ')" } else { '' }
        Add-Result 'Config' 'Config file present' 'FAIL' "No file named ClientConfig-*.json in $ConfigFolder.$hint" 'AWS requires the file name to start with ClientConfig-. Ask your admin for a correct export.'
        return
    }
    Add-Result 'Config' 'Config file present' 'PASS' ("Found: {0}" -f (($files | ForEach-Object { $_.Name }) -join ', '))

    foreach ($f in $files) {
        # STEP 9.2 - File isn't empty and is valid JSON
        $script:CurrentStep = '9.2'
        $raw = Get-Content -LiteralPath $f.FullName -Raw
        if ([string]::IsNullOrWhiteSpace($raw)) {
            Add-Result 'Config' "Valid JSON: $($f.Name)" 'FAIL' 'File is empty.' 'Ask your admin for a fresh export.'
        } else {
            try {
                $null = $raw | ConvertFrom-Json
                Add-Result 'Config' "Valid JSON: $($f.Name)" 'PASS' 'File parses as JSON.'
            } catch {
                Add-Result 'Config' "Valid JSON: $($f.Name)" 'FAIL' "Not valid JSON: $($_.Exception.Message)" 'AWS: a missing or malformed config stops the sign-in browser from opening. Ask your admin for a fresh export.'
            }
        }
        $raw = $null

        # STEP 9.3 - Owner is the Administrators group (AWS requirement)
        $script:CurrentStep = '9.3'
        $acl = Get-Acl -LiteralPath $f.FullName
        $ownerSid = $acl.GetOwner([System.Security.Principal.SecurityIdentifier]).Value
        if ($ownerSid -eq 'S-1-5-32-544') {
            Add-Result 'Config' "Owner is Administrators: $($f.Name)" 'PASS' "Owner: $($acl.Owner)"
        } else {
            Add-Result 'Config' "Owner is Administrators: $($f.Name)" 'FAIL' "Owner: $($acl.Owner) ($ownerSid)" 'AWS requires the file to be owned by Administrators. Ask IT to change the owner.'
        }

        # STEP 9.4 - Regular users can't edit it (AWS: an untrusted config can redirect to phishing)
        $script:CurrentStep = '9.4'
        $writeMask = 2 -bor 4 -bor 65536 -bor 262144 -bor 524288   # WriteData, AppendData, Delete, ChangePermissions, TakeOwnership
        $broad = @{ 'S-1-1-0' = 'Everyone'; 'S-1-5-11' = 'Authenticated Users'; 'S-1-5-32-545' = 'Users' }
        $risky = @()
        foreach ($rule in $acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier])) {
            $sid = $rule.IdentityReference.Value
            if ([string]$rule.AccessControlType -eq 'Allow' -and $broad.ContainsKey($sid) -and (([int64]$rule.FileSystemRights) -band $writeMask)) {
                $risky += "{0}: {1}" -f $broad[$sid], $rule.FileSystemRights
            }
        }
        if ($risky.Count -gt 0) {
            Add-Result 'Config' "Only admins can edit: $($f.Name)" 'WARN' ($risky -join '; ') 'Ask IT to remove write access for non-admin groups, so the file cannot be swapped for an untrusted config.'
        } else {
            Add-Result 'Config' "Only admins can edit: $($f.Name)" 'PASS' 'No write access for Everyone, Authenticated Users, or Users.'
        }
    }
}

# ===========================================================================
# STEP 10 - NETWORK (skipped with -SkipNetworkTests)
# ===========================================================================
if (-not $SkipNetworkTests) {
    # STEP 10.1 - Outbound TCP 80 (AWS: control traffic)
    Invoke-Check -Step '10.1' 'Network' 'Outbound TCP 80 works' {
        $r = Test-Tcp -HostName 'aws.amazon.com' -Port 80
        $st = if ($r.Ok) { 'PASS' } else { 'FAIL' }
        Add-Result 'Network' 'Outbound TCP 80 works' $st "aws.amazon.com:80 $($r.Text)" 'Outbound TCP 80 looks blocked (firewall, proxy, or network). AWS says the client needs it for control traffic.'
    }

    # STEP 10.2 - Outbound TCP 443 (sign-in and tunnel)
    Invoke-Check -Step '10.2' 'Network' 'Outbound TCP 443 works' {
        $r = Test-Tcp -HostName 'aws.amazon.com' -Port 443
        $st = if ($r.Ok) { 'PASS' } else { 'FAIL' }
        Add-Result 'Network' 'Outbound TCP 443 works' $st "aws.amazon.com:443 $($r.Text)" 'Outbound HTTPS is blocked. Sign-in and the tunnel will not work.'
    }

    # STEP 10.3 - Outbound TCP 443 to the Microsoft Entra ID sign-in page (production sign-in)
    Invoke-Check -Step '10.3' 'Network' 'Entra sign-in page reachable' {
        $r = Test-Tcp -HostName 'login.microsoftonline.com' -Port 443
        $st = if ($r.Ok) { 'PASS' } else { 'FAIL' }
        Add-Result 'Network' 'Entra sign-in page reachable' $st "login.microsoftonline.com:443 $($r.Text)" 'The client opens this page for the Entra sign-in in production. Ask IT whether a firewall or proxy blocks it.'
    }
}
else {
    Add-Result 'Network' 'Network tests' 'INFO' 'Skipped (-SkipNetworkTests).'
}

# ===========================================================================
# STEP 11 - S3 FILE GATEWAY DRIVE (SMB)
# ===========================================================================
# The gateway takes SMB on TCP 445 (AWS port requirements). 11.1-11.3 always run;
# 11.4 runs only with -GatewayHost, with the Connectivity Client connected.

# STEP 11.1 - Workstation service (the Windows SMB client) is running
Invoke-Check -Step '11.1' 'SMB' 'Workstation service running' {
    $svc = Get-Service -Name LanmanWorkstation -ErrorAction Stop
    if ([string]$svc.Status -eq 'Running') {
        Add-Result 'SMB' 'Workstation service running' 'PASS' "Workstation (LanmanWorkstation): $($svc.Status)"
    } else {
        Add-Result 'SMB' 'Workstation service running' 'FAIL' "Workstation (LanmanWorkstation): $($svc.Status)" 'Windows needs this service to map network drives. Ask IT why it is stopped.'
    }
}

# STEP 11.2 - SMB client signing and insecure guest logon settings (read only)
Invoke-Check -Step '11.2' 'SMB' 'SMB client security settings' {
    $c = Get-SmbClientConfiguration -ErrorAction Stop
    $detail = "RequireSecuritySignature=$($c.RequireSecuritySignature); EnableInsecureGuestLogons=$($c.EnableInsecureGuestLogons)"
    if ($c.EnableInsecureGuestLogons) {
        Add-Result 'SMB' 'SMB client security settings' 'WARN' $detail 'Insecure guest logons are ON. Microsoft recommends leaving them off. Ask IT to review; File Gateway guest access uses a password, so test the drive with this setting off.'
    } else {
        Add-Result 'SMB' 'SMB client security settings' 'PASS' "$detail (secure defaults). If signing is required, the gateway's SMB security level must support signing; don't turn signing off on the laptop."
    }
}

# STEP 11.3 - Outbound Windows Firewall rules blocking TCP 445
Invoke-Check -Step '11.3' 'SMB' 'No outbound rule blocks TCP 445' {
    $rules = Get-OutboundBlockRules -Port 445
    if ($rules.Count -gt 0) {
        Add-Result 'SMB' 'No outbound rule blocks TCP 445' 'WARN' (($rules | ForEach-Object { $_.Text }) -join '; ') 'These may block the drive. Many agencies block outbound 445 on purpose; IT should allow it only to the gateway address.'
    } else {
        Add-Result 'SMB' 'No outbound rule blocks TCP 445' 'PASS' 'No enabled outbound Windows Firewall rule blocks TCP 445.'
    }
}

# STEP 11.4 - Gateway reachable on TCP 445 (only with -GatewayHost; Connectivity Client connected)
if ($GatewayHost) {
    Invoke-Check -Step '11.4' 'SMB' "Gateway $GatewayHost on TCP 445" {
        $r = Test-Tcp -HostName $GatewayHost -Port 445
        $st = if ($r.Ok) { 'PASS' } else { 'FAIL' }
        Add-Result 'SMB' "Gateway $GatewayHost on TCP 445" $st $r.Text 'Connect the Connectivity Client first and use the DNS name Verified Access gives the gateway''s TCP 445 endpoint. Then ask IT to check the Verified Access policy and the gateway security group.'
    }
}
else {
    Add-Result 'SMB' 'Gateway on TCP 445' 'INFO' 'Skipped: no -GatewayHost given.'
}

# STEP 11.5 - NTLM sign-in not blocked (read only)
# RestrictSendingNTLMTraffic = 2 means Windows may not use NTLM to sign in to other computers.
# BlockNTLM is the same kind of rule for the SMB client only (Windows 11 24H2 and later).
Invoke-Check -Step '11.5' 'SMB' 'NTLM sign-in not blocked' {
    $restrict = Get-RegValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa\MSV1_0' -Name 'RestrictSendingNTLMTraffic'
    $c = Get-SmbClientConfiguration -ErrorAction Stop
    $block = Get-Prop $c 'BlockNTLM'
    $detail = "RestrictSendingNTLMTraffic=$(if ($null -eq $restrict) { 'not set' } else { $restrict }); BlockNTLM=$(if ($block) { $block } else { 'not shown' })"
    if ($restrict -eq 2 -or $block -eq 'True') {
        Add-Result 'SMB' 'NTLM sign-in not blocked' 'WARN' $detail 'NTLM is blocked. If step 11.6 shows no domain controller in reach, Windows cannot sign in to the drive. Only IT can allow the gateway as an exception. Do not change it yourself.'
    } else {
        Add-Result 'SMB' 'NTLM sign-in not blocked' 'PASS' "$detail (no block found)"
    }
}

# STEP 11.6 - Domain controllers of the Billers' domain reachable for Kerberos (only with -DomainName)
# Windows finds the domain controllers that give Kerberos tickets through this DNS record,
# then asks one of them for a ticket on TCP port 88. Without that, Windows signs in with NTLM.
if ($DomainName) {
    Invoke-Check -Step '11.6' 'SMB' "Domain controllers of $DomainName" {
        $dcs = @(Resolve-DnsName "_kerberos._tcp.dc._msdcs.$DomainName" -Type SRV -ErrorAction SilentlyContinue | Where-Object { [string]$_.Type -eq 'SRV' } | ForEach-Object { $_.NameTarget } | Sort-Object -Unique)
        if ($dcs.Count -eq 0) {
            Add-Result 'SMB' "Domain controllers of $DomainName" 'INFO' 'Not found in DNS from this laptop. Windows will sign in to the drive with NTLM (see 11.5).'
            return
        }
        $open = @($dcs | Where-Object { (Test-Tcp -HostName $_ -Port 88).Ok })
        if ($open.Count -gt 0) {
            Add-Result 'SMB' "Domain controllers of $DomainName" 'INFO' ("Found in DNS, and {0} of {1} answer on TCP 88. Kerberos may be possible. The drive test (section 10) shows which method Windows uses." -f $open.Count, $dcs.Count)
        } else {
            Add-Result 'SMB' "Domain controllers of $DomainName" 'INFO' ("Found in DNS, but none of the {0} answers on TCP 88. Windows will sign in to the drive with NTLM (see 11.5)." -f $dcs.Count)
        }
    }
}
else {
    Add-Result 'SMB' 'Domain controllers' 'INFO' 'Skipped: no -DomainName given.'
}

# ===========================================================================
# STEP 12 - RESULTS
# ===========================================================================
# STEP 12.1 - Print each check, color-coded, then the summary and reminders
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
$conflicts = @($Results | Where-Object { $_.Area -eq 'VPN' -and @('WARN','FAIL') -contains $_.Status })
if ($conflicts.Count -gt 0) {
    Write-Host ""
    Write-Host "REMINDER: disconnect and quit these before you connect, then run the check again:" -ForegroundColor Yellow
    foreach ($c in $conflicts) { Write-Host ("  - {0}" -f $c.Detail) -ForegroundColor Yellow }
    Write-Host "  Do NOT turn off antivirus, EDR, or the firewall. IT handles any exclusions." -ForegroundColor Yellow
}

# STEP 12.2 - Save the .txt report and .csv to the report folder
$header = @(
    "AWS Verified Access Connectivity Client - Windows pre-flight check"
    "Script version : $ScriptVersion ($ScriptDate)"
    "Run at         : $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')"
    "Computer       : $env:COMPUTERNAME"
    "Run as         : $env:USERDOMAIN\$env:USERNAME"
    "Window         : $(if ($IsAdmin) { 'Admin (elevated)' } else { 'Standard user (not elevated)' })"
    "Mode           : $Mode$(if ($Mode -eq 'Standard') { ' (admin-only checks skipped)' } else { '' })"
    "Need admin     : $(@($AdminChecks.Keys) -join ', ')"
    "No admin       : all other checks"
    "Config folder  : $ConfigFolder"
    "S3 gateway     : $(if ($GatewayHost) { $GatewayHost } else { '(not given)' })"
    "Billers domain : $(if ($DomainName) { $DomainName } else { '(not given)' })"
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

# STEP 12.3 - Exit code 1 if any check failed (for Intune/SCCM)
if (@($Results | Where-Object { $_.Status -eq 'FAIL' }).Count -gt 0) { exit 1 } else { exit 0 }
```

## 9. How to run it

Close the apps listed in "Before you start" (section 3) and leave the Connectivity Client disconnected. IT should review section 6 first and, ideally, sign the script.

For all checks, open PowerShell as administrator. For standard mode, open it normally. Go to the folder with the script and run the lines below. The script asks which mode to use.

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
Unblock-File .\Test-VerifiedAccessConnectivityClient.ps1
.\Test-VerifiedAccessConnectivityClient.ps1
```

Optional extras (add to the last line as needed):

```powershell
# Unattended (Intune, SCCM): skip the question
.\Test-VerifiedAccessConnectivityClient.ps1 -Mode Admin
.\Test-VerifiedAccessConnectivityClient.ps1 -Mode Standard

# Save reports to a local, non-synced folder:
.\Test-VerifiedAccessConnectivityClient.ps1 -ReportFolder C:\<local-folder>

# S3 File Gateway test on TCP 445 (connect the Connectivity Client first):
.\Test-VerifiedAccessConnectivityClient.ps1 -GatewayHost <gateway-endpoint-dns-name>

# Domain controllers of the Billers' domain, for Kerberos sign-in:
.\Test-VerifiedAccessConnectivityClient.ps1 -DomainName <billers-domain-dns-name>
```

## 10. Drive test

The pre-flight check never connects the drive. This separate script does, so it proves that a Biller can open the drive. Run it only after the pre-flight check shows no FAIL, after IT agrees, and after option 2 is deployed. The AWS Connectivity Client must show **Connected**. Use sample files only.

The script asks for three things: the share's host name from the person who deployed option 2, the user name, and a free drive letter. Windows then asks for the password. The script never reads or stores the password, and it saves no report.

| Environment | User name to type | Password |
| --- | --- | --- |
| Production | The domain's short name, a backslash and the Biller's own user name, for example `AADDS\first.last` | The Biller's Entra password |
| Proof of concept | The gateway ID, a backslash and `smbguest`, for example `sgw-0123ABCD\smbguest` | The shared guest password |

It runs 8 steps. Steps 1 to 3 check the path to the share, step 4 connects the drive, step 5 shows whether Windows signed in with Kerberos or NTLM, steps 6 and 7 write, read and delete one test file, and step 8 disconnects the drive. Step 8 runs even when an earlier step fails.

Save everything inside the block below as `Test-S3DriveVerifiedAccess.ps1`. Open PowerShell as the normal user, **not** as administrator, and run it the same way as the pre-flight check in section 9.

```powershell
<#
.SYNOPSIS
    Drive test for curs3drive option 2. Connects the S3 File Gateway share through the
    AWS Verified Access Connectivity Client, writes, reads and deletes one test file,
    shows whether Windows signed in with Kerberos or NTLM, and disconnects the drive.

.NOTES
    Script version : 1.0.0
    Guide          : 'AWS Verified Access Connectivity Client - Windows Pre-flight Check' v2.1, section 10.
    Run as         : the normal user, not as administrator.
    Windows asks for the password. The script never reads or stores it, and it saves no report.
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
function Step($Number, $Text) { Write-Host "Step $Number of 8 - $Text" -ForegroundColor Cyan }
# Status shows the result of a step: green is good, red stops the test, yellow needs action.
function Status($Result, $Check, $Detail) {
    $color = 'Gray'
    if ($Result -eq 'PASS' -or $Result -eq 'DONE') { $color = 'Green' }
    if ($Result -eq 'STOP') { $color = 'Red' }
    if ($Result -eq 'TO DO') { $color = 'Yellow' }
    Write-Host "    $Result - ${Check}: $Detail" -ForegroundColor $color
}

Write-Host 'This test connects the gateway share, uses one small test file, and disconnects the share.'
if (-not (Yes 'Has IT agreed to this test, and does the AWS Connectivity Client show Connected?')) { Write-Host 'Nothing was changed.'; exit 0 }

# THE VALUES OF THE SHARE
# The person who deployed option 2 knows the host name. The script holds no old values,
# so the laptop never signs in to a computer that only has the name of a deleted share.
do { $share = Ask 'Host name of the share, which ends in .amazonaws.com, or Q to quit' } until ($share -eq 'Q' -or $share -match '^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.verified-access\.[a-z0-9-]+\.amazonaws\.com$')
if ($share -eq 'Q') { Write-Host 'Nothing was changed.'; exit 0 }
do { $user = Ask 'User name, such as AADDS\first.last in production or sgw-0123ABCD\smbguest in the proof of concept, or Q to quit' } until ($user -eq 'Q' -or $user -match '^[^\\\s]+\\[^\\\s]+$')
if ($user -eq 'Q') { Write-Host 'Nothing was changed.'; exit 0 }
do {
    $letter = Ask 'Free drive letter, or Enter for S'
    if ($letter -eq '') { $letter = 'S' }
    $free = ($letter -match '^[D-Zd-z]$') -and -not (Get-PSDrive -Name $letter -ErrorAction SilentlyContinue)
    if (-not $free) { Write-Host 'That letter is taken or not valid.' }
} until ($free)

$mapped = $false
$passed = $false
$method = 'unknown'
$file = ''
try {
    # STEP 1: does the share's name resolve?
    # The name resolves to an IPv6 address only while the client is connected.
    Step 1 'Name of the share'
    $ip = $null
    try { $ip = @([System.Net.Dns]::GetHostAddresses($share) | Where-Object { "$($_.AddressFamily)" -eq 'InterNetworkV6' })[0] } catch { }
    if (-not $ip) { Status 'STOP' 'Name' 'It did not resolve to an IPv6 address. Check that the client shows Connected and that IPv6 is on.'; return }
    Status 'PASS' 'Name' 'It resolved to an IPv6 address.'

    # STEP 2: does the traffic go through the client?
    # The client adds routes only for the addresses of Verified Access.
    # The default route, ::/0, means that the traffic would not go through the client.
    Step 2 'Route to the share'
    $route = @(Find-NetRoute -RemoteIPAddress "$ip" -ErrorAction SilentlyContinue | Where-Object { $_.DestinationPrefix })[0]
    if (-not $route -or "$($route.DestinationPrefix)" -eq '::/0') { Status 'STOP' 'Route' 'The share is not reached through the client. Connect the AWS Connectivity Client.'; return }
    $adapter = "$($route.InterfaceAlias)"
    $card = Get-NetAdapter -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue
    if ($card) { $adapter = "$adapter, $($card.InterfaceDescription)" }
    if (-not (Yes "Windows will use this network adapter: $adapter. Does it belong to the AWS Connectivity Client?")) { Status 'STOP' 'Route' 'The traffic would not go through the AWS Connectivity Client.'; return }
    Status 'PASS' 'Route' 'You confirmed the adapter of the AWS Connectivity Client.'

    # STEP 3: can the laptop reach the share?
    # TCP port 445 is the Windows file-sharing port. Verified Access forwards only this port.
    Step 3 'TCP port 445, up to 30 seconds'
    if (-not (Test-NetConnection "$ip" -Port 445 -InformationLevel Quiet -WarningAction SilentlyContinue)) { Status 'STOP' 'Port 445' 'It did not open.'; return }
    Status 'PASS' 'Port 445' 'It opened.'

    # STEP 4: connect the drive
    # /requireprivacy makes Windows refuse a connection that is not encrypted.
    # /persistent:no stops Windows from connecting the drive again after a restart.
    # LASTEXITCODE is 0 when net use worked. On an error, Windows shows a number such as 53 or 1326.
    Step 4 'Connect the drive'
    Write-Host '    Type the password when Windows asks: your Entra password in production, or the guest password in the proof of concept. Nothing shows while you type.'
    net use "${letter}:" "\\$share\cur" "/user:$user" /requireprivacy /persistent:no
    if ($LASTEXITCODE -ne 0) { Status 'STOP' 'Drive' 'It was not connected. Look up the error number in section 11.'; return }
    $mapped = $true
    Status 'PASS' 'Drive' "${letter}: is connected, and Windows requires encryption."

    # STEP 5: which sign-in method did Windows use?
    # klist lists this user's Kerberos tickets. A ticket for cifs/ and the share's name means Kerberos.
    # Without one, Windows used NTLM, and the gateway checked the password with a domain controller.
    # The guest account of the proof of concept always uses NTLM.
    Step 5 'Sign-in method'
    $method = 'NTLM'
    if (((klist 2>$null) -join ' ') -match [regex]::Escape("cifs/$share")) { $method = 'Kerberos' }
    Status 'INFO' 'Sign-in method' "Windows signed in to the drive with $method."

    # STEPS 6 AND 7: can the user write, read and delete a file?
    # The test file holds only the word test. Its name has the date and time, so it replaces no other file.
    # S3 keeps an old version of the deleted file until the bucket's version rules remove it.
    $file = "${letter}:\curs3drive-check-$(Get-Date -Format 'yyyyMMdd-HHmmss').txt"
    try {
        Step 6 'Write and read a test file'
        'test' | Set-Content $file -ErrorAction Stop
        if ((Get-Content $file -ErrorAction Stop) -ne 'test') { Status 'STOP' 'Test file' 'The text that was read is different.'; return }
        Status 'PASS' 'Test file' 'It was written and read.'
        Step 7 'Delete the test file'
        Remove-Item $file -ErrorAction Stop
        Status 'PASS' 'Test file' 'It was deleted.'
        $passed = $true
    } catch { Status 'STOP' 'Test file' "$($_.Exception.Message)" }
    $null = Read-Host "Open ${letter}: in File Explorer if you want to see it, then close it. Press Enter here to disconnect"
} finally {
    # STEP 8: disconnect the drive
    # This runs even if an earlier step stopped, but only if this script connected the drive.
    # If the test file is still there, the script first tries to delete it once more.
    Step 8 'Disconnect the drive'
    if ($mapped) {
        if ($file -and (Test-Path $file)) { Remove-Item $file -ErrorAction SilentlyContinue }
        if ($file -and (Test-Path $file)) { Status 'TO DO' 'Test file' "Ask the person who deployed option 2 to delete $file." }
        net use "${letter}:" /delete
        if ($LASTEXITCODE -eq 0) { Status 'DONE' 'Drive' "${letter}: is disconnected." }
        else { Status 'TO DO' 'Drive' "It is still connected. Run: net use ${letter}: /delete" }
    } else { Status 'DONE' 'Drive' 'It was not connected.' }
    if ($passed) { Write-Host "RESULT: the drive works from this laptop, and Windows signed in with $method." -ForegroundColor Green }
    else { Write-Host 'RESULT: the test stopped. Copy the STOP line and any error number.' -ForegroundColor Red }
}
```

The script uses `/persistent:no`, which Windows then remembers as this user's default for `net use`. If the test stopped and Windows still remembers the share's password, remove it in **Credential Manager** under **Windows Credentials**.

## 11. Errors in the drive test

| What you see | Likely cause | Who acts |
| --- | --- | --- |
| The name did not resolve to an IPv6 address | The client is not connected, or IPv6 is off | User checks the client, then IT |
| The share is not reached through the client | The client is not connected, or another VPN takes the traffic | User checks the client and disconnects other VPNs |
| Port 445 did not open | The Verified Access policy, a firewall, or another VPN | Person who deployed option 2, then IT |
| Error 5 | Access was denied. In production, the Biller may not be in the Billers group. | Person who deployed option 2, or the Entra administrator |
| Error 53 | The share was not found, or something blocked it | User checks the client, then IT |
| Error 85 | The drive letter is taken | User picks another letter |
| Error 1219 | The laptop is already connected to the share as another user | User runs `net use` to find the connection, removes it, and tries again |
| Error 1272 | Windows blocked the sign-in as a guest | Stop and record it. Do not weaken the laptop's security. |
| Error 1326 | Wrong user name or password, or NTLM is blocked (see step 11.5) | User, then IT |
| Any other error | Unknown. The connection may not be encrypted. | Record the number and message |

## 12. Ask IT

1. Will you install the AWS Connectivity Client and the Microsoft Edge WebView2 Runtime? AWS offers the client for x64 processors only.
2. Will you put the configuration file in `C:\ProgramData\Connectivity Client`, owned by the Administrators group?
3. May the client connect to AWS, with outgoing TCP port 80 allowed and IPv6 turned on? Does the network inspect encrypted traffic, or require a proxy?
4. May other VPNs be disconnected while the share is used, as AWS requires?
5. May the laptop use TCP port 445 through that connection, with NTLM sign-in?
6. Can the laptop reach the domain controllers of the Billers' domain in Entra Domain Services, for example through an office network or a company VPN to Azure?
7. Does data loss prevention block saving to this share?

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
