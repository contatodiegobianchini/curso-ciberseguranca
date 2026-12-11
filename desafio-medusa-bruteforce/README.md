# Força bruta com Medusa no Kali Linux

Esse projeto é a minha documentação de um laboratório de força bruta que montei pra praticar segurança ofensiva. A ideia foi simular ataques de senha em três serviços diferentes — FTP, um formulário web no DVWA e SMB (com password spraying) — usando o Medusa a partir do Kali, tendo o Metasploitable 2 como alvo. No fim de cada cenário eu anoto também como se defende daquilo, que no fundo é a parte que importa.

## Antes de tudo: aviso

Tudo aqui rodou numa rede isolada, em VMs minhas, sem saída pra internet. Força bruta em sistema que não é seu, sem autorização por escrito, é crime (no Brasil cai na Lei 12.737/2012). Então não repita isso fora de um lab seu.

## O que eu quis aprender

- Como força bruta funciona na prática em serviços diferentes, porque cada um pede um módulo e uma sintaxe própria no Medusa
- Usar Kali + Medusa pra auditar senha num ambiente controlado
- Documentar direito, de um jeito que eu mesmo consiga repetir depois
- E, principalmente, saber o que fazer pra cada uma dessas portas não cair tão fácil

## Como montei o lab

Duas VMs no VirtualBox:

- **Kali Linux** — o atacante (no meu caso ficou em `192.168.56.101`)
- **Metasploitable 2** — o alvo cheio de buraco de propósito (`192.168.56.102`)

O pulo do gato é a rede. Nas duas VMs eu deixei em **Rede interna** (host-only). Assim elas se enxergam mas o Metasploitable nunca fica exposto pra minha rede de casa nem pra internet — que é exatamente o que você não quer com uma máquina propositalmente vulnerável.

Pra confirmar que uma enxergava a outra:

```bash
ip a                      # pra ver meu próprio IP
ping 192.168.56.102       # e alcançar o alvo
```

O login padrão do Metasploitable 2, se precisar entrar nele, é `msfadmin` / `msfadmin`.

## Reconhecimento primeiro

Antes de sair atacando eu rodei o Nmap pra ver o que tava aberto. Metade do trabalho é isso aqui — é o que decide pra onde você vai:

```bash
nmap -sV -p 21,139,445,80 192.168.56.102
```

O que me interessava apareceu certinho: FTP (vsftpd 2.3.4) na 21, Apache na 80 e o Samba nas 139/445.

> Deixei a pasta `images/` pros prints. Vou colocando as capturas de cada etapa lá.

## Cenário 1 — FTP

Comecei pelo FTP porque é o alvo mais óbvio: porta 21, credencial trafegando em texto puro. O comando que usei:

```bash
medusa -h 192.168.56.102 -U wordlists/users.txt -P wordlists/passwords.txt -M ftp -t 4 -f
```

Traduzindo o que cada parte faz: `-h` é o alvo, `-U` e `-P` são os arquivos de usuário e senha, `-M ftp` escolhe o módulo, `-t 4` roda quatro tentativas em paralelo e o `-f` faz ele parar assim que achar um login que presta (senão fica martelando à toa).

Deu certo rápido com `msfadmin:msfadmin` — o Medusa marca a linha com `SUCCESS` quando acha.

Script pronto: [`scripts/ftp_bruteforce.sh`](scripts/ftp_bruteforce.sh)

## Cenário 2 — formulário web do DVWA

Esse foi o mais chato de acertar a sintaxe. O DVWA tem uma página de brute force feita pra isso, mas por ser formulário HTTP o Medusa precisa saber três coisas: o cookie da sessão logada, como mandar os campos e qual texto a página mostra quando o login **falha** (é assim que ele percebe que ainda não acertou).

Antes de rodar eu precisei logar no DVWA (`admin` / `password`), botar o **Security em Low** e pegar o `PHPSESSID` no DevTools (aba Application > Cookies). Com isso em mãos:

```bash
medusa -h 192.168.56.102 -U wordlists/users.txt -P wordlists/passwords.txt \
  -M http -m DIR:/dvwa/vulnerabilities/brute/ \
  -m FORM:"username=^USER^&password=^PASS^&Login=Login" \
  -m FORM-DATA:"GET" \
  -m DENY-SIGNAL:"Username and/or password incorrect" \
  -m COOKIE:"PHPSESSID=SEU_COOKIE; security=low" \
  -t 4 -f
```

