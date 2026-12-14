# B3-1. 내가 만든 웹사이트를 인터넷에 올려 누구나 쓰게 하기

AWS 서울 리전(ap-northeast-2)에 VPC를 직접 설계하고, Public Subnet의 EC2에 Nginx를 배포해 외부에서 접속 가능한 웹 서비스를 만든다. 보안 그룹과 IAM에는 최소권한 원칙을 적용한다.

## 제출물

| # | 결과물 | 위치 | 상태 |
| --- | --- | --- | --- |
| 1 | 아키텍처 다이어그램 | [`docs/architecture.png`](./docs/architecture.png) | 완료 |
| 2 | 웹 서비스 외부 접속 증빙 | 이 문서의 [외부 접속 검증](#외부-접속-검증) + `docs/screenshots/health-check.png` | 실습 후 IP · 스크린샷 기입 필요 |
| 3 | 트러블슈팅 보고서 | [`docs/troubleshooting.md`](./docs/troubleshooting.md) | 실습 후 실측 기록 기입 필요 |
| 4 | 리소스 정리 체크리스트 | [`docs/cleanup-checklist.md`](./docs/cleanup-checklist.md) | 정리 후 체크 · 근거 기입 필요 |

## 아키텍처

![아키텍처 다이어그램](./docs/architecture.png)

| 리소스 | 이름 | 설정 |
| --- | --- | --- |
| VPC | `b3-1-vpc` | `10.0.0.0/16` |
| Public Subnet | `b3-1-public-subnet` | `10.0.1.0/24`, `ap-northeast-2a`, 퍼블릭 IPv4 자동 할당 |
| Internet Gateway | `b3-1-igw` | VPC에 연결 |
| Route Table | `b3-1-public-rt` | `0.0.0.0/0 → b3-1-igw` |
| Security Group | `b3-1-web-sg` | 인바운드 80 ← `0.0.0.0/0`, 22 ← 내 IP/32 |
| EC2 | `b3-1-web` | t3.micro, Ubuntu Server LTS, gp3 8GiB, Nginx |
| IAM 사용자 | `b3-1-lab-user` | 정책 `b3-1-lab-least-privilege` 만 연결 |

## 외부 접속 검증

**선택한 방식: (B) `GET http://<퍼블릭IP>/health` 호출**

| 항목 | 값 |
| --- | --- |
| 접속 URL | `http://<퍼블릭IP>/health` ← 실습 후 실제 퍼블릭 IP로 교체 |
| 기대 응답 | `200 OK`, 본문 `OK` |
| 검증 일시 | `<YYYY-MM-DD HH:MM KST>` |
| 검증 위치 | AWS 외부(개인 PC) |

검증 명령 (PC의 PowerShell):

```powershell
curl.exe -i http://<퍼블릭IP>/health
```

기대 출력:

```text
HTTP/1.1 200 OK
Content-Type: text/plain
...

OK
```

접속 결과 스크린샷 (실습 후 `docs/screenshots/health-check.png` 로 저장):

![/health 호출 결과](./docs/screenshots/health-check.png)

> 리소스를 정리하면 퍼블릭 IP는 반납되어 위 URL은 더 이상 열리지 않는다. 그래서 스크린샷을 증빙으로 남긴다.

## 저장소 구조

```text
.
├── README.md
├── docs/
│   ├── architecture.png          # 아키텍처 다이어그램 (제출물 1)
│   ├── src/architecture.html     # 다이어그램 원본 (수정 후 PNG로 다시 내보내기)
│   ├── setup-guide.md            # 콘솔 구축 순서
│   ├── troubleshooting.md        # 트러블슈팅 보고서 (제출물 3)
│   ├── cleanup-checklist.md      # 리소스 정리 체크리스트 (제출물 4)
│   └── screenshots/              # 접속 · 정리 증빙 스크린샷
├── iam/
│   ├── b3-1-lab-least-privilege.json   # IAM 최소권한 정책
│   └── README.md                       # 정책 설계 설명
└── scripts/
    ├── setup-web.sh              # Nginx 설치 + /health 구성
    └── verify-internal.sh        # 인스턴스 내부 요구사항 점검
```

## 진행 순서

1. [`docs/setup-guide.md`](./docs/setup-guide.md) 를 따라 IAM 사용자 → VPC → Subnet → IGW → Route Table → SG → EC2 순으로 만든다.
2. [`scripts/setup-web.sh`](./scripts/setup-web.sh) 로 웹 서버를 배포하고 [`scripts/verify-internal.sh`](./scripts/verify-internal.sh) 로 내부 검증한다.
3. PC에서 `/health` 를 호출해 스크린샷을 남기고 이 문서의 접속 URL을 채운다.
4. [`docs/troubleshooting.md`](./docs/troubleshooting.md) 의 재현 절차를 수행하고 실측 기록을 채운다.
5. [`docs/cleanup-checklist.md`](./docs/cleanup-checklist.md) 순서대로 전부 삭제하고 근거를 남긴다.

## 요구사항 대응표

| 구분 | 요구사항 | 구현 / 확인 방법 |
| --- | --- | --- |
| 네트워크 | VPC 1개, Public Subnet 1개 | `b3-1-vpc`, `b3-1-public-subnet` |
| 네트워크 | IGW를 VPC에 연결 | `b3-1-igw` 상태 `Attached` |
| 네트워크 | `0.0.0.0/0 → IGW` 경로 | `b3-1-public-rt` 라우팅 + 서브넷 연결 |
| 네트워크 | 아웃바운드 통신 가능 | 인스턴스에서 `curl https://example.com` → 200 |
| 컴퓨트 | EC2 1대, SSH 접속 | `ssh -i b3-1-key.pem ubuntu@<퍼블릭IP>` |
| 컴퓨트 | 웹 서버 실행, `curl http://localhost` 200 | `scripts/setup-web.sh`, `scripts/verify-internal.sh` |
| 보안 그룹 | 80 ← `0.0.0.0/0`, 22 ← 내 IP, 전체 포트 개방 없음 | `b3-1-web-sg` 인바운드 2개 규칙 |
| IAM | 전용 사용자, EC2/VPC/SG 범위, 관리자 권한 없음 | `iam/b3-1-lab-least-privilege.json` |
| 외부 접속 | 방식 A/B 중 택 1 | 방식 B (`/health`) |
| 과금 방지 | EC2, EBS, EIP, IGW, VPC 정리 확인 | `docs/cleanup-checklist.md` |

## 핵심 개념 정리

### VPC, Subnet, Route Table, Internet Gateway

- **VPC**: AWS 안에 만드는 나만의 격리된 사설 네트워크. IP 대역(`10.0.0.0/16`)을 정한다.
- **Subnet**: VPC 대역을 잘라 특정 가용 영역에 배치한 구역(`10.0.1.0/24`). 인스턴스는 서브넷 안에 놓인다.
- **Route Table**: 서브넷에서 나가는 패킷이 목적지별로 어디로 가야 하는지 적은 표. `10.0.0.0/16 → local` 은 VPC 내부, `0.0.0.0/0 → IGW` 는 그 외 전부를 인터넷으로 보낸다.
- **Internet Gateway**: VPC와 인터넷을 잇는 출입문. 인스턴스의 사설 IP와 퍼블릭 IP를 1:1로 변환한다.

흐름: 외부 요청 → IGW(퍼블릭 IP → 사설 IP 변환) → 서브넷 → Security Group 검사 → EC2. 응답은 서브넷의 Route Table에서 `0.0.0.0/0 → IGW` 를 찾아 IGW를 거쳐 돌아간다.

### 외부 요청이 EC2 웹 서버에 도달하기 위한 조건

네 가지가 모두 충족되어야 하고 하나라도 빠지면 접속되지 않는다.

1. 인스턴스에 **퍼블릭 IP**가 있다 (외부에서 지정할 주소).
2. VPC에 **IGW가 연결**되어 있고, 서브넷의 Route Table에 **`0.0.0.0/0 → IGW`** 가 있다 (들어오고 나갈 길).
3. **Security Group 인바운드**에 TCP 80이 허용되어 있다 (문지기 통과).
4. 인스턴스에서 **웹 서버가 80 포트를 리슨**하고 있다 (받는 프로세스).

### Security Group과 IAM의 차이

| | Security Group | IAM |
| --- | --- | --- |
| 통제 대상 | 네트워크 패킷 (어떤 IP · 포트의 트래픽이 인스턴스에 드나드는가) | AWS API 호출 (누가 어떤 리소스에 어떤 작업을 할 수 있는가) |
| 적용 위치 | 인스턴스의 네트워크 인터페이스 | 사용자 · 역할 |
| 실패 시 증상 | 접속 타임아웃 | `not authorized` / `AccessDenied` 오류 |
| 이번 실습 | 80은 전체, 22는 내 IP만 | EC2/VPC/SG 작업, 서울 리전, micro 타입만 |

**최소권한 원칙**: 일에 필요한 만큼만 허용한다. 계정이나 포트가 뚫렸을 때 피해 범위가 허용된 범위를 넘지 못하기 때문이다. SSH를 내 IP로만 제한하면 인터넷 전체의 무차별 대입 시도가 서버에 닿지 않고, IAM을 EC2/VPC로만 제한하면 자격 증명이 유출되어도 다른 서비스나 고사양 인스턴스로 번지지 않는다.

### 트러블슈팅 접근

증상을 요청 경로(`PC → IGW → Route Table → SG → OS → Nginx`)에 대입해 가설을 세우고, 로그와 명령으로 하나씩 기각한다. `timeout` 은 도달 실패(SG · 라우팅), `refused` 는 도달했으나 받는 프로세스 없음을 뜻한다. 자세한 사례는 [`docs/troubleshooting.md`](./docs/troubleshooting.md).

### 과금 요인과 정리 순서

대표 과금 요인은 실행 중인 EC2, EBS 볼륨(중지 상태에서도 과금), 퍼블릭 IPv4 주소와 Elastic IP, NAT Gateway, 로드 밸런서, RDS다. 정리는 의존 관계의 안쪽부터 한다: **EC2 종료 → EBS 확인 → EIP 확인 → IGW 분리 · 삭제 → SG · Subnet · Route Table → VPC**. 인스턴스가 남아 있으면 그 바깥 리소스는 삭제되지 않는다. 자세한 내용은 [`docs/cleanup-checklist.md`](./docs/cleanup-checklist.md).

## 환경

- 클라우드: Amazon Web Services, 서울 리전(ap-northeast-2), 프리 티어 범위
- 계정: 루트 계정 미사용, IAM 사용자 `b3-1-lab-user` 로만 콘솔 접근
- 인스턴스: t3.micro, Ubuntu Server LTS, EBS gp3 8GiB
- 웹 서버: Nginx

## 주의

- 키 파일(`*.pem`)과 자격 증명 CSV는 `.gitignore` 로 제외되어 있다. 저장소에 올리지 않는다.
- 보너스 과제(HTTPS, Docker)는 범위에 포함하지 않았다.
