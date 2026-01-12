#!/bin/bash/
sudo apt update && sudo apt upgrade -y

# Crear directorio para tu stack
mkdir -p ~/homeserver
cd ~/homeserver

# Crear carpetas para volúmenes persistentes
mkdir -p data/{n8n,portainer,obsidian,ollama,open-webui,litellm}

cat > docker-compose.yml << EOF
version: '3.8'

services:
cloudflared:
    image: cloudflare/cloudflared:latest
    container_name: cloudflared
    restart: unless-stopped
    command: tunnel --no-autoupdate run --token ${CLOUDFLARE_TUNNEL_TOKEN}
    networks:
    - homeserver
    environment:
        - TUNNEL_TOKEN=${CLOUDFLARE_TUNNEL_TOKEN}
portainer:
    image: portainer/portainer-ce:latest
    container_name: portainer
    restart: unless-stopped
    ports:
        - "9000:9000"
    volumes:
    - /var/run/docker.sock:/var/run/docker.sock
    - ./data/portainer:/data
    networks:
    - homeserver

n8n:
    image: n8nio/n8n:latest
    container_name: n8n
    restart: unless-stopped
    ports:
    - "5678:5678"
    environment:
    - N8N_HOST=0.0.0.0
    - N8N_PORT=5678
    - N8N_PROTOCOL=http
    - GENERIC_TIMEZONE=America/Argentina/Buenos_Aires
    - TZ=America/Argentina/Buenos_Aires
    volumes:
    - ./data/n8n:/home/node/.n8n
    networks:
    - homeserver

obsidian-couchdb:
    image: couchdb:3.3
    container_name: obsidian-couchdb
    restart: unless-stopped
    ports:
    - "5984:5984"
    environment:
    - COUCHDB_USER=admin
    - COUCHDB_PASSWORD=tu_password_seguro_aqui  # CAMBIA ESTO
    volumes:
    - ./data/obsidian:/opt/couchdb/data
    networks:
    - homeserver

ollama:
    image: ollama/ollama:latest
    container_name: ollama
    restart: unless-stopped
    ports:
    - "11434:11434"
    volumes:
    - ./data/ollama:/root/.ollama
    networks:
    - homeserver
    deploy:
    resources:
        reservations:
        devices:
    - driver: nvidia
        count: all
        capabilities: [gpu]
    # Comenta la sección "deploy" si no tienes GPU NVIDIA

open-webui:
    image: ghcr.io/open-webui/open-webui:main
    container_name: open-webui
    restart: unless-stopped
    ports:
    - "3000:8080"
    environment:
    - OLLAMA_BASE_URL=http://ollama:11434
    - WEBUI_AUTH=false  # Cambia a true si quieres login
    volumes:
    - ./data/open-webui:/app/backend/data
    networks:
    - homeserver
    depends_on:
    - ollama

litellm:
    image: ghcr.io/berriai/litellm:main-latest
    container_name: litellm
    restart: unless-stopped
    ports:
    - "4000:4000"
    environment:
    - LITELLM_MASTER_KEY=sk-1234  # CAMBIA ESTO
    - OLLAMA_API_BASE=http://ollama:11434
    volumes:
    - ./data/litellm:/app/config
    networks:
    - homeserver
    depends_on:
    - ollama

networks:
    homeserver:
    driver: bridge

volumes:
    portainer_data:
    n8n_data:
    obsidian_data:
    ollama_data:
    open-webui_data:
    litellm_data:
EOF

nano data/litellm/config.yaml

cat > docker-compose.yml << EOF
model_list:
    - model_name: llama3.2
    litellm_params:
    model: ollama/llama3.2:3b
    api_base: http://ollama:11434

    - model_name: phi3
    litellm_params:
    model: ollama/phi3:mini
    api_base: http://ollama:11434

litellm_settings:
    drop_params: true
    set_verbose: true
EOF

# Crear 4GB de swap
sudo fallocate -l 4G /swapfile
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile

# Hacer permanente
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab

# Verificar
free -h

nano ~/backup.sh


# Instalar Docker y Docker Compose
sudo apt install docker.io docker-compose git curl htop -y

# Habilitar Docker
sudo systemctl enable docker
sudo systemctl start docker

docker-compose up -- build -d