Os `^USER^` e `^PASS^` são onde ele encaixa cada combinação. O `DENY-SIGNAL` é aquele texto de erro do DVWA — é o sinal de "errou, tenta a próxima".

Uma coisa que descobri: isso só funciona liso no nível Low. Subindo pra medium/high o DVWA passa a usar token CSRF e delay, e aí o Medusa sozinho não dá conta. Pra esses casos o certo é partir pro Hydra (que consegue ler token dinâmico) ou pro Burp Intruder.

Script pronto: [`scripts/dvwa_web_bruteforce.sh`](scripts/dvwa_web_bruteforce.sh)

## Cenário 3 — password spraying no SMB

Esse cenário tem uma pegada diferente. Em vez de jogar mil senhas num usuário só (o que num ambiente real dispara bloqueio de conta na hora), o password spraying faz o contrário: pega **uma** senha comum e testa ela contra **vários** usuários. É bem mais discreto.

Primeiro enumerei os usuários do SMB, que é o que alimenta o ataque:

```bash
nmap --script smb-enum-users.nse -p445 192.168.56.102
```

Com a lista de usuários, pulverizei uma senha só (note o `-p` minúsculo, que é senha única, diferente do `-P` dos outros cenários):

```bash
medusa -h 192.168.56.102 -U wordlists/users.txt -p "msfadmin" -M smbnt -t 2 -v 4
```

O `-v 4` aumenta o nível de detalhe na saída, então dá pra acompanhar tentativa por tentativa.

Script pronto: [`scripts/smb_passwordspray.sh`](scripts/smb_passwordspray.sh)

## Sobre as wordlists

As listas que deixei aqui na pasta `wordlists/` são propositalmente pequenas, só pra o exercício rodar rápido. Em teste de verdade vale usar as que já vêm no Kali:

```bash
sudo gunzip /usr/share/wordlists/rockyou.txt.gz   # a clássica rockyou
sudo apt install seclists                          # e o pacote seclists
```

## Como se defende disso

Essa pra mim é a parte mais importante do desafio. Nenhuma dessas portas precisava ter caído. O que resolve, de modo geral:

- **Senha forte** — `msfadmin:msfadmin` cai em segundos. 12+ caracteres com complexidade já muda o jogo.
- **MFA/2FA** — segundo fator derruba quase todo ataque de senha, mesmo quando a senha vaza.
- **Bloqueio de conta** depois de X tentativas erradas, e **rate limiting** pra atrasar a resposta a cada falha.
- **Monitorar** os picos de tentativa de login — é aí que entra o fail2ban, que bane o IP automaticamente.

E o que é específico de cada serviço:

- **FTP** — o ideal é nem usar FTP puro; migrar pra SFTP/FTPS, que é criptografado, e cortar login anônimo.
- **Web** — token CSRF, CAPTCHA depois de algumas falhas, e um WAF na frente.
- **SMB** — desligar o SMBv1 (que é um horror de antigo), exigir assinatura e segmentar a rede.

Pra testar a defesa no próprio lab, o fail2ban se instala com `sudo apt install fail2ban` e você configura as jails pro vsftpd, sshd e apache em `/etc/fail2ban/jail.local`.

## O que ficou de aprendizado

No fim o recado é meio óbvio mas bate forte vendo acontecer: senha fraca é o elo que arrebenta primeiro, e reconhecimento bem feito encurta todo o resto. Cada protocolo tem sua manha no Medusa, e pra ambiente corporativo o spraying costuma ser mais esperto que força bruta pura por causa do bloqueio de conta. E defesa não é uma coisa só — é a soma de senha boa, MFA, bloqueio e monitoramento junto.

## Referências

- [Kali Linux](https://www.kali.org/)
- [Medusa (documentação)](http://www.foofus.net/jmk/medusa/medusa.html)
- [DVWA](https://github.com/digininja/DVWA)
- [Metasploitable 2 (Rapid7)](https://docs.rapid7.com/metasploit/metasploitable-2/)
- [Nmap](https://nmap.org/book/)
- [OWASP — Brute Force](https://owasp.org/www-community/attacks/Brute_force_attack)

---

Projeto feito pro desafio de Kali + Medusa da [DIO](https://www.dio.me/), documentando minha evolução em segurança ofensiva.
