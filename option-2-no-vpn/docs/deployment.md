# Deploying Option 2

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

This page shows how to deploy option 2 in its two environments, give people access, and remove a deployment. Both environments use the same Terraform module, in `option-2-no-vpn/terraform/modules/file-share`, and each has its own folder with its own settings and state:

| Environment | Folder | What it builds | Status |
|---|---|---|---|
| Proof of concept | `option-2-no-vpn/terraform/poc` | A public subnet, one shared guest password, and a test bucket that is deleted with its files | Deployed and tested from a Mac on 3 December 2026, then removed |
| Production | `option-2-no-vpn/terraform/prod` | The [production design](../../docs/production.md): private subnets, each Biller's own Entra account, a customer managed KMS key, logs and alarms | Not deployed or tested |

[Back to the option 2 README](../README.md)

## Before you start, in both environments

- **Tools:** Terraform 1.10 or later and the AWS CLI version 2, on the computer that runs Terraform. Terraform calls the AWS CLI to create the Verified Access endpoint.
- **The right AWS account:** Each environment names the one account it may change, in `aws_account_id`. Terraform stops before any change if the profile signs in to another account. Check the account with `aws sts get-caller-identity --profile YOUR-PROFILE --query Account`. Never deploy to the organization's management account.
- **Sample files only in the proof of concept.** Do not use real Cost and Usage Report data there.

## Proof of concept

### What the proof of concept needs

- **AWS sign-in:** A profile with administrator rights in the proof-of-concept account.
- **IAM Identity Center:** The organization's IAM Identity Center must be turned on in the same Region. Each user who will connect must be able to sign in to it.
- **Your public IP address:** Terraform opens port 80 to this address only, for the gateway's one-time activation.

### Settings

```bash
cd option-2-no-vpn/terraform/poc
```

```bash
cp terraform.tfvars.example terraform.tfvars
```

| Setting | What to enter |
|---|---|
| `aws_profile` | The AWS CLI profile for the proof-of-concept account. |
| `aws_account_id` | The proof-of-concept account's ID. |
| `bucket_name` | A new, globally unique S3 bucket name. Terraform creates the bucket. |
| `activation_cidrs` | Your public IP address followed by `/32`, for the first apply only. |
| `allowed_emails` | The email addresses that may connect, exactly as the sign-in service shows them. |
| `trust_provider` | `iam-identity-center`, or `oidc` for direct Entra sign-in. |
| `fips_enabled` | Leave it `false` for a test. It cannot be changed after the instance exists. |

Keep `terraform.tfvars` private. The repository's ignore rules already stop it from being committed.

### Deploy the proof of concept

```bash
terraform init
```

```bash
terraform apply
```

Most of the apply time is spent waiting for the Verified Access endpoint to become active. Then close the activation port: set `activation_cidrs = []` in `terraform.tfvars` and run `terraform apply` again. After this, the gateway's only inbound rule is port 445 from the Verified Access endpoint.

### Give people access to the proof of concept

1. Export the client configuration file and install it on each laptop, as the [macOS guide](connect-macos.md) or the [Windows guide](connect-windows.md) describes:

   ```bash
   eval "$(terraform output -raw export_client_config_command)"
   ```

2. Give each user the guest password through your password manager. This copies it to the clipboard without showing it:

   ```bash
   terraform output -raw smb_guest_password | pbcopy
   ```

3. Show the share's host name:

   ```bash
   eval "$(terraform output -raw show_connection_command)"
   ```

To add or remove a person, change `allowed_emails` and run `terraform apply`. AWS says that Verified Access keeps checking open connections and ends any that the policy no longer allows. Removing a person has not been tested yet.

### Remove the proof of concept

1. **Each laptop:** Eject the share, then quit and uninstall the AWS Connectivity Client and delete its configuration file.
2. **AWS:** In `option-2-no-vpn/terraform/poc`, run `terraform destroy`. It deletes the Verified Access endpoint first, then the bucket with every file version in it, and everything else.
3. **Check AWS:** This command only reads, and it prints `LEFT` for anything that remains:

   ```bash
   ../../scripts/check-removed.sh YOUR-BUCKET-NAME YOUR-PROFILE
   ```

4. **Entra:** If you used direct Entra sign-in, the Entra administrator deletes the app registration.
5. **Local files:** Delete `terraform.tfvars`, the Terraform state files and the exported `ClientConfig-` file. The state file holds the guest password.

## Production

Production has not been deployed or tested. Plan it with the people who run the production AWS account, Microsoft Entra ID and the Azure network.

### What production needs from other teams

| Team | What they provide |
|---|---|
| AWS account owner | The production account's ID and an S3 bucket for the Terraform state, with versioning turned on. |
| Entra administrator | An app registration for Verified Access with a client secret and the scopes `openid`, `profile`, `email` and `offline_access`. **Assignment required** is turned on, and the Billers group is assigned to it, so only Billers can sign in. |
| Entra administrator | Microsoft Entra Domain Services with password hash sync, the Billers group, and an account in the AAD DC Administrators group that the gateway uses to join the domain. |
| Azure network team | The Azure VPN gateway's public IP address and the Azure network's address range. Later, they enter the two tunnel addresses and keys from Terraform on the Azure VPN gateway. |
| IT | The AWS Connectivity Client and its configuration file on each Biller's laptop, and the laptop passes the [Windows 11 pre-flight check](Verified-Access-Connectivity-Client-Preflight-Check.md). |

Billers who have only ever used Entra in the cloud must change their password once after Entra Domain Services is turned on. Microsoft creates the password data that the domain needs only at that change.

### Production settings

```bash
cd option-2-no-vpn/terraform/prod
```

```bash
cp terraform.tfvars.example terraform.tfvars
```

```bash
cp backend.hcl.example backend.hcl
```

`backend.hcl` names the S3 bucket for the Terraform state. `terraform.tfvars` holds the settings below. Set the two secrets only in the shell, so they are never saved in a file:

```bash
export TF_VAR_entra_client_secret='...'
```

```bash
export TF_VAR_active_directory_password='...'
```

| Setting | What to enter |
|---|---|
| `aws_profile`, `aws_account_id` | The production profile and account ID. |
| `vpc_cidr` | An address range that does not overlap the Azure network. |
| `bucket_name` | The bucket for the workbooks. Terraform creates it. |
| `activation_cidrs` | The private address of the computer that runs Terraform, for the first apply only. See the next section. |
| `allowed_email_domain` | The email domain of the Billers' Entra accounts. |
| `entra_tenant_id`, `entra_client_id` | From the Entra app registration. |
| `active_directory` | The domain name, the two domain controller addresses, the joining account's user name, and the Entra groups that may use the share. |
| `azure_network` | The Azure VPN gateway's public IP address and the Azure network's address range. |
| `alarm_email` | The address that receives the alarms. AWS sends a confirmation email that must be accepted. |

### Activation needs a computer inside the network

The production gateway has no public address. Terraform activates it once over TCP port 80 on its private address, so the first apply must run from a computer that can reach the VPC, for example a computer in the Azure network once the Site-to-Site VPN is up. If no such computer is available, get the activation key from inside the network as AWS describes, and set `activation_key` instead.

### Deploy production

```bash
terraform init -backend-config=backend.hcl
```

```bash
terraform plan -out=tfplan
```

```bash
terraform apply tfplan
```

The gateway can join the domain only after the Azure side of the Site-to-Site VPN is configured. Show the tunnel details for the Azure network team:

```bash
terraform output -json azure_vpn_tunnels
```

Then set `activation_cidrs = []` and apply again.

### Give Billers access in production

1. Export the client configuration file, and give it to IT for the laptops:

   ```bash
   eval "$(terraform output -raw export_client_config_command)"
   ```

2. Add a Biller to the Billers group in Entra. That single change lets them sign in to the connection and use the drive. There is no shared password to hand out.
3. To remove a Biller, remove them from the group or disable their Entra account.

### Remove production

Production keeps its bucket on `terraform destroy`: Terraform stops if the bucket still holds files. Empty or keep the bucket on purpose, then run `terraform destroy` in `option-2-no-vpn/terraform/prod`. The Entra administrator deletes the app registration, and the Azure network team removes the Azure side of the VPN.

AWS keeps the CloudTrail history of API calls and the billing lines for the hours a deployment ran. Neither can be deleted.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
