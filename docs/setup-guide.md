# 인프라 구축 가이드

AWS 콘솔에서 이 저장소의 아키텍처를 그대로 만드는 순서다.
모든 작업은 **서울 리전(ap-northeast-2)** 에서, **IAM 사용자 `b3-1-lab-user`** 로 로그인해 수행한다.

> 표기: `<...>` 는 본인 환경 값으로 바꿔 넣는 자리다.

## 리소스 명세

| 리소스 | 이름(Name 태그) | 설정 |
| --- | --- | --- |
| VPC | `b3-1-vpc` | IPv4 CIDR `10.0.0.0/16` |
| Public Subnet | `b3-1-public-subnet` | `10.0.1.0/24`, AZ `ap-northeast-2a`, 퍼블릭 IPv4 자동 할당 ON |
| Internet Gateway | `b3-1-igw` | `b3-1-vpc` 에 연결 |
| Route Table | `b3-1-public-rt` | `0.0.0.0/0 → b3-1-igw`, 서브넷에 연결 |
| Security Group | `b3-1-web-sg` | 인바운드 80 ← `0.0.0.0/0`, 22 ← `<내 IP>/32` |
| Key Pair | `b3-1-key` | ED25519 또는 RSA, `.pem` |
| EC2 | `b3-1-web` | t3.micro(또는 t2.micro), Ubuntu Server LTS, gp3 8GiB |

생성한 리소스 ID는 [정리 체크리스트](./cleanup-checklist.md)의 추적표에 바로 적어 둔다. 만든 시점부터 "정리 대상"이다.

---

## 0. IAM 사용자 준비 (계정당 1회)

1. IAM → 정책 → 정책 생성 → JSON 탭에 [`iam/b3-1-lab-least-privilege.json`](../iam/b3-1-lab-least-privilege.json) 내용을 붙여넣고 이름을 `b3-1-lab-least-privilege` 로 저장한다.
2. IAM → 사용자 → 사용자 생성 → 이름 `b3-1-lab-user`, "AWS Management Console 액세스 제공" 체크.
3. 권한 설정에서 "직접 정책 연결" → `b3-1-lab-least-privilege` **하나만** 연결한다. `AdministratorAccess` 는 연결하지 않는다.
4. 가능하면 MFA를 등록한다. 액세스 키는 만들지 않는다(콘솔만 사용).
5. 로그아웃 후 `b3-1-lab-user` 로 다시 로그인하고, 우측 상단 리전을 **아시아 태평양(서울)** 로 맞춘다.

확인: S3 콘솔을 열었을 때 권한 오류가 나오면 정상이다(실습과 무관한 서비스는 막혀 있어야 한다).

## 1. VPC 생성

VPC → VPC 생성 → **"VPC만"** 선택 (구성 요소를 하나씩 직접 만들기 위해 "VPC 등"은 쓰지 않는다).

- 이름: `b3-1-vpc`
- IPv4 CIDR: `10.0.0.0/16`

## 2. Public Subnet 생성

VPC → 서브넷 → 서브넷 생성.

- VPC: `b3-1-vpc`
- 이름: `b3-1-public-subnet`
- 가용 영역: `ap-northeast-2a`
- IPv4 CIDR: `10.0.1.0/24`

생성 후 서브넷 선택 → 작업 → 서브넷 설정 편집 → **"퍼블릭 IPv4 주소 자동 할당 활성화"** 체크.

## 3. Internet Gateway 생성 및 연결

VPC → 인터넷 게이트웨이 → 인터넷 게이트웨이 생성 → 이름 `b3-1-igw`.
생성 후 작업 → **VPC에 연결** → `b3-1-vpc`.

상태가 `Attached` 인지 확인한다. IGW는 만들기만 해서는 아무 역할도 하지 않는다.

## 4. Route Table 생성 및 연결

VPC → 라우팅 테이블 → 라우팅 테이블 생성 → 이름 `b3-1-public-rt`, VPC `b3-1-vpc`.

1. 라우팅 탭 → 라우팅 편집 → 라우팅 추가: 대상 `0.0.0.0/0`, 대상(Target) **인터넷 게이트웨이 `b3-1-igw`**.
2. 서브넷 연결 탭 → 서브넷 연결 편집 → `b3-1-public-subnet` 체크.

최종 라우팅:

