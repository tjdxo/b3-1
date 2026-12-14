# 트러블슈팅 보고서

> **작성 상태: 실측 기록 대기**
> 각 사례의 증상 → 가설 → 검증 → 조치 → 결과 → 재발방지 흐름과 실행할 명령은 작성되어 있다.
> `실측 기록` 칸은 실습 중 실제로 나온 출력/로그/스크린샷으로 채운다. 실제 결과가 아래 "예상"과 다르면 예상 쪽을 고치지 말고 다른 내용을 그대로 적는다.

| 항목 | 값 |
| --- | --- |
| 작성자 | `<이름>` |
| 실습 일시 | `<YYYY-MM-DD HH:MM ~ HH:MM KST>` |
| 리전 | ap-northeast-2 |
| 대상 | EC2 `b3-1-web` (`<인스턴스 ID>`), SG `b3-1-web-sg` (`<SG ID>`) |

## 요약

| # | 유형 | 증상 | 원인 | 조치 |
| --- | --- | --- | --- | --- |
| 1 | 통신 | 외부에서 `http://<퍼블릭IP>/health` 타임아웃 | SG 인바운드에 TCP 80 규칙 없음 | 80 ← `0.0.0.0/0` 규칙 추가 |
| 2 | 권한 | 인스턴스 시작 시 `not authorized ... explicit deny` | IAM 정책의 인스턴스 타입 Deny 문에 해당 | 권한을 넓히지 않고 `t3.micro` 로 변경 |

---

## 사례 1. 외부에서 웹 서버 접속 불가 (타임아웃)

### 재현 방법

`b3-1-web-sg` 인바운드에서 HTTP(80) 규칙을 삭제한다(또는 처음부터 SSH 규칙만 넣고 SG를 만든다).

### 1) 증상

- PC에서 `curl.exe -m 10 -i http://<퍼블릭IP>/health` 실행 시 응답 없이 타임아웃.
- 브라우저는 계속 로딩하다 "사이트에 연결할 수 없음".
- 같은 시각 SSH 접속은 정상.

실측 기록:

```text
(PC에서 실행한 curl 명령과 출력 전체를 붙여 넣는다)
```

### 2) 원인 가설

요청이 지나가는 경로 순서대로 후보를 세운다: `PC → 인터넷 → IGW → Route Table → Subnet → Security Group → EC2 OS → Nginx`

| 가설 | 내용 | 맞다면 보여야 할 것 |
| --- | --- | --- |
| H1 | Nginx가 죽었거나 80을 리슨하지 않음 | 인스턴스 내부 `curl localhost` 도 실패, 외부에서는 보통 `Connection refused` |
| H2 | 퍼블릭 IP 없음 / IGW 미연결 / 라우팅 누락 | SSH도 안 되고, 인스턴스에서 `curl https://example.com` 도 실패 |
| H3 | SG 인바운드에서 80이 막힘 | 내부는 정상, 외부만 타임아웃, Nginx 로그에 외부 요청 기록 없음 |

단서: 증상이 `refused` 가 아니라 `timeout` 이다. 거절 응답조차 오지 않았다는 것은 패킷이 인스턴스에 닿기 전에 조용히 버려졌을 가능성이 높다는 뜻이다(SG는 허용되지 않은 패킷을 응답 없이 버린다).

### 3) 검증

**(a) H1 확인 – 인스턴스 내부**

```bash
systemctl is-active nginx
sudo ss -ltnp | grep ':80 '
curl -i http://localhost/health
```

예상: `active`, `0.0.0.0:80` 리슨, `HTTP/1.1 200 OK`. → H1 기각.

실측 기록:

```text
(위 세 명령의 출력)
```

**(b) H2 확인 – 네트워크 경로**

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://example.com
```

- 콘솔: 인스턴스에 퍼블릭 IPv4 주소가 있는지, IGW 상태가 `Attached` 인지, `b3-1-public-rt` 에 `0.0.0.0/0 → igw-...` 가 있고 서브넷에 연결되어 있는지 확인.

예상: `200`. SSH가 되고 아웃바운드도 되므로 IP · IGW · 라우팅은 정상. → H2 기각.

실측 기록:

```text
(curl 출력, 라우팅 테이블 화면 캡처 경로)
```

**(c) H3 확인 – 로그로 "도달 여부" 판단**

인스턴스에서 로그를 실시간으로 띄워 둔다.

```bash
sudo tail -f /var/log/nginx/access.log
```

이 상태에서 PC로 다시 `curl.exe -m 10 http://<퍼블릭IP>/health` 를 보낸다.

예상: 외부 요청에 대한 줄이 **하나도 찍히지 않는다**(내부에서 보낸 `127.0.0.1` 요청만 보임). 요청이 Nginx까지 오지 못했다는 근거다.

이어서 콘솔에서 `b3-1-web-sg` 인바운드 규칙을 확인한다.

예상: TCP 22 규칙만 있고 TCP 80 규칙이 없다. → H3 채택.

실측 기록:

```text
(access.log 출력, SG 인바운드 규칙 캡처 경로)
```

### 4) 조치

`b3-1-web-sg` → 인바운드 규칙 편집 → 규칙 추가: 유형 HTTP, TCP 80, 소스 `0.0.0.0/0`.

