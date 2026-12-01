resource "aws_sns_topic_subscription" "alerts_email" {
  endpoint  = var.alert_email
  protocol  = "email"
  topic_arn = aws_sns_topic.alerts.arn
}

resource "aws_sns_topic" "alerts" {
  #checkov:skip=CKV_AWS_26:비용·장애 알림만 담는다. 암호화하면 Budgets에 KMS 키 권한을 따로 줘야 한다(AWS Budgets 문서는 암호화를 끄라고 안내)
  name = "fitjob-prod-alerts"
}

# aws_sns_topic_policy (리소스): 토픽에 붙는 "리소스 기반 정책"이다.
# IAM 정책이 "이 사용자·역할이 무엇을 할 수 있나"를 적는다면, 이 정책은 "이 토픽에 누가 무엇을 할 수 있나"를 적는다.
# 토픽 하나에 정책은 하나뿐이라 apply하면 기존 정책 전체를 덮어쓴다. 그래서 콘솔이 넣어 둔 기본 문장도 아래에 같이 적는다.
# 이 리소스를 두 개 만들거나 aws_sns_topic에 policy 인자를 같이 쓰면 서로 덮어써서 plan이 계속 바뀐다.
resource "aws_sns_topic_policy" "alerts" {
  arn = aws_sns_topic.alerts.arn # 정책을 붙일 토픽

  policy = data.aws_iam_policy_document.sns_topic_policy.json # 아래 data 블록이 만든 JSON 문자열
}

# aws_iam_policy_document (데이터 소스): AWS에 아무것도 만들지 않는다.
# HCL 블록으로 쓴 내용을 정책 JSON 문자열로 바꿔 주는 도구이고, 결과는 .json 속성으로 꺼낸다.
# JSON을 직접 쓸 때보다 따옴표·쉼표 실수가 없고, 리소스 참조(arn)나 data 값(계정 ID)을 바로 넣을 수 있다.
# 이름에 iam이 붙지만 SNS 토픽·S3 버킷·KMS 키 정책처럼 AWS 정책 JSON이면 어디든 쓴다.
# statement 블록 하나가 문장 하나다. 문장은 effect(허용·거부), principals(누가), actions(무엇을),
# resources(어디에), condition(어떤 조건에서)으로 읽는다.
data "aws_iam_policy_document" "sns_topic_policy" {
  policy_id = "__default_policy_ID" # 정책 전체의 이름(Id). 콘솔 기본 정책과 같은 값

  # ① 기본 문장: 콘솔이 토픽을 만들 때 넣은 문장을 그대로 옮겼다(2026-12-01 AWS에서 읽은 정책과 같은 8개 동작).
  # principals는 "*"(모두)지만 condition이 우리 계정으로 좁힌다.
  # 같은 계정 서비스(예: 나중에 붙일 CloudWatch 알람)의 게시도 이 문장으로 허용된다.
  statement {
    actions = [
      "SNS:Subscribe",
      "SNS:SetTopicAttributes",
      "SNS:RemovePermission",
      "SNS:Publish",
      "SNS:ListSubscriptionsByTopic",
      "SNS:GetTopicAttributes",
      "SNS:DeleteTopic",
      "SNS:AddPermission"
    ]

    condition { # 토픽에 접근하는 쪽의 주인 계정 = 우리 계정일 때만
      test     = "StringEquals"
      variable = "AWS:SourceOwner"

      values = [
        data.aws_caller_identity.current.account_id
      ]
    }

    effect = "Allow"

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    resources = [
      aws_sns_topic.alerts.arn,
    ]

    sid = "__default_statement_ID"
  }

  # ② Budgets 문장: AWS Budgets 서비스가 예산 알림을 이 토픽에 게시하게 허용한다(AWS Budgets 문서의 예시).
  # principals의 type "Service"는 사람이나 역할이 아니라 AWS 서비스 자체를 가리킨다.
  # condition 2개는 "혼동된 대리인(confused deputy)" 방지다. Budgets는 모든 AWS 계정이 같이 쓰는 서비스라서,
  # 조건이 없으면 다른 계정의 예산도 우리 토픽 ARN을 적어 알림을 보낼 수 있다. 우리 계정의 예산일 때만 허용한다.
  statement {
    sid = "AWSBudgetsSNSPublishingPermissions"

    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["budgets.amazonaws.com"]
    }

    actions = ["SNS:Publish"]

    resources = [aws_sns_topic.alerts.arn]

    condition { # 알림을 보낸 예산이 속한 계정 = 우리 계정. AWS 문서의 조건 키는 aws:SourceAccount다
      test     = "StringEquals"
      variable = "AWS:SourceAccount"

      values = [
        data.aws_caller_identity.current.account_id
      ]
    }

    condition { # 보낸 쪽이 우리 계정의 예산(arn:aws:budgets::<계정ID>:...)일 때만. ArnLike라서 * 와일드카드를 쓸 수 있다
      test     = "ArnLike"
      variable = "aws:SourceArn"

      values = [
        "arn:aws:budgets::${data.aws_caller_identity.current.account_id}:*"
      ]
    }
  }

}