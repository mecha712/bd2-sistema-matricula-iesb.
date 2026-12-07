# Sistema de Matrícula Acadêmica — Banco de Dados II

Projeto acadêmico da disciplina Banco de Dados II (CCO072) · IESB · 2026/2
Autor: Gabriel Marques Saraiva

Banco de dados PostgreSQL para um sistema de matrícula: campi, cursos, currículos,
disciplinas e pré-requisitos, turmas e horários, alunos, matrículas e histórico.

## Modelo conceitual

![Modelo conceitual](docs/DER_conceitual.drawio.png)

## Modelo lógico

![Modelo lógico](docs/DER_logico.drawio.png)

Os dois PNGs têm o diagrama embutido: abra no draw.io (ou na extensão
Draw.io Integration do VS Code) para editar.

---

## O que tem nesta pasta

| Arquivo / pasta | Para que serve |
|---|---|
| `docker-compose.yml` | Diz ao Docker como criar o banco e o pgAdmin: nome dos contêineres, portas, senhas, onde guardar os dados. |
| `docker/pgadmin_servers.json` | Deixa o servidor do projeto já cadastrado no pgAdmin do navegador. |
| `sql/` | Os scripts do projeto, numerados na ordem em que rodam. |
| `docs/` | Diagramas conceitual e lógico e a documentação do modelo (`MODELO.md`). |
| `evidencias/EXPLAIN_ANALYZE.md` | O EXPLAIN antes e depois de cada índice, com o ganho medido. |
| `demo/ROTEIRO.md` | Roteiro da demonstração ao vivo. |
| `AUTORES.md` | A frente de cada integrante. |
| `backup/` | Criada na primeira subida; recebe os arquivos de backup (fica fora do Git). |

| Script | O que faz |
|---|---|
| `01_ddl.sql` | Cria o schema `academico`, os tipos, domínios, tabelas, chaves e restrições de integridade. |
| `02_carga.sql` | Carrega os dados (800 alunos, 204 turmas, 9.400 matrículas, 9.158 históricos). Sempre gera os mesmos dados. |
| `03_consultas.sql` | As 10 consultas (CTE, CTE recursiva, funções de janela). |
| `04_views.sql` | 5 views e 1 materialized view. |
| `05_indices.sql` | Os índices (parcial, trigramas, composto), com EXPLAIN antes e depois. |
| `06_transacoes.sql` | A disputa pela última vaga e as duas correções (`FOR UPDATE` e `SERIALIZABLE`). |
| `07_seguranca.sql` | Papéis (aluno, secretaria, coordenação), GRANT/REVOKE e segurança por linha (RLS). |
| `08_backup.sql` | A função de inventário (`fn_inventario`), usada para conferir o backup, e o procedimento de backup. |
| `09_auditoria.sql` | Bônus: auditoria das matrículas em JSONB com índice GIN. |

---

## Resumo rápido

Para quem já leu o passo a passo e só quer os comandos. Tudo no cmd, **dentro da pasta do projeto**, com o Docker Desktop aberto.

**1. Subir e conferir**

```
cd /d "C:\caminho\da\pasta\bd2-sistema-matricula-iesb"
docker compose up -d --wait
docker compose ps
docker exec bd2_projeto_db psql -U postgres -d bd2 -c "SELECT * FROM academico.fn_inventario();"
```

**2. Abrir o pgAdmin no navegador:** http://localhost:5051

| Campo | Valor |
|---|---|
| E-mail | `aluno@iesb.br` |
| Senha | `iesb2026` |

Expanda **Servers → BD2 Projeto** (senha `iesb2026`, ligue *Save Password*) → **Databases → bd2 → Schemas → academico → Tables**. Se o servidor não aparecer, cadastre à mão (botão direito em **Servers → Register → Server...**):

| Campo | Valor |
|---|---|
| Name (aba General) | `BD2 Projeto` |
| Host name/address | `db` |
| Port | `5432` |
| Maintenance database | `bd2` |
| Username | `postgres` |
| Password | `iesb2026` |

No Query Tool, comece sempre com `SET search_path TO academico, public;`.

**3. Desligar**

```
docker compose down
```

---

## Antes de começar

1. **Abra o Docker Desktop** e espere aparecer *Engine running* no rodapé (a baleia fica parada). Sem ele aberto, nenhum comando `docker` funciona.
2. **Tenha a pasta do projeto no computador**: `git clone` do repositório ou a pasta extraída do zip (botão direito no zip → *Extrair tudo*). Não rode de dentro do zip.
3. **Na primeira vez precisa de internet**: o Docker baixa o PostgreSQL 17 e o pgAdmin.

---

## Parte 1 — Subir o banco pelo cmd

### Passo 1: abrir o cmd dentro da pasta do projeto

