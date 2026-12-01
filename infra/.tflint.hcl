# TFLint 설정 (하네스 2-2, Phase 1). 모든 스택·모듈이 이 파일 하나를 쓴다.
# 하위 폴더는 이 파일을 스스로 찾지 않으므로 --config로 넘긴다(2026-11-30 TFLint 0.66.0으로 확인).
#   한 스택(스택 폴더에서):  tflint --config=../../.tflint.hcl
#   전체(저장소 루트에서):   tflint --chdir=infra --recursive --config="$PWD/infra/.tflint.hcl"
# 플러그인 설치: tflint --chdir=infra --init (처음 한 번, ~/.tflint.d/plugins에 받는다)

# Terraform 문법 규칙. recommended = 안 쓰는 변수, 버전 고정 누락, 낡은 문법 등 13개
plugin "terraform" {
  enabled = true
  preset  = "recommended"
}

# AWS 규칙. 없는 인스턴스 유형 같은 잘못된 값을 apply 전에 잡는다. AWS에 접속하지 않는다
plugin "aws" {
  enabled = true
  version = "0.50.0"
  source  = "github.com/terraform-linters/tflint-ruleset-aws"
}
