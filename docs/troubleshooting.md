# Troubleshooting for Both Options

_DRAFT - For internal use only. Last modified: 2026-12-04 12:08 EST by mbitar._

This page covers the problems that can happen with either option, because they come from the gateway, S3, Terraform sign-in, Excel, or macOS. Each option has its own page for problems with its connection: [option 1, with a VPN](../option-1-vpn/docs/troubleshooting.md), and [option 2, without a VPN](../option-2-no-vpn/docs/troubleshooting.md).

[Back to the repository README](../README.md)

## Sign-in and Terraform

### Terraform stops with an expired AWS sign-in

**What you see.** Terraform or the AWS CLI reports that the token has expired or that the session is invalid, for example `Error when retrieving token from sso: Token has expired and refresh failed`. Signing in to the AWS console does not fix it.

**Fix.** Sign in again for the command line, and finish the approval in the browser window that opens:

```bash
aws sso login --profile YOUR-PROFILE
```

### Terraform stops because the local disk was not found

**Cause.** The gateway reports its cache disk under a different path than the configuration expects.

**Fix.** Follow [If the cache disk is not found](../option-1-vpn/docs/deployment.md#if-the-cache-disk-is-not-found) in the option 1 deployment guide. The setting has the same name, `cache_disk_path`, in both options.

## Network tests

### A port test succeeds but the share does not answer

**Cause.** Some routers and internet providers accept every outgoing connection themselves and pass on only web traffic. A port test such as `nc` or `Test-NetConnection` then reports success for any address and port. The test network in this project behaved this way.

**How to tell.** Test a server that certainly offers no file sharing. If this also reports success, port tests prove nothing on that network:

```bash
nc -vz -G 4 8.8.8.8 445
```

**Fix.** Use the SMB probe, which only a real SMB server can answer. Give it the address of the share:

```bash
python3 tools/smb_probe.py 10.40.0.217
```

## Windows and Excel

### Excel opens files in Protected View and blocks macros

**Cause.** Windows treats a share addressed by an IP address or a full internet name as an internet location, and Microsoft blocks macros in files from the internet by default.

**Fix.** In Excel, open **File**, **Options**, **Trust Center**, **Trust Center Settings**, **Trusted Locations**. Tick **Allow Trusted Locations on my network**, then add the share's address, for example `\\10.40.0.217\cur`. For many laptops, an administrator can add the share to the Local intranet zone through Group Policy instead. Scenario W5 in the [option 1 test plan](../option-1-vpn/docs/test-plan.md) checks this.

## macOS

### The save window shows the server as disconnected

**What you see.** In the save or export window of Excel or the Mac Numbers spreadsheet app, the server entry in the sidebar shows as disconnected, even though Finder has the share open.

**Cause.** Open and Save windows cannot browse a server entry. They can only use a mounted share.

**Fix.** In the window, press Cmd+Shift+G, type `/Volumes/cur`, and press Return. The window then saves to the share.

### The Numbers spreadsheet app always asks where to save

**Cause.** The Mac Numbers spreadsheet app converts Excel files into its own format and cannot save `.xlsx` files in place.

**Fix.** Use **File**, **Export To**, **Excel**.

### An app or Terminal says "Operation not permitted" on the share

**Cause.** macOS asks before an app may use network volumes, and the app has not been allowed yet.

**Fix.** Open the file from inside the app and choose **Allow** when macOS asks. The permission then appears under **System Settings**, **Privacy & Security**, **Files & Folders**. Copying the file by dragging it in Finder also works.

### Finder stays on "Connecting" after the share drops

**Cause.** The macOS process that handles network sign-ins can stop responding after a dropped connection.

**Fix.** Run `killall NetAuthSysAgent` in Terminal. macOS restarts it automatically. Then connect to the share again in Finder.

### Files whose names start with `._`, or `.DS_Store` files, appear in the bucket

**Cause.** macOS writes these hidden files onto network shares to store folder settings and file details.

**Fix.** They are harmless, and Windows users do not see them. To stop `.DS_Store` files, run `defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true` on each Mac, then sign out and back in.

## Files in S3

### A large file shows several versions in S3 after one copy

**Cause.** The gateway uploaded the file while it was still being written.

**Fix.** Nothing is needed, because the final version is complete. In option 1, a 30-day cleanup rule deletes the partial versions. Option 2 keeps every version until its bucket is removed.

### A file added straight to S3 does not appear on the share

**Cause.** The gateway checks the bucket for changes every 5 minutes.

**Fix.** Wait 5 minutes. To refresh at once, run:

```bash
aws storagegateway refresh-cache --file-share-arn <file share ARN>
```

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../LICENSE) and the [disclaimers](../DISCLAIMER.md)._
