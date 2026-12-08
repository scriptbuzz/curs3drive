#!/usr/bin/env bash
# DRAFT - For internal use only. Proprietary and confidential. FPT owns this solution. See LICENSE.
#
# Creates, deletes or shows the Verified Access endpoint that forwards TCP port 445 to the gateway.
# Terraform runs "create" during apply and "delete" during destroy. People run "show".
# The AWS CLI is used because Terraform's AWS provider 6.73.0 sends an empty port next to the
# port range, which AWS rejects for TCP endpoints.
#
# Settings come from environment variables: GROUP_ID, REGION and PROFILE, and for create
# also ENI_ID, SG_ID, NAME, PORT and ENVIRONMENT (poc or prod, used as a tag).

set -euo pipefail
action="${1:?Use create, delete or show.}"
aws_args=(--region "$REGION")
[ -n "${PROFILE:-}" ] && aws_args+=(--profile "$PROFILE")

# endpoints lists the IDs of the endpoints in the option's own Verified Access group.
endpoints() {
  aws ec2 describe-verified-access-endpoints --verified-access-group-id "$GROUP_ID" \
    --query 'VerifiedAccessEndpoints[].VerifiedAccessEndpointId' --output text "${aws_args[@]}"
}

case "$action" in
  create)
    if [ -n "$(endpoints)" ]; then
      echo "The endpoint already exists."
      exit 0
    fi
    tags="ResourceType=verified-access-endpoint,Tags=[{Key=Name,Value=$NAME},{Key=Project,Value=$NAME},{Key=Environment,Value=${ENVIRONMENT:-poc}}]"
    aws ec2 create-verified-access-endpoint \
      --verified-access-group-id "$GROUP_ID" \
      --endpoint-type network-interface \
      --attachment-type vpc \
      --endpoint-domain-prefix cur \
      --security-group-ids "$SG_ID" \
      --network-interface-options "NetworkInterfaceId=$ENI_ID,Protocol=tcp,PortRanges=[{FromPort=$PORT,ToPort=$PORT}]" \
      --description "$NAME SMB to the gateway" \
      --tag-specifications "$tags" \
      --query 'VerifiedAccessEndpoint.VerifiedAccessEndpointId' --output text "${aws_args[@]}"
    # Wait until the endpoint is active, for up to 15 minutes.
    for _ in $(seq 90); do
      state=$(aws ec2 describe-verified-access-endpoints --verified-access-group-id "$GROUP_ID" \
        --query 'VerifiedAccessEndpoints[0].Status.Code' --output text "${aws_args[@]}")
      echo "Endpoint status: $state"
      [ "$state" = "active" ] && exit 0
      [ "$state" = "deleted" ] || [ "$state" = "deleting" ] && { echo "The endpoint failed."; exit 1; }
      sleep 10
    done
    echo "The endpoint did not become active within 15 minutes."
    exit 1
    ;;
  delete)
    for id in $(endpoints); do
      aws ec2 delete-verified-access-endpoint --verified-access-endpoint-id "$id" "${aws_args[@]}" >/dev/null
      echo "Deleting endpoint $id."
    done
    # Wait until no endpoint remains, so that the group can be deleted next.
    for _ in $(seq 90); do
      left=$(aws ec2 describe-verified-access-endpoints --verified-access-group-id "$GROUP_ID" \
        --query "VerifiedAccessEndpoints[?Status.Code!='deleted'].VerifiedAccessEndpointId" --output text "${aws_args[@]}" 2>/dev/null || true)
      [ -z "$left" ] && { echo "The endpoint is deleted."; exit 0; }
      sleep 10
    done
    echo "The endpoint was not deleted within 15 minutes."
    exit 1
    ;;
  show)
    aws ec2 describe-verified-access-endpoints --verified-access-group-id "$GROUP_ID" \
      --query 'VerifiedAccessEndpoints[0].[Status.Code,EndpointDomain]' --output text "${aws_args[@]}" |
      while read -r state domain; do
        echo "Endpoint status: $state"
        echo "Share host:      $domain"
        echo "Mac address:     smb://smbguest@$domain/cur"
      done
    ;;
  *)
    echo "Use create, delete or show."
    exit 1
    ;;
esac
