# Option 1: CUR Excel Files on an S3 Network Drive through AWS Client VPN

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

**This option gives Excel users an S3 network drive through AWS Client VPN. Each laptop runs the AWS VPN Client, which carries the file-sharing traffic over TCP port 443, so the drive works even on networks that block the file-sharing port 445.**

[Back to the repository README](../README.md)

![Option 1 architecture. Laptops with the AWS VPN Client connect through an AWS Client VPN endpoint to an S3 File Gateway on EC2, which keeps a cache volume and stores files in an S3 bucket.](docs/diagrams/architecture-poc.svg)

## How it compares with option 2

Option 1 and option 2 use the same Amazon S3 File Gateway and S3 bucket design. They differ only in how a laptop reaches the gateway. The [comparison in the repository README](../README.md#how-the-two-options-compare) sets out every difference, and the [pros and cons](../README.md#pros-and-cons) of each option.

Both options still sign in to the file share itself with one shared guest password. Each user's own sign-in to the share is part of the [production design](../docs/production.md).

## At a glance

| Question | Answer |
|---|---|
| Which AWS services are used? | Amazon S3 File Gateway on EC2 and Amazon S3, plus AWS Client VPN and AWS Certificate Manager. |
| Is the file-sharing port open to the internet? | Only to public addresses that you list in the settings for a test. Otherwise the gateway accepts port 445 only from the Client VPN endpoint. |
| What does a user need? | The free AWS VPN Client, the VPN profile file that Terraform writes, and the guest password. |
| Does it work? | Yes, on a Mac. Finder and the Mac Numbers spreadsheet app opened and saved workbooks on the share, and a recorded live demo succeeded at every step. See [Test results](docs/test-results.md). |
| How fast is it? | The [114 MB workbook](docs/test-results.md#large-workbook-test-the-114-mb-file) copied from the share in 20.8 seconds over a 65 Mbit/s home connection, against 15 seconds straight from S3. Files in the gateway's cache open at disk speed. |
| What is not proven? | Excel on Windows 11 with VBA macros. It is the first block of the [test plan](docs/test-plan.md). |
| What does it cost? | About $277 a month in fixed charges. See [Costs](docs/costs.md). |
| Is it deployed? | No. It ran in the proof-of-concept account in us-east-1 and was removed on 23 November 2026. |

## Live demo

This recording of a real run copies a workbook to the share, follows it into S3, compares checksums, saves an edited version, and shows a file written straight to S3 appearing on the share. Every step succeeded, and the whole run took 32 seconds. The [demo page](docs/demo.md) has the full transcript.

![Animated terminal window that plays the live demo one step at a time.](docs/demo/demo.svg)

## Quick start

1. Sign in to the proof-of-concept AWS account with `aws sso login --profile YOUR-PROFILE`. Never use the organization's management account.
2. In `option-1-vpn/terraform/`, copy `terraform.tfvars.example` to `terraform.tfvars` and fill in the bucket name and your public IP address.
3. Run `terraform init`, then `terraform plan -out=poc.tfplan`, then `terraform apply poc.tfplan`.
4. Install the AWS VPN Client, import the profile file that Terraform wrote, and connect.
5. Map the share with `option-1-vpn/scripts/connect-windows.ps1` on Windows, or `option-1-vpn/scripts/connect-macos.sh` on a Mac.

The [deployment guide](docs/deployment.md) has every step, including how to close the activation port and how to remove everything.

## Documentation

| Guide | What it covers |
|---|---|
| [Architecture](docs/architecture.md) | How opening and saving a file works, the design decisions, and the limits that remain. |
| [Deployment guide](docs/deployment.md) | Deploying, handing out access, and removing everything. |
| [Connect from Windows 11](docs/connect-windows.md) | Installing the VPN app, mapping drive S:, and tips for large workbooks. |
| [Connect from macOS](docs/connect-macos.md) | Opening the share in Finder, and saving from Excel and the Mac Numbers spreadsheet app. Tested. |
| [Windows 11 pre-flight check](docs/AWS-VPN-Client-Preflight-Check.md) | A read-only script that checks a Windows 11 laptop for the known reasons the AWS VPN Client or the drive can fail, and a separate drive test. |
| [Security](docs/security.md) | The protections in place, the weaknesses accepted for the proof of concept, and where each secret lives. |
| [Costs](docs/costs.md) | Monthly costs for option 1, and what each charge depends on. |
| [Live demo](docs/demo.md) | A recorded end-to-end run, with the full transcript and how to run it again. |
| [Test results](docs/test-results.md) | Every test run so far, with measured results. |
| [Test plan](docs/test-plan.md) | The scenarios that have not run yet. They need a new deployment. |
| [Troubleshooting](docs/troubleshooting.md) | Problems with the VPN connection. Problems shared by both options are on the [shared troubleshooting page](../docs/troubleshooting.md). |

## Test results so far

| Area | Result |
|---|---|
| Large workbook, the 114 MB file | The copy from the share took 20.8 seconds, against 15 seconds straight from S3. The Mac Numbers spreadsheet app took about 3 minutes to open it, mostly spent converting it. See the [large workbook results](docs/test-results.md#large-workbook-test-the-114-mb-file). |
| Terraform security tests | 13 of 13 passed. |
| Deployment | 41 resources created. The activation port was closed afterwards. |
| Live demo | Every step succeeded. A 6.5 MB workbook reached S3 within 1 second of the copy finishing, and its checksum matched. |
| Share over the public internet | Blocked by the test network, which drops port 445. |
| Share through the VPN | Works, with SMB 3.1.1 and AES-128-GCM encryption. |
| Save from macOS | Works. S3 kept the previous version. |
| Windows 11 with Excel and VBA | Not tested. The deployment was removed first. |
| Removal | Terraform deleted the 40 resources that remained after closing port 80 removed one, and a check found nothing left in the account. |

## Folder layout

```text
option-1-vpn/
├── README.md                  This page
├── docs/                      Guides, results and diagrams for option 1
│   ├── demo/                  Animated demo and the recording it is built from
│   └── diagrams/              Finished diagrams, with their icons built in
│       └── src/               Diagram sources, which use the shared icons in docs/diagrams/icons
├── terraform/                 Everything Terraform creates for option 1
│   ├── main.tf                Network, bucket, IAM role, gateway and file share
│   ├── vpn.tf                 Certificates, Client VPN endpoint and VPN profile file
│   ├── variables.tf           Settings, with checks on allowed values
│   ├── outputs.tf             Addresses, commands and the guest password
│   └── tests/                 Security tests that run without an AWS account
└── scripts/
    ├── connect-macos.sh       Opens the share on a Mac
    ├── connect-windows.ps1    Maps the share as drive S: on Windows
    └── demo.sh                Runs and records the live demo
```

Option 1 shares no files with option 2. Its Terraform state, names and VPC are its own, so both options can be deployed in one AWS account at the same time. The diagram builder, the demo builder and the other tools in the repository's `tools/` folder serve both options.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../LICENSE) and the [disclaimers](../DISCLAIMER.md)._
