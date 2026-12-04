# Connecting from macOS without a VPN

_DRAFT - For internal use only. Last modified: 2026-12-04 11:53 EST by mbitar._

This page shows how to open the S3 file share on a Mac through AWS Verified Access. These steps were tested on a Mac with an Apple M4 chip on 3 December 2026.

[Back to the option 2 README](../README.md)

## What you need

- A Mac with an administrator account. Installing the client and its configuration file needs administrator rights.
- The client configuration file from your administrator. Its name starts with `ClientConfig-`.
- An email address on the allow list, and the guest password for the share.
- IPv6 turned on for your network, which is the macOS default.
- No other VPN connected while you use the share.

## Step 1: Install the AWS Connectivity Client

Download the macOS version from the [AWS Connectivity Client download page](https://aws.amazon.com/verified-access/connectivity-client-download/). Pick the Apple silicon version for an M-series Mac, or the Intel version for an older Mac. Open the installer and follow its steps.

## Step 2: Install the configuration file

The client reads its configuration file only from its system folder, and only when root owns the file. Open Terminal in the folder that holds the file and run these commands. Each one asks for your Mac password. Replace `ClientConfig-cur-no-vpn.json` with your file's name.

```bash
sudo mkdir -p "/Library/Application Support/Connectivity Client"
```

```bash
sudo cp ClientConfig-cur-no-vpn.json "/Library/Application Support/Connectivity Client/"
```

```bash
sudo chown root:wheel "/Library/Application Support/Connectivity Client/ClientConfig-cur-no-vpn.json"
```

If an older configuration file from an earlier deployment is in that folder, delete it with `sudo rm`, so the client shows only the current instance.

## Step 3: Sign in

1. Open the AWS Connectivity Client. In Finder it is the **Connectivity Client** app inside the **Connectivity Client** folder in **Applications**.
2. Choose **Sign in**. A browser page opens for your organization's AWS sign-in.
3. Sign in with your work account, including multi-factor authentication if asked.
4. Go back to the client. It shows **Status: Connected**.

## Step 4: Open the share in Finder

1. In Finder, choose **Go > Connect to Server**.
2. Enter the address your administrator gave you. It looks like this:

   ```text
   smb://smbguest@cur.vai-0123456789abcdef0.prod.verified-access.us-east-1.amazonaws.com/cur
   ```

3. Choose **Connect** and type the guest password. Do not save it in the keychain.
4. The share opens and appears under **Locations** in Finder, and at `/Volumes/cur`.

## Step 5: Open and save files

- **Copying:** Drag files into the share in Finder. Large files appear in S3 within a minute or two after the copy finishes.
- **Opening:** Open a workbook from the share in Excel or Numbers through their **Open** window.
- **Saving to the share from an app:** If the server shows as disconnected in the save window's sidebar, press Command+Shift+G, type `/Volumes/cur`, and press Return. Then save.

## When you are done

Eject the share in Finder, then choose **Disconnect** in the AWS Connectivity Client.

If something goes wrong, see [Troubleshooting](troubleshooting.md).

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
