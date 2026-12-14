#!/bin/bash
# Nginx 설치 + 기본 페이지(/) + 헬스체크(/health) 구성 스크립트
# 대상 OS: Ubuntu Server LTS
#
# 사용법 (둘 중 하나)
#   1) SSH 접속 후 직접 실행:   sudo bash setup-web.sh
#   2) EC2 시작 시 "사용자 데이터(User data)"에 이 파일 내용을 그대로 붙여넣기
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "root 권한이 필요합니다. 'sudo bash $0' 로 실행하세요." >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

echo "[1/4] Nginx 설치"
apt-get update -y
apt-get install -y nginx curl

echo "[2/4] 기본 페이지 작성"
cat > /var/www/html/index.html <<'EOF'
<!DOCTYPE html>
<html lang="ko">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Hello Cloud</title>
  <style>
    body { font-family: system-ui, sans-serif; margin: 0; min-height: 100vh;
           display: grid; place-items: center; background: #f4f6f8; color: #1f2933; }
    main { text-align: center; padding: 2rem; }
    h1 { font-size: 2.5rem; margin: 0 0 .5rem; }
    code { background: #e4e7eb; padding: .15rem .4rem; border-radius: 4px; }
  </style>
</head>
<body>
  <main>
    <h1>Hello Cloud</h1>
    <p>VPC Public Subnet 위의 EC2에서 Nginx가 응답하고 있습니다.</p>
    <p>헬스체크: <code>GET /health</code></p>
  </main>
</body>
</html>
EOF

echo "[3/4] Nginx 사이트 설정 (/health 추가)"
cat > /etc/nginx/sites-available/default <<'EOF'
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    server_name _;
    root /var/www/html;
    index index.html;

    location / {
        try_files $uri $uri/ =404;
    }

    # 헬스체크: 항상 200 과 고정 문구 "OK" 를 반환한다
    location = /health {
        default_type text/plain;
        return 200 "OK\n";
    }
}
EOF

echo "[4/4] 설정 검사 후 서비스 시작"
nginx -t
systemctl enable nginx
systemctl restart nginx

echo
echo "완료. 내부 검증:"
echo "  curl -i http://localhost"
echo "  curl -i http://localhost/health"
