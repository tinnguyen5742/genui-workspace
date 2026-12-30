FROM debian:bookworm-slim AS flutter-build

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl git unzip xz-utils libglu1-mesa \
    && rm -rf /var/lib/apt/lists/*

ENV FLUTTER_ROOT=/opt/flutter
ENV PATH="$FLUTTER_ROOT/bin:${PATH}"

RUN git clone https://github.com/flutter/flutter.git \
    --branch 3.41.6 --depth 1 "$FLUTTER_ROOT" \
    && flutter config --enable-web \
    && flutter precache --web

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
COPY assets ./assets
COPY web ./web
COPY lib ./lib

ARG API_PROXY_URL=
RUN flutter pub get && \
    flutter build web --release --dart-define=API_PROXY_URL="$API_PROXY_URL"

FROM nginx:1.27-alpine

RUN apk add --no-cache python3

COPY --from=flutter-build /app/build/web /usr/share/nginx/html
COPY tool/odoo_proxy.py /app/odoo_proxy.py

RUN printf '%s\n' \
    'server {' \
    '  listen 8080;' \
    '  server_name _;' \
    '  root /usr/share/nginx/html;' \
    '  index index.html;' \
    '  location ~ ^/(jsonrpc|zalo-api|zalo-oauth|zalo-proxy)(/|$) {' \
    '    proxy_pass http://127.0.0.1:8063;' \
    '    proxy_http_version 1.1;' \
    '    proxy_set_header Host $host;' \
    '    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;' \
    '    proxy_set_header X-Forwarded-Proto $scheme;' \
    '  }' \
    '  location / {' \
    '    try_files $uri $uri/ /index.html;' \
    '  }' \
    '}' \
    > /etc/nginx/conf.d/default.conf

EXPOSE 8080 8063

CMD ["sh", "-c", "python3 /app/odoo_proxy.py & exec nginx -g 'daemon off;'"]
