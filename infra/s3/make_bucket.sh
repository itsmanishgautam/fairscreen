#!/usr/bin/env bash
# OPS-11: create and harden the FairScreen S3 bucket. Safe to re-run.
set -euo pipefail

cd "$(dirname "$0")/../.."          # run from the repo root
PROFILE="${AWS_PROFILE:-fairscreen}"
REGION="${AWS_REGION:-us-east-2}"
BUCKET="$(grep -E '^FAIRSCREEN_DATA_URI=' .env | cut -d= -f2- | sed -E 's#^s3://##; s#/.*##')"
[[ -n "$BUCKET" ]] || { echo "Set FAIRSCREEN_DATA_URI=s3://<bucket> in .env" >&2; exit 1; }

aws_() { aws --profile "$PROFILE" --region "$REGION" "$@"; }

if aws_ s3api head-bucket --bucket "$BUCKET" >/dev/null 2>&1; then
  echo "Bucket exists, applying settings"
else
  aws_ s3api create-bucket --bucket "$BUCKET" \
    --create-bucket-configuration LocationConstraint="$REGION"
fi

aws_ s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws_ s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws_ s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
aws_ s3api put-bucket-policy --bucket "$BUCKET" \
  --policy "$(sed "s/__BUCKET__/$BUCKET/g" infra/s3/bucket-policy.json)"
aws_ s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" \
  --lifecycle-configuration file://infra/s3/lifecycle.json
aws_ s3api put-bucket-tagging --bucket "$BUCKET" \
  --tagging 'TagSet=[{Key=project,Value=fairscreen}]'

echo "OPS-11 settings applied"