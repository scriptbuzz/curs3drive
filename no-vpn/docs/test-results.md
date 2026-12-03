# Test Results for Option 2

_DRAFT - For internal use only. Last modified: 2026-12-03 16:46 EST by mbitar._

This page records what was tested for option 2 on 3 December 2026, and what has not been tested yet. All files used were made-up sample data.

[Back to the option 2 README](../README.md)

## Test setup

| Item | Value |
|---|---|
| Laptop | A Mac with an Apple M4 chip, running macOS 27.2.1 |
| Client | AWS Connectivity Client for Apple silicon |
| Sign-in | IAM Identity Center, which signs users in through Microsoft Entra ID |
| AWS Region | us-east-1 |
| Gateway | Amazon S3 File Gateway on an m5.xlarge EC2 instance, with a 150 GiB cache disk |
| File share | SMB share named `cur`, with encryption required and guest sign-in |

## Results

| Test | Result |
|---|---|
| AWS accepts a Verified Access endpoint for TCP port 445 on the gateway's network interface | **Passed.** The endpoint had to be created with the AWS CLI because of a bug in the Terraform AWS provider. |
| Verified Access accepts IAM Identity Center as the sign-in service for TCP connections | **Passed.** |
| The AWS Connectivity Client installs and connects on the Mac | **Passed.** The client showed "Connected". macOS did not ask to approve a network extension. |
| The share's name resolves only through the tunnel | **Passed.** The name resolved to an IPv6 address that was reached through the client's tunnel. |
| The file share answers through the tunnel | **Passed.** The gateway answered the SMB handshake in about 0.2 seconds. |
| Finder opens the share | **Passed.** The share opened with the guest password. |
| A 125 MB workbook copied to the share reaches S3 | **Passed.** The file reached S3 at its full size of 125,011,003 bytes, about 12 seconds after a partial upload appeared. |
| The Mac Numbers spreadsheet app exports a workbook to the share | **Passed.** An 11.4 MiB workbook reached S3. Numbers needed the share's folder path typed in its save window. See [Troubleshooting](troubleshooting.md). |
| The gateway accepts port 445 only from Verified Access | **Passed.** The AWS API showed the gateway's only inbound rule as port 445 from the endpoint's security group. |

Testing from this Mac could not show whether port 445 is closed on the gateway's public IP address, because the local network answered every TCP connection to public addresses. The AWS security group rules are the evidence instead.

## Not tested yet

| Test | Why it matters |
|---|---|
| Opening, editing and saving in Excel for Mac | Excel's save method differs from a Finder copy and from Numbers. |
| Windows 11 | The client, the drive mapping and Excel all differ on Windows. See [Connect from Windows 11](connect-windows.md). |
| Removing a user's email address from the allow list | It proves that access can be removed for one person without affecting others. |
| Opening the 125 MB workbook, with timings | It shows whether the cache and the connection are fast enough for daily use. |
| Two users opening the same workbook | Excel should offer the second user a read-only copy. |
| FIPS mode on the Verified Access instance | FedRAMP environments may require it. |
| Why the share disconnected once during the test | The cause was not found. Reconnecting worked after a fix described in [Troubleshooting](troubleshooting.md). |

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
