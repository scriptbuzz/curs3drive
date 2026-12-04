# Troubleshooting Option 1

_DRAFT - For internal use only. Last modified: 2026-12-04 12:08 EST by mbitar._

This page covers the problems with option 1's connection through AWS Client VPN. Problems that can happen with either option, such as sign-in, Excel, macOS and S3 problems, are on the [shared troubleshooting page](../../docs/troubleshooting.md).

[Back to the option 1 README](../README.md)

## The VPN connects but the share does not open

1. Check that the VPN shows **Connected** in the AWS VPN Client.
2. Run the SMB probe against the gateway's private address. A reply of SMB 3.02 with status 0 means the gateway and the network path are fine:

   ```bash
   python3 tools/smb_probe.py 10.40.0.217
   ```

3. Check the address: use the private address, such as `10.40.0.217`, not the public one.
4. Check the user name: `smbguest` on a Mac, and `<gateway ID>\smbguest` on Windows.

## The share does not answer on the gateway's public address

**Cause.** The public address answers on port 445 only when your public IP address is listed in `allowed_client_cidrs`, and many networks block port 445 anyway.

**Fix.** Connect through the Client VPN and use the gateway's private address.

## Windows says drive S: is already in use

**Fix.** Run the connection script with another letter, for example `-DriveLetter T`, or remove the old mapping with `net use S: /delete`.

---

_DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See the [license](../../LICENSE) and the [disclaimers](../../DISCLAIMER.md)._
