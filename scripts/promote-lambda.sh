#!/usr/bin/env bash
# Terraform이 바꾼 람다 설정을 새 버전으로 발행하고 live 별칭에 연결한다.
set -euo pipefail

declare -A REVISION

sha() {
  aws lambda get-function-configuration --function-name "$1" --qualifier "$2" --query CodeSha256 --output text
}

# 설정만 옮긴다. 실행 중인 코드와 최신 코드가 다르면 아무것도 바꾸지 않고 멈춘다.
for FUNCTION in "$@"; do
  aws lambda wait function-updated-v2 --function-name "$FUNCTION"
  REVISION[$FUNCTION]="$(aws lambda get-alias --function-name "$FUNCTION" --name live --query RevisionId --output text)"
  if [ "$(sha "$FUNCTION" live)" != "$(sha "$FUNCTION" '$LATEST')" ]; then
    echo "::error::$FUNCTION: live와 최신 코드가 달라 멈춥니다. 백엔드 Deploy를 다시 성공시킨 뒤 Apply를 실행하세요."
    exit 1
  fi
done

for FUNCTION in "$@"; do
  # 확인한 뒤 코드가 바뀌었으면 발행이 실패한다.
  VERSION="$(aws lambda publish-version --function-name "$FUNCTION" --code-sha256 "$(sha "$FUNCTION" live)" --query Version --output text)"
  aws lambda wait published-version-active --function-name "$FUNCTION" --qualifier "$VERSION"
  # 확인한 뒤 백엔드가 live를 바꿨으면 덮어쓰지 않고 실패한다.
  if ! aws lambda update-alias --function-name "$FUNCTION" --name live --function-version "$VERSION" \
    --revision-id "${REVISION[$FUNCTION]}" --query '[Name,FunctionVersion]' --output text; then
    echo "::error::$FUNCTION: live를 바꾸지 못했습니다. 백엔드 배포가 끝났는지 확인한 뒤 Apply를 다시 실행하세요."
    exit 1
  fi
done
