#!/bin/bash
# roda no GitHub. A chave privada só existe no cofre do repositório (Secrets).
set -euo pipefail
R=${GITHUB_REPOSITORY:?}; V=$(node -p "require('./pacote/versao.json').versao")
# colar no site pode trazer uma quebra de linha junto
export TAURI_SIGNING_PRIVATE_KEY="$(printf %s "${TAURI_SIGNING_PRIVATE_KEY:-}" | tr -d '[:space:]')" TAURI_SIGNING_PRIVATE_KEY_PASSWORD="$(printf %s "${TAURI_SIGNING_PRIVATE_KEY_PASSWORD:-}" | tr -d '\r\n')"
[ -n "${TAURI_SIGNING_PRIVATE_KEY:-}" ] || { echo "::error::Falta o segredo CHAVE_PRIVADA"; exit 1; }
echo "$(node -p "require('./pacote/versao.json').sha256")  pacote/Instalar-Exilio.exe" | sha256sum -c
if [ -z "${ENSAIO:-}" ] && gh release view "v$V" -R "$R" >/dev/null 2>&1; then echo "::error::A versão $V já foi publicada"; exit 1; fi
npx --yes @tauri-apps/cli@2.13.1 signer sign --app-version "$V" pacote/Instalar-Exilio.exe >/dev/null
# a assinatura tem de ser da mesma chave que está dentro do app, senão ninguém conseguiria atualizar
node -e '
const fs = require("fs"), d = t => Buffer.from(t.trim(), "base64").toString().split("\n")[1], id = l => Buffer.from(l, "base64").subarray(2, 10).toString("hex")
const s = fs.readFileSync("pacote/Instalar-Exilio.exe.sig", "utf8").trim(), v = require("./pacote/versao.json")
if (id(d(s)) !== id(d(fs.readFileSync("chave-publica.txt", "utf8")))) { console.log("::error::O segredo CHAVE_PRIVADA não é o par da chave-publica.txt"); process.exit(1) }
const url = `https://github.com/${process.env.GITHUB_REPOSITORY}/releases/download/v${v.versao}/Instalar-Exilio.exe`
fs.writeFileSync("latest.json", JSON.stringify({ version: v.versao, notes: v.notas.map(n => "- " + n).join("\n"), pub_date: new Date().toISOString(), platforms: { "windows-x86_64": { url, signature: s } } }, null, 1))
fs.writeFileSync("notas.md", v.notas.map(n => "- " + n).join("\n") + "\n\nBaixe **Instalar-Exilio.exe** e dê dois cliques. Quem já tem o app recebe o aviso dentro dele.\n\nProjeto de fã, não afiliado à Grinding Gear Games.\n")'
[ -n "${ENSAIO:-}" ] && exit 0
# rascunho primeiro: o app só enxerga o lançamento quando todos os arquivos já estão lá
gh release create "v$V" pacote/Instalar-Exilio.exe latest.json -R "$R" --draft --target "$GITHUB_SHA" --title "Exílio $V" --notes-file notas.md
gh release edit "v$V" -R "$R" --draft=false --latest