| 대상(Destination) | 대상(Target) |
| --- | --- |
| `10.0.0.0/16` | local |
| `0.0.0.0/0` | `igw-...` (`b3-1-igw`) |

서브넷이 "퍼블릭"인 이유는 이름이 아니라 이 `0.0.0.0/0 → IGW` 경로가 연결되어 있기 때문이다.

## 5. Security Group 생성

먼저 내 공인 IP를 확인한다(PC에서 실행).

```powershell
curl.exe https://checkip.amazonaws.com
```

VPC → 보안 그룹 → 보안 그룹 생성.

- 이름: `b3-1-web-sg`, 설명: `b3-1 web server`, VPC: `b3-1-vpc`
- 인바운드 규칙

| 유형 | 프로토콜 | 포트 | 소스 | 설명 |
| --- | --- | --- | --- | --- |
| HTTP | TCP | 80 | `0.0.0.0/0` | web |
| SSH | TCP | 22 | `<내 IP>/32` ("내 IP" 선택) | admin only |

- 아웃바운드 규칙: 기본값(전체 허용) 유지

금지: `0.0.0.0/0` 에 "모든 트래픽" 또는 `0-65535` 를 여는 규칙, SSH를 `0.0.0.0/0` 으로 여는 규칙.

## 6. EC2 인스턴스 시작

EC2 → 인스턴스 → 인스턴스 시작.

- 이름: `b3-1-web`
- AMI: Ubuntu Server LTS (프리 티어 사용 가능 표시 확인)
- 인스턴스 유형: `t3.micro` (또는 `t2.micro`)
- 키 페어: 새 키 페어 생성 → `b3-1-key`, `.pem` → 다운로드한 파일을 `C:\Users\<사용자>\.ssh\` 로 옮긴다. **재발급이 안 되므로 잃어버리면 안 되고, 저장소에 커밋해서도 안 된다.**
- 네트워크 설정 → 편집
  - VPC: `b3-1-vpc`, 서브넷: `b3-1-public-subnet`
  - 퍼블릭 IP 자동 할당: 활성화
  - 방화벽: **기존 보안 그룹 선택** → `b3-1-web-sg`
- 스토리지: 8GiB gp3

인스턴스 상태가 `실행 중`, 상태 검사가 통과될 때까지 기다린 뒤 **퍼블릭 IPv4 주소**를 확인한다.

## 7. SSH 접속

PC(PowerShell)에서:

```powershell
ssh -i "$HOME\.ssh\b3-1-key.pem" ubuntu@<퍼블릭IP>
```

Amazon Linux를 골랐다면 사용자 이름은 `ec2-user` 다.

## 8. 웹 서버 배포

PC에서 스크립트를 인스턴스로 복사한다(저장소 루트에서 실행).

```powershell
scp -i "$HOME\.ssh\b3-1-key.pem" scripts/setup-web.sh scripts/verify-internal.sh ubuntu@<퍼블릭IP>:~
```

인스턴스에서:

```bash
sudo bash setup-web.sh
```

[`scripts/setup-web.sh`](../scripts/setup-web.sh) 는 Nginx 설치, 기본 페이지 작성, `/health` 엔드포인트 설정, 서비스 시작까지 수행한다.

## 9. 검증

### 인스턴스 내부

```bash
bash verify-internal.sh
```

또는 하나씩:

```bash
systemctl status nginx --no-pager      # active (running)
curl -i http://localhost               # HTTP/1.1 200 OK
curl -i http://localhost/health        # HTTP/1.1 200 OK / 본문 OK
curl -I https://example.com            # 아웃바운드 통신 확인
```

### 외부 (PC에서, 방식 B)

```powershell
curl.exe -i http://<퍼블릭IP>/health
```

`HTTP/1.1 200 OK` 와 본문 `OK` 가 보이면 성공이다. 이 화면을 캡처해 `docs/screenshots/health-check.png` 로 저장한다.

## 10. 트러블슈팅 재현 → 기록

[`docs/troubleshooting.md`](./troubleshooting.md) 의 재현 절차를 따라 장애를 한 번 만들어 보고, 실제 출력과 로그를 문서에 붙여 넣는다.

## 11. 리소스 정리

[`docs/cleanup-checklist.md`](./cleanup-checklist.md) 순서대로 삭제하고 근거를 남긴다. 실습을 하루 넘겨 이어서 할 경우에도 인스턴스를 켜 둔 채 두지 않는다.
