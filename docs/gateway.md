# How the File Gateway Works

_DRAFT - For internal use only. Last modified: 2026-12-04 12:08 EST by mbitar._

Both options use the same Amazon S3 File Gateway behind their connection. This page explains how the gateway opens and saves files, why it was chosen, and the limits that remain with either option. How a laptop reaches the gateway is explained on the architecture page of [option 1](../option-1-vpn/docs/architecture.md) and of [option 2](../option-2-no-vpn/docs/architecture.md).

[Back to the repository README](../README.md)

## How a file is opened

1. The user's laptop reaches the gateway through the chosen option's connection.
2. The user opens the share in File Explorer or Finder and signs in as `smbguest` with the guest password. The gateway requires SMB 3 encryption on every connection. The Mac in the option 1 tests negotiated SMB 3.1.1 with AES-128-GCM encryption.
3. When Excel opens a workbook, the gateway checks its cache volume. If the file is there, it is served at disk speed. If not, the gateway downloads the object from S3 first, and later opens are served from the cache.

## How a file is saved

1. Excel writes the new version of the workbook to the share. The gateway stores it on the cache volume and confirms the write at once, so Excel never waits for S3.
2. The gateway uploads the whole file to S3 as a new object version over HTTPS, using its IAM role. S3 has no way to change part of an object, so every save uploads the entire workbook.
3. S3 versioning keeps the previous version. In option 1, a lifecycle rule deletes versions that are older than 30 days. Option 2 keeps every version until its bucket is removed.

## How files added to S3 appear on the share

Files can also arrive in the bucket without going through the share, for example a new CUR export. The gateway checks the bucket for such changes every 5 minutes, so a new file appears on the share within 5 minutes.

## Design decisions shared by both options

| Decision | Reason |
|---|---|
| S3 File Gateway instead of a desktop tool that mounts S3 | It needs nothing on the laptops except a mapped drive. It supports Windows file locking, so a second user gets Excel's read-only prompt. AWS supports it. |
| The gateway runs on EC2 in AWS | Nothing has to run on the laptops or on office hardware. The cost is that every file open and save crosses the internet. |
| One guest password | It is the quickest way to get a working proof of concept. Production uses each person's own account, as described in [Production design](production.md). |
| Mandatory SMB encryption | Every connection to the share is encrypted, whatever path it takes. |
| S3 versioning | An earlier copy of every workbook survives a bad save or an accidental overwrite. |
| Terraform for everything | The whole setup can be reviewed before it is created, recreated in another account, and removed with one command. |

## Limits that neither option removes

- **Excel's row limit.** A worksheet holds at most 1,048,576 rows. A file with 4 million rows has to be split across sheets, or loaded into Excel's Data Model with Power Query. The storage cannot change that.
- **Whole-file uploads.** Every save uploads the whole workbook. In the option 1 tests, the gateway also uploaded intermediate versions while the [114 MB workbook](../option-1-vpn/docs/test-results.md#large-workbook-test-the-114-mb-file) was still being copied in.
- **One gateway per group of users.** File locking only works between users of the same gateway. Two gateways on the same bucket do not know about each other's locks.
- **No automatic failover.** The gateway is a single EC2 instance. If it stops, the share is unavailable until it starts again. Files already uploaded to S3 are safe.
- **macOS apps behave differently.** The Mac Numbers spreadsheet app converts Excel files instead of editing them, and both Excel and Numbers on macOS need permission to use network volumes. The [shared troubleshooting page](troubleshooting.md) covers both.
- **A client app on every laptop.** Both options need an app on each laptop, and installing it needs an administrator.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../LICENSE) and the [disclaimers](../DISCLAIMER.md)._
