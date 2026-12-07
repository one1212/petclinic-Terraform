# 이미 있는 것을 "조회"만 한다 (만들지 않음)

# AMI: Canonical 공식 Ubuntu 24.04 (SSM Agent 기본 설치)
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }
}

# VPC: 기본 VPC (수업 방식)
data "aws_vpc" "default" {
  default = true
}

# 서브넷: 기본 VPC 의 ap-northeast-2a 기본 서브넷
data "aws_subnets" "default_2a" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "availability-zone"
    values = ["ap-northeast-2a"]
  }

  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

data "aws_region" "current" {}
