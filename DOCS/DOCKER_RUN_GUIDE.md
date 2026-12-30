# Huong dan chay Web va Proxy bang Docker

Tai lieu nay chay hai compose:

- Web va Cloudflare Tunnel: `docker-compose.web.yml`
- Proxy Odoo/Zalo: `docker-compose.proxy.yml`

Can Docker Desktop dang bat.

## 1. Cau hinh environment

Khong commit `.env`, token Cloudflare va credential/Zalo/Odoo vao Git.

Tai thu muc du an, tao/sua `.env`:

```dotenv
CLOUDFLARED_TUNNEL_TOKEN=TOKEN_CLOUDFLARED_TUNNEL
API_PROXY_URL=https://proxy-domain-cua-ban.example
```

`CLOUDFLARED_TUNNEL_TOKEN` lay tu Cloudflare Tunnel dashboard. Neu `.env` da ton tai va token duoc thay doi, can recreate cloudflared container.

Neu chay web local va muon app web goi proxy local:

```dotenv
CLOUDFLARED_TUNNEL_TOKEN=TOKEN_CLOUDFLARED_TUNNEL
API_PROXY_URL=http://localhost:8063
```

Khong dung `http://localhost:8063` cho app public HTTPS vi browser se coi localhost la may cua nguoi dung va co the gay mixed-content.

## 2. Chay Web + Cloudflared

Tu thu muc du an:

```bash
cd /Users/tinn/Documents/Coding/genui-workspace

docker compose --env-file .env -f docker-compose.web.yml build --no-cache codee-nginx
docker compose --env-file .env -f docker-compose.web.yml up -d --remove-orphans
```

Docker Compose se build:

- `codee-nginx`: Nginx port 8080, chua Flutter web release.
- `cloudflared`: ket noi tunnel tu token trong `.env`.

Kiem tra container:

```bash
docker compose --env-file .env -f docker-compose.web.yml ps
docker compose --env-file .env -f docker-compose.web.yml logs -f cloudflared
docker compose --env-file .env -f docker-compose.web.yml logs -f codee-nginx
```

Web compose tao network Docker:

```text
genui-web-net
```

Origin tren Cloudflare remote config phai khop:

```text
http://codee-nginx:8080
```

## 3. Chay Proxy Odoo/Zalo

Proxy compose dung external network `genui-web-net`, vi vay web compose phai duoc start truoc.

Terminal/thu muc du an:

```bash
cd /Users/tinn/Documents/Coding/genui-workspace

docker compose -f docker-compose.proxy.yml up -d --build
```

Kiem tra:

```bash
docker compose -f docker-compose.proxy.yml ps
docker compose -f docker-compose.proxy.yml logs -f api-proxy
```

Proxy duoc publish tren may host:

```text
http://localhost:8063
```

Proxy cung duoc truy cap trong Docker network bang:

```text
http://api-proxy:8063
```

Neu web compose chua chay, tao network chua co va lenh proxy se bao external network not found. Hay chay web compose truoc:

```bash
docker compose --env-file .env -f docker-compose.web.yml up -d
docker compose -f docker-compose.proxy.yml up -d --build
```

## 4. Test Proxy local

Test Odoo JSON-RPC:

```bash
curl -i -X POST http://localhost:8063/jsonrpc \
  -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","method":"call","params":{"service":"db","method":"list","args":[],"kwargs":{}},"id":1}'
```

Du kien HTTP 200 va body JSON co key `result`.

Test Zalo:

```bash
curl -i 'http://localhost:8063/zalo-api/v2.0/oa/getoa' \
  -H 'access_token: OA_ACCESS_TOKEN_THAT'
```

Test proxy tu Docker network chung:

```bash
docker run --rm --network genui-web-net curlimages/curl:latest \
  -X POST http://api-proxy:8063/jsonrpc \
  -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","method":"call","params":{"service":"db","method":"list","args":[],"kwargs":{}},"id":1}'
```

## 5. Cau hinh Cloudflare Public Hostname

Trong tunnel dang dung remote config, Public Hostnames can route:

| Hostname | Type | URL |
|---|---|---|
| Domain web | HTTP | `codee-nginx:8080` |
| Domain proxy | HTTP | `api-proxy:8063` |

Neu proxy dung hostname:

```text
https://proxy.example.com
```

thì Public Hostname proxy phai trỏ:

```text
HTTP: api-proxy:8063
```

Sau khi luu Public Hostname, test:

```bash
curl -I https://web-domain-cua-ban.example
curl -i -X POST https://proxy-domain-cua-ban.example/jsonrpc \
  -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","method":"call","params":{"service":"db","method":"list","args":[],"kwargs":{}},"id":1}'
```

Test Zalo:

```bash
curl -i 'https://proxy-domain-cua-ban.example/zalo-api/v2.0/oa/getoa' \
  -H 'access_token: OA_ACCESS_TOKEN_THAT'
```

Cloudflare DNS CNAME cua hostname phai thuộc zone/domaine va tunnel dung.

## 6. Build web voi domain proxy public

`API_PROXY_URL` duoc compile vao Flutter web qua Docker build arg va `--dart-define`.

Dat trong `.env`:

```dotenv
API_PROXY_URL=https://proxy-domain-cua-ban.example
```

Sau do rebuild web:

```bash
docker compose --env-file .env -f docker-compose.web.yml build --no-cache codee-nginx
docker compose --env-file .env -f docker-compose.web.yml up -d --remove-orphans
```

Thay doi domain proxy bat buoc rebuild image web.

## 7. Lenh chay hang ngay

Tu thu muc du an:

```bash
cd /Users/tinn/Documents/Coding/genui-workspace

# 1. Web + tunnel
docker compose --env-file .env -f docker-compose.web.yml up -d

# 2. Proxy + gan external network
docker compose -f docker-compose.proxy.yml up -d
```

Dung may nao co Docker va compose can giu may/tunnel chay neu muon public service hoat dong.

## 8. Stop / restart / rebuild

Dung web/tunnel:

```bash
docker compose --env-file .env -f docker-compose.web.yml down
```

Dung proxy:

```bash
docker compose -f docker-compose.proxy.yml down
```

Restart:

```bash
docker compose --env-file .env -f docker-compose.web.yml restart
docker compose -f docker-compose.proxy.yml restart
```

Rebuild sau khi sua Flutter/Dockerfile:

```bash
docker compose --env-file .env -f docker-compose.web.yml build --no-cache codee-nginx
docker compose --env-file .env -f docker-compose.web.yml up -d --force-recreate codee-nginx
```

Rebuild proxy sau khi sua `odoo_proxy.py`:

```bash
docker compose -f docker-compose.proxy.yml up -d --build --force-recreate api-proxy
```

## 9. Loi thuong gap

### External network `genui-web-net` not found

Web compose chua tao network. Chay truoc:

```bash
docker compose --env-file .env -f docker-compose.web.yml up -d
```

Sau do moi chay proxy compose.

### Cloudflared restart (code 255)

Kiem tra:

```bash
docker compose --env-file .env -f docker-compose.web.yml logs cloudflared
docker compose --env-file .env -f docker-compose.web.yml config
```

Dam bao:

- dung file `.env`, khong phai `. env`;
- `CLOUDFLARED_TUNNEL_TOKEN` khong rong;
- dung token cua tunnel dang cau hinh trong dashboard.

### 502 / unable to reach origin

Kiem tra log tunnel:

```bash
docker compose --env-file .env -f docker-compose.web.yml logs -f cloudflared
```

Doi voi web, origin phai la `codee-nginx:8080`.
Doi voi proxy, origin phai la `api-proxy:8063`.

Hai container phai cung network `genui-web-net`.

### Public proxy tra HTML

- Bao dam route khong nham vao web `codee-nginx:8080`.
- Bao dam hostname proxy co origin `api-proxy:8063`.
- Test dung base proxy neu can `/jsonrpc`, `/zalo-api/*`, `/zalo-oauth/*`.

### App public goi localhost

Khong dung `http://localhost:8063` trong public HTTPS app. Rebuild web voi `API_PROXY_URL=https://proxy-domain-cua-ban.example`.

## 10. Bao mat

- Rotate tunnel token neu token da xuat hien trong chat/anh/log.
- Khong commit `.env`.
- Khong dua Zalo App Secret, Refresh Token, OA Access Token vao Flutter web build neu khong bat buoc.
- Neu proxy public cho toan bo internet, chi nen enable can thiet va xem xet Cloudflare Access, IP allowlist/rate limit cho cac route API.
