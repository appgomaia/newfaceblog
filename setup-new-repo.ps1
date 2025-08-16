# Configurar novo repositório GitHub
# https://github.com/appgomaia/newfaceblog.git

Write-Host "🔧 Configurando novo repositório GitHub..." -ForegroundColor Green

# Remover remote antigo
git remote remove origin 2>$null

# Adicionar novo remote
git remote add origin https://github.com/appgomaia/newfaceblog.git

# Verificar configuração
git remote -v

# Fazer push inicial
Write-Host "📤 Fazendo push inicial..." -ForegroundColor Yellow
git add .
git commit -m "Initial commit: FaceBlog multi-tenant platform"
git branch -M main
git push -u origin main

Write-Host "✅ Repositório configurado com sucesso!" -ForegroundColor Green
