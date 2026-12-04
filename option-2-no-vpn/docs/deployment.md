# Deploying Option 2

_DRAFT - For internal use only. Last modified: 2026-12-04 11:53 EST by mbitar._

This page shows how to deploy option 2, give people access, and remove everything afterwards.

[Back to the option 2 README](../README.md)

## Before you start

- **Tools:** Terraform 1.9 or later and the AWS CLI version 2, on the computer that runs Terraform. Terraform calls the AWS CLI to create the Verified Access endpoint.
- **The right AWS account:** Deploy only to a proof-of-concept account, never to the organization's management account. Check which account your profile signs in to with `aws sts get-caller-identity --profile YOUR-PROFILE --query Account`.
- **AWS sign-in:** A profile with administrator rights in that account, signed in with `aws sso login --profile YOUR-PROFILE`.
- **IAM Identity Center:** The organization's IAM Identity Center must be turned on in the same Region and connected to Microsoft Entra ID. AWS requires the organization's instance, not an instance that belongs to one account. Each user who will connect must be able to sign in to it.
- **Your public IP address:** Terraform opens port 80 to this address only, for the gateway's one-time activation.
- **Sample files only.** Do not use real Cost and Usage Report data in a test deployment.

## Settings

Copy the example settings file and edit it:

```bash
cd option-2-no-vpn/terraform
```

```bash
cp terraform.tfvars.example terraform.tfvars
```

| Setting | What to enter |
|---|---|
| `aws_profile` | The AWS CLI profile for the proof-of-concept account. |
| `aws_account_id` | The proof-of-concept account's ID. Terraform refuses to change any other account, so a profile that points at the wrong account fails before anything is created. |
| `bucket_name` | A new, globally unique S3 bucket name. Terraform creates the bucket. |
| `activation_cidrs` | Your public IP address followed by `/32`, for the first apply only. |
| `allowed_emails` | The email addresses that may connect, exactly as IAM Identity Center shows them. |
| `trust_provider` | Leave it as `iam-identity-center`. Use `oidc` only for direct Entra sign-in, described below. |
| `fips_enabled` | Leave it `false` for a test. Set it to `true` where FIPS-validated encryption is required. It cannot be changed after the instance exists. |

Keep `terraform.tfvars` private. The repository's ignore rules already stop it from being committed.

## Deploy

```bash
terraform init
```

```bash
terraform apply
```

Most of the apply time is spent waiting for the Verified Access endpoint to become active.

Then close the activation port. Set `activation_cidrs = []` in `terraform.tfvars` and run:

```bash
terraform apply
```

After this, the gateway has no inbound rule open to the internet. Its only inbound rule is port 445 from the Verified Access endpoint.

## Give people access

1. Export the client configuration file:

   ```bash
   eval "$(terraform output -raw export_client_config_command)"
   ```

   This saves a file whose name starts with `ClientConfig-`. It names the Verified Access instance and the sign-in service, and holds no password. Install it on each laptop as the [macOS guide](connect-macos.md) or the [Windows guide](connect-windows.md) describes.

2. Give each user the guest password for the share through your password manager. Copy it to the clipboard without showing it on screen:

   ```bash
   terraform output -raw smb_guest_password | pbcopy
   ```

3. Show the share's address:

   ```bash
   eval "$(terraform output -raw show_connection_command)"
   ```

To add or remove a person, change `allowed_emails` and run `terraform apply`. AWS says that Verified Access keeps checking open connections and ends any that the policy no longer allows. Removing a person has not been tested yet.

## Direct Entra sign-in, if needed

Use this only if IAM Identity Center cannot be used. It has not been tested.

1. An Entra administrator registers an app, creates a client secret, and allows the scopes `openid`, `profile`, `email` and `offline_access`.
2. In `terraform.tfvars`, set `trust_provider = "oidc"`, `entra_tenant_id` and `entra_client_id`.
3. Set the secret only in your shell, so it is never saved in a file: `export TF_VAR_entra_client_secret='...'`.
4. Run `terraform apply`, then export and install the client configuration file again.
5. If Entra shows error AADSTS50011, the message names the redirect address that the client sent. The Entra administrator adds that address to the app.

## Remove everything

1. **Each laptop:** Eject the share. Quit the AWS Connectivity Client and uninstall it. On a Mac, the **Connectivity Client Uninstaller** app in the **Applications > Connectivity Client** folder removes it. Then delete its configuration file from the client's system folder.
2. **AWS:** In `option-2-no-vpn/terraform`, run:

   ```bash
   terraform destroy
   ```

   It deletes the Verified Access endpoint first, then the bucket with every file version in it, and everything else.

3. **Check AWS:** This command only reads, and it prints `LEFT` for anything that remains:

   ```bash
   ../scripts/check-removed.sh YOUR-BUCKET-NAME YOUR-PROFILE
   ```

   The tag list in AWS can keep naming deleted resources for some time after they are gone. If only the tag list reports something left, check that resource directly before you delete anything by hand.

4. **Entra:** If you used direct Entra sign-in, the Entra administrator deletes the app registration.
5. **Local files:** Delete `terraform.tfvars`, the Terraform state files and the exported `ClientConfig-` file. The state file holds the guest password.

AWS keeps the CloudTrail history of API calls and the billing lines for the hours the deployment ran. Neither can be deleted, and neither holds files or passwords.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
