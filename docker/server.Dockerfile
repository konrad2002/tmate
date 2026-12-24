# Local build of tmate-server from source (the CI Dockerfile in tmate-server/ expects a prebuilt binary).
FROM golang:1.24-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o /out/tmate-server .

FROM alpine:3.20
RUN apk add --no-cache tzdata ca-certificates
ENV TZ=Europe/Berlin
WORKDIR /app
COPY --from=build /out/tmate-server ./service
COPY assets/ ./assets
# config/ is mounted at runtime (see docker-compose.yml)
EXPOSE 8080
ENTRYPOINT ["./service"]
