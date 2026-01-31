# ==========================================
# 1. 외부 접근 포인트 (Public Access)
# ==========================================

# 관리자가 Tailscale 설정 및 내부망 관리를 위해 접속할 Bastion 호스트의 공인 IP입니다.
output "bastion_public_ip" {
  description = "Bastion 호스트의 공인 IP 주소입니다. SSH 접속 시 사용됩니다."
  value       = aws_instance.bastion.public_ip
}

# ==========================================
# 2. 내부 자원 식별 (Internal Resources)
# ==========================================

# 사설 서브넷에 배치되어 Bastion을 통해서만 접근 가능한 DB 서버들의 사설 IP 목록입니다.
output "db_private_ips" {
  description = "사설 서브넷에 격리된 MySQL DB 서버들의 사설 IP 주소 목록입니다."
  value       = aws_instance.db_server[*].private_ip
}