# Architecture of Option 1

_DRAFT - For internal use only. Last modified: 2026-12-04 12:08 EST by mbitar._

This page explains how option 1 connects laptops to the file share through AWS Client VPN, and why it is built this way. How the gateway itself opens and saves files is the same in both options, and is explained in [How the file gateway works](../../docs/gateway.md).

[Back to the option 1 README](../README.md)

![Option 1 architecture. Laptops with the AWS VPN Client connect through an AWS Client VPN endpoint to an S3 File Gateway on EC2, which keeps a cache volume and stores files in an S3 bucket.](diagrams/architecture-poc.svg)

## The idea in one paragraph

Amazon S3 File Gateway runs as an EC2 instance and presents an S3 bucket as a Windows file share on TCP port 445. Users reach the gateway through AWS Client VPN, which carries the file-sharing traffic over TCP port 443, because many home and office networks block port 445. Once connected, the laptop is on the VPC network and opens the share by the gateway's private address.

## How a connection is made

1. The user connects the AWS VPN Client app, which signs in to the Client VPN endpoint with a certificate. The laptop gets an address from the range 10.50.0.0/22, and traffic for the VPC now goes through the tunnel. All other traffic uses the normal internet connection.
2. The user opens `\\10.40.0.217\cur` in File Explorer or `smb://10.40.0.217/cur` in Finder and signs in as `smbguest` with the guest password.
3. The gateway's security group accepts port 445 from the Client VPN endpoint. From there, opening and saving files works as described in [How the file gateway works](../../docs/gateway.md).

## Design decisions

| Decision | Reason |
|---|---|
| AWS Client VPN on TCP port 443 | The test network dropped every connection on port 445 but passed port 443. TCP is slower than UDP for a VPN, but it passes through the most networks. |
| Split tunnel | Only traffic for the VPC uses the VPN, so web browsing and video calls are not slowed down. |
| One shared client certificate | It is the quickest way to get a working proof of concept. Production signs users in through Microsoft Entra ID, as described in [Production design](../../docs/production.md). |
| A 300 GiB cache volume at 6,000 IOPS and 500 MiB/s | It holds the test workbooks with room to spare, with more speed than the volume type includes by default. |
| A 30-day cleanup rule for old versions | Old versions of workbooks are deleted after 30 days, so storage costs stay flat. |

## Limits of option 1

- **One certificate for everyone.** Removing one person's access means replacing the certificate for everyone, because no revocation list is set up.
- **The laptop joins the VPC network.** The security groups, not the connection, limit what a connected laptop can reach.
- The limits that both options share are listed in [How the file gateway works](../../docs/gateway.md#limits-that-neither-option-removes).

## Repository parts that build this

| File | What it holds |
|---|---|
| [`terraform/main.tf`](../terraform/main.tf) | The VPC, bucket, IAM role, EC2 instance, cache disk, gateway and file share. |
| [`terraform/vpn.tf`](../terraform/vpn.tf) | The certificates, Client VPN endpoint and VPN profile file. |
| [`terraform/variables.tf`](../terraform/variables.tf) | Every setting, with a description and checks on the allowed values. |
| [`terraform/tests/security.tftest.hcl`](../terraform/tests/security.tftest.hcl) | Tests that check the security settings without creating anything. |

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
