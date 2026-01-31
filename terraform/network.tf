# ==========================================
# 1. 공통 기반 시설 (Common Base)
# ==========================================

# 전체 가상 네트워크의 토대가 되는 VPC를 생성합니다.
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "vpn-seminar-vpc" }
}

# 외부 인터넷과의 통신을 위한 관문인 인터넷 게이트웨이(IGW)입니다.
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
}

# ==========================================
# 2. 공인 영역 정의 (Public Infrastructure)
# ==========================================

# Bastion 호스트가 배치되어 외부 중계 역할을 수행하는 서브넷입니다.
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.0.0/28"
  map_public_ip_on_launch = true # 외부 접속을 위해 공인 IP를 자동 할당합니다.
  tags                    = { Name = "vpn-public-subnet" }
}

# 공인 서브넷을 인터넷 게이트웨이(IGW)와 연결하는 라우팅 테이블입니다.
resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0" # 모든 외부 트래픽을 IGW로 라우팅합니다.
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public_rt.id
}

# ==========================================
# 3. 사설 영역 정의 (Private Infrastructure)
# ==========================================

# 외부와 완전히 격리된 환경에서 데이터베이스가 안전하게 운용되는 서브넷입니다.
resource "aws_subnet" "private" {
  vpc_id     = aws_vpc.main.id
  cidr_block = "10.0.1.0/28"
  tags       = { Name = "vpn-private-subnet" }
}

# 외부 인터넷과의 모든 직접/간접 연결이 차단된 폐쇄형 라우팅 테이블입니다.
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "vpn-private-rt" }
}

resource "aws_route_table_association" "private_assoc" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private_rt.id
}