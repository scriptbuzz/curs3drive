# Costs

_DRAFT - For internal use only. Last modified: 2026-12-04 12:08 EST by mbitar._

This page estimates what option 1 costs per month. The prices are AWS on-demand list prices for the us-east-1 Region, and a month is 730 hours. Check them in the [AWS Pricing Calculator](https://calculator.aws/) before you rely on them, because prices change and differ by Region.

[Back to the option 1 README](../README.md)

## Proof of concept, as deployed

| Item | How it is charged | Monthly cost |
|---|---|---|
| EC2 instance for the gateway, m5.xlarge | $0.192 per hour | $140.16 |
| Cache disk, 300 GiB gp3 | $0.08 per GiB | $24.00 |
| Extra cache disk speed, 6,000 IOPS and 500 MiB/s | The first 3,000 IOPS and 125 MiB/s are included. Each extra IOPS costs $0.005 and each extra MiB/s costs $0.04. | $30.00 |
| System disk, 80 GiB gp3 | $0.08 per GiB | $6.40 |
| Elastic IP address | $0.005 per hour for a public IPv4 address | $3.65 |
| Client VPN endpoint attached to one subnet | $0.10 per hour | $73.00 |
| **Fixed monthly total** | | **$277.21** |

These items depend on use:

| Item | How it is charged | Example |
|---|---|---|
| Client VPN connections | $0.05 per hour for each connected user | 5 users connected 8 hours a day on 22 working days cost $44. |
| Data written to S3 through the gateway | $0.01 per GB, up to $125 per gateway per month | 200 saves of a 100 MB workbook write 20 GB and cost $0.20. |
| S3 storage | $0.023 per GB per month, including old versions | 50 GB of workbooks plus 50 GB of old versions cost $2.30. |
| Data downloaded by users | $0.09 per GB leaving AWS for the internet, after the first 100 GB each month | 300 GB of file opens cost $18. |
| S3 requests | $0.005 per 1,000 uploads and $0.0004 per 1,000 downloads | Usually less than $1. |
| AWS Certificate Manager | Imported certificates are free. | $0 |

**Stopping the costs.** Stopping the EC2 instance saves the instance cost, but the disks, the Elastic IP address and the VPN endpoint keep charging. To stop every charge, remove the deployment with `terraform destroy`, as described in the [deployment guide](deployment.md#remove-the-deployment).

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
