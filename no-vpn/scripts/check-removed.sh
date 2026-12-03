#!/usr/bin/env bash
# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
#
# Checks that terraform destroy left nothing of option 2 in AWS. It only reads.
# Usage: scripts/check-removed.sh BUCKET_NAME [AWS_PROFILE] [REGION] [NAME_PREFIX]

set -u
bucket="${1:?Give the test bucket name as the first argument.}"
profile="${2:-}"
region="${3:-us-east-1}"
name="${4:-cur-no-vpn}"
aws_args=(--region "$region" --output text)
[ -n "$profile" ] && aws_args+=(--profile "$profile")
left=0

# report prints one line per check and counts what is still there.
report() {
  if [ -z "$2" ] || [ "$2" = "None" ]; then
    echo "REMOVED  $1"
  else
    echo "LEFT     $1: $2"
    left=$((left + 1))
  fi
}

tag=(--filters "Name=tag:Project,Values=$name")
report "Tagged resources" "$(aws resourcegroupstaggingapi get-resources --tag-filters "Key=Project,Values=$name" --query 'ResourceTagMappingList[].ResourceARN' "${aws_args[@]}")"
report "Verified Access instances" "$(aws ec2 describe-verified-access-instances "${tag[@]}" --query 'VerifiedAccessInstances[].VerifiedAccessInstanceId' "${aws_args[@]}")"
report "Verified Access sign-in providers" "$(aws ec2 describe-verified-access-trust-providers "${tag[@]}" --query 'VerifiedAccessTrustProviders[].VerifiedAccessTrustProviderId' "${aws_args[@]}")"
report "Verified Access endpoints" "$(aws ec2 describe-verified-access-endpoints "${tag[@]}" --query 'VerifiedAccessEndpoints[].VerifiedAccessEndpointId' "${aws_args[@]}")"
report "File gateways" "$(aws storagegateway list-gateways --query "Gateways[?GatewayName=='$name'].GatewayARN" "${aws_args[@]}")"
report "EC2 instances" "$(aws ec2 describe-instances "${tag[@]}" "Name=instance-state-name,Values=pending,running,stopping,stopped" --query 'Reservations[].Instances[].InstanceId' "${aws_args[@]}")"
report "Disks" "$(aws ec2 describe-volumes "${tag[@]}" --query 'Volumes[].VolumeId' "${aws_args[@]}")"
report "Public IP addresses" "$(aws ec2 describe-addresses "${tag[@]}" --query 'Addresses[].PublicIp' "${aws_args[@]}")"
report "VPCs" "$(aws ec2 describe-vpcs "${tag[@]}" --query 'Vpcs[].VpcId' "${aws_args[@]}")"
report "IAM role" "$(aws iam get-role --role-name "$name-s3-access" --query 'Role.RoleName' "${aws_args[@]}" 2>/dev/null)"
report "S3 bucket" "$(aws s3api head-bucket --bucket "$bucket" "${aws_args[@]}" >/dev/null 2>&1 && echo "$bucket")"

if [ "$left" -eq 0 ]; then
  echo "RESULT: nothing of option 2 is left in AWS."
else
  echo "RESULT: $left kinds of resources are left. Run terraform destroy again, or delete them in the console."
  exit 1
fi
