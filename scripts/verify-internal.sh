#!/bin/bash
# EC2 인스턴스 "내부"에서 실행하는 요구사항 점검 스크립트
# 사용법: bash verify-internal.sh
set -u

pass=0
fail=0

check() {
  local desc=$1
  shift
  if "$@" >/dev/null 2>&1; then
    echo "[PASS] $desc"
    pass=$((pass + 1))
  else
    echo "[FAIL] $desc"
    fail=$((fail + 1))
  fi
}

http_code() {
  curl -s -o /dev/null -m 10 -w '%{http_code}' "$1"
}

code_is_200() {
  [ "$(http_code "$1")" = "200" ]
}

health_body_is_ok() {
  [ "$(curl -s -m 10 http://localhost/health)" = "OK" ]
}

port_80_listening() {
  ss -ltn | grep -q ':80 '
}

echo "== 웹 서버 =="
check "nginx 서비스가 active 상태"                 systemctl is-active --quiet nginx
check "80 포트 리슨 중"                            port_80_listening
check "curl http://localhost -> 200"               code_is_200 http://localhost
check "curl http://localhost/health -> 200"        code_is_200 http://localhost/health
check "/health 응답 본문이 OK"                     health_body_is_ok

echo
echo "== 아웃바운드 (Route Table 0.0.0.0/0 -> IGW) =="
check "curl https://example.com -> 200"            code_is_200 https://example.com

echo
echo "결과: PASS ${pass} / FAIL ${fail}"
[ "$fail" -eq 0 ]
