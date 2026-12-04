# Security of Option 2

_DRAFT - For internal use only. Last modified: 2026-12-04 11:53 EST by mbitar._

This page lists the protections in option 2, the weaknesses accepted for now, and where each secret lives. The gateway and bucket protections are the same as in option 1 and are described in the [option 1 security page](../../option-1-vpn/docs/security.md).

[Back to the option 2 README](../README.md)

## Protections in place

| Protection | How it works |
|---|---|
| Port 445 is never open to the internet | The gateway's only inbound rule allows port 445 from the Verified Access endpoint's security group. The AWS API confirmed this during the test on 3 December 2026. |
| Each user signs in with their own account | The AWS Connectivity Client signs users in through IAM Identity Center and Microsoft Entra ID, so Entra's multi-factor authentication and sign-in rules apply. |
| Every connection is checked against a policy | Verified Access allows a connection only when the signed-in user's email address is on the allow list. AWS says that it keeps checking while the connection is open, which has not been tested yet. |
| Users reach one port on one address | The endpoint forwards only TCP port 445 to the gateway. Users cannot reach anything else in the VPC. |
| Two layers of encryption | The client's tunnel to AWS is encrypted, and the file share itself requires SMB encryption. |
| The activation port is closed after setup | Port 80 is open only to one IP address during the first apply, and the second apply removes that rule. |
| Terraform changes only the intended account | The `aws_account_id` setting makes Terraform stop before any change if the profile signs in to a different account. |
| The bucket is private and encrypted | All public access is blocked, files are encrypted at rest, and versioning keeps old copies. |

## Weaknesses accepted for the test

| Weakness | Why it is accepted now | What production does instead |
|---|---|---|
| One shared guest password for the share | The test needs to prove the network path, not per-user file permissions. | Each person signs in to the share with their own account through Active Directory, as the [production design](../../docs/production.md) describes. |
| An allow list of email addresses | It is simple to read and to test. | The policy checks Entra group membership, so access follows the person's role. |
| The gateway has a public IP address | It needs it to reach AWS and for the one-time activation. No user traffic uses it. | VPC endpoints let the gateway reach AWS privately, without a public address. |
| FIPS mode is off | The test does not handle regulated data. | Turn on `fips_enabled` where FIPS-validated encryption is required. |
| The bucket can be deleted with its files | A test must be removable without leaving anything behind. | A production bucket keeps its files and uses Object Lock or a lifecycle rule. |
| No logs from Verified Access | The test is short. | Verified Access sends its access logs to CloudWatch Logs or S3, so every connection is recorded. |

## Where each secret lives

| Secret | Where it is kept | Who needs it |
|---|---|---|
| Guest password for the share | The Terraform state file, and the output marked sensitive | Each user, through a password manager |
| Client configuration file | The administrator's computer, then the client's system folder on each laptop | Each laptop. It holds no password or private key, but it names the instance, so keep it inside the organization. |
| The users' sign-in passwords | Microsoft Entra ID only | Each user. Option 2 never sees them. |
| Entra client secret, only for direct Entra sign-in | An environment variable during `terraform apply`, and the Terraform state | Terraform only |

The Terraform state file holds the guest password, so keep it on an encrypted disk or in an encrypted remote state store, and never commit it.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
