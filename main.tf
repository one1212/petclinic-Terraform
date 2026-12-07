# 보안 그룹: 서비스 포트만 연다. SSH(22)는 열지 않음 → 접속은 SSM 으로
resource "aws_security_group" "web" {
  name        = local.name.sg
  description = "petclinic app server - service port only (no SSH)"
  vpc_id      = local.vpc_id

  tags = {
    Name = local.name.sg
  }
}

# 인바운드: 허용한 IP 대역 → 서비스 포트 (대역마다 규칙 1개)
resource "aws_vpc_security_group_ingress_rule" "web_app" {
  for_each = toset(var.allowed_cidrs)

  security_group_id = aws_security_group.web.id
  description       = "petclinic web"
  ip_protocol       = "tcp"
  from_port         = var.app_port
  to_port           = var.app_port
  cidr_ipv4         = each.value
}

# 아웃바운드: 전체 허용 (apt · git · Docker Hub · SSM 엔드포인트로 나가야 함)
resource "aws_vpc_security_group_egress_rule" "web_all" {
  security_group_id = aws_security_group.web.id
  description       = "all outbound"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# 애플리케이션 서버 1대 (키 페어 없음)
resource "aws_instance" "app" {
  ami           = data.aws_ami.ubuntu.id
  instance_type = var.instance_type

  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true

  iam_instance_profile = aws_iam_instance_profile.ec2_ssm.name

  # IMDSv2 만 허용 (메타데이터 탈취 방지)
  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size
    encrypted   = true
  }

  tags = {
    Name = local.name.instance
  }
}