빨리 해결하려고 "모든 트래픽 / 0.0.0.0/0" 을 여는 방식은 쓰지 않는다. 필요한 포트 하나만 연다.

### 5) 결과

```powershell
curl.exe -i http://<퍼블릭IP>/health
```

예상: `HTTP/1.1 200 OK`, 본문 `OK`. 동시에 `access.log` 에 PC의 공인 IP로 `GET /health ... 200` 줄이 기록된다.

실측 기록:

```text
(curl 출력과 access.log 한 줄)
```

### 6) 재발 방지

- 배포 직후 점검 순서를 고정한다: ① 내부 `curl localhost` → ② SG 인바운드 80 → ③ 외부 `curl /health`.
- `timeout` 이면 SG/라우팅(패킷이 도달하지 못함), `refused` 면 프로세스/포트(도달했으나 받는 쪽 없음)부터 본다.
- SG는 인스턴스 시작 마법사의 "새 보안 그룹 생성" 대신, 미리 만들어 검토한 `b3-1-web-sg` 를 선택한다.

---

## 사례 2. 인스턴스 시작 시 권한 오류 (IAM)

### 재현 방법

인스턴스 시작 화면에서 인스턴스 유형을 `t3.small` 로 바꾸고 시작을 누른다.

### 1) 증상

인스턴스 시작 실패. 오류 메시지에 `You are not authorized to perform this operation` 와 함께 사용자 ARN, 작업(`ec2:RunInstances`), 거부 사유가 표시된다.

실측 기록:

```text
(콘솔 오류 메시지 전문. 계정 ID는 가려도 된다)
```

### 2) 원인 가설

| 가설 | 내용 | 맞다면 보여야 할 것 |
| --- | --- | --- |
| H1 | 정책에 `ec2:RunInstances` Allow가 빠져 있음 | 메시지에 "no identity-based policy allows" (암묵적 거부) |
| H2 | 리전이 서울이 아니어서 리전 조건에 걸림 | 콘솔 리전이 ap-northeast-2 가 아님, 암묵적 거부 |
| H3 | 인스턴스 타입 제한 Deny 문에 걸림 | 메시지에 "with an explicit deny" (명시적 거부) |

### 3) 검증

- 오류 메시지의 거부 사유 문구를 확인한다: `explicit deny` 인지, `no identity-based policy allows` 인지.
- 콘솔 우측 상단 리전이 서울인지 확인한다.
- IAM 정책 [`b3-1-lab-least-privilege.json`](../iam/b3-1-lab-least-privilege.json) 에서 `RunInstances` 를 다루는 문을 찾는다.

예상: 사유가 `explicit deny` 이고 리전은 서울이다. 정책의 `DenyNonMicroInstanceTypes` 문이 `t2.micro` / `t3.micro` 가 아닌 타입의 `RunInstances` 를 거부한다. → H3 채택.

실측 기록:

```text
(거부 사유 문구, 선택했던 인스턴스 유형, 리전)
```

### 4) 조치

정책을 수정하지 않는다. 이 Deny는 과금 사고를 막기 위해 의도적으로 넣은 통제다. 인스턴스 유형을 `t3.micro` 로 되돌려 다시 시작한다.

### 5) 결과

예상: 인스턴스 시작 성공, 상태 `실행 중`.

실측 기록:

```text
(인스턴스 ID, 상태)
```

### 6) 재발 방지

- 권한 오류는 메시지에서 세 가지를 먼저 읽는다: **누가(ARN) / 무슨 작업(Action) / 왜(explicit deny vs 허용 정책 없음)**.
- `explicit deny` 는 Allow를 추가해도 풀리지 않는다. 의도된 통제인지부터 확인한다.
- 허용 정책이 없어서 막힌 경우에도 `ec2:*` 나 `AdministratorAccess` 로 넓히지 않고, 메시지에 나온 Action 하나만 검토 후 추가한다.

---

## 부록. 증상별 빠른 진단표

| 증상 | 의미 | 먼저 볼 곳 |
| --- | --- | --- |
| HTTP `Connection timed out` | 패킷이 인스턴스에 도달하지 못함 | SG 인바운드 80, 퍼블릭 IP, Route Table `0.0.0.0/0 → IGW` |
| HTTP `Connection refused` | 도달했지만 80 포트에 받는 프로세스가 없음 | `systemctl status nginx`, `ss -ltnp` |
| HTTP 404 / 5xx | Nginx까지 도달, 설정/파일 문제 | `/var/log/nginx/error.log`, `nginx -t` |
| SSH `Connection timed out` | SG 22 소스가 현재 내 IP와 다름 (IP 변경 등) | `curl.exe https://checkip.amazonaws.com` 결과와 SG 22 소스 비교 |
| SSH `Permission denied (publickey)` | 네트워크는 정상, 키 또는 사용자 이름 문제 | 키 파일 경로, 사용자 이름(`ubuntu` / `ec2-user`) |
| 인스턴스에서 `apt update` 실패 | 아웃바운드 경로 없음 | Route Table, IGW 연결 상태, 퍼블릭 IP |
| 콘솔 `not authorized ...` | IAM 권한 문제 (SG와 무관) | 오류 메시지의 Action 과 거부 사유 |
