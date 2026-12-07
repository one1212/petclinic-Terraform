# Terraform 전환 — 단계 ① EC2 + IAM(SSM)

콘솔로 만들었던 펫클리닉 인프라를 Terraform 코드로 옮긴다. 이 폴더는 단계 ①: 기본 VPC 에 애플리케이션 서버 1대를 만들고, SSH 없이 SSM 으로 접속한다.

## 파일 구성

| 파일 | 내용 |
| --- | --- |
| `providers.tf` | Terraform `>= 1.17.0`, AWS Provider `~> 6.0`, 리전 `ap-northeast-2`, `default_tags` (Organization · Project · ManagedBy) |
| `locals.tf` | `org` · `project` · `namespace`, 이름 규칙 `{namespace}-{유형}-{이름}` |
| `variables.tf` | `instance_type` · `app_port` · `allowed_cidrs` · `root_volume_size` (모두 `type` + `validation`) |
| `datasources.tf` | AMI(Ubuntu 24.04), 기본 VPC, 2a 기본 서브넷, 리전 |
| `iam.tf` | 신뢰 정책(`aws_iam_policy_document`), 역할, `AmazonSSMManagedInstanceCore` 연결, 인스턴스 프로파일 |
| `main.tf` | 보안 그룹(서비스 포트만, SSH 없음) + 규칙, EC2 1대 |
| `outputs.tf` | 인스턴스 ID · 공인 IP · 접속 주소 · SSM 명령을 객체로 출력 |

만들어지는 이름: `petclinic-sg-web`, `petclinic-role-ec2-ssm`, `petclinic-profile-ec2-ssm`, `petclinic-ec2-app`

---

## 리소스 대응표

중간 프로젝트(캡스톤 ③ EC2 kubeadm, ④ EKS + RDS)에서 **콘솔로 만든 리소스 전체**와 대응하는 Terraform 리소스 유형.

- **★ 표시**: 콘솔에서는 한 화면(또는 다른 리소스의 설정 하나)으로 끝나지만 Terraform 에서는 **별도 리소스**인 항목
- **전환 단계**: ① EC2 + IAM(SSM) · ② 네트워크(VPC) · ③ kubeadm 클러스터 · ④ 컨테이너 레지스트리 · 데이터베이스 · ⑤ EKS

### 단계 ① — 이번 코드 (기본 VPC)

| 콘솔에서 한 일 | Terraform 리소스 유형 | 비고 |
| --- | --- | --- |
| AMI 고르기 | `data "aws_ami"` | 조회만 (data source) |
| 기본 VPC · 서브넷 고르기 | `data "aws_vpc"`, `data "aws_subnets"` | 조회만 |
| IAM 역할 만들기 (사용 사례 EC2) | `aws_iam_role` | 신뢰 정책은 `data "aws_iam_policy_document"` |
| └ 권한 정책 체크 | ★ `aws_iam_role_policy_attachment` | 콘솔은 역할 화면의 체크박스 |
| └ (자동) 인스턴스 프로파일 | ★ `aws_iam_instance_profile` | 콘솔은 EC2 용 역할을 만들면 같은 이름으로 자동 생성 |
| 보안 그룹 만들기 | `aws_security_group` | |
| └ 인바운드 규칙 | ★ `aws_vpc_security_group_ingress_rule` | 규칙 1줄 = 리소스 1개 |
| └ 아웃바운드 규칙 (기본 전체 허용) | ★ `aws_vpc_security_group_egress_rule` | Terraform 은 기본 규칙을 지우므로 직접 선언 |
| EC2 인스턴스 시작 | `aws_instance` | 키 페어 대신 `iam_instance_profile` (SSM 접속) |

### 단계 ② ~ ⑤ — 중간 프로젝트 콘솔 리소스