Abra a pasta `bd2-sistema-matricula-iesb` no Explorador de Arquivos, clique na **barra de endereço** (onde aparece o caminho da pasta), apague o que estiver escrito, digite `cmd` e aperte **Enter**.

Outra forma: abra o cmd pelo menu Iniciar e vá até a pasta com `cd /d "C:\caminho\da\pasta\bd2-sistema-matricula-iesb"`.
No VS Code: *Terminal → New Terminal* já abre na pasta do projeto.

### Passo 2: conferir se o Docker está respondendo

```
docker ps
```

> **Para que serve:** lista os contêineres ligados. Se aparecer uma tabela (mesmo vazia), o Docker está funcionando. Se aparecer erro, o Docker Desktop está fechado.

### Passo 3: criar e ligar o banco e o pgAdmin

```
docker compose up -d --wait
```

> **Para que serve cada parte:**
> - `docker compose up` — cria e liga o que está descrito no `docker-compose.yml`: o banco (`bd2_projeto_db`) e o pgAdmin (`bd2_projeto_pgadmin`).
> - `-d` — roda em segundo plano, e o cmd fica livre para você continuar.
> - `--wait` — só devolve o cmd quando o banco estiver **pronto** para uso e o pgAdmin estiver ligado.

Na primeira vez leva de 1 a 3 minutos, porque baixa as imagens e o PostgreSQL roda sozinho os scripts `sql/01` a `sql/09`, em ordem alfabética (a pasta `sql/` é montada em `/docker-entrypoint-initdb.d`). Quando terminar, aparece algo como `Container bd2_projeto_db Healthy`. Nas próximas vezes sobe em segundos, com os dados como você deixou.

### Passo 4: conferir se o banco está ligado

```
docker compose ps
```

> **Para que serve:** tem que aparecer `bd2_projeto_db` com o status `Up ... (healthy)` e `bd2_projeto_pgadmin` com `Up`. *healthy* quer dizer que o banco terminou de ser criado e está aceitando conexões.

### Passo 5 (opcional): conferir os dados pelo próprio cmd

```
docker exec bd2_projeto_db psql -U postgres -d bd2 -c "SELECT * FROM academico.fn_inventario();"
```

> **Para que serve:** `docker exec` roda um comando **dentro** do contêiner. Aqui ele abre o `psql` no banco `bd2` e mostra quantas linhas tem cada tabela, com uma assinatura (md5) do conteúdo. Esperado: 16 tabelas, com `aluno` 800, `matricula` 9400 e `historico` 9158.

---

## Parte 2 — Abrir no pgAdmin pelo navegador

Nesse modo, o pgAdmin roda dentro do Docker e você usa pelo Chrome (ou outro navegador). Ele **já foi ligado no Passo 3**, junto com o banco: não precisa de nenhum comando a mais.

### Passo B1: abrir no navegador

Digite na barra de endereço do navegador:

```
http://localhost:5051
```

Se aparecer *Não é possível acessar esse site*, espere uns 30 segundos e aperte F5 (o pgAdmin demora a iniciar). Entre com:

| Campo | Valor |
|---|---|
| E-mail | `aluno@iesb.br` |
| Senha | `iesb2026` |

### Passo B2: abrir o servidor do projeto

Na lateral esquerda, expanda **Servers → BD2 Projeto**. Quando pedir senha, digite `iesb2026` e ligue **Save Password**.

O servidor já vem cadastrado pelo arquivo `docker/pgadmin_servers.json`. Se ele não aparecer, cadastre à mão:

1. Botão direito em **Servers** → **Register** → **Server...**
2. Aba **General**: em **Name**, escreva `BD2 Projeto` (é só um apelido).
3. Aba **Connection**:

| Campo | Valor |
|---|---|
| Host name/address | `db` |
| Port | `5432` |
| Maintenance database | `bd2` |
| Username | `postgres` |
| Password | `iesb2026` |

4. Ligue **Save password** e clique em **Save**.

> **Por que `db` e porta `5432`, e não `localhost` e `5434`:** o pgAdmin e o banco estão na mesma rede do Docker, criada pelo `docker-compose.yml`. Dentro dela, o banco se chama `db` (o nome do serviço) e atende na porta interna `5432`. Para o pgAdmin, `localhost` seria o próprio contêiner do pgAdmin, onde não tem banco nenhum. A porta `5434` é a porta "de fora", usada pelo que roda direto no Windows (Parte 3). Também funciona `host.docker.internal` com a porta `5434`: é o caminho do contêiner até o seu computador.

### Passo B3: ver as tabelas e rodar uma consulta

1. Abra **Servers → BD2 Projeto → Databases → bd2 → Schemas → academico → Tables**: aparecem 16 tabelas (15 do modelo + `log_matricula`). Aparece também o banco `postgres`, mas o do projeto é o **`bd2`**.
2. Clique com o botão direito em **bd2** → **Query Tool** (ou `Alt+Shift+Q`).
3. Digite e aperte **F5** (ou o botão ▶):

