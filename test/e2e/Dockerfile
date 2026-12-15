FROM docker:28.5.2-dind@sha256:2a232a42256f70d78e3cc5d2b5d6b3276710a0de0596c145f627ecfae90282ac
RUN apk add --no-cache bash grep python3 py3-yaml && docker compose version
RUN test "$(docker compose version --short)" = 2.40.3
WORKDIR /multi_run
