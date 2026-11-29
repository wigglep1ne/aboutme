# Stage 1 — build the site
FROM alpine:latest AS build

# Install Hugo Extended and Go
RUN apk add --update --no-cache hugo go git nodejs

# Allow Go to download required toolchain version (go.mod requires >=1.26.4, Alpine ships 1.26.3)
ENV GOTOOLCHAIN=auto

RUN hugo version && go version

WORKDIR /src

COPY . .

# Download Hugo modules
RUN hugo mod get

# Build and obfuscate the personal site
RUN hugo --minify --environment production --cleanDestinationDir
RUN go run github.com/wigglep1ne/wigglep1ne.github.io/cmd/obfuscate@latest ./public || true
RUN node scripts/refresh-css-fingerprints.js ./public

# Stage 2 — serve
FROM nginx:alpine

WORKDIR /usr/share/nginx/html

COPY --from=build /src/public .

EXPOSE 80
