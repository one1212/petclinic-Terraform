# EC2 가 SSM 에 등록되도록 하는 역할
#   콘솔: 역할 만들기 한 화면 (신뢰 정책 + 정책 연결 + 인스턴스 프로파일 자동 생성)
#   Terraform: 신뢰 정책 문서 / 역할 / 정책 연결 / 인스턴스 프로파일 = 4개로 나뉨

# 신뢰 정책: "EC2 서비스가 이 역할을 맡을 수 있다"
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# AWS 관리형 정책 (ARN 을 직접 쓰지 않고 이름으로 조회)
data "aws_iam_policy" "ssm_core" {
  name = "AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role" "ec2_ssm" {
  name               = local.name.role
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json

  tags = {
    Name = local.name.role
  }
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_core" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = data.aws_iam_policy.ssm_core.arn
}

# EC2 에는 역할을 직접 못 붙이고, 역할을 담은 인스턴스 프로파일을 붙인다
resource "aws_iam_instance_profile" "ec2_ssm" {
  name = local.name.profile
  role = aws_iam_role.ec2_ssm.name

  tags = {
    Name = local.name.profile
  }
}
