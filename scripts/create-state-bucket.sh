#!/usr/bin/env bash
# Terraform 상태를 저장할 S3 버킷을 만든다. 계정당 한 번만 실행한다.
set -euo pipefail

REGION="ap-northeast-2"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
BUCKET="zeroonetwo-tfstate-${ACCOUNT_ID}"

aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
  --create-bucket-configuration "LocationConstraint=$REGION"
aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
aws s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration \
  '{"Rules":[{"ID":"expire-plans","Status":"Enabled","Filter":{"Prefix":"plans/"},"Expiration":{"Days":7},"NoncurrentVersionExpiration":{"NoncurrentDays":7}}]}'

echo "$BUCKET"
