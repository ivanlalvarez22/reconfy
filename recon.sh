#!/bin/bash

# Colores para una mejor UX
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

DOMAIN=$1
if [ -z "$DOMAIN" ]; then
    echo -e "${RED}✘ Uso: ./recon.sh dominio.com.ar${NC}"
    exit 1
fi

# Preparación de carpetas
OUT_DIR="recon_$DOMAIN"
JS_DIR="$OUT_DIR/js_files"
mkdir -p "$JS_DIR"

echo -e "${BLUE}🚀 INICIANDO RECON PARA: $DOMAIN${NC}"
echo "--------------------------------------------------"

# 1. Encontrar subdominios
echo -e "${GREEN}[+] Buscando subdominios...${NC}"
(assetfinder --subs-only "$DOMAIN"; subfinder -d "$DOMAIN") | sort -u > "$OUT_DIR/subs.txt"
echo "    ✔ $(wc -l < "$OUT_DIR/subs.txt") subdominios guardados en subs.txt"

# 2. Encontrar y descargar archivos .js
echo -e "${GREEN}[+] Recolectando archivos JavaScript...${NC}"
# Combinamos GAU y extracción local, normalizando URLs
(
    echo "$DOMAIN" | gau | grep '\.js'
    curl -sL "https://$DOMAIN" | grep -Eo 'src=["'\''][^"'\'' ]+\.js' | cut -d'"' -f2 | cut -d"'" -f2 | \
    sed "s|^/|https://$DOMAIN/|" | sed "s|^//|https://|"
) | sort -u > "$OUT_DIR/js_urls.txt"

echo -e "${YELLOW}[!] Descargando archivos JS para análisis local...${NC}"
# Descargamos los JS en paralelo para que el grep sea instantáneo después
cat "$OUT_DIR/js_urls.txt" | xargs -P 15 -I {} sh -c 'curl -sL "{}" > "'$JS_DIR'/$(echo "{}" | md5sum | cut -d" " -f1).js"'

# 3. Análisis Masivo (Grep sobre archivos locales)
echo -e "${GREEN}[+] Analizando contenido de JS...${NC}"

# Definimos una función para buscar y guardar
search_js() {
    grep -rhEo "$1" "$JS_DIR/" | sort -u > "$OUT_DIR/$2"
}

# Ejecutamos todas las búsquedas sin volver a internet
search_js "(https?://[a-zA-Z0-9./_-]+|/api/[a-zA-Z0-9_/.-]*)" "endpoints.txt"
search_js "[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}" "emails.txt"
search_js "(api_key|apikey|secret|password|auth_token|bearer|access_token)[^\"' ]{1,50}" "secrets.txt"
search_js "AIza[0-9A-Za-z\\-_]{35}" "google_keys.txt"
search_js "window\.open\([^)]+\)" "redirects.txt"
search_js "/\*.*?\*/" "comments.txt"

echo "    ✔ Endpoints extraídos"
echo "    ✔ Emails extraídos"
echo "    ✔ Tokens y Secrets identificados"
echo "    ✔ Google Keys filtradas"
echo "    ✔ Comentarios y Redirecciones guardados"

echo "--------------------------------------------------"
echo -e "${BLUE}✅ PROCESO COMPLETADO EN /$OUT_DIR${NC}"
