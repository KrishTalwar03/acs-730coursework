#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
mode="${1:?Usage: benchmark.sh ansible|golden AMI_ID SECURITY_GROUP_ID SUBNET_ID}"
ami="${2:?Provide the AMI ID}"
security_group="${3:?Provide the Assignment 2 security group}"
subnet_id="${4:?Provide the Assignment 2 subnet}"
export AWS_DEFAULT_REGION=us-east-1

case "$mode" in
  ansible) : "${ASSIGNMENT2_SSM_BUCKET:?Set the SSM transfer bucket}" ;;
  golden) ;;
  *) echo "Mode must be ansible or golden." >&2; exit 2 ;;
esac

instance_id=$(aws ec2 run-instances --image-id "$ami" --instance-type t3.micro \
  --iam-instance-profile Name=LabInstanceProfile --security-group-ids "$security_group" \
  --subnet-id "$subnet_id" --associate-public-ip-address --metadata-options HttpTokens=required \
  --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=acs730-assignment2-benchmark-$mode},{Key=Assignment,Value=assignment2},{Key=Role,Value=assignment2-benchmark}]" \
  --query 'Instances[0].InstanceId' --output text)
start=$SECONDS
trap 'aws ec2 terminate-instances --instance-ids "$instance_id" >/dev/null' EXIT

converge_pid=
if [[ "$mode" == ansible ]]; then
  (
    cd ansible
    export ANSIBLE_INVENTORY_ENABLED=host_list
    args=(-i "$instance_id," -e ansible_connection=community.aws.aws_ssm
      -e ansible_aws_ssm_region=us-east-1 -e ansible_remote_tmp=/tmp/.ansible-ssm
      -e "ansible_aws_ssm_bucket_name=$ASSIGNMENT2_SSM_BUCKET")
    for ((attempt = 1; attempt <= 60; attempt++)); do
      status=$(aws ssm describe-instance-information --filters "Key=InstanceIds,Values=$instance_id" \
        --query 'InstanceInformationList[0].PingStatus' --output text)
      if [[ "$status" == Online ]]; then
        ansible-playbook "${args[@]}" site.yml
        exit
      fi
      sleep 2
    done
    exit 1
  ) > /dev/null 2>&1 &
  converge_pid=$!
fi

printf 'Mode: %s\nStart: EC2 RunInstances returned successfully.\nStop: first HTTP 200 from the Assignment 2 landing page.\n' "$mode"
public_ip=
while (( SECONDS - start < 600 )); do
  if [[ -n "$converge_pid" ]] && ! kill -0 "$converge_pid" 2>/dev/null; then
    wait "$converge_pid"
    converge_pid=
  fi
  if [[ -z "$public_ip" || "$public_ip" == None ]]; then
    public_ip=$(aws ec2 describe-instances --instance-ids "$instance_id" \
      --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)
  elif response=$(curl --silent --max-time 2 -w $'\n%{http_code}' "http://$public_ip/") &&
       [[ "${response##*$'\n'}" == 200 && "$response" == *"ACS730 Assignment 2"* ]]; then
    elapsed=$((SECONDS - start))
    if [[ -n "$converge_pid" ]]; then wait "$converge_pid"; fi
    printf 'Elapsed seconds: %s\n' "$elapsed"
    exit 0
  fi
  sleep 1
done
echo "The Assignment 2 landing page did not return HTTP 200 within 600 seconds." >&2
exit 1
