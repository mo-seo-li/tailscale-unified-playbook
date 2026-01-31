# ==========================================
# 1. 커스텀 이미지 데이터 소스 (Custom AMI)
# ==========================================

# 사용자가 직접 생성한 MySQL 및 기본 환경 설정이 완료된 AMI를 검색합니다.
data "aws_ami" "mysql_golden_image" {
  most_recent = true
  owners      = ["self"] # 사용자의 AWS 계정에서 생성된 이미지만을 대상으로 합니다.

  filter {
    name   = "name"
    # 생성하신 AMI의 이름 규칙(예: fisa-mysql-ami-20260128)에 맞춰 검색합니다.
    values = ["fisa-mysql-ami-*"] 
  }
}

# ==========================================
# 2. 공인 영역 인스턴스 (Bastion Host)
# ==========================================

# 외부 네트워크와의 접점이자 사설망 관리를 위한 중계 서버입니다.
resource "aws_instance" "bastion" {
  ami                    = data.aws_ami.mysql_golden_image.id
  instance_type          = "t3.micro"
  key_name               = "vpn-node" # 사전에 등록된 SSH 키 페어를 사용합니다.
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.bastion_sg.id]

  # 인스턴스가 패킷의 최종 목적지가 아니더라도 통과시킬 수 있게 합니다.
  source_dest_check = false

  # Tailscale 연동을 통해 외부 관리자가 보안 터널을 통해 접속할 수 있도록 설정합니다.
  user_data = <<-EOF
              #!/bin/bash
              # 1. 커널 레벨에서 IP 포워딩 허용 (Subnet Routing 필수 설정)
              echo "net.ipv4.ip_forward = 1" | sudo tee -a /etc/sysctl.conf
              sudo sysctl -p

              # 2. Tailscale 설치
              curl -fsSL https://tailscale.com/install.sh | sh

              # 3. Subnet Router 기능 활성화와 함께 인증
              # --advertise-routes에 우리가 정의한 Private Subnet 대역을 넣어줍니다.
              tailscale up --authkey=${var.tailscale_auth_key} --advertise-routes=10.0.1.0/28
              EOF

  tags = { Name = "vpn-bastion" }
}

# ==========================================
# 3. 사설 영역 인스턴스 (Database Servers)
# ==========================================

# 외부 인터넷이 차단된 폐쇄망 환경에서 구동되는 핵심 데이터베이스 서버입니다.
resource "aws_instance" "db_server" {
  count                  = 2 # 가용성 확보 및 클러스터 구성을 위해 2대의 서버를 배포합니다.
  ami                    = data.aws_ami.mysql_golden_image.id
  instance_type          = "t3.micro"
  key_name               = "vpn-node"
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.internal_sg.id]

  # 골든 이미지 전략에 따라 설치 과정은 생략하며, 네트워크 바인딩 설정 및 서비스 기동만 수행합니다.
  user_data = <<-EOF
              #!/bin/bash
              # MySQL 외부 접속 허용을 위한 설정 업데이트 (localhost -> 0.0.0.0)
              sed -i "s/bind-address.*/bind-address = 0.0.0.0/" /etc/mysql/mysql.conf.d/mysqld.cnf
              
              # 변경된 설정을 적용하기 위해 서비스를 재시작합니다.
              systemctl restart mysql
              EOF

  tags = { Name = "vpn-db-${count.index + 1}" }
}