# ZEROONETWO-INFRA

CS 에이전트 서비스의 AWS 인프라를 Terraform으로 관리한다. 앱 코드와 배포는 [ZEROONETWO-BACKEND](https://github.com/TEAM-ZEROONETWO/ZEROONETWO-BACKEND)에 있다.

> 현재 코드는 AWS 없이 문법과 구성 검사만 마쳤다. 실제 계정에는 아직 적용하지 않았다.

## 구성

| 경로 | 내용 | 적용 방법 |
|---|---|---|
| `bootstrap/` | GitHub OIDC와 권한, ECR, 예산 알림 | 관리자가 직접, 처음 한 번 |
| `envs/dev/` | 모듈을 조립한 실제 환경 | PR과 승인을 거쳐 GitHub Actions |
| `modules/network` | VPC, 서브넷, NAT, S3 엔드포인트, 보안 그룹 | |
| `modules/database` | RDS PostgreSQL, 비밀번호 | |
| `modules/storage` | 이사 전후 사진 버킷 | |
| `modules/messaging` | SQS, DLQ, EventBridge 스케줄러 | |
| `modules/compute` | API·워커 람다, API Gateway | |
| `modules/monitoring` | 알람과 메일 알림 | |

## 변경 방법

1. 이슈를 만들고 `main`에서 `feat/{이슈 번호}` 브랜치를 만든다.
2. 커밋은 `{이슈 번호} {타입}: {요약}` 형식으로 쓴다. (예: `1 feat: 네트워크 모듈 구현`) PR 제목도 같은 형식이다.
3. PR을 올리면 형식, 문법, 테스트, plan이 자동으로 실행된다.
4. plan에서 **삭제(destroy)나 교체(replace)**가 있는지 확인하고 리뷰한다.
5. 머지하면 plan을 다시 만들고 승인을 기다린다. 승인하면 그 plan이 그대로 적용된다.

환경이 하나이므로 `develop` 없이 `main`만 쓴다. AWS 콘솔에서 직접 바꾸지 않는다. 급하게 바꿨다면 같은 내용을 바로 코드에 반영한다.

## 역할 구분

| 변경 | 담당 |
|---|---|
| 인프라, 람다 메모리·환경 변수 | 이 레포 |
| 람다에서 실행되는 앱 버전 | 백엔드 레포의 CD |
| LLM API 키 | Parameter Store에 직접 등록 |

람다의 이미지와 `live` 별칭 버전은 Terraform이 되돌리지 않도록 `ignore_changes`로 두었다.

백엔드를 배포하는 중에는 `Apply`를 승인하지 않는다. 확인이 끝나지 않은 이미지가 함께 배포될 수 있다. 백엔드 배포를 중간에 취소했다면 `live` 별칭이 가리키는 버전을 확인한다.

`Apply`는 `live`에서 실행 중인 코드와 람다의 최신 코드가 다르면 람다 설정을 `live`에 반영하지 않고 실패한다. 배포에 실패했거나 되돌린 코드가 다시 서비스되는 것을 막기 위해서다. 이때는 백엔드 `Deploy`를 성공시킨 뒤 `Apply`를 다시 실행한다.

`Apply`가 새 버전을 준비하는 사이 백엔드가 `live`를 바꾸면 덮어쓰지 않고 실패한다. 이때는 백엔드 배포나 되돌리기가 끝난 것을 확인하고 `Apply`를 다시 실행한다.

## 처음 적용하기

관리자 권한의 AWS CLI 로그인이 필요하다. Windows에서는 Git Bash로 실행한다.

1. **상태 버킷:** `bash scripts/create-state-bucket.sh`를 실행하고 출력된 이름을 적어둔다.
2. **bootstrap:** `bootstrap/terraform.tfvars.example`을 `terraform.tfvars`로 복사해 채운다.
   ```bash
   cd bootstrap
   terraform init -backend-config="bucket=<버킷 이름>"
   terraform apply
   ```
3. **GitHub 설정:** 아래 순서를 지킨다. `dev` 환경이 없는 상태로 `Apply`가 실행되면 GitHub가 보호 규칙 없는 환경을 만들어 **승인 없이 적용된다.**
   1. `dev` 환경을 만들고 승인자를 지정한다. 배포 브랜치는 **Selected branches**에서 `main`만 허용하고, 관리자 우회(Allow administrators to bypass)는 끈다. 승인자가 두 명 이상이면 Prevent self-review도 켠다.
   2. 첫 커밋을 올린 뒤, 이 레포의 `main`과 백엔드 레포의 `develop`에 PR 필수 규칙을 건다.
   3. 아래 값을 등록한다. `AWS_ENABLED`는 마지막에 등록한다.

   | 레포 | 종류 | 이름 | 값 |
   |---|---|---|---|
   | INFRA | Secret | `AWS_PR_ROLE_ARN`, `AWS_PLAN_ROLE_ARN`, `AWS_APPLY_ROLE_ARN` | bootstrap 출력의 `infra-pr`, `infra-plan`, `infra-apply` |
   | INFRA | Secret | `TF_STATE_BUCKET` | 1번의 버킷 이름 |
   | INFRA | Secret | `ALERT_EMAIL` | 알람 받을 주소 |
   | BACKEND | Secret | `AWS_DEPLOY_ROLE_ARN` | bootstrap 출력의 `backend-deploy` |
   | BACKEND | Variable | `AWS_ENABLED` | `true` |

4. **첫 이미지:** 백엔드 `develop`에 `Dockerfile`, 배포 워크플로, Parameter Store 라이브러리(`spring-cloud-aws-starter-parameter-store`)를 먼저 머지한다. 라이브러리가 없으면 람다에서 앱이 시작되지 않는다. 그다음 `Deploy`를 실행해 ECR에 이미지를 올린다. 람다는 이미지가 있어야 만들 수 있다. 올라간 태그(커밋 SHA 전체)를 이 레포의 Variable `INITIAL_IMAGE_TAG`로 등록하고, `AWS_ENABLED`를 `true`로 등록한다.
5. **dev 적용:** Actions에서 `Apply`를 실행하고 plan을 확인한 뒤 승인한다. 코드 때문에 실패했다면 고쳐서 머지한 뒤 새로 시작된 `Apply`를 쓴다. 다시 실행하면 이전 코드로 돌기 때문이다. 코드 밖의 문제였다면 **Re-run all jobs**로 plan부터 다시 실행한다.
6. **LLM 키:** AWS 콘솔의 Parameter Store에서 `/zeroonetwo/dev/app/LLM_API_KEY`를 SecureString으로 등록한다.
7. **배포 연결:** `api_url` 출력값을 백엔드 레포의 Variable `API_URL`로 등록하고 `Deploy`를 다시 실행한다. 등록하지 않으면 이미지만 올라가고 람다는 바뀌지 않는다.
8. **확인:** `Apply`를 다시 실행해 plan이 `No changes`인지 확인한다.

## DB 비밀번호 바꾸기

비밀번호는 Parameter Store에 먼저 저장되고, DB는 그 값을 읽어 쓴다. DB 생성이 실패했다면 `Apply`를 다시 실행하면 된다.

비밀번호를 바꿀 때는 `envs/dev/variables.tf`의 `db_password_version` 기본값을 1 올려 PR로 적용한다. 적용하는 동안 잠시 DB 연결이 실패할 수 있으므로 서비스를 쓰지 않는 시간에 바꾸고, `Apply`가 끝난 뒤 앱이 DB에 접속하는지 확인한다.

**바꾸는 중에 실패하면 다시 실행해도 맞춰지지 않는다.** Terraform은 비밀번호가 아니라 버전 숫자만 비교하고, 실패해도 새 숫자를 기록할 수 있기 때문이다. plan에 `No changes`가 나와도 원인을 고친 뒤 숫자를 **한 번 더** 올려 적용한다.

## 비용과 정리

요청이 없어도 나오는 요금이다. 서울 리전, 2026년 12월 AWS 가격표 기준이며 세금은 제외했다.

| 자원 | 시간당 | 한 달(730시간) |
|---|---|---|
| NAT Gateway | $0.059 | 약 $43 |
| NAT 공인 IP | $0.005 | 약 $4 |
| RDS `db.t4g.micro` | $0.025 | 약 $18 |
| RDS 저장 공간 20GB | | 약 $3 |
| **합계** | **약 $0.09** | **약 $68** |

AWS **무료 플랜은 가입 후 6개월이 지나거나 크레딧을 다 쓰면 계정이 닫힌다**([AWS 문서](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/free-tier-plans.html)). AWS Organizations에 가입하면 유료 플랜으로 자동 전환된다.

쓰지 않을 때는 관리자가 아래 명령으로 삭제한다.

```bash
cd envs/dev
terraform init -backend-config="bucket=<버킷 이름>"
terraform destroy -var="alert_email=<알림 주소>" -var="initial_image_tag=<이미지 태그>"
```

**DB 데이터도 함께 사라지고**, 사진이 남아 있으면 버킷 삭제에서 멈춘다. 실행 후 콘솔에서 NAT Gateway, Elastic IP, RDS가 남아 있지 않은지 확인한다.

ECR에서는 태그 없는 이미지만 자동으로 지운다. 배포한 이미지는 계속 쌓이므로, 필요 없어지면 `live`가 쓰는 이미지와 되돌릴 이미지를 빼고 직접 지운다.

다시 만들 때는 `INITIAL_IMAGE_TAG`를 ECR에 남아 있는 태그로 바꾸고 `Apply`를 실행한다. API 주소가 바뀌므로 백엔드 레포의 `API_URL`도 고친다.

## 공개 레포 주의사항

- 비밀값, 계정 ID, 이메일, `*.tfvars`, 상태 파일, plan 파일을 커밋하거나 아티팩트로 올리지 않는다.
- Actions 로그는 누구나 볼 수 있다. 비밀값이 될 수 있는 변수와 출력은 `sensitive`로 표시한다.