| 출처 | 콘솔 리소스 (이름) | Terraform 리소스 유형 | 단계 |
| --- | --- | --- | --- |
| ③ kubeadm | VPC `k8s-core-cluster-vpc` | `aws_vpc` | ② |
| ③ kubeadm | 서브넷 `…-subnet-public-a` | `aws_subnet` | ② |
| ③ kubeadm | └ 서브넷 설정 편집: 퍼블릭 IP 자동 할당 | `aws_subnet` 의 `map_public_ip_on_launch` 인수 | ② |
| ③ kubeadm | 인터넷 게이트웨이 `k8s-core-cluster-igw` | `aws_internet_gateway` | ② |
| ③ kubeadm | └ VPC에 연결 | `aws_internet_gateway` 의 `vpc_id` 인수 | ② |
| ③ kubeadm | 라우팅 테이블 | `aws_route_table` | ② |
| ③ kubeadm | └ 라우팅 편집: `0.0.0.0/0 → IGW` | ★ `aws_route` | ② |
| ③ kubeadm | └ 서브넷 연결 편집 | ★ `aws_route_table_association` | ② |
| ③ kubeadm | 보안 그룹 `k8s-sg` | `aws_security_group` | ③ |
| ③ kubeadm | └ 인바운드 규칙 10개 (6443 · 10250 · NodePort · IP 프로토콜 4 …) | ★ `aws_vpc_security_group_ingress_rule` × 10 | ③ |
| ③ kubeadm | └ 아웃바운드 전체 허용 | ★ `aws_vpc_security_group_egress_rule` | ③ |
| ③ kubeadm | 키 페어 `k8s-key` | `aws_key_pair` | ③ (SSM 으로 대체 → 만들지 않음) |
| ③ kubeadm | EC2 3대 (master · worker1 · worker2) | `aws_instance` (`for_each` 3개) | ③ |
| ④ EKS | VPC `petclinic-vpc` ("VPC 등" 마법사) | `aws_vpc` | ② |
| ④ EKS | └ 서브넷 4개 (퍼블릭 2 · 프라이빗 2) | ★ `aws_subnet` × 4 | ② |
| ④ EKS | └ 서브넷 태그 `kubernetes.io/role/elb` 등 | `aws_subnet` 의 `tags` 인수 | ② |
| ④ EKS | └ 인터넷 게이트웨이 `petclinic-igw` | ★ `aws_internet_gateway` | ② |
| ④ EKS | └ NAT 게이트웨이 | ★ `aws_nat_gateway` | ② |
| ④ EKS | └ 탄력적 IP (NAT 용) | ★ `aws_eip` | ② |
| ④ EKS | └ 라우팅 테이블 3개 (public · private1 · private2) | ★ `aws_route_table` × 3 | ② |
| ④ EKS | └ 라우트 (`→ IGW`, `→ NAT`) | ★ `aws_route` × 3 | ② |
| ④ EKS | └ 서브넷 연결 4개 | ★ `aws_route_table_association` × 4 | ② |
| ④ EKS | ECR 리포지토리 `tomcat-backend` · `apache-backend` (Immutable) | `aws_ecr_repository` × 2 | ④ |
| ④ EKS | RDS 보안 그룹 `petclinic-rds-sg` | `aws_security_group` | ④ |
| ④ EKS | └ 인바운드 3306, 소스 = EKS 클러스터 보안 그룹 | ★ `aws_vpc_security_group_ingress_rule` (`referenced_security_group_id`) | ④ |
| ④ EKS | DB 서브넷 그룹 `petclinic-db-subnet` | `aws_db_subnet_group` | ④ |
| ④ EKS | 파라미터 그룹 `petclinic-mysql84` (utf8mb4 · Asia/Seoul) | `aws_db_parameter_group` (`parameter` 블록 3개) | ④ |
| ④ EKS | RDS `petclinic-db` (MySQL 8.4) | `aws_db_instance` | ④ |
| ④ EKS | IAM 역할 `petclinic-eks-cluster-role` | `aws_iam_role` + `data "aws_iam_policy_document"` | ⑤ |
| ④ EKS | └ 정책 `AmazonEKSClusterPolicy` | ★ `aws_iam_role_policy_attachment` | ⑤ |
| ④ EKS | IAM 역할 `petclinic-eks-node-role` | `aws_iam_role` | ⑤ |
| ④ EKS | └ 정책 3개 (WorkerNode · CNI · ECR ReadOnly) | ★ `aws_iam_role_policy_attachment` × 3 | ⑤ |
| ④ EKS | IAM 역할 `AmazonEKSPodIdentityAmazonEBSCSIRole` | `aws_iam_role` | ⑤ |
| ④ EKS | └ 정책 `AmazonEBSCSIDriverPolicyV2` | ★ `aws_iam_role_policy_attachment` | ⑤ |
| ④ EKS | EKS 클러스터 `petclinic-eks` | `aws_eks_cluster` | ⑤ |
| ④ EKS | └ 클러스터 관리자 액세스 허용 | ★ `aws_eks_access_entry` + `aws_eks_access_policy_association` | ⑤ |
| ④ EKS | └ 추가 기능 7개 (vpc-cni · coredns · kube-proxy · pod-identity-agent · ebs-csi · metrics-server · node-monitoring) | ★ `aws_eks_addon` × 7 | ⑤ |
| ④ EKS | └ EBS CSI 의 Pod Identity 연결 | ★ `aws_eks_pod_identity_association` | ⑤ |
| ④ EKS | 노드 그룹 (t3.medium × 2, 프라이빗) | `aws_eks_node_group` | ⑤ |

