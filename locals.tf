locals {
  org     = "tf-core"
  project = "petclinic"

  # 리소스 이름 접두어. 과제 규칙: tf-core 는 넣지 않는다 → petclinic-sg-web
  namespace = local.project

  # 이름 규칙: {namespace}-{유형}-{이름}
  name = {
    sg       = "${local.namespace}-sg-web"
    role     = "${local.namespace}-role-ec2-ssm"
    profile  = "${local.namespace}-profile-ec2-ssm"
    instance = "${local.namespace}-ec2-app"
  }

  # 기본 VPC 의 2a 서브넷 하나에 서버를 둔다 (퍼블릭 IP 자동 할당 서브넷)
  vpc_id    = data.aws_vpc.default.id
  subnet_id = data.aws_subnets.default_2a.ids[0]
}
