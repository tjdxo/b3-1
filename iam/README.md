# IAM 최소권한 정책

실습용 IAM 사용자 `b3-1-lab-user`에 연결하는 고객 관리형 정책이다.
정책 본문: [`b3-1-lab-least-privilege.json`](./b3-1-lab-least-privilege.json)

## 설계 원칙

| 원칙 | 적용 내용 |
| --- | --- |
| 필요한 서비스만 | `ec2:*` 네임스페이스 중 VPC / Subnet / IGW / Route Table / Security Group / Key Pair / Instance 작업만 허용. S3, RDS, IAM, Billing 등은 Allow가 없어 암묵적으로 거부된다. |
| 필요한 리전만 | 모든 Allow 문에 `aws:RequestedRegion = ap-northeast-2` 조건. 다른 리전에서는 조회조차 되지 않는다. |
| 필요한 크기만 | `t2.micro` / `t3.micro`가 아니면 `RunInstances`를 명시적으로 거부(Deny). 10GiB를 넘는 볼륨도 거부. |
| 관리자 권한 금지 | `AdministratorAccess`, `PowerUserAccess`, `AmazonEC2FullAccess` 같은 관리형 정책은 연결하지 않는다. |

## 문(Statement)별 역할

| Sid | Effect | 용도 |
| --- | --- | --- |
| `ReadEc2AndVpcInSeoul` | Allow | 콘솔 화면에 리소스 목록을 표시하기 위한 조회(`Describe*`), 부팅 로그 확인(`GetConsoleOutput`) |
| `ManageVpcNetworkingInSeoul` | Allow | VPC, Subnet, Internet Gateway, Route Table의 생성 · 연결 · 삭제 |
| `ManageSecurityGroupsInSeoul` | Allow | Security Group 생성 · 삭제, 인바운드/아웃바운드 규칙 수정 |
| `ManageKeyPairAndInstancesInSeoul` | Allow | 키 페어 생성 · 삭제, 인스턴스 시작 · 중지 · 종료, 남은 볼륨 삭제 |
| `TagLabResourcesInSeoul` | Allow | `Name` 태그 부여(콘솔에서 이름을 붙일 때 필요) |
| `DenyNonMicroInstanceTypes` | Deny | micro 급 이외 인스턴스 타입 실행 차단 (과금 사고 방지) |
| `DenyVolumesOver10GiB` | Deny | 10GiB 초과 볼륨으로 인스턴스 실행 차단 |

## 일부러 넣지 않은 권한

- `ec2:AllocateAddress` 등 Elastic IP 관련 권한: 이번 실습은 서브넷의 퍼블릭 IPv4 자동 할당만 사용한다.
- `ec2:CreateNatGateway`, `elasticloadbalancing:*`, `rds:*`, `s3:*`: 실습과 무관하다.
- `iam:*`: 실습 사용자가 자기 권한을 스스로 넓힐 수 없어야 한다.

## 알아둘 점

- 콘솔의 EC2 대시보드에서 로드 밸런서, CloudWatch 경보, Compute Optimizer 같은 일부 위젯에 "권한 없음" 표시가 나올 수 있다. 실습과 무관한 서비스를 조회하려다 거부된 것이며, 최소권한이 의도대로 동작하고 있다는 뜻이다.
- 실습 중 꼭 필요한 작업이 권한 오류로 막히면, 오류 메시지에 나온 **작업(Action) 하나만** 정책에 추가하고 그 과정을 `docs/troubleshooting.md`에 기록한다. `ec2:*`로 넓히지 않는다.
- IAM 사용자와 정책 자체는 IAM을 관리할 수 있는 주체가 계정 초기 설정 때 한 번 만들어야 한다. 그 이후의 모든 실습 작업은 `b3-1-lab-user`로만 수행한다.
