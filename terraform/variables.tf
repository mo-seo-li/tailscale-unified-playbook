# ==========================================
# 1. 인증 및 자동화 변수 (Automation)
# ==========================================

variable "tailscale_auth_key" {
  description = "Tailscale 네트워크에 Bastion을 자동 등록하기 위한 일회성 인증 키입니다."
  type        = string
  sensitive   = true # 테라폼 로그 및 상태 파일에서 값이 노출되지 않도록 보호합니다.
}

# ==========================================
# 2. 접근 제어 및 보안 변수 (Security)
# ==========================================

variable "admin_ip" {
  description = "Bastion 호스트에 SSH로 원격 접속할 수 있는 관리자의 공인 IP 주소입니다. (화이트리스트 방식)"
  type        = string
  default     = "0.0.0.0/0"
  # default     = "39.115.172.182/32"
}