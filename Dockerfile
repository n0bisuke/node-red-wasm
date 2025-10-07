FROM nodered/node-red:1.0.0-10-minimal

USER root

# シンプルな起動スクリプト（デバッグ用）
RUN echo '#!/bin/sh' > /usr/local/bin/start.sh && \
    echo 'echo "=== Starting Node-RED on port 1880 ==="' >> /usr/local/bin/start.sh && \
    echo 'cd /usr/src/node-red' >> /usr/local/bin/start.sh && \
    echo 'exec npm start -- --userDir /data' >> /usr/local/bin/start.sh && \
    chmod +x /usr/local/bin/start.sh

USER node-red
EXPOSE 1880
ENTRYPOINT []
CMD ["/usr/local/bin/start.sh"]
