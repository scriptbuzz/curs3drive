# Option 2: CUR Excel Files on an S3 Network Drive without a VPN

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

**This option gives Excel users an S3 network drive without a VPN. Laptops connect through AWS Verified Access. Each user signs in with their own account, and Verified Access then forwards only the file-sharing port to the gateway, so users get no access to the rest of the network.**

[Back to the repository README](../README.md)

![Option 2 architecture. A Mac with the AWS Connectivity Client signs in through IAM Identity Center and Microsoft Entra ID. AWS Verified Access checks the allow list and forwards only TCP port 445 to an S3 File Gateway, which stores files in an S3 bucket.](docs/diagrams/architecture-no-vpn.svg)

## How it compares with option 1

Option 1 and option 2 use the same Amazon S3 File Gateway and S3 bucket design. They differ only in how a laptop reaches the gateway. The [comparison in the repository README](../README.md#how-the-two-options-compare) sets out every difference, and the [pros and cons](../README.md#pros-and-cons) of each option.

Option 2 still has a tunnel. The AWS Connectivity Client builds an encrypted tunnel to AWS, but the tunnel carries only the one allowed connection to the file share, not traffic to the whole network.

## Two environments

Option 2 has a proof of concept and a production environment. Both use the same Terraform module, and each has its own folder, settings, AWS account and state.

| Environment | Folder | In short |
|---|---|---|
| Proof of concept | `terraform/poc` | A public subnet, IAM Identity Center sign-in, and one shared guest password for the drive. Tested on a Mac, then removed. |
| Production | `terraform/prod` | Private subnets, and each Biller's own Entra ID account for both the connection and the drive. A KMS key, logs and alarms. Not deployed or tested. See the [production design](../docs/production.md). |

## At a glance

| Question | Answer |
|---|---|
| Which AWS services are used? | Amazon S3 File Gateway on EC2 and Amazon S3, plus AWS Verified Access and IAM Identity Center. |
| Is the file-sharing port open to the internet? | No. The gateway accepts port 445 only from Verified Access. |
| What does a user need? | The AWS Connectivity Client, its configuration file, an allowed email address, and the guest password. |
| Does it work? | Yes, on a Mac. The share opened in Finder, a 125 MB workbook copied to S3, and the Mac Numbers spreadsheet app exported a workbook to the share. See [Test results](docs/test-results.md). |
| What is not proven? | Excel itself, Windows 11, removing a user's access, FIPS mode, and performance, which has not been measured. |
| What does it cost? | About $308 a month in fixed charges. See [Costs](docs/costs.md). |

## Quick start

These steps deploy the proof of concept. The [deployment guide](docs/deployment.md#production) covers production.

1. Sign in to the proof-of-concept AWS account with `aws sso login --profile YOUR-PROFILE`. Never use the organization's management account.
2. In `option-2-no-vpn/terraform/poc/`, copy `terraform.tfvars.example` to `terraform.tfvars`. Fill in the profile, the account ID, the bucket name, your public IP address and the email addresses that may connect.
3. Run `terraform init`, then `terraform apply`.
4. Set `activation_cidrs = []` and run `terraform apply` again, to close the activation port.
5. Export the client configuration file and install it on the Mac, as the [macOS guide](docs/connect-macos.md) describes.
6. Sign in with the AWS Connectivity Client and open the share in Finder.

The [deployment guide](docs/deployment.md) has every step for both environments, including how to remove a deployment.

## Documentation

| Guide | What it covers |
|---|---|
| [Architecture](docs/architecture.md) | How sign-in and the connection work, and why each part was chosen. |
| [Deployment guide](docs/deployment.md) | Deploying, giving people access, and removing everything. |
| [Connect from macOS](docs/connect-macos.md) | Installing the AWS Connectivity Client, signing in, opening the share and saving to it. Tested. |
| [Connect from Windows 11](docs/connect-windows.md) | The same steps for Windows. Not tested. |
| [Windows 11 pre-flight check](docs/Verified-Access-Connectivity-Client-Preflight-Check.md) | A read-only script that checks a Windows 11 laptop for the known reasons the AWS Connectivity Client or the drive can fail, and a separate drive test. |
| [Security](docs/security.md) | The protections in place, the weaknesses accepted for now, and where each secret lives. |
| [Costs](docs/costs.md) | Monthly costs, compared with option 1. |
| [Test results](docs/test-results.md) | What was tested on 3 December 2026, and what was not. |
| [Troubleshooting](docs/troubleshooting.md) | Problems with the Verified Access connection. Problems shared by both options are on the [shared troubleshooting page](../docs/troubleshooting.md). |

## Folder layout

```text
option-2-no-vpn/
├── README.md                  This page
├── docs/                      Guides, results and diagrams for option 2
│   └── diagrams/              Finished diagrams, with their icons built in
│       └── src/               Diagram sources, which use the shared icons in docs/diagrams/icons
├── terraform/
│   ├── modules/file-share/    The shared module: network, bucket, gateway, Verified Access,
│   │                          the production-only parts, and plan-only tests for both environments
│   ├── poc/                   Proof of concept: settings, outputs and a local state file
│   └── prod/                  Production: settings, outputs and state in an encrypted S3 bucket
└── scripts/
    ├── endpoint.sh            Creates, deletes and shows the Verified Access endpoint
    └── check-removed.sh       Confirms that nothing is left in AWS after removal
```

Option 2 shares no files with option 1. Its Terraform state, names and VPC are its own, so both options can be deployed in one AWS account at the same time. The diagram builder and the other tools in the repository's `tools/` folder serve both options.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../LICENSE) and the [disclaimers](../DISCLAIMER.md)._
