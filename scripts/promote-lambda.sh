#!/usr/bin/env bash
# Terraform이 바꾼 람다 설정을 새 버전으로 발행하고 live 별칭에 연결한다.
set -euo pipefail

for FUNCTION in "$@"; do
  aws lambda wait function-updated-v2 --function-name "$FUNCTION"
  VERSION="$(aws lambda publish-version --function-name "$FUNCTION" --query Version --output text)"
  aws lambda wait published-version-active --function-name "$FUNCTION" --qualifier "$VERSION"
  aws lambda update-alias --function-name "$FUNCTION" --name live --function-version "$VERSION" \
    --query '[Name,FunctionVersion]' --output text
done
