# FaceBlog Deploy via GitHub - PowerShell
# Repositório: https://github.com/appgomaia/newfaceblog.git

$VPS_IP = "65.181.118.38"
$VPS_USER = "root"
$REPO_URL = "https://github.com/appgomaia/newfaceblog.git"

Write-Host "🚀 FaceBlog GitHub Deploy - $(Get-Date)" -ForegroundColor Green
Write-Host "=========================================="

# 1. Push local changes to GitHub
Write-Host "[STEP 1] Fazendo push para GitHub..." -ForegroundColor Yellow
git add .
git commit -m "Deploy: Atualizações backend porta 5000, endpoints deployment, UI melhorada"
git push origin main

if ($LASTEXITCODE -eq 0) {
    Write-Host "[SUCCESS] ✅ Push para GitHub concluído" -ForegroundColor Green
} else {
    Write-Host "[ERROR] ❌ Falha no push para GitHub" -ForegroundColor Red
    exit 1
}

# 2. Deploy no VPS via git pull
Write-Host "[STEP 2] Fazendo deploy no VPS..." -ForegroundColor Yellow

# Parar serviços
ssh "${VPS_USER}@${VPS_IP}" "pm2 stop faceblog 2>/dev/null || echo 'PM2 já parado'"

# Fazer git pull
ssh "${VPS_USER}@${VPS_IP}" "cd /opt/faceblog && git pull origin main"

# Instalar dependências
ssh "${VPS_USER}@${VPS_IP}" "cd /opt/faceblog && npm install --production"

# Reiniciar serviços
ssh "${VPS_USER}@${VPS_IP}" "cd /opt/faceblog && pm2 restart faceblog || pm2 start src/simple-server.js --name faceblog"

# 3. Verificar status
Write-Host "[STEP 3] Verificando status..." -ForegroundColor Yellow
ssh "${VPS_USER}@${VPS_IP}" "pm2 list | grep faceblog"
ssh "${VPS_USER}@${VPS_IP}" "curl -s http://localhost:5000/health"

Write-Host ""
Write-Host "🎉 Deploy GitHub concluído!" -ForegroundColor Green
Write-Host "URL: https://faceblog.top" -ForegroundColor Cyan
