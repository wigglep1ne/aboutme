# Stage 1 — build the site
FROM ghcr.io/gohugoio/hugo:v0.170.1 AS build

USER root
RUN apk add --no-cache bash
RUN hugo version && go version && node --version

WORKDIR /src

COPY . .

# Download the pinned Hugo theme and Go build tools.
RUN go mod download

# Build and obfuscate the personal site
RUN hugo --minify --environment production --cleanDestinationDir
RUN go tool github.com/wigglep1ne/theme/cmd/obfuscate -verbose ./public
RUN bash scripts/refresh-asset-fingerprints.sh ./public

# Stage 2 — serve
FROM nginx:alpine

WORKDIR /usr/share/nginx/html

COPY --from=build /src/public .

EXPOSE 80
