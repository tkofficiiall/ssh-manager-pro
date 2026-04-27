#!/bin/bash

clear
echo "====================================="
echo "     SSH Manager Pro"
echo "====================================="
sleep 1

# ROOT CHECK
if [ "$EUID" -ne 0 ]; then
  echo "Execute como root!"
  exit
fi

# ================= FUNÇÕES =================

criar_usuario() {
  read -p "Usuário: " user
  adduser $user
  usermod -aG sudo $user
}

mudar_porta() {
  read -p "Nova porta SSH: " porta
  sed -i "s/^#Port 22/Port $porta/" /etc/ssh/sshd_config
  sed -i "s/^Port 22/Port $porta/" /etc/ssh/sshd_config
  systemctl restart ssh
}

firewall_basico() {
  apt install ufw -y
  ufw allow OpenSSH
  ufw --force enable
}

abrir_porta_tcp() {
  read -p "Porta TCP: " porta
  ufw allow $porta/tcp
}

abrir_porta_udp() {
  read -p "Porta UDP: " porta
  ufw allow $porta/udp
}

reiniciar_ssh() {
  systemctl restart ssh
}

# ===== SSL TUNNEL =====
instalar_ssl_tunnel() {
  apt update -y
  apt install stunnel4 -y

  read -p "Porta interna (SSH 22): " porta

  sed -i 's/ENABLED=0/ENABLED=1/' /etc/default/stunnel4

  openssl req -new -x509 -days 3650 -nodes \
  -out /etc/stunnel/stunnel.pem \
  -keyout /etc/stunnel/stunnel.pem

  chmod 600 /etc/stunnel/stunnel.pem

  cat > /etc/stunnel/stunnel.conf <<EOF
[ssh]
accept = 443
connect = 127.0.0.1:$porta
cert = /etc/stunnel/stunnel.pem
EOF

  ufw allow 443/tcp

  systemctl restart stunnel4
  systemctl enable stunnel4

  echo "SSL Tunnel ativo na porta 443"
}

# ===== WEBSOCKET =====
instalar_websocket() {
  apt update -y
  apt install nginx -y

  read -p "Porta interna: " porta

  cat > /etc/nginx/sites-available/default <<EOF
server {
    listen 80;

    location /ws {
        proxy_pass http://127.0.0.1:$porta;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "Upgrade";
        proxy_set_header Host \$host;
    }
}
EOF

  ufw allow 80/tcp
  systemctl restart nginx
  systemctl enable nginx

  echo "WebSocket ativo em /ws"
}

# ===== WEBSOCKET + SSL =====
instalar_websocket_ssl() {
  apt update -y
  apt install nginx certbot python3-certbot-nginx -y

  read -p "Domínio: " dominio
  read -p "Porta interna: " porta

  ufw allow 80/tcp
  ufw allow 443/tcp

  systemctl start nginx

  certbot --nginx -d $dominio --non-interactive --agree-tos -m admin@$dominio

  cat > /etc/nginx/sites-available/default <<EOF
server {
    listen 443 ssl;
    server_name $dominio;

    ssl_certificate /etc/letsencrypt/live/$dominio/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/$dominio/privkey.pem;

    location /ws {
        proxy_pass http://127.0.0.1:$porta;
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "Upgrade";
        proxy_set_header Host \$host;
    }
}
EOF

  systemctl restart nginx

  echo "WebSocket + SSL ativo"
}

# ================= MENU =================

while true; do
clear
echo "====== SSH MANAGER PRO ======"
echo "1  - Criar usuário"
echo "2  - Mudar porta SSH"
echo "3  - Ativar firewall"
echo "4  - Abrir porta TCP"
echo "5  - Abrir porta UDP"
echo "6  - Reiniciar SSH"
echo "7  - SSL Tunnel (443)"
echo "8  - WebSocket (80)"
echo "9  - WebSocket + SSL (443)"
echo "0  - Sair"
echo "=============================="

read -p "Opção: " op

case $op in
1) criar_usuario ;;
2) mudar_porta ;;
3) firewall_basico ;;
4) abrir_porta_tcp ;;
5) abrir_porta_udp ;;
6) reiniciar_ssh ;;
7) instalar_ssl_tunnel ;;
8) instalar_websocket ;;
9) instalar_websocket_ssl ;;
0) exit ;;
*) echo "Opção inválida" ;;
esac

read -p "ENTER para continuar..."
done
