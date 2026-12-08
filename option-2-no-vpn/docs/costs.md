# Costs of Option 2

_DRAFT - For internal use only. Last modified: 2026-12-08 10:11 EST by mbitar._

This page estimates what option 2 costs per month and compares it with option 1. The prices are AWS on-demand list prices for the us-east-1 Region, and a month is 730 hours. Check them in the [AWS Pricing Calculator](https://calculator.aws/) before you rely on them, because prices change and differ by Region.

[Back to the option 2 README](../README.md)

## Fixed monthly cost, as deployed

| Item | How it is charged | Monthly cost |
|---|---|---|
| EC2 instance for the gateway, m5.xlarge | $0.192 per hour | $140.16 |
| Cache disk, 150 GiB gp3, at the included speed | $0.08 per GiB | $12.00 |
| System disk, 80 GiB gp3 | $0.08 per GiB | $6.40 |
| Elastic IP address | $0.005 per hour for a public IPv4 address | $3.65 |
| Verified Access endpoint for TCP connections | About $0.20 per hour | $146.00 |
| **Fixed monthly total** | | **$308.21** |

The Verified Access instance, the sign-in service and IAM Identity Center have no separate charge. The test deployment cost about $0.42 an hour, or about $10 a day, while it ran.

## Costs that depend on use

| Item | How it is charged | Example |
|---|---|---|
| Data through Verified Access | A charge for each GB that the endpoint processes. Check the current rate on the [AWS Verified Access pricing page](https://aws.amazon.com/verified-access/pricing/). | Opening and saving a 100 MB workbook moves about 200 MB. |
| Data written to S3 through the gateway | $0.01 per GB, up to $125 per gateway per month | 200 saves of a 100 MB workbook write 20 GB and cost $0.20. |
| S3 storage | $0.023 per GB per month, including old versions | 50 GB of workbooks plus 50 GB of old versions cost $2.30. |
| Data downloaded by users | $0.09 per GB leaving AWS for the internet, after the first 100 GB each month | 300 GB of file opens cost $18. |

Option 2 has no charge for each connected user, unlike AWS Client VPN in option 1, which costs $0.05 an hour for each connected user.

## Compared with option 1

| Item | Option 1, with a VPN | Option 2, without a VPN |
|---|---|---|
| Gateway machine, disks and IP address | $204.21, with a 300 GiB faster cache disk | $162.21, with a 150 GiB cache disk |
| Connection service | $73.00 for the Client VPN endpoint | $146.00 for the Verified Access endpoint |
| Fixed monthly total | $277.21 | $308.21 |
| Each connected user | $0.05 an hour | No charge |

The gateway parts differ only because option 2 uses the smallest cache disk to keep the test cheap. With the same 300 GiB faster cache disk as option 1, option 2 would cost about $350 a month. With five users connected for a full working month, option 1's user charge adds about $44, which brings option 1 to about $321 and makes it the more expensive option.

The [production design page](../../docs/production.md#monthly-cost) estimates the cost of option 2's production environment.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
