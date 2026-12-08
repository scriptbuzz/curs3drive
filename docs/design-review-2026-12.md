# Search for a Simpler Design, December 2026

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

This page records a check of AWS's documentation and announcements, including the AWS re:Invent 2026 conference in early December, for a simpler way to give Billers the S3 bucket as a shared drive on their Windows 11 laptops.

[Back to the production design](production.md)

## What the design has to do

- Billers open the workbooks as a drive letter in Windows 11 and work on them in Excel.
- The Billers' Excel workbooks are stored in the S3 bucket. The Cost and Usage Report files that AWS Data Exports writes to S3 can be opened from the same drive.
- Each Biller signs in with their own Microsoft Entra ID work account.
- The design uses AWS services only.

## Answer

No simpler AWS design meets all four needs. The current production design is still the simplest one: S3 File Gateway shares the bucket, AWS Verified Access with the AWS Connectivity Client carries the connection, and Microsoft Entra Domain Services checks each Biller's password over a Site-to-Site VPN to Azure.

AWS's own June 2026 guidance for Entra ID users on Windows file shares uses the same pattern. Its file servers cannot check Entra ID passwords directly, so they join Entra Domain Services over a Site-to-Site VPN to Azure.

## The candidates that were checked

| Candidate | What it is | Why it does not fit |
|---|---|---|
| Amazon S3 Files, released in April 2026 | It makes an S3 bucket a file system. At re:Invent 2026 AWS added mounting from AI agents outside a VPC. | It speaks only NFS versions 4.1 and 4.2, not SMB. Only AWS compute in the same Region can mount it, and AWS says that on-premises networks are not supported. The NFS client built into Windows supports only NFS version 3. |
| Mountpoint for Amazon S3 | AWS's own program that mounts a bucket as a folder | It runs only on Linux. |
| AWS Transfer Family web apps | A web page where users browse, download and upload files in S3. Users sign in through IAM Identity Center, which your Entra sign-in already uses, and S3 Access Grants decides what each user may see. | It works in a browser only, with no drive letter. Billers would download a workbook, edit it and upload it again. It needs no gateway, no Verified Access and no Site-to-Site VPN, so it is the simplest choice if a drive letter is not required. |
| Amazon FSx for Windows File Server | A managed Windows file server | It needs an Active Directory domain in the same way, so it still needs Entra Domain Services and the Site-to-Site VPN. The Excel workbooks would be stored on FSx instead of in S3, and the Cost and Usage Report files would have to be copied to FSx to be opened from the drive. |
| S3 File Gateway, the current design | It shares the bucket over SMB, the Windows file-sharing protocol. | The SMB share accepts only an Active Directory domain or one shared guest password. None of the gateway software releases of 2026 adds another sign-in method. |
| AWS Verified Access and the AWS Connectivity Client | The connection without a VPN, which the current design uses | No announcement about either was found for re:Invent 2026. |

## Simpler versions of the current design, and what each one gives up

| Change | What it removes | What it gives up |
|---|---|---|
| One shared drive password, as in the proof of concept | Entra Domain Services, the Site-to-Site VPN and the Route 53 Resolver endpoint, about $219 a month on the AWS side | Nobody can tell which Biller opened or changed a file, and removing one Biller means changing the password for all of them. |
| AWS Managed Microsoft AD instead of Entra Domain Services | The Site-to-Site VPN and the link to Azure | Each Biller has a second password for the drive, which IT creates and resets separately. Two domain controllers cost roughly $175 a month. |
| Transfer Family web apps instead of a drive | The gateway, Verified Access, the Site-to-Site VPN and the AWS Connectivity Client | Billers use a web page instead of a drive letter, and Excel cannot open the files in place. |

## A risk found during the check

The production design expects Billers' laptops to sign in to the drive with NTLM, an older Windows sign-in method, because the laptops cannot reach the domain controllers in Azure. The gateway forwards each sign-in check to a domain controller. In March 2026, gateway software versions 2.1.4 and 1.28.4 continued AWS's removal of NTLM between the domain controllers and the gateway. AWS's notes do not say whether laptops that cannot reach a domain controller can still sign in after that change.

This must be tested on the first production laptop before Billers move over. The [option 2 pre-flight check](../option-2-no-vpn/docs/Verified-Access-Connectivity-Client-Preflight-Check.md) now checks it: step 11.6 shows whether the laptop can reach a domain controller of the Billers' domain, and step 5 of its drive test shows whether Windows signed in to the drive with Kerberos or NTLM. AWS Support should also be asked to confirm it in writing. If it does not work, the laptops need a network path to the domain controllers so that Windows can use Kerberos, the newer sign-in method, and that would make the design more complex.

## Sources

- [Announcing Amazon S3 Files](https://aws.amazon.com/about-aws/whats-new/2026/04/amazon-s3-files), AWS, 7 April 2026
- [Amazon S3 Files in the S3 user guide](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-files.html) and its [networking](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-files-networking.md) and [quotas](https://docs.aws.amazon.com/AmazonS3/latest/userguide/s3-files-quotas.md) pages
- [Mountpoint for Amazon S3](https://docs.aws.amazon.com/AmazonS3/latest/userguide/mountpoint.html), AWS
- [Transfer Family web apps](https://docs.aws.amazon.com/transfer/latest/userguide/web-app.html) and [S3 Access Grants for web apps](https://docs.aws.amazon.com/transfer/latest/userguide/webapp-access-grant.html), AWS
- [Integrating Amazon FSx with Microsoft Entra ID](https://aws.amazon.com/blogs/storage/integrating-amazon-fsx-for-netapp-ontap-and-amazon-fsx-for-windows-file-server-with-microsoft-entra-id/), AWS Storage Blog, June 2026, as summarized by [Windows Forum](https://windowsforum.com/news/aws-fsx-entra-domain-services-for-smb-cross-cloud-ad-bridge-pattern.432592/), because the AWS page could not be read in full
- [Creating an SMB file share](https://docs.aws.amazon.com/filegateway/latest/files3/CreatingAnSMBFileShare.html) and [gateway software release notes](https://docs.aws.amazon.com/filegateway/latest/files3/release-notes.html), AWS
- [Buckets' guide to AWS Storage at re:Invent 2026](https://aws.amazon.com/blogs/storage/buckets-guide-to-whats-in-store-with-aws-storage-at-reinvent-2026/), AWS Storage Blog
- [AWS re:Invent 2026: Top Announcements and Takeaways](https://ranthebuilder.cloud/blog/aws-re-invent-2026-top-announcements-and-takeaways/)
- [AWS re:Invent 2026 highlights](https://infoq.com/news/2026/12/aws-reinvent-2026-highlights/), InfoQ

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../LICENSE) and the [disclaimers](../DISCLAIMER.md)._
