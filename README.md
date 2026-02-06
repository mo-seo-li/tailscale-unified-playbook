# The Tailscale Playbook: Unified Multi-Cloud Networking

본 플레이북은 현대적인 클라우드 네트워킹의 핵심인 투명한 연결과 자동화된 보안을 다룹니다. 전통적인 Bastion Host 방식의 번거로운 점프와 복잡한 VPN 설정을 배제하고, Tailscale Subnet Routing과 Terraform을 결합하여 로컬과 클라우드의 경계를 허무는 과정을 기록했습니다.

* [Part I. Demonstration Workflow: From Isolation to Seamless Access](#part-i-demonstration-workflow-from-isolation-to-seamless-access)

    * [1. Terraform 인프라 자동 배포 및 리소스 확인](#1-terraform-인프라-자동-배포-및-리소스-확인)

    * [2. SSH 접속 및 망 분리 검증](#2-ssh-접속-및-망-분리-검증)

    * [3. Tailscale Subnet Routing 승인](#3-tailscale-subnet-routing-승인)

    * [4. 직접 접속 성공 및 DB 툴(DBeaver) 연동](#4-직접-접속-성공-및-db-툴dbeaver-연동)

    * [5. Terraform 인프라 자동 삭제](#5-terraform-인프라-자동-삭제)

* [Part II. Technical Deep Dive: Architecture & Infrastructure as Code](#part-ii-technical-deep-dive-architecture--infrastructure-as-code)

    * [1. Pre-Work: Make Golden AMI Image with MySQL](#1-pre-work-make-golden-ami-image-with-mysql)

    * [2. Terraform](#2-terraform)

    * [3. Start Things Up](#3-start-things-up)

    * [4. Goodbye; World](#4-goodbye-world)

## Part I. Demonstration Workflow: From Isolation to Seamless Access

현재 시연에 사용되는 노트북은 Tailscale 가상 망에 사전에 등록된 관리 노드입니다.

이 환경을 통해 외부 접근이 차단된 AWS Private VPC 내의 인스턴스와 데이터베이스에 투명하게 접속하는 과정을 시연하겠습니다.

### 1. Terraform 인프라 자동 배포 및 리소스 확인

Terraform을 사용하여 VPC, Subnet, EC2 등 핵심 인프라 리소스를 코드 기반으로 일괄 배포합니다.

배포 완료 후 AWS 콘솔을 통해 외부 접속용 인스턴스 1개와, 보안을 위해 사설망에 완전히 격리된 DB 인스턴스 2개의 가동 상태를 확인합니다.

![A](./images/A.png)

### 2. SSH 접속 및 망 분리 검증

관리자 노드에서 Bastion Host에 접속하여 인프라 진입을 확인합니다.

Bastion을 통한 사설망 내부 진입은 가능하지만, 외부에서 사설 DB 인스턴스로 직접 접근하는 경로는 철저히 차단된 망 분리 상태를 검증합니다.

![B](./images/B.png)

### 3. Tailscale Subnet Routing 승인

매번 Bastion을 경유하는 번거로운 Hop 과정을 생략하기 위해 Tailscale Subnet Routing 기능을 활성화합니다.

관리자 콘솔에서 사설 서브넷 대역 (10.0.1.0/28)을 승인하여, 복잡한 터널링 설정 없이도 사설망으로의 직접적인 통신 경로를 확보합니다.

![C](./images/C.png)

### 4. 직접 접속 성공 및 DB 툴(DBeaver) 연동

Tailscale 활성화 이후, 이전 단계에서 실패했던 사설 DB로의 직접 접속을 다시 시도합니다.

네트워크 계층의 투명한 통합 덕분에 이제 어떠한 복잡한 설정 없이도 사설 IP만으로 SSH 접속이 가능하며, DBeaver와 같은 GUI 툴에서도 로컬 DB처럼 쾌적하게 연동되는 것을 확인할 수 있습니다.

![D](./images/D.png)

### 5. Terraform 인프라 자동 삭제

모든 시연 과정을 마쳤으므로, Terraform을 통해 구축했던 AWS 인프라 전체를 일괄 삭제합니다.

코드로 시작한 인프라를 코드로 깔끔하게 정리함으로써 자원 관리의 효율성을 높이고, 불필요한 비용 발생을 원천 차단하며 시연을 마무리합니다.

![E](./images/E.png)

## Part II. Technical Deep Dive: Architecture & Infrastructure as Code

두 번째 파트에서는 시연에 사용된 인프라가 어떻게 설계되고 구현되었는지 상세히 파고듭니다. 단순히 서버를 띄우는 것이 아니라, Golden AMI 전략을 통한 불변 인프라(Immutable Infrastructure) 구축 과정과, 테라폼을 이용한 네트워크 오케스트레이션의 핵심 로직을 분석합니다.

### 1. Pre-Work: Make Golden AMI Image with MySQL

#### 1.1 Running Base Instance

* **AMI:** Ubuntu Server 24.04 LTS (HVM) SSD Volume Type

* **키 페어(로그인):** SSH 접속용 키 페어 선택

* **퍼블릭 IP 자동 할당:** 활성화

* **보안 그룹:** 관리자 IP에 대해 SSH(22) 허용

#### 1.2 Package Installation

```Bash
# 시스템 최신화 및 MySQL 설치
sudo apt-get update && sudo apt-get upgrade -y
sudo apt-get install -y mysql-server netcat-openbsd nano
```

#### 1.3 Service Configuration

##### 1. 네트워크 바인딩: 외부 접속 허용을 위해 127.0.0.1을 0.0.0.0으로 변경

```Bash
# 설정 파일 수정 (localhost -> 0.0.0.0)
sudo sed -i "s/bind-address.*/bind-address = 0.0.0.0/" /etc/mysql/mysql.conf.d/mysqld.cnf
# 서비스 재시작
sudo systemctl restart mysql
```

##### 2. MySQL 계정 생성

```Bash
sudo mysql -u root
```

```SQL
-- MySQL 접속 후 실행
CREATE USER 'user01'@'%' IDENTIFIED BY 'user01';
GRANT ALL PRIVILEGES ON *.* TO 'user01'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
exit;
```

#### 1.4 System Cleanup

```Bash
sudo rm -rf /var/log/mysql/*.log
history -c && exit
```

#### 1.5 Generate AMI

* **경로:** [작업] -> [이미지 및 템플릿] -> [이미지 생성]

* **이미지 이름:** fisa-mysql-ami-v1 (Terraform 필터와 일치 필수)

* **상태 확인:** Available 확인 후 원본 인스턴스는 즉시 종료하여 비용을 절감

### 2. Terraform

#### 2.1 `variables.tf`

* **Tailscale API Key**

* **ADMIN_IP**

#### 2.2 `provider.tf`

* **Tokyo, Japan: ap-northeast-1**

#### 2.3 `network.tf`

* **VPC:** 10.0.0.0/16

* **IGW (Internet Gateway)**

* **Subnets**

    * **Public (10.0.0.0/28):** Bastion 배치 및 외부 중계 구역

    * **Private (10.0.1.0/28):** 인터넷이 차단된 순수 데이터 구역

#### 2.4 `security.tf`

* **Bastion Instance SG**

    * **Ingress:**
    
        * **Tailscale:** 0.0.0.0/0 -> 41641/UDP

        * **SSH:** ADMIN_IP -> 22/TCP

    * **Egress:** ANY → IGW - 외부 통신 허용

* **DB Instance SG**

    * **Ingress:**
        
        * **MySQL:** BASTION_SG → 3306/TCP

        * **SSH:** BASTION_SG → 22/TCP

    * **Egress:** ANY → PRIVATE_ROUTE - 응답 트래픽 전송

#### 2.5 `compute.tf`

* **Bastion Host (The Subnet Router)**

    * **Route Advertisement:** Tailscale, Private Subnet (10.0.1.0/28) 전파

    * **Network Bypass:** **EXPLICITLY DISABLE Source/Destination Check**

    * **Subnet Routing:** 커널 수준의 IP Forwarding을 통한 L3 라우팅 구현

* **DB Host**

    * **Golden AMI:** 사전 생성한 이미지 기반의 인스턴스

    * **Immutable Logic:** 부팅 즉시 서비스가 가동

#### 2.6 `output.tf`

* **Bastion Public IP:** 외부에서 관리자가 1차적으로 접근할 지점

* **DB Private IPs:** 외부와 격리된 사설 대역 내 실제 데이터 서버 주소

* **Connection Guide:** Bastion을 거쳐 사설 IP로 직접 통신 가능

### 3. Start Things Up

#### 3.1 Terraform Deployment

```Bash
terraform init
terraform apply
```

```Bash
Apply complete! Resources: 14 added, 0 changed, 0 destroyed.

Outputs:

bastion_public_ip = "<REDACTED>.236.248"
db_private_ips = [
  "10.0.1.14",
  "10.0.1.5",
]
```

#### 3.2 Tailscale Subnet Approval

![01](./images/01.png)

![02](./images/02.png)

![03](./images/03.png)

#### 3.3 Testing SSH

##### 1. ADMIN_IP -> Bastion Host

```Bash
ssh-add -K ./Desktop/vpn-node.pem
ssh -A ubuntu@<REDACTED>.236.248
```

```Bash
Last login: Wed Jan 28 13:11:11 2026 from ADMIN_IP
ubuntu@ip-10-0-0-6:~$
```

##### 2. Bastion Host -> DB Host (10.0.1.14)

```Bash
ssh ubuntu@10.0.1.14
```

```Bash
Last login: Wed Jan 28 13:11:11 2026 from ADMIN_IP
ubuntu@ip-10-0-1-14:~$
```

##### 3. ADMIN_IP -> DB Host (10.0.1.5)

```Bash
ssh ubuntu@10.0.1.5 -i ./Desktop/vpn-node.pem
```

```Bash
Last login: Wed Jan 28 13:11:11 2026 from ADMIN_IP
ubuntu@ip-10-0-1-5:~$
```

#### 3.4 DBeaver Connection

![04](./images/04.png)

![05](./images/05.png)

### 4. Goodbye; World

```Bash
terraform destroy
```

```Bash
Destroy complete! Resources: 14 destroyed.
```