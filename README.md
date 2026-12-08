<div align="center">

# CUR Excel Files on an S3 Network Drive with Amazon S3 File Gateway

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

**Excel users on Windows 11 and macOS open, edit and save Cost and Usage Report workbooks that are stored in Amazon S3, through an ordinary network drive. The AWS service that turns the S3 bucket into that network drive is Amazon S3 File Gateway, one type of AWS Storage Gateway.**

**This repository offers two equally complete ways to reach that drive. [Option 1](option-1-vpn/README.md) connects laptops through AWS Client VPN. [Option 2](option-2-no-vpn/README.md) connects them without a VPN, through AWS Verified Access. Each option has its own guides, Terraform and test results.**

![Terraform 1.15](https://img.shields.io/badge/Terraform-1.15-7B42BC?logo=terraform&logoColor=white)
![AWS provider 6](https://img.shields.io/badge/AWS%20provider-6.x-FF9900?logo=amazonwebservices&logoColor=white)
![Terraform tests: 17 passed](https://img.shields.io/badge/Terraform%20tests-17%20passed-2EA44F)
![Python tests: 16 passed](https://img.shields.io/badge/Python%20tests-16%20passed-2EA44F)
![Options: with a VPN and without](https://img.shields.io/badge/options-VPN%20%7C%20no%20VPN-0078D4)
![Clients: Windows 11 and macOS](https://img.shields.io/badge/clients-Windows%2011%20%7C%20macOS-0078D4)
![Status: proof of concept](https://img.shields.io/badge/status-proof%20of%20concept-orange)
![License: proprietary](https://img.shields.io/badge/license-proprietary-B31B1B)
![Draft: for internal use only](https://img.shields.io/badge/draft-internal%20use%20only-6E7781)

</div>

## The problem

Cost and Usage Report (CUR) workbooks live in Amazon S3. The analysts who use them work in Excel on Windows 11 laptops and run VBA macros on files that can hold millions of rows. Excel cannot open files straight from S3, because S3 is object storage reached through web requests, not a file system.

## The shared design

**Amazon S3 File Gateway**, one type of **AWS Storage Gateway**, runs on EC2 and presents the S3 bucket as a Windows file share over SMB, the Windows file-sharing protocol. Each file on the share is one object in the bucket. Excel opens and saves files on the share like on any network drive. The gateway keeps recently used files on a fast local cache volume and uploads every save to S3 in the background.

The file-sharing port 445 must never be open to the internet, and many networks block it anyway. The two options solve this in different ways. Everything else, from the gateway to the bucket, is the same in both.

## The two options

### Option 1: with a VPN

Each laptop runs the AWS VPN Client, which connects to an AWS Client VPN endpoint over TCP port 443. The laptop then joins the VPC network and reaches the gateway on port 445 through the encrypted tunnel.

[![Option 1 architecture. Laptops with the AWS VPN Client connect through an AWS Client VPN endpoint to an S3 File Gateway on EC2, which keeps a cache volume and stores files in an S3 bucket.](option-1-vpn/docs/diagrams/architecture-poc.svg)](option-1-vpn/README.md)

**[Start with the option 1 README](option-1-vpn/README.md)**

### Option 2: without a VPN

Each laptop runs the AWS Connectivity Client. The user signs in with their own work account through IAM Identity Center and Microsoft Entra ID. AWS Verified Access checks each connection against an allow list and forwards only port 445 to the gateway, so the laptop never joins the VPC network.

[![Option 2 architecture. Laptops with the AWS Connectivity Client sign in through IAM Identity Center and Microsoft Entra ID. AWS Verified Access forwards only TCP port 445 to an S3 File Gateway on EC2, which stores files in an S3 bucket.](option-2-no-vpn/docs/diagrams/architecture-no-vpn.svg)](option-2-no-vpn/README.md)

**[Start with the option 2 README](option-2-no-vpn/README.md)**

## How the two options compare

| Question | Option 1, with a VPN | Option 2, without a VPN |
|---|---|---|
| What carries the traffic? | AWS Client VPN, which puts the laptop on the VPC network. | AWS Verified Access, which checks every connection against a policy. |
| What do users install? | The free AWS VPN Client. | The free AWS Connectivity Client. |
| Which laptops can run the client? | Windows on x64 and Arm processors, macOS, and Linux. | Windows on x64 processors and macOS. |
| How does a user sign in to the connection? | With a VPN certificate that everyone shares. Option 1 has no production environment for now. | In the proof of concept, through IAM Identity Center. In production, with the Entra ID work account they use for the laptop. |
| What can a connected user reach? | The VPC network, where the security group allows only port 445 on the gateway. | Only port 445 on the gateway. |
| How is one person's access removed? | In the proof of concept, the certificate is replaced for everyone. With Entra sign-in, their account is disabled. | Their email address is removed from the allow list. |
| How does a user sign in to the file share? | With one shared guest password. | With one shared guest password. |
| What else must already exist? | Nothing outside the AWS account. | The organization's IAM Identity Center, connected to Microsoft Entra ID, in the same Region. |
| What is the fixed monthly cost? | About $277. Each connected user adds $0.05 an hour. | About $308. There is no charge for each connected user. |
| What has been tested? | A Mac on 23 November 2026, including file opens, saves, a 114 MB workbook, a recorded live demo and removal. | A Mac on 3 December 2026, including sign-in, opening the share, a 125 MB workbook reaching S3, and removal. |
| Has performance been measured? | Yes. The 114 MB workbook copied from the share in 20.8 seconds over a 65 Mbit/s home connection. | No. Option 2 has not been timed yet. |
| Have Excel and Windows 11 been tested? | Not yet. | Not yet. |

## Pros and cons

| | Option 1, with a VPN | Option 2, without a VPN |
|---|---|---|
| **Pros** | • The client runs on more kinds of laptops, including Windows on Arm.<br>• The fixed monthly cost is lower.<br>• It needs nothing outside the AWS account, so it can be set up in any account.<br>• It has the most test evidence, including measured file timings and a recorded live demo.<br>• Terraform creates every part of it, with no extra scripts. | • Each person signs in with their own work account and multi-factor authentication from the start.<br>• Users reach only the file share, and nothing else in the VPC.<br>• One person's access is removed without affecting anyone else.<br>• There is no charge for each connected user, so the cost stays flat as users are added.<br>• The policy can later check Entra groups instead of single email addresses. |
| **Cons** | • In the proof of concept, everyone shares one VPN certificate, so removing one person means replacing it for everyone.<br>• A connected laptop joins the VPC network, so the security groups alone limit what it can reach.<br>• Each connected user adds to the monthly cost. | • The client does not run on Windows laptops with Arm processors.<br>• It needs the organization's IAM Identity Center in the same Region, or an Entra app registration.<br>• The fixed monthly cost is higher, mostly because of the Verified Access endpoint.<br>• The laptop needs IPv6 turned on, and no other VPN connected at the same time.<br>• A bug in the Terraform AWS provider means a script creates the endpoint through the AWS CLI.<br>• It has less test evidence so far, and no measured timings. |
| **Shared by both** | • One shared guest password protects the file share.<br>• Excel and Windows 11 have not been tested yet.<br>• Each laptop needs a client app that an administrator installs. | Same as option 1. |

**When to choose which.** Choose option 1 when the laptops include Windows on Arm, when IAM Identity Center is not available, or when the lowest fixed cost matters most. Choose option 2 when each person must sign in with their own account from day one and reach nothing but the file share. Either option can grow into the production design below.

## Proof of concept and production

Option 2 now has two environments, built from the same Terraform module. The proof of concept shows that the idea works, and it accepts weaknesses that real cost data must not be exposed to. The production environment fixes them. Option 1 has a proof of concept only.

| Area | Proof of concept | Production |
|---|---|---|
| Terraform folder | `option-1-vpn/terraform` and `option-2-no-vpn/terraform/poc` | `option-2-no-vpn/terraform/prod` |
| Status | Both options were deployed and tested from a Mac, and since removed. Excel on Windows 11 was not tested. | Not deployed or tested. |
| Sign-in to the connection | Option 1 uses one shared VPN certificate. Option 2 uses IAM Identity Center and a list of email addresses. | Each Biller's Entra ID work account, the same one they use for the laptop. An Entra group decides who may sign in. |
| Sign-in to the drive | Everyone uses one shared guest password. | Each Biller's Entra account, through Microsoft Entra Domain Services. |
| Sign-in to the AWS account | Billers never sign in to AWS to use the drive. | Billers never sign in to AWS to use the drive. Any other access to S3 is separate from this solution. |
| Folder permissions | Everyone can read and change every file. | Only the Billers group may use the share, with Windows folder permissions. |
| Exposure to the internet | The gateway has a public IP address. Port 445 is never open to the internet in option 2. | No public IP address and no internet gateway. |
| Path from the gateway to S3 | Encrypted traffic crosses the internet. | Traffic stays inside AWS, through VPC endpoints. |
| Encryption keys | AWS manages the keys. | A customer managed AWS KMS key encrypts the bucket, the share and the disks. |
| Gateway size | An m5.xlarge instance with a 150 GiB cache in option 2. | An m5.2xlarge instance with a 1 TiB cache. |
| Logging and alarms | Both are off. | Connections, network traffic and gateway health are logged, and alarms send email. |
| Monthly AWS cost | About $277 for option 1 and about $308 for option 2, in fixed charges. | About $766 to $806 for 10 Billers, including typical use. Microsoft's charges are extra. |

[![Production design. Billers sign in to their laptops with Entra ID, connect through AWS Verified Access with the same account, and open an S3 File Gateway in a private subnet. The gateway joins Microsoft Entra Domain Services over a Site-to-Site VPN to Azure and reaches S3 through VPC endpoints.](docs/diagrams/architecture-production.svg)](docs/production.md)

The [production design page](docs/production.md) explains how Billers sign in, every change from the proof of concept, and the cost. The [option 2 deployment guide](option-2-no-vpn/docs/deployment.md) deploys either environment.

## Documentation

| Guide | Option 1, with a VPN | Option 2, without a VPN |
|---|---|---|
| Overview and quick start | [README](option-1-vpn/README.md) | [README](option-2-no-vpn/README.md) |
| Architecture | [Architecture](option-1-vpn/docs/architecture.md) | [Architecture](option-2-no-vpn/docs/architecture.md) |
| Deployment and removal | [Deployment guide](option-1-vpn/docs/deployment.md) | [Deployment guide](option-2-no-vpn/docs/deployment.md) |
| Connect from macOS | [macOS guide](option-1-vpn/docs/connect-macos.md), tested | [macOS guide](option-2-no-vpn/docs/connect-macos.md), tested |
| Connect from Windows 11 | [Windows guide](option-1-vpn/docs/connect-windows.md), not tested | [Windows guide](option-2-no-vpn/docs/connect-windows.md), not tested |
| Security | [Security](option-1-vpn/docs/security.md) | [Security](option-2-no-vpn/docs/security.md) |
| Costs | [Costs](option-1-vpn/docs/costs.md) | [Costs](option-2-no-vpn/docs/costs.md) |
| Test results | [Test results](option-1-vpn/docs/test-results.md) | [Test results](option-2-no-vpn/docs/test-results.md) |
| Troubleshooting of the connection | [Troubleshooting](option-1-vpn/docs/troubleshooting.md) | [Troubleshooting](option-2-no-vpn/docs/troubleshooting.md) |
| Extra pages | [Live demo](option-1-vpn/docs/demo.md), [test plan](option-1-vpn/docs/test-plan.md), [Windows 11 pre-flight check](option-1-vpn/docs/AWS-VPN-Client-Preflight-Check.md) | [Windows 11 pre-flight check](option-2-no-vpn/docs/Verified-Access-Connectivity-Client-Preflight-Check.md) |

These pages cover both options:

| Guide | What it covers |
|---|---|
| [How the file gateway works](docs/gateway.md) | How files are opened and saved, the design decisions both options share, and the limits that neither removes. |
| [Troubleshooting](docs/troubleshooting.md) | Problems that can happen with either option, from sign-in to Excel, macOS and S3. |
| [Production design](docs/production.md) | The production environment of option 2: how Billers sign in, what changes from the proof of concept, and the monthly cost. |
| [Alternatives](docs/alternatives.md) | The S3 File Gateway approach compared with FSx for Windows, WorkSpaces, desktop mount tools and Athena, including their costs. |

## Repository layout

```text
.
├── README.md                  This page
├── option-1-vpn/              Option 1: the file share through AWS Client VPN
│   ├── README.md              Overview, quick start and test results
│   ├── docs/                  Guides, results, demo and diagrams
│   ├── terraform/             Everything Terraform creates for option 1
│   └── scripts/               Drive-mapping scripts and the live demo
├── option-2-no-vpn/           Option 2: the file share through AWS Verified Access
│   ├── README.md              Overview, quick start and test results
│   ├── docs/                  Guides, results and diagrams
│   ├── terraform/             Option 2's Terraform: one shared module, and a poc and a prod folder
│   └── scripts/               Endpoint and removal-check scripts
├── docs/                      Pages, diagrams and AWS icons that cover both options
├── tools/                     SMB probe, sample workbook, diagram and demo builders, date stamper
├── tests/                     Tests for the Python tools
├── LICENSE                    Proprietary license from FPT, the solution owner
├── DISCLAIMER.md              Disclaimers that form part of the license
├── NOTICE.md                  Third-party material and its terms
└── .github/workflows/ci.yml   Checks that run on every push and pull request
```

## Working on this repository

Run the Terraform tests of each option. They need no AWS account. Option 2's tests cover both its proof of concept and its production environment:

```bash
cd option-1-vpn/terraform && terraform init -backend=false && terraform test
```

```bash
cd option-2-no-vpn/terraform/modules/file-share && terraform init -backend=false && terraform test
```

Run the Python tool tests:

```bash
python3 -m unittest discover -s tests
```

Rebuild the diagrams after editing a file in any `docs/diagrams/src/` folder. The builder needs Google Chrome, and it fails if any text is clipped or overlaps. Add `--png FOLDER` to also save PNG copies, for slides or a visual check:

```bash
python3 tools/build_diagrams.py
```

Update the stamp at the top of each document you changed. The stamp marks the document as a draft for internal use, and records the date, time and the person who changed it. Use `--by` to give a different name:

```bash
python3 tools/stamp_docs.py README.md option-1-vpn/README.md
```

## Credits

The diagrams use the [AWS Architecture Icons](https://aws.amazon.com/architecture/icons/), released by AWS on 31 July 2026, under AWS's terms for use in architecture diagrams.

## License and disclaimers

This repository is a draft for internal use only. It is proprietary and confidential, and it is not open source. FPT owns this solution. Nobody may use, copy, change or share any part of it without FPT's written permission.

| File | What it says |
|---|---|
| [LICENSE](LICENSE) | The proprietary license. It grants no rights, and it excludes every warranty and all liability. |
| [DISCLAIMER.md](DISCLAIMER.md) | The disclaimers about cloud costs, cost estimates, test results, security, data loss and trademarks. They form part of the license. |
| [NOTICE.md](NOTICE.md) | The third-party material in this repository and the tools it uses, with the terms that cover each. |

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](LICENSE) and the [disclaimers](DISCLAIMER.md)._
