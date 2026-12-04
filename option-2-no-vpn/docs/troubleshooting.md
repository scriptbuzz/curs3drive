# Troubleshooting Option 2

_DRAFT - For internal use only. Last modified: 2026-12-04 11:53 EST by mbitar._

This page lists the problems found while testing option 2, with their causes and fixes. Problems with the gateway itself are the same as in option 1 and are covered in the [option 1 troubleshooting page](../../option-1-vpn/docs/troubleshooting.md).

[Back to the option 2 README](../README.md)

## Terraform cannot create the endpoint

**What you see:** `terraform apply` fails with the message that the port in the network interface options is not valid.

**Cause:** The Terraform AWS provider, version 6.73.0, sends an empty port next to the port range for TCP endpoints, and AWS rejects that. Setting the port to 445 fails too, because AWS does not accept a port for TCP endpoints.

**Fix:** This folder already works around it. A Terraform resource runs [`scripts/endpoint.sh`](../scripts/endpoint.sh), which creates the endpoint with the AWS CLI and deletes it on `terraform destroy`. The AWS CLI must be installed and signed in on the computer that runs Terraform.

## The AWS sign-in has expired

**What you see:** Terraform or the AWS CLI reports that the token has expired or the session is invalid. Signing in to the AWS console does not fix it.

**Fix:** Sign in again for the command line with `aws sso login --profile YOUR-PROFILE`.

## The client does not show the connection

**What you see:** The AWS Connectivity Client shows no instance to sign in to.

**Cause:** The client reads its configuration file only from its system folder, and only when root owns the file.

**Fix:** On a Mac, copy the file to `/Library/Application Support/Connectivity Client` and make root its owner, as the [macOS guide](connect-macos.md) shows. Then quit and reopen the client.

## The share's name does not resolve

**What you see:** Finder cannot find the server, or a name lookup returns no address.

**Cause:** The name resolves only to an IPv6 address, and only while the client is connected. A lookup that asks for IPv4 addresses only finds nothing.

**Fix:** Check that the client shows "Connected" and that IPv6 is turned on for the active network in **System Settings > Network**. Disconnect any other VPN.

## Finder stays on "Connecting" after the share drops

**What you see:** After the share disconnects, Finder shows "Connecting" and never finishes.

**Cause:** The macOS process that handles network sign-ins can stop responding after a dropped connection. The reason for the original drop was not found during testing.

**Fix:** Run `killall NetAuthSysAgent` in Terminal. macOS restarts it automatically. Then connect to the share again in Finder.

## The save window in Numbers or Excel shows the server as disconnected

**What you see:** In an app's save or export window, the server entry in the sidebar shows as disconnected, even though Finder has the share open.

**Fix:** In the save window, press Command+Shift+G, type `/Volumes/cur`, and press Return. The window then saves to the share.

## Terminal or another app cannot write to the share

**What you see:** Copying a file to `/Volumes/cur` from Terminal or another app fails with "Operation not permitted".

**Cause:** macOS privacy settings block that app from network volumes.

**Fix:** Copy the file by dragging it in Finder. Or, if your organization allows it, give the app access to network volumes in **System Settings > Privacy & Security**.

## Hidden files appear in the bucket

**What you see:** The bucket holds files named `.DS_Store` or files whose names start with `._`.

**Cause:** macOS writes these hidden files to network shares to store folder settings and file details.

**Fix:** They are harmless. To stop most of them, run `defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true` and sign out of the Mac. Excel users on Windows do not create them.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
