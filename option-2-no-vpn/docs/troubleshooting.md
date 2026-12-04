# Troubleshooting Option 2

_DRAFT - For internal use only. Last modified: 2026-12-04 12:08 EST by mbitar._

This page covers the problems with option 2's connection through AWS Verified Access. Problems that can happen with either option, such as sign-in, Excel, macOS and S3 problems, are on the [shared troubleshooting page](../../docs/troubleshooting.md).

[Back to the option 2 README](../README.md)

## Terraform cannot create the endpoint

**What you see.** `terraform apply` fails with the message that the port in the network interface options is not valid.

**Cause.** The Terraform AWS provider, version 6.73.0, sends an empty port next to the port range for TCP endpoints, and AWS rejects that. Setting the port to 445 fails too, because AWS does not accept a port for TCP endpoints.

**Fix.** This folder already works around it. A Terraform resource runs [`scripts/endpoint.sh`](../scripts/endpoint.sh), which creates the endpoint with the AWS CLI and deletes it on `terraform destroy`. The AWS CLI must be installed and signed in on the computer that runs Terraform.

## The client does not show the connection

**What you see.** The AWS Connectivity Client shows no instance to sign in to.

**Cause.** The client reads its configuration file only from its system folder, and only when root owns the file.

**Fix.** On a Mac, copy the file to `/Library/Application Support/Connectivity Client` and make root its owner, as the [macOS guide](connect-macos.md) shows. Then quit and reopen the client.

## The share's name does not resolve

**What you see.** Finder cannot find the server, or a name lookup returns no address.

**Cause.** The name resolves only to an IPv6 address, and only while the client is connected. A lookup that asks for IPv4 addresses only finds nothing.

**Fix.** Check that the client shows "Connected" and that IPv6 is turned on for the active network in **System Settings > Network**. Disconnect any other VPN.

## The share dropped once during testing

**What you see.** The share disconnected once during the test on 3 December 2026, and Finder then stayed on "Connecting".

**Cause.** The cause of the drop was not found. Finder's hang afterwards is a macOS problem, which the [shared troubleshooting page](../../docs/troubleshooting.md#finder-stays-on-connecting-after-the-share-drops) explains how to fix.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
