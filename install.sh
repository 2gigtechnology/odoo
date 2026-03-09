#!/bin/bash

clear

# User input prompts
read -p "Enter domain name: " domain
read -p "Enter email for Lets Encrypt: " email
read -p "Use Lets Encrypt staging environment (y/n): " staging

# Convert inputs to lowercase
domain=$(echo "$domain" | tr '[:upper:]' '[:lower:]')
email=$(echo "$email" | tr '[:upper:]' '[:lower:]')
staging=$(echo "$staging" | tr '[:upper:]' '[:lower:]')

# Generate random username and password for databse
db_pass=$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 32)
db_user=$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 8)

# Generate 4096 bit DH Params
openssl dhparam -out ~/docker/certbot/conf/etc/letsencrypt/dhparams.pem 4096

# Copy example environment files to the relevant location
cp ~/docker/postgres/.env.example ~/docker/postgres/.env
cp ~/docker/odoo/.env.example ~/docker/odoo/.env

# Set database, user, and password 
sed -i s/DB_NAME=/DB_NAME=$domain/g ~/docker/odoo/.env
sed -i s/DB_NAME=/DB_NAME=$domain/g ~/docker/postgres/.env
sed -i s/DB_PASS=/DB_PASS=$db_pass/g ~/docker/odoo/.env
sed -i s/DB_PASS=/DB_PASS=$db_pass/g ~/docker/postgres/.env
sed -i s/DB_USER=/DB_USER=$db_user/g ~/docker/odoo/.env
sed -i s/DB_USER=/DB_USER=$db_user/g ~/docker/postgres/.env

# Configure Nginx server block using entered domain
sed -i s/example.com/$domain/g ~/docker/nginx/conf/etc/nginx/conf.d/default.conf

# Configure docker network and volumes
sudo docker network create -d bridge backend
sudo docker volume create odoo
sudo docker volume create postgres

# Create SSL Certificate using Lets Encrypt
sudo docker compose -f ~/docker/nginx/compose.yml up -d
case "$staging" in
    n)
        sudo docker compose -f ~/docker/certbot/compose.yml run --rm certbot certonly --webroot --webroot-path /var/www/certbot -d $domain --email $email --agree-tos --no-eff-email
        ;;

    y)
        sudo docker compose -f ~/docker/certbot/compose.yml run --rm certbot certonly --staging --webroot --webroot-path /var/www/certbot -d $domain --email $email --agree-tos --no-eff-email
        ;;
esac
sudo docker compose -f ~/docker/nginx/compose.yml down

# Enable Nginx server block to serve via HTTPS
sed -i s/##//g ~/docker/nginx/conf/etc/nginx/conf.d/default.conf

# Start Docker containers
sudo docker compose -f ~/docker/postgres/compose.yml up -d
sudo docker compose -f ~/docker/odoo/compose.yml up -d
sudo docker compose -f ~/docker/nginx/compose.yml up -d