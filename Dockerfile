FROM alpine:3.20

LABEL org.opencontainers.image.source="https://github.com/harry-leon/Devops-Ss08-Ex03"
LABEL org.opencontainers.image.description="Payment Service container image for GHCR lab"
LABEL org.opencontainers.image.version="1.0.0"

WORKDIR /app
RUN echo '#!/bin/sh' > /app/start.sh && \
    echo 'echo "payment-service v1.0.0 is running..."' >> /app/start.sh && \
    chmod +x /app/start.sh

CMD ["/app/start.sh"]
