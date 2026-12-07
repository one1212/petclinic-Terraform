variable "instance_type" {
  description = "애플리케이션 서버 유형 (DB · WAS · WEB 컨테이너 3개 + Maven 빌드 → 2GB 이상)"
  type        = string
  default     = "t3.medium"

  validation {
    condition     = contains(["t3.small", "t3.medium", "t3.large"], var.instance_type)
    error_message = "instance_type 은 t3.small, t3.medium, t3.large 중 하나여야 합니다."
  }
}

variable "app_port" {
  description = "밖에서 접속하는 서비스 포트 (docker compose 의 WEB 공개 포트)"
  type        = number
  default     = 8088

  validation {
    condition     = var.app_port >= 1024 && var.app_port <= 65535 && floor(var.app_port) == var.app_port
    error_message = "app_port 는 1024 ~ 65535 사이의 정수여야 합니다 (22 같은 관리 포트는 열지 않음)."
  }
}

variable "allowed_cidrs" {
  description = "서비스 포트에 접속을 허용할 IP 대역 (예: [\"내공인IP/32\"])"
  type        = list(string)

  validation {
    condition     = length(var.allowed_cidrs) > 0 && alltrue([for c in var.allowed_cidrs : can(cidrhost(c, 0))])
    error_message = "allowed_cidrs 에는 1.2.3.4/32 같은 올바른 CIDR 을 1개 이상 넣어야 합니다."
  }
}

variable "root_volume_size" {
  description = "루트 디스크 크기(GB). 이미지 빌드 · MySQL 데이터 용"
  type        = number
  default     = 20

  validation {
    condition     = var.root_volume_size >= 10 && var.root_volume_size <= 50
    error_message = "root_volume_size 는 10 ~ 50(GB) 사이여야 합니다."
  }
}
