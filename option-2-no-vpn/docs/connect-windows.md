# Connecting from Windows 11 without a VPN

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

This page shows how to map the S3 file share as a drive on Windows 11 through AWS Verified Access. **These steps have not been tested.** They follow AWS's documentation and the steps that worked on a Mac.

[Back to the option 2 README](../README.md)

## What you need

- A Windows 11 laptop with an x64 processor. AWS does not offer the AWS Connectivity Client for Windows on Arm.
- A TPM chip, which Windows 11 already requires, and the Microsoft Edge WebView2 runtime, which Windows 11 usually includes.
- A Windows administrator to install the client and its configuration file.
- The client configuration file, an email address on the allow list, the guest password, and the gateway ID from your administrator.
- IPv6 turned on, and no other VPN connected while you use the share.

## Step 1: Install the client and the configuration file

An administrator does these steps:

1. Download the Windows version from the [AWS Connectivity Client download page](https://aws.amazon.com/verified-access/connectivity-client-download/) and install it.
2. Copy the configuration file to `C:\ProgramData\Connectivity Client`.
3. Make sure the Administrators group owns the file.

## Step 2: Sign in

Open the AWS Connectivity Client, which Windows lists as **Connectivity Client**, choose **Sign in**, and sign in with your work account in the browser page that opens. The client then shows **Connected**.

## Step 3: Map the drive

Open PowerShell and run this command. Replace `SHARE-HOST` with the share's host name, for example `cur.vai-0123456789abcdef0.prod.verified-access.us-east-1.amazonaws.com`, and `GATEWAY-ID` with the gateway ID, for example `sgw-0123ABCD`.

```powershell
net use T: \\SHARE-HOST\cur /user:GATEWAY-ID\smbguest /requireprivacy /persistent:no
```

Type the guest password when asked. The `/requireprivacy` option refuses the connection unless it is encrypted. The `/persistent:no` option stops Windows from reconnecting the drive at sign-in.

Do not turn off SMB signing or allow insecure guest sign-ins to make this work. The gateway requires encryption, and the guest account here has a password, so neither change is needed.

## Step 4: Open and save files

Open workbooks from drive T: in Excel, and save them back to the same place.

## When you are done

```powershell
net use T: /delete
```

Then choose **Disconnect** in the AWS Connectivity Client.

## What to record when you test this

Record the laptop model, the Windows version, the client version, and every error message. The tests still to run are listed in [Test results](test-results.md). On a company laptop, run the [Windows 11 pre-flight check](Verified-Access-Connectivity-Client-Preflight-Check.md) first.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
