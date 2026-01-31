# ==========================================
# 1. 공인 영역 보안 설정 (Public Security)
# ==========================================

# 외부 접점인 Bastion 호스트를 보호하기 위한 보안 그룹입니다.
resource "aws_security_group" "bastion_sg" {
  name   = "vpn-bastion-sg"
  vpc_id = aws_vpc.main.id

  # Tailscale 터널링 통신을 위한 포트를 허용합니다.
  ingress {
    from_port   = 41641
    to_port     = 41641
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # 지정된 관리자 IP에 대해서만 원격 제어(SSH)를 허용합니다.
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.admin_ip]
  }

  # 외부로 나가는 모든 트래픽을 허용합니다.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ==========================================
# 2. 사설 영역 보안 설정 (Private Security)
# ==========================================

# 내부 데이터베이스 서버를 보호하며, 오직 Bastion을 통한 접근만 허용합니다.
resource "aws_security_group" "internal_sg" {
  name   = "vpn-internal-sg"
  vpc_id = aws_vpc.main.id

  # Bastion 보안 그룹을 통과한 트래픽에 대해서만 MySQL 접속을 허용합니다.
  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  # Bastion 보안 그룹을 통한 내부망 관리용 SSH 접속을 허용합니다.
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  # 아웃바운드 트래픽은 기본 설정을 따릅니다.
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ==========================================
# 3. 네트워크 접근 제어 (Network ACL)
# ==========================================

# 서브넷 단위의 무상태(Stateless) 방화벽 설정을 통해 이중 보안을 구현합니다.
resource "aws_network_acl" "private_nacl" {
  vpc_id     = aws_vpc.main.id
  subnet_ids = [aws_subnet.private.id]

  # 관리 및 서비스 운영을 위한 필수 포트만 개방합니다.
  ingress {
    protocol   = "tcp"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 22
    to_port    = 22
  }

  ingress {
    protocol   = "tcp"
    rule_no    = 110
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 3306
    to_port    = 3306
  }

  # 응답 패킷 전송을 위한 임시 포트(Ephemeral Ports) 범위를 허용합니다.
  ingress {
    protocol   = "tcp"
    rule_no    = 130
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  # 아웃바운드 트래픽은 전체 허용하여 통신의 연속성을 보장합니다.
  egress {
    protocol   = "-1"
    rule_no    = 100
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }
}