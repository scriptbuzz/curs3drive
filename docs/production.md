# Production Design

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

This page describes the production environment of the file share for the Billers. Production is built from option 2, which connects through AWS Verified Access without a VPN. Its Terraform is in [`option-2-no-vpn/terraform/prod`](../option-2-no-vpn/terraform/prod), and the [option 2 deployment guide](../option-2-no-vpn/docs/deployment.md#production) shows how to deploy it. It has not been deployed or tested. Option 1, with a VPN, has no production environment for now. The README has a [shorter comparison](../README.md#proof-of-concept-and-production) of the two environments.

[Back to the repository README](../README.md)

![Production design. Billers sign in to their laptops with Entra ID, connect through AWS Verified Access with the same account, and open an S3 File Gateway in a private subnet. The gateway joins Microsoft Entra Domain Services over a Site-to-Site VPN to Azure and reaches S3 through VPC endpoints.](diagrams/architecture-production.svg)

## How a Biller signs in

This solution covers one thing: Billers opening the S3 data as a shared drive. A Biller uses only their Microsoft Entra ID work account for it.

| What the Biller opens | Account | How the sign-in works |
|---|---|---|
| The Windows laptop | Their Microsoft Entra ID work account | Windows sign-in, managed by IT. |
| The connection to the share | The same Entra ID work account | The AWS Connectivity Client opens the browser at Entra's sign-in page. Verified Access trusts Entra ID directly through an app registration. Only members of the Entra group assigned to that app can sign in, and the Verified Access policy also checks the email domain. |
| The drive itself | The same Entra ID work account | The gateway is a member of a Microsoft Entra Domain Services domain. The Biller types the domain name, a backslash, their user name, and their Entra password when Windows asks. |

Billers never sign in to the AWS account to use the drive. The connection sign-in gives them no AWS permissions and no AWS credentials. A Biller who needs S3 in any other way, for example in the AWS console, keeps using their usual IAM user sign-in with a password and MFA. That sign-in is separate and is not part of this solution.

## What changes from the proof of concept

| Area | Proof of concept | Production |
|---|---|---|
| Status | Deployed and tested from a Mac on 3 December 2026, then removed. Excel on Windows 11 was not tested. See the [test results](../option-2-no-vpn/docs/test-results.md). | Not deployed or tested |
| Terraform folder | `option-2-no-vpn/terraform/poc` | `option-2-no-vpn/terraform/prod` |
| AWS account | The proof-of-concept account | The production account. Terraform refuses to change any other account. |
| Sign-in to the connection | IAM Identity Center, with a list of email addresses in Terraform | Entra ID directly. The Entra group assigned to the app registration decides who may sign in. |
| Sign-in to the drive | One shared guest password | Each Biller's own Entra account, through Microsoft Entra Domain Services |
| Folder permissions | Everyone can read and change everything | Windows folder permissions. Only the Billers group may use the share, and an administrators group may change permissions. |
| Public exposure | Public subnet and an Elastic IP address. Port 445 is closed to the internet. | Private subnets, no public address and no internet gateway |
| Gateway traffic to AWS | Through the internet | Through VPC endpoints for S3 and Storage Gateway |
| Outbound traffic from the gateway | All traffic is allowed | Only the Storage Gateway and S3 endpoints, and the domain controllers in Azure |
| Instance metadata service | Version 1 requests are accepted | Version 2 can be required with one setting, after a test shows that the gateway still works with it |
| Encryption keys | AWS-managed keys | A customer managed AWS KMS key, rotated every year, for the bucket, the file share and the disks |
| Gateway size | m5.xlarge with a 150 GiB cache | m5.2xlarge with a 1 TiB cache, sized to a month of working files |
| Logging | Off | Verified Access connection logs, VPC flow logs and gateway health logs in CloudWatch, kept for a year |
| Alarms | None | Email alarms for gateway health, availability, upload backlog and cache hit rate |
| Terraform state | Local file | Encrypted S3 bucket with versioning and a lock file |
| Removal | The bucket is deleted with its files | The bucket is kept unless someone empties it on purpose |

## Microsoft Entra ID and Azure

S3 File Gateway can join only an Active Directory domain, so it cannot use Entra ID directly. Microsoft Entra Domain Services provides a managed Active Directory domain that stays in sync with Entra ID. It runs in an Azure network, so production connects that network to the AWS VPC with an AWS Site-to-Site VPN. Route 53 Resolver sends the gateway's name lookups for the domain to the domain controllers.

If a Biller's laptop can't reach the domain controllers, Windows sends the Biller's user name and password to the gateway, and the gateway checks them with the domain controllers over the Site-to-Site VPN. This uses NTLM, an older Windows sign-in method, so a laptop policy that blocks NTLM sign-in to other computers stops the drive. If the laptop can reach a domain controller, for example through an office network connected to Azure, Windows may use Kerberos instead. The [option 2 pre-flight check](../option-2-no-vpn/docs/Verified-Access-Connectivity-Client-Preflight-Check.md) shows both: whether NTLM is blocked, and whether the laptop can reach a domain controller.

## Steps to build it

1. The Entra administrator prepares the app registration, Entra Domain Services, the Billers group and the joining account. The Azure network team names the VPN gateway and the network range.
2. The AWS account owner creates the bucket for the Terraform state.
3. Deploy `option-2-no-vpn/terraform/prod` as the [deployment guide](../option-2-no-vpn/docs/deployment.md#production) describes, and have the Azure network team configure their side of the Site-to-Site VPN.
4. IT installs the AWS Connectivity Client and its configuration file on the Billers' laptops.
5. Run the [option 2 pre-flight check and drive test](../option-2-no-vpn/docs/Verified-Access-Connectivity-Client-Preflight-Check.md) on one laptop, then a full test with Excel, before Billers move over.

## Longer-term improvement for very large CUR files

For workbooks with millions of rows, consider moving the heavy lifting out of Excel. Amazon Athena can query the CUR data in S3 directly, and Excel's Power Query can pull in only the summarized result. The file share then holds smaller summary workbooks, which removes the row limit and the cost of uploading huge files on every save. See [Alternatives](alternatives.md#recommendation).

## Monthly cost

This estimate is for 10 Billers in us-east-1, with the production settings in the Terraform.

| Item | Basis | Monthly cost |
|---|---|---|
| EC2 instance for the gateway, m5.2xlarge | $0.384 per hour | $280.32 |
| Cache disk, 1 TiB gp3 | $0.08 per GiB | $81.92 |
| System disk, 80 GiB gp3 | | $6.40 |
| Verified Access endpoint | One endpoint | about $146 |
| Route 53 Resolver outbound endpoint | Two network interfaces at $0.125 per hour each | $182.50 |
| Site-to-Site VPN to Azure | $0.05 per hour | $36.50 |
| Interface VPC endpoint for Storage Gateway | Two Availability Zones at $0.01 per hour each, plus $0.01 per GB | about $15 |
| Gateway VPC endpoint for S3 | Free | $0 |
| Customer managed KMS key | $1 per key per month, plus requests | about $2 |
| CloudWatch logs and alarms | A few GB of logs and four alarms | about $5 |
| Storage Gateway writes, S3 storage and requests, Verified Access data | Depends on use | about $10 to $50 |
| **Approximate AWS total** | | **about $766 to $806** |

Microsoft charges separately for Microsoft Entra Domain Services and for the Azure VPN gateway. The Route 53 Resolver endpoint is the largest new item. It can be left out if the gateway joins the domain reliably with only the domain controller addresses, which has not been tested.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../LICENSE) and the [disclaimers](../DISCLAIMER.md)._
