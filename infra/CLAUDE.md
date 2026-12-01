# infra/ — Terraform

`infra/` 안에서 작업할 때 읽는 지도다. 자세한 설정은 [인프라 명세](../docs/05-infrastructure.md)에 있다.

## 구조
- `stacks/<스택>/`: 폴더 하나 = state 하나. 상시 5개(`bootstrap` `network` `storage` `edge` `pipeline`) + 온디맨드 4개(`nat` `database` `app` `observability`). 담는 것과 적용 순서는 [10.2](../docs/05-infrastructure.md#102-스택-구성과-적용-순서)
- `modules/<이름>/`: 스택이 부르는 부품. `provider`·`backend`를 쓰지 않는다
- state: S3 `fitjob-prod-tfstate-<계정ID>`, 키 `stacks/<스택>/terraform.tfstate`. `bootstrap`만 처음에 로컬 state로 가져온 뒤 옮긴다

## 작업 방식 (Phase 1~, 2026-11-30 결정)
- 스택 코드와 콘솔 작업, terraform 명령은 사용자가 직접 한다. Claude는 개념 설명, 코드·plan 검토, 검사 장치, 문서를 맡는다
- 순서: ① 콘솔 구축 → ② import·초안 정리 → ③ `plan` "No changes" → ④ 재현 확인 → ⑤ 코드로만 변경 ([13.1](../docs/05-infrastructure.md#131-절차)). 가져온 뒤에는 콘솔에서 고치지 않는다

## 지킬 것
- 태그 4개(`Project` `Env` `ManagedBy` `Stack`)는 provider `default_tags`로. 이름은 `fitjob-prod-<역할>`, 버킷은 `fitjob-prod-<용도>-<계정ID>`
- 계정 ID·알림 이메일은 코드에 적지 않는다. `backend.s3.tfbackend`, `terraform.tfvars`(둘 다 커밋 안 함), `data "aws_caller_identity"`로 ([10.3](../docs/05-infrastructure.md#103-기본-설정))
- 보안 그룹은 모두 `network`에. 라우팅 테이블에 인라인 `route` 금지(`aws_route` 사용)
- 상시 스택은 온디맨드 스택의 remote_state를 읽지 않는다. DB 주소 등은 SSM 파라미터로
- 시크릿은 틀만 import하고 값(`aws_secretsmanager_secret_version`)은 import하지 않는다
- import 블록은 `imports.tf`에 두고 가져온 뒤 지운다. 커밋하지 않는다(구독 ARN 등). 초안 정리 항목은 [13.1](../docs/05-infrastructure.md#131-절차) 표
- checkov 예외는 리소스 안에 `#checkov:skip=<ID>:<사유>` 주석으로 남긴다
- state 파일은 읽지 않는다(`state pull`, `show -json` 포함)

## 명령 (WSL, 저장소 루트에서)
- 읽기는 해도 된다: `wsl -e terraform -chdir=infra/stacks/<스택> fmt|validate|plan`, `wsl -e tflint --chdir=infra/stacks/<스택> --config=../../.tflint.hcl`(설정은 `infra/.tflint.hcl` 하나, `--config` 없으면 AWS 규칙이 빠진다), `wsl -e checkov -d infra/stacks/<스택>`
- `apply`·`destroy`·`import`·`-migrate-state`는 사용자가 요청할 때만. 실행 전에 대상 스택과 비용 영향을 말한다
- `.tf`를 고치면 훅이 `fmt`와 (init한 폴더면) `validate`를 돌린다(`scripts/check_tf_hook.py`)
- 끝난 기준: `fmt -check`, `validate`, `tflint`, `checkov` 통과, 바뀐 스택 `plan` 확인. 가져온 스택은 "No changes"