```sql
SET search_path TO academico, public;
SELECT * FROM fn_inventario();
```

> **Para que serve o `SET search_path`:** as tabelas estão no schema `academico`, e não no `public`. O `SET` diz onde procurar, e vale só para aquela aba. Sem ele, escreva o nome completo: `academico.aluno`.

### Passo B4: executar os scripts e as consultas

- **Abrir um script:** abra o arquivo da pasta `sql/` no VS Code (ou no Bloco de Notas), `Ctrl+A`, `Ctrl+C` e cole no Query Tool. Pelo próprio pgAdmin: ícone de pasta (*Open File*, `Ctrl+O`) → botão **Upload** → arraste o `.sql` → selecione o arquivo enviado e clique em *Select*.
- **Executar tudo:** `F5`.
- **Executar só um trecho:** selecione as linhas com o mouse e aperte `F5`; só a seleção roda. É assim que se roda uma consulta de cada vez do `03_consultas.sql`.
- **Plano de execução:** selecione a consulta e aperte `Shift+F7` (*Explain Analyze*) para ver o plano em forma gráfica, ou rode o `EXPLAIN (ANALYZE, BUFFERS)` do `05_indices.sql` para ver em texto.
- **Duas sessões (concorrência do 06):** abra **dois** Query Tools no `bd2`; cada aba é uma conexão separada.

---

## Parte 3 — Abrir no pgAdmin aplicativo (instalado no Windows)

Nesse modo, o pgAdmin é um programa instalado no computador. Se ainda não tiver, baixe em **pgadmin.org** → *Download* → *Windows* e instale normalmente. O banco continua rodando no Docker (Parte 1).

1. Abra o **pgAdmin 4** pelo menu Iniciar. Na primeira vez ele pode pedir para criar uma senha mestra (é só do pgAdmin, escolha uma e anote).
2. Clique com o botão direito em **Servers** → **Register** → **Server...**
3. Aba **General**: **Name** = `BD2 Projeto`.
4. Aba **Connection**:

| Campo | Valor |
|---|---|
| Host name/address | `localhost` |
| Port | `5434` |
| Maintenance database | `bd2` |
| Username | `postgres` |
| Password | `iesb2026` |

5. Ligue **Save password** e clique em **Save**.
6. Para ver as tabelas e rodar consultas, siga os **Passos B3 e B4**.

> **Por que aqui é `localhost` e `5434`:** o aplicativo roda direto no Windows, e não dentro do Docker. Para ele, `localhost` é o seu computador, e o `docker-compose.yml` liga a porta `5434` do computador à porta `5432` do banco (`"5434:5432"`). A porta é 5434, e não a padrão 5432, para não brigar com um PostgreSQL instalado no Windows nem com o banco da BD I (5433).

**Resumo da diferença:**

| | pgAdmin no navegador | pgAdmin aplicativo |
|---|---|---|
| Onde roda | Dentro do Docker | Instalado no Windows |
| Como abre | `http://localhost:5051` | Menu Iniciar → pgAdmin 4 |
| Host para o banco | `db` (ou `host.docker.internal`) | `localhost` |
| Porta do banco | `5432` (ou `5434` com `host.docker.internal`) | `5434` |
| Servidor cadastrado | Já vem pronto | Cadastrar uma vez |

---

## Parte 4 — Desligar

Feche o pgAdmin (a aba do navegador ou o aplicativo). Depois, no cmd, **dentro da pasta do projeto**:

### Passo D1: desligar o banco e o pgAdmin

```
docker compose down
```

> **Para que serve:** pede ao PostgreSQL para parar com calma (gravando tudo no disco) e remove os dois contêineres. **Os dados não somem:** ficam guardados nos volumes `bd2_pgdata` (banco) e `bd2_pgadmin` (login e senha salva do pgAdmin).

### Passo D2: fechar o Docker Desktop (opcional)

Clique com o botão direito na baleia, perto do relógio → **Quit Docker Desktop**. Isso libera a memória do computador.

### Na próxima vez

Com o Docker Desktop aberto e o cmd na pasta do projeto:

```
docker compose up -d --wait
```

Liga o banco, com os dados como você deixou, e o pgAdmin do navegador. Depois é só abrir `http://localhost:5051` ou o aplicativo.

---

## Recriar o banco do zero

Use só se quiser voltar o banco ao estado original (por exemplo, se algo deu errado ou depois de mudar um script):

```
docker compose down -v
docker compose up -d --wait
```

> **Para que serve:** o `-v` **apaga os volumes** com os dados. Na subida seguinte, o PostgreSQL roda os scripts 01 a 09 de novo e cria o banco do início. Os scripts só rodam quando o volume está vazio: mudar um `.sql` e dar só `up` não muda o banco.

**Pelo pgAdmin, sem apagar o volume:** rode o `01_ddl.sql` (ele apaga e recria o schema `academico`) e depois os outros **na ordem**, um por vez: 02 → 03 → 04 → 05 → 06 → 07 → 08 → 09. Pular um script quebra os seguintes (o 09, por exemplo, depende dos papéis criados no 07).

---

## Backup e restauração

Tudo no cmd, dentro da pasta do projeto, com o banco ligado. A pasta `backup/` do projeto está ligada à pasta `/backup` do contêiner, então os arquivos aparecem direto nela, sem precisar copiar.

### Passo 1: guardar o inventário de antes

```
docker exec bd2_projeto_db psql -U postgres -d bd2 -c "SELECT * FROM academico.fn_inventario();"
```

### Passo 2: fazer o backup

```
docker exec bd2_projeto_db pg_dumpall -U postgres --globals-only -f /backup/globais.sql
docker exec bd2_projeto_db pg_dump -U postgres -d bd2 -Fc -f /backup/bd2.backup
```

> **Para que serve:**
> - `pg_dumpall --globals-only` — salva os papéis e as senhas (g_aluno, g_secretaria, g_coordenacao e os logins). Eles pertencem ao servidor, e não ao banco, por isso o `pg_dump` não os leva.
> - `pg_dump -Fc` — salva o banco `bd2` inteiro (tabelas, dados, índices, views, funções, permissões, políticas de RLS), num arquivo compactado. É uma "foto" consistente: lê tudo dentro de uma única transação, com o banco ligado.

### Passo 3: apagar e restaurar

```
docker exec bd2_projeto_db dropdb -U postgres --force bd2
docker exec bd2_projeto_db pg_restore -U postgres -d postgres --create --exit-on-error /backup/bd2.backup
```

> **Para que serve:**
> - `dropdb --force` — apaga o banco `bd2`, derrubando quem estiver conectado (inclusive o pgAdmin, que reconecta sozinho depois).
> - `pg_restore --create` — conecta no banco `postgres`, recria o banco `bd2` e devolve todo o conteúdo.
> - `--exit-on-error` — para no primeiro erro, em vez de restaurar pela metade.

Se for restaurar num servidor novo, onde os papéis ainda não existem, rode isto **antes** do `pg_restore`:

```
docker exec bd2_projeto_db psql -U postgres -d postgres -f /backup/globais.sql
```

### Passo 4: conferir se voltou igual

Rode de novo o inventário do Passo 1:

```
docker exec bd2_projeto_db psql -U postgres -d bd2 -c "SELECT * FROM academico.fn_inventario();"
```

As contagens e as assinaturas (md5) de cada tabela têm de ser **iguais** às de antes do backup.

---

## Deu problema?

| O que aparece | O que fazer |
|---|---|
| `docker: command not found` ou `cannot connect to the Docker daemon` | O Docker Desktop está fechado. Abra e espere aparecer *Engine running*. |
| `no configuration file provided: not found` | O cmd não está dentro da pasta do projeto. Volte ao Passo 1. |
| `port is already allocated` ao subir o banco | Outro programa usa a porta 5434. No `docker-compose.yml`, troque `"5434:5432"` por `"5435:5432"` e use 5435 no pgAdmin aplicativo. |
| `port is already allocated` ao subir o pgAdmin | Outro programa usa a porta 5051. Troque `"5051:80"` por `"5052:80"` e abra `http://localhost:5052`. |
| Navegador: *Não é possível acessar esse site* (`ERR_CONNECTION_REFUSED`) | O pgAdmin ainda está iniciando: espere 30 s e aperte F5. Se continuar, veja `docker compose logs pgadmin --tail 40`. |
| `The user does not have permission to read and write to the specified storage directory` | Os dados do pgAdmin ficaram com permissão errada. Rode `docker compose down`, `docker volume rm bd2-sistema-matricula-iesb_bd2_pgadmin` e `docker compose up -d --wait` (o banco não é apagado). |
| `dependency failed to start: container bd2_projeto_db is unhealthy` | Algum script da pasta `sql/` deu erro. Veja qual com `docker compose logs db`, corrija e recrie do zero. |
| pgAdmin: `Unable to connect to server` / `Connection refused` | Confira o host e a porta (`db`/`5432` no navegador, `localhost`/`5434` no aplicativo) e se o banco está ligado (`docker compose ps`). |
| `password authentication failed` | A senha é `iesb2026`, tudo minúsculo. |
| `relation "aluno" does not exist` | Faltou o `SET search_path TO academico, public;` na aba, ou a Query Tool está no banco `postgres`. Abra a Query Tool clicando com o botão direito no banco **`bd2`**. |
| O banco ficou "pela metade" depois de um erro | Recrie do zero (seção acima). |
