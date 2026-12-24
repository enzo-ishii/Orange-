# Base local (desenvolvimento)

Roda o back end único da Orange (NestJS + Prisma + MariaDB, o mesmo para iOS e Android)
no seu computador, Mac, Windows ou Linux. Precisa só do [Docker Desktop](https://www.docker.com/products/docker-desktop/).

```bash
cd infra/local
cp .env.example .env        # BACKEND_DIR = ../../backend (pasta codigo/backend/)
docker compose up -d
docker compose logs -f api  # acompanhar a subida (1ª vez instala dependências)
```

| Endereço | O quê |
|---|---|
| http://localhost:4000/api/health | API |
| http://localhost:8025 | Mailpit: todo e-mail enviado pela API cai aqui, nada sai para fora |
| `127.0.0.1:3306` | Banco MariaDB: abra com DBeaver/TablePlus, usuário e senha do `.env` |

O `backend/.env` (se existir) é carregado; o compose sobrescreve `DATABASE_URL`, `PORT` e o SMTP para os locais.
Para criar o login do dono, ponha `SEED_ADMIN_USERS` no `backend/.env` (formato no `.env.example`).
Sem as chaves do WhatsApp/SMS, o código de login aparece no log da API (`docker compose logs api`).

App: simulador iOS usa `http://localhost:4000/api`; emulador Android `http://10.0.2.2:4000/api`.
Celular de verdade na mesma rede: troque `127.0.0.1:4000:4000` por `4000:4000` e use o IP do computador.

`docker compose down` para · `docker compose down -v` apaga o banco local.
Produção: a mesma pasta `backend/` vai para a VPS com `infra/vps/` (ver `infra/vps/README.md`).
