#!/bin/bash
set -eux
dnf install -y nginx
echo "<h1>${project_name} - ${environment}</h1>" > /usr/share/nginx/html/index.html
systemctl enable --now nginx