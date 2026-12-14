#!/usr/bin/env bash
set -euo pipefail
export AWS_PAGER=""

REGION="us-east-1"
SUFFIX="${1:--flavio-heh}"   # optionnel, si un nom est déjà pris

for env in dev staging prod; do
  bucket="heh-tfstate-${env}${SUFFIX}"

  if aws s3api head-bucket --bucket "$bucket" >/dev/null 2>&1; then
    echo "Bucket déjà présent : $bucket"
  else
    aws s3api create-bucket --bucket "$bucket" --region "$REGION"
  fi

  # Historique des versions du state (récupération possible)
  aws s3api put-bucket-versioning --bucket "$bucket" \
    --versioning-configuration Status=Enabled

  # Aucun accès public
  aws s3api put-public-access-block --bucket "$bucket" \
    --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

  # Chiffrement au repos
  aws s3api put-bucket-encryption --bucket "$bucket" \
    --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
done