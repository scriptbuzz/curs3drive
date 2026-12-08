# Changelog

_DRAFT - For internal use only. Last modified: 2026-12-08 12:12 EST by mbitar._

This file lists the notable changes to the repository, newest first.

## 2026-12-08

### Added

- Option 2 has a production environment next to its proof of concept. Both are built from one shared Terraform module, and each has its own folder, settings, AWS account check and state: `option-2-no-vpn/terraform/poc` and `option-2-no-vpn/terraform/prod`. Production has not been deployed.
- Production uses private subnets with no internet access, and VPC endpoints for S3 and Storage Gateway. Billers open both the connection and the drive with their Entra ID work account: Verified Access trusts Entra ID directly, and the gateway joins Microsoft Entra Domain Services over a Site-to-Site VPN to Azure. A customer managed KMS key, CloudWatch logs and email alarms are added. The Terraform state is kept in an encrypted S3 bucket with a lock file.
- Plan-only tests for the production environment.

- A page for option 2 that says whether it can run on a production Windows 11 laptop and what needs a Windows administrator. It has an interactive test script that checks the laptop, tests the drive through the AWS Connectivity Client, and cleans up. The script has not been run on Windows.

### Changed

- The production design now describes option 2's production environment: how Billers sign in, what changes from the proof of concept, and a new monthly cost estimate of about $766 to $806. The solution covers only Billers opening the S3 data as a shared drive, so Billers never sign in to the AWS account for it. Any other access to S3, with their usual IAM user sign-in, is separate. Option 1 has no production design for now.
- The production diagram is redrawn for the new design.
- The option 2 deployment guide covers both environments.
- The option 2 laptop test script asks for the user name, so it tests the drive with a Biller's own account in production.
- The Verified Access policy can allow an email domain instead of a list of addresses.
- The repository's ignore rules now refuse screenshot files and the production state settings file.
- Each option's Windows 11 laptop page is replaced by a new pre-flight check: `option-1-vpn/docs/AWS-VPN-Client-Preflight-Check.md` for the AWS VPN Client, and `option-2-no-vpn/docs/Verified-Access-Connectivity-Client-Preflight-Check.md` for the AWS Connectivity Client. Each one is a read-only script that saves a report, and has a security review for IT.
- Both pre-flight checks also check that NTLM sign-in is not blocked, and each has a separate drive test that connects the drive, uses one test file and disconnects it. The option 1 check also looks for laptop networks that overlap the VPN's address ranges. The option 2 check also tests the Entra sign-in page, and whether the laptop can reach a domain controller of the Billers' domain. Its drive test shows whether Windows signed in with Kerberos or NTLM.
- A new page records a search of AWS's documentation and the re:Invent 2026 announcements for a simpler design. None was found.
- Every diagram now shows the draft marking and the date and time of its last change under its title. The stamp script updates that line in diagrams as it does in documents.

## 2026-12-04

### Changed

- The repository presents its two options as equals. Option 1 now lives in `option-1-vpn/` and option 2 in `option-2-no-vpn/`, each with its own README, guides, Terraform and scripts. Pages and diagrams that cover both options stay in `docs/`, and the shared tools stay in `tools/`.
- The README compares both options side by side, lists the pros and cons of each in one table, and says when to choose which.
- The production design now works with either option for remote users.
- Option 2's pages no longer give timings, because its performance has not been measured.
- The Windows 11 production PC page calls its test script's menu items choices, so they cannot be confused with the two options.
- One diagram builder now builds the diagrams of both options and the production design.
- Problems that can happen with either option moved to one shared troubleshooting page. Each option's page keeps only the problems with its own connection.
- How the gateway opens and saves files, and the limits both options share, moved to a new shared page, `docs/gateway.md`.
- The production cost estimate moved to the production design page, with the cost for either option. The cost comparison with other products moved to the alternatives page, which is renamed from `pros-and-cons.md` to `alternatives.md`.
- The three copies of the AWS icons are merged into one folder, `docs/diagrams/icons/`.

### Removed

- The PNG copies of the diagrams, which no page used. The diagram builder writes them on request with `--png FOLDER`.

## 2026-12-03

### Added

- Option 2, in the `no-vpn` folder, opens the same S3 file share without a VPN. Laptops connect through AWS Verified Access, and each user signs in with their own account through IAM Identity Center and Microsoft Entra ID. The folder has its own Terraform, tests, scripts, diagram and guides.
- Option 2 was tested on a Mac with an Apple M4 chip. Finder opened the share, a 125 MB workbook reached S3, and the Mac Numbers spreadsheet app exported a workbook to the share.
- Option 2's Terraform refuses to change any AWS account other than the one named in its settings.

### Changed

- The README explains both options, compares them, and links to each.
- The automated checks now also validate and test option 2's Terraform.
- The option 1 test results no longer show the test Mac's public IP address.
- The test results now explain why 41 resources were created but 40 were deleted.
- Option 1's proof-of-concept and production diagrams are redrawn in the official AWS style that option 2 uses, with right-angle lines. Icons that no diagram uses are removed.

## 2026-11-25

### Added

- A page that says what needs a Windows administrator on a production Windows 11 PC, with checks to paste into the PC.

### Changed

- The Windows guide now describes the profile menu of version 6 of the AWS VPN Client.
- Check 1 on the production PC page now also checks AppLocker and App Control, and ends with one answer for drive S:. Its result word `ADMIN` is now `WINDOWS ADMIN`.
- The production PC page now lists who fixes what, the network addresses and the sources.
- The two checks on the production PC page are now one interactive script with a menu, a progress bar, a status for each step and a cleanup option. The drive test asks for the gateway address, requires encryption, and disconnects the drive at the end.
- The production PC page now tells IT which steps may trigger security tools, and has a cleanup section.

## 2026-11-24

### Added

- A README section that compares the proof of concept with the production design, with the production diagram.
- Status, remote access, outbound traffic, instance metadata and cost in the comparison on the production design page.

### Fixed

- The production design page no longer says that the test plan has already run.
- The outbound rule recommended for production now includes the traffic that a domain-joined gateway needs.

## 2026-11-23

### Added

- Terraform configuration for an S3 File Gateway on EC2, with an encrypted and versioned S3 bucket, a least-privilege IAM role and an SMB file share that requires encryption.
- AWS Client VPN on TCP port 443, with certificates and a profile file created by Terraform, for networks that block the file-sharing port.
- A randomly generated guest password, so no password has to be typed into a file.
- Thirteen Terraform security tests that run with mock providers and need no AWS account.
- An SMB probe that checks a file server without signing in, and is reliable on networks that fake successful port tests.
- Drive-mapping scripts for Windows 11 and macOS.
- Architecture diagrams for the proof of concept and the production design, drawn with the official AWS Architecture Icons and checked automatically for clipped or overlapping text.
- Guides for deployment, connecting from Windows and macOS, security, costs, pros and cons, troubleshooting and the production design.
- Test results from the deployment in the sandbox01 account, and a test plan for the scenarios still open.
- A CI workflow that checks formatting, validates the configuration, runs the tests and scans the code with Checkov.
- A live demo script that runs the whole flow against the deployment and records it, a builder that turns the recording into an animated terminal view and a transcript page, and a generator for workbooks of made-up CUR data.

### Changed

- Made the repository proprietary, owned by FPT. Added a proprietary license, a set of disclaimers and a list of third-party material.
- Added a notice to every source file, and a footer to every document, saying that the material is confidential and that FPT owns the solution. The repository carries no copyright notice.
- Marked every document as a draft for internal use only. The stamp under each title now also records who made the last change.

### Removed

- Removed the deployment from the sandbox01 account, including the bucket and all its files. The README, the test results, the test plan and the deployment guide now say so.

### Fixed

- Closed port 80 after the gateway was activated.
- Corrected the removal instructions, which would have made Terraform try to delete the bucket instead of keeping it.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](LICENSE) and the [disclaimers](DISCLAIMER.md)._
