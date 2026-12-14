#!/bin/sh
# Renders the S3 access config from environment variables and starts SeaweedFS.
set -eu

mkdir -p /etc/seaweedfs
cat > /etc/seaweedfs/s3.json <<EOF
{
  "identities": [
    {
      "name": "bot",
      "credentials": [
        {"accessKey": "${S3_ACCESS_KEY}", "secretKey": "${S3_SECRET_KEY}"}
      ],
      "actions": ["Admin", "Read", "Write", "List", "Tagging"]
    }
  ]
}
EOF

exec weed server \
  -dir=/data \
  -s3 \
  -s3.port=8333 \
  -s3.config=/etc/seaweedfs/s3.json \
  -master.volumeSizeLimitMB=1024 \
  -volume.max=0
