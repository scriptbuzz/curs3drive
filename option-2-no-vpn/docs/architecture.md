# Architecture of Option 2

_DRAFT - For internal use only. Last modified: 2026-12-08 10:11 EST by mbitar._

This page explains how option 2 lets a laptop open the S3 file share without a VPN, and why each part was chosen.

[Back to the option 2 README](../README.md)

## The idea in one paragraph

Amazon S3 File Gateway shares the S3 bucket over SMB, the Windows file-sharing protocol, on TCP port 445. That port must never be open to the internet. Option 2 reaches it through AWS Verified Access. The user signs in with their own account, Verified Access checks an allow list on every connection, and it forwards only port 445 to the gateway's private address. The laptop never joins the VPC network.

![Option 2 architecture. A Mac with the AWS Connectivity Client signs in through IAM Identity Center and Microsoft Entra ID. AWS Verified Access checks the allow list and forwards only TCP port 445 to an S3 File Gateway, which stores files in an S3 bucket.](diagrams/architecture-no-vpn.svg)

## How a connection is made

1. **Configuration.** An administrator installs the client configuration file on the laptop. The file names the Verified Access instance and the sign-in service. It holds no password and no private key.
2. **Sign-in.** The AWS Connectivity Client opens a browser page for IAM Identity Center, which sends the user to Microsoft Entra ID. The user signs in with multi-factor authentication if Entra requires it. The client keeps the resulting sign-in token.
3. **Tunnel.** The client builds an encrypted tunnel from the laptop to Verified Access in AWS. It adds network routes for Verified Access's IPv6 addresses only, so the laptop's other traffic is unchanged.
4. **Name lookup.** The share's name, for example `cur.vai-0123456789abcdef0.prod.verified-access.us-east-1.amazonaws.com`, resolves to an IPv6 address that is reached only through the tunnel. This is why AWS requires IPv6 on the laptop.
5. **Policy check.** Verified Access checks the user's email address against the allow list in the group policy. AWS says that it keeps checking for as long as the connection stays open, so removing an address should end that person's access. That has not been tested yet.
6. **Forwarding.** Verified Access forwards the connection to port 445 on the gateway's private IPv4 address. The gateway's security group accepts port 445 only from the Verified Access endpoint.

From there, opening and saving files works the same in both options, as described in [How the file gateway works](../../docs/gateway.md).

## Design decisions

| Decision | Reason |
|---|---|
| AWS Verified Access instead of AWS Client VPN | It gives each user only the one connection they need, checks every connection against a policy, and removes one person's access without affecting anyone else. |
| A network interface endpoint on port 445 only | The gateway needs nothing else from users. Opening only one port on one address keeps the rest of the VPC unreachable. |
| IAM Identity Center as the sign-in service | It is already connected to Microsoft Entra ID, so no new Entra app is needed. The test on 3 December 2026 showed that Verified Access accepts it for TCP connections. |
| Direct Entra sign-in as a fallback | If IAM Identity Center cannot be used, the `oidc` setting signs users in to Entra directly. It needs an Entra app registration and has not been tested. |
| An allow list of email addresses | It is the simplest policy to read and test. A production policy should use Entra groups instead. |
| The endpoint is created with the AWS CLI | Terraform's AWS provider 6.73.0 sends an empty port next to the port range, and AWS rejects that for TCP endpoints. A Terraform resource runs a script that creates the endpoint at apply time and deletes it at destroy time. |
| The same gateway design as option 1 | Only the network path differs from option 1. The cache disk is 150 GiB, the smallest that AWS allows, to keep the cost down. It can be made larger. |
| The gateway keeps a public IP address | The gateway needs it to reach AWS and to be activated once on port 80. Port 445 is never open on it. The production design removes it with VPC endpoints. |

## What the AWS Connectivity Client is

The AWS Connectivity Client is AWS's app for Verified Access connections that are not web traffic. It signs the user in, keeps the sign-in token, builds the encrypted tunnel, and sends through it only the traffic for the allowed endpoints. Its configuration file contains OpenVPN settings, so it uses the same tunnel technology as the AWS VPN Client. The difference is what the tunnel reaches: one port on one address, checked against a policy, instead of a whole network.

## Limits of option 2

The limits that both options share are listed in [How the file gateway works](../../docs/gateway.md#limits-that-neither-option-removes). These limits apply to option 2:

- **One shared guest password for the share.** Verified Access identifies each user, but the file share still has one guest sign-in. The [production design](../../docs/production.md) replaces it with each person's own account.
- **No Windows on Arm.** AWS offers the AWS Connectivity Client for macOS and for Windows on x64 processors only.
- **No other VPN at the same time.** AWS says to disconnect other VPN clients while the AWS Connectivity Client runs.
- **IPv6 is required.** The tunnel uses IPv6 addresses, so IPv6 must stay turned on.

## Parts of the repository that build this

| File | What it creates |
|---|---|
| [`terraform/modules/file-share/main.tf`](../terraform/modules/file-share/main.tf) | The VPC, the bucket, the gateway's IAM role, the gateway, its cache disk and the file share |
| [`terraform/modules/file-share/verified-access.tf`](../terraform/modules/file-share/verified-access.tf) | The Verified Access instance, the sign-in service, the policy, the security groups and the endpoint |
| [`terraform/modules/file-share/production.tf`](../terraform/modules/file-share/production.tf) | Production only: the KMS key, the VPC endpoints, the Site-to-Site VPN to Azure, the name lookups for the domain, the logs and the alarms |
| [`terraform/poc`](../terraform/poc) and [`terraform/prod`](../terraform/prod) | The settings of each environment, which use the module above |
| [`scripts/endpoint.sh`](../scripts/endpoint.sh) | Creates, deletes and shows the endpoint with the AWS CLI |

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
