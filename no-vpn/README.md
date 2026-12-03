# Option 2: CUR Excel Files on an S3 Network Drive without a VPN

_DRAFT - For internal use only. Last modified: 2026-12-03 17:19 EST by mbitar._

**This option gives Excel users the same S3 network drive as option 1, but replaces AWS Client VPN with AWS Verified Access. Each user signs in with their own account, and Verified Access then forwards only the file-sharing port to the gateway. Users get no access to the rest of the network.**

[Back to the repository README](../README.md)

![Option 2 architecture. A Mac with the AWS Connectivity Client signs in through IAM Identity Center and Microsoft Entra ID. AWS Verified Access checks the allow list and forwards only TCP port 445 to an S3 File Gateway, which stores files in an S3 bucket.](docs/diagrams/architecture-no-vpn.svg)

## How it differs from option 1

Option 1 and option 2 use the same Amazon S3 File Gateway and S3 bucket design. They differ only in how a laptop reaches the gateway. The [comparison table in the repository README](../README.md#two-options-with-a-vpn-or-without) sets out every difference, including the cost and what has been tested.

Option 2 still has a tunnel. The AWS Connectivity Client builds an encrypted tunnel to AWS, but the tunnel carries only the one allowed connection to the file share, not traffic to the whole network.

Both options still sign in to the file share itself with one shared guest password. Each user's own sign-in to the share is part of the [production design](../docs/production.md).

## At a glance

| Question | Answer |
|---|---|
| Which AWS services are used? | Amazon S3 File Gateway on EC2 and Amazon S3, as in option 1, plus AWS Verified Access and IAM Identity Center. |
| Is the file-sharing port open to the internet? | No. The gateway accepts port 445 only from Verified Access. |
| What does a user need? | The AWS Connectivity Client, its configuration file, an allowed email address, and the guest password. |
| Does it work? | Yes, on a Mac. The share opened in Finder, a 125 MB workbook copied to S3, and the Mac Numbers spreadsheet app exported a workbook to the share. See [Test results](docs/test-results.md). |
| What is not proven? | Excel itself, Windows 11, removing a user's access, and FIPS mode. |
| What does it cost? | About $308 a month in fixed charges. See [Costs](docs/costs.md). |

## Quick start

1. Sign in to the proof-of-concept AWS account with `aws sso login --profile YOUR-PROFILE`. Never use the organization's management account.
2. In `no-vpn/terraform/`, copy `terraform.tfvars.example` to `terraform.tfvars`. Fill in the profile, the account ID, the bucket name, your public IP address and the email addresses that may connect.
3. Run `terraform init`, then `terraform apply`.
4. Set `activation_cidrs = []` and run `terraform apply` again, to close the activation port.
5. Export the client configuration file and install it on the Mac, as the [macOS guide](docs/connect-macos.md) describes.
6. Sign in with the AWS Connectivity Client and open the share in Finder.

The [deployment guide](docs/deployment.md) has every step, including how to remove everything.

## Documentation

| Guide | What it covers |
|---|---|
| [Architecture](docs/architecture.md) | How sign-in, the connection and the file share work, and why each part was chosen. |
| [Deployment guide](docs/deployment.md) | Deploying, giving people access, and removing everything. |
| [Connect from macOS](docs/connect-macos.md) | Installing the AWS Connectivity Client, signing in, opening the share and saving to it. Tested. |
| [Connect from Windows 11](docs/connect-windows.md) | The same steps for Windows. Not tested. |
| [Security](docs/security.md) | The protections in place, the weaknesses accepted for now, and where each secret lives. |
| [Costs](docs/costs.md) | Monthly costs, compared with option 1. |
| [Test results](docs/test-results.md) | What was tested on 3 December 2026, and what was not. |
| [Troubleshooting](docs/troubleshooting.md) | Problems found during testing, with their causes and fixes. |

## Folder layout

```text
no-vpn/
├── README.md                  This page
├── docs/                      Guides, results and diagrams for option 2
│   └── diagrams/              Finished diagrams in SVG and PNG
│       └── src/               Diagram sources and the AWS icons they use
├── terraform/                 Everything Terraform creates for option 2
│   ├── main.tf                Network, bucket, IAM role, gateway and file share
│   ├── verified-access.tf     Verified Access instance, sign-in, policy and endpoint
│   ├── variables.tf           Settings, with checks on allowed values
│   ├── outputs.tf             Commands and the guest password
│   └── tests/                 Plan-only tests that run without an AWS account
├── scripts/
│   ├── endpoint.sh            Creates, deletes and shows the Verified Access endpoint
│   └── check-removed.sh       Confirms that nothing is left in AWS after removal
└── tools/
    └── build_diagrams.py      Builds the diagrams and checks their layout
```

Option 2 shares no files with option 1. Its Terraform state, names and VPC are its own, so both options can be deployed in one AWS account at the same time.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../LICENSE) and the [disclaimers](../DISCLAIMER.md)._
