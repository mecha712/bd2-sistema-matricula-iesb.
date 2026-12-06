# Sistema de Matrícula Acadêmica — Banco de Dados II

Autor: Gabriel Marques Saraiva

Banco de dados PostgreSQL para um sistema de matrícula: campi, cursos, currículos,
disciplinas e pré-requisitos, turmas e horários, alunos, matrículas e histórico.

## Modelo conceitual

![Modelo conceitual](docs/DER_conceitual.drawio.png)

## Modelo lógico

![Modelo lógico](docs/DER_logico.drawio.png)

Os dois PNGs têm o diagrama embutido: abra no draw.io (ou na extensão
Draw.io Integration do VS Code) para editar.

## Estrutura

```
docs/        diagramas e documentação do modelo (MODELO.md)
docker/      configuração do pgAdmin (servidor já cadastrado)
sql/         scripts, executados em ordem (01 a 09)
evidencias/  planos EXPLAIN ANALYZE e testes de concorrência
demo/        scripts usados na apresentação ao vivo
```

## Como executar

Pré-requisito: Docker Desktop aberto.

```bash
docker compose up -d
```

Na primeira subida, o PostgreSQL 17 cria o banco `bd2` e executa sozinho os
scripts `sql/01_ddl.sql` a `sql/09_auditoria.sql`, em ordem. Acompanhe com
`docker compose logs -f db` (aparece "database system is ready" no fim).

| Serviço | Endereço | Acesso |
|---|---|---|
| PostgreSQL | `localhost:5434`, banco `bd2` | usuário `postgres`, senha `iesb2026` |
| pgAdmin | http://localhost:5051 | `aluno@iesb.br` / `iesb2026`; servidor "BD2 Projeto" já cadastrado (senha `iesb2026`) |

## Passo a passo pelo pgAdmin (navegador)

### 1. Subir os containers

1. Abra o **Docker Desktop** e espere aparecer *Engine running* no rodapé.
2. Abra um terminal **na pasta do projeto** (no VS Code: *Terminal → New Terminal*) e rode:

   ```bash
   docker compose up -d
   ```

   Pelo VS Code também dá: botão direito no `docker-compose.yml` → **Compose Up**
   (precisa da extensão Docker).
3. Confira se o banco terminou de subir:

   ```bash
   docker compose ps
   ```

   O `bd2_projeto_db` tem que estar **healthy** e o `bd2_projeto_pgadmin`,
   **running**. Na primeira subida os scripts 01 a 09 rodam sozinhos e isso
   leva alguns segundos; o pgAdmin só inicia depois que o banco fica healthy.

### 2. Entrar no pgAdmin

1. No navegador, abra **http://localhost:5051**
   (se der erro de conexão, espere uns 20 s e atualize: o pgAdmin demora a iniciar).
2. Login: **aluno@iesb.br** / senha **iesb2026**.
3. No painel da esquerda, expanda **Servers → BD2 Projeto**.
   Quando pedir senha, digite **iesb2026** e marque *Save Password*.

O servidor já vem cadastrado pelo arquivo `docker/pgadmin_servers.json`
(host `db`, porta `5432`). Se precisar cadastrar à mão: botão direito em
*Servers → Register → Server*; aba *General*: nome `BD2 Projeto`; aba
*Connection*: host **`db`** (não `localhost`: dentro do Docker o banco se chama
`db`), porta **5432**, banco `bd2`, usuário `postgres`, senha `iesb2026`.

### 3. Conferir que o banco subiu

1. Expanda **Databases → bd2 → Schemas → academico → Tables**:
   devem aparecer 16 tabelas (15 do modelo + `log_matricula`).
2. Clique em **bd2** e abra o **Query Tool** (botão direito → *Query Tool*,
   ou `Alt+Shift+Q`).
3. Rode a conferência (`F5` executa):

   ```sql
   SET search_path TO academico, public;
   SELECT tabela, linhas FROM fn_inventario() ORDER BY tabela;
   ```

   Esperado: `aluno` 800, `matricula` 9400, `historico` 9158, `turma` 205.

### 4. Executar os scripts e as consultas

- **Abrir um script:** o jeito mais rápido é abrir o arquivo da pasta `sql/` no
  VS Code (ou no Bloco de Notas), `Ctrl+A`, `Ctrl+C` e colar no Query Tool.
  Pelo próprio pgAdmin: ícone de pasta (*Open File*, `Ctrl+O`) → botão
  **Upload** → arraste o `.sql` da pasta `sql/` do projeto → depois selecione
  o arquivo enviado e clique em *Select*.
- **Executar tudo:** `F5` (ou o botão ▶).
- **Executar só um trecho:** selecione as linhas com o mouse e aperte `F5`;
  só a seleção roda. É assim que se roda uma consulta de cada vez do
  `03_consultas.sql`.
- **Plano de execução:** selecione a consulta e use *Explain Analyze*
  (`Shift+F7`) para ver o plano em forma gráfica, ou rode o
  `EXPLAIN (ANALYZE, BUFFERS)` do `05_indices.sql` para ver em texto.
- **Duas sessões (concorrência do 06):** abra **dois** Query Tools no `bd2`;
  cada aba é uma conexão separada.
- Toda aba nova precisa de `SET search_path TO academico, public;` antes das
  consultas (ou escreva `academico.tabela`).

### 5. Recriar o banco pelo pgAdmin (sem terminal)

Rodar o **01** apaga e recria o schema `academico`. Depois execute os outros
**na ordem**, um por vez: 02 → 03 → 04 → 05 → 06 → 07 → 08 → 09.
Pular um script quebra os seguintes (o 09, por exemplo, depende das roles
criadas no 07).

### 6. Desligar

```bash
docker compose down      # para os containers; os dados ficam guardados
docker compose down -v   # para e APAGA o banco (na próxima subida os scripts rodam de novo)
```

Recomeçar do zero (apaga os dados e roda os scripts de novo):

```bash
docker compose down -v
docker compose up -d
```

Backup (script 08), com o arquivo saindo na pasta `backup/` do projeto:

```bash
docker exec bd2_projeto_db pg_dump -U postgres -d bd2 -Fc -f /backup/bd2.backup
```