**Terraform 으로 만들지 않는 것**

| 리소스 | 이유 |
| --- | --- |
| EKS 클러스터 보안 그룹 | EKS 가 자동 생성 → `aws_eks_cluster` 속성 `vpc_config[0].cluster_security_group_id` 로 참조만 |
| 노드 그룹의 시작 템플릿 · Auto Scaling 그룹 | `aws_eks_node_group` 이 자동 생성 · 관리 |
| NLB, EBS 볼륨(PVC) | Kubernetes(`Service type LoadBalancer`, StorageClass)가 생성 → kubectl 로 관리 |
| Namespace · ConfigMap · Secret · Deployment 등 | Kubernetes 리소스 → `k8s/` 매니페스트 유지 |

---

## 실행 순서

### 1. 준비

```bash
cd ~/petclinic-Terraform
cp terraform.tfvars.example terraform.tfvars   # allowed_cidrs 에 내 공인 IP/32
curl -s https://checkip.amazonaws.com          # 내 공인 IP 확인
```

### 2. 적용 (캡처: plan 요약 줄, apply 후 output)

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan        # 마지막 줄 "Plan: N to add, 0 to change, 0 to destroy." 캡처
terraform apply
terraform output      # app · sg · iam 캡처
```

### 3. SSM 접속 (캡처: 세션 화면)

EC2 콘솔 → 인스턴스 `petclinic-ec2-app` → **연결** → **Session Manager** 탭 → **연결**.
(apply 직후에는 SSM 등록까지 1~2분 걸림. 또는 `terraform output` 의 `ssm_command` — Session Manager 플러그인 필요)

```bash
whoami; hostname -I     # ssm-user, 사설 IP → SSH 없이 접속됨
```

### 4. 애플리케이션 수동 설치 · 실행 (SSM 세션 안에서)

```bash
sudo apt-get update && sudo apt-get install -y docker.io docker-compose-v2 git
```

```bash
cd ~ && git clone https://github.com/one1212/docker-petclinic.git && cd docker-petclinic
```

```bash
cp .env.example .env && for k in DB_ROOT_PASSWORD DB_APP_PASSWORD ADMIN_PASSWORD; do sed -i "s|^$k=.*|$k=$(openssl rand -hex 12)|" .env; done && sed -i 's|^ADMIN_USER=.*|ADMIN_USER=admin|' .env && sed 's/=.*/=****/' .env
```

```bash
sudo docker compose up -d --build     # 처음은 Maven 빌드로 5~10분
```

```bash
sudo docker compose ps && curl -s http://localhost:8088/api/health
```

### 5. 접속 확인 (캡처: 브라우저)

`terraform output` 의 `url` (예: `http://<공인IP>:8088`) 을 브라우저로 연다 → `/`, `/petclinic/`, 예약 등록.

### 6. 정리

```bash
terraform destroy
```

---

## 제출 체크

- [ ] 대응표 (위 표) → 최종 문서 「리소스 대응표」 절
- [ ] `Plan: N to add, …` 줄 캡처
- [ ] `terraform output` 캡처
- [ ] SSM 세션 화면 캡처
- [ ] 브라우저 접속 화면 캡처 (주소창 포함)
- [ ] 단계 ① 코드 커밋
