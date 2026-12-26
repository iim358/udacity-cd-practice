#!/usr/bin/env bash
set -euo pipefail

ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
PREFIX="uda-cd-${ACCOUNT}-${GITHUB_RUN_ID}"
STACK="uda-cd-${GITHUB_RUN_ID}"
CF_BUCKET="${PREFIX}-cf"

export TF_VAR_prefix="$PREFIX"
export TF_IN_AUTOMATION=true

cleanup() {
  RESULT=$?
  trap - EXIT
  set +e

  echo "========== INFRASTRUCTURE CLEANUP =========="

  if [ -f terraform/terraform.tfstate ]; then
    terraform -chdir=terraform destroy \
      -auto-approve -input=false || RESULT=1
  fi

  if aws cloudformation describe-stacks \
    --stack-name "$STACK" >/dev/null 2>&1
  then
    if aws s3api head-bucket --bucket "$CF_BUCKET" 2>/dev/null
    then
      aws s3 rm "s3://$CF_BUCKET" --recursive || RESULT=1
    fi

    aws cloudformation delete-stack \
      --stack-name "$STACK" || RESULT=1

    aws cloudformation wait stack-delete-complete \
      --stack-name "$STACK" || RESULT=1
  fi

  echo "Cleanup exit status: $RESULT"
  exit "$RESULT"
}

trap cleanup EXIT

echo "========== CLOUDFORMATION DEPLOY =========="

aws cloudformation validate-template \
  --template-body file://cloudformation/s3.yml

aws cloudformation deploy \
  --template-file cloudformation/s3.yml \
  --stack-name "$STACK" \
  --parameter-overrides BucketName="$CF_BUCKET"

echo "========== WORKFLOW INPUT AND AWS CLI =========="

printf '%s\n' "$SITE_MESSAGE" > website/message.txt

aws s3 sync website/ "s3://$CF_BUCKET/"

aws s3 ls "s3://$CF_BUCKET/"

aws s3 cp "s3://$CF_BUCKET/message.txt" -

echo "========== TERRAFORM INIT =========="
terraform -chdir=terraform init -input=false

echo "========== TERRAFORM VALIDATE =========="
terraform -chdir=terraform validate

echo "========== TERRAFORM PLAN =========="
terraform -chdir=terraform plan -input=false -out=tfplan

echo "========== TERRAFORM APPLY =========="
terraform -chdir=terraform apply -input=false tfplan

BLUE=$(terraform -chdir=terraform output -raw blue_bucket)
GREEN=$(terraform -chdir=terraform output -raw green_bucket)

echo "========== BLUE-GREEN DEPLOYMENT =========="

echo "Version 1.0" | aws s3 cp - "s3://$BLUE/version.txt"

echo "Blue" > active-environment.txt

echo "Active environment: $(cat active-environment.txt)"

echo "Version 2.0" | aws s3 cp - "s3://$GREEN/version.txt"

if aws s3 cp "s3://$GREEN/version.txt" - | grep -q "Version 2.0"
then
  echo "Green smoke test passed."

  if [ "$(cat active-environment.txt)" = "Blue" ]; then
    echo "Green" > active-environment.txt
    echo "Simulated traffic switch: Blue -> Green"
  fi
else
  echo "Green smoke test failed. Blue remains active."
  exit 1
fi

echo "Active environment: $(cat active-environment.txt)"

echo "========== SIMULATE ROLLBACK =========="

if [ "$(cat active-environment.txt)" = "Green" ]; then
  echo "Blue" > active-environment.txt
  echo "Simulated rollback: Green -> Blue"
fi

echo "Active environment: $(cat active-environment.txt)"
echo "Blue-Green exercise completed."
