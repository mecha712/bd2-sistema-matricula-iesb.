-- BACKUP E RESTAURAÇÃO


SET search_path TO academico, public;


-- INVENTÁRIO: contagem + "impressão digital" (hash md5) de cada tabela
--    O hash junta todas as linhas da tabela, em ordem, e calcula o md5
--    (um código de 32 caracteres). Se UMA linha voltar diferente depois
--    da restauração, o código muda. Mesmo código = mesmos dados.
-- RETURNS TABLE: devolve uma linha por tabela (nome, linhas, hash)
CREATE OR REPLACE FUNCTION fn_inventario()
RETURNS TABLE (tabela TEXT, linhas BIGINT, hash TEXT)
LANGUAGE plpgsql AS $$
DECLARE
    t TEXT;
BEGIN
    -- percorre as tabelas do schema academico, em ordem alfabética
    --   pg_class: catálogo do sistema com tabelas, índices, views...
    --   pg_namespace: catálogo dos schemas
    --   relkind = 'r': só tabelas comuns (r = relation; views seriam 'v')
    FOR t IN
        SELECT c.relname
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'academico' AND c.relkind = 'r'
        ORDER BY c.relname
    LOOP
        -- o nome da tabela muda a cada volta, então a consulta é montada
        -- em texto (format) e executada com RETURN QUERY EXECUTE:
        --   x::text           -> a linha inteira da tabela como texto
        --   string_agg(..., '|' ORDER BY x::text) -> junta todas as linhas,
        --                        em ordem fixa, separadas por |
        --   coalesce(..., '') -> tabela vazia vira texto vazio (não NULL)
        --   md5(...)          -> a "impressão digital"
        -- %L coloca o nome como texto; %I como identificador (nome de tabela)
        -- '' dentro do texto = uma aspa simples
        RETURN QUERY EXECUTE format(
            'SELECT %L::text, count(*), md5(coalesce(string_agg(x::text, ''|'' ORDER BY x::text), ''''))
             FROM academico.%I x', t, t);
    END LOOP;
END;
$$;

-- mostra o inventário atual (uma linha por tabela)
SELECT * FROM fn_inventario();


-- ROTEIRO (no TERMINAL)
--    Com o docker-compose do projeto, coloque na frente de cada comando:
--        docker exec -i bd2_projeto_db
--    e use a pasta /backup (ela aparece como backup/ na pasta do projeto):
--        docker exec -i bd2_projeto_db pg_dump -U postgres -d bd2 -Fc -f /backup/bd2.backup
-- =====================================================================
--
-- PASSO 1 · Inventário ANTES (o > grava a saída num arquivo)
--   psql -U postgres -d bd2 -c "SELECT * FROM academico.fn_inventario()" > evidencias/inventario_antes.txt
--
-- PASSO 2 · Papéis e senhas (o pg_dump NÃO leva: papéis são do SERVIDOR)
--   pg_dumpall -U postgres --globals-only > backup/globais.sql
--     --globals-only: só os objetos globais (papéis, senhas), sem dados
--
-- PASSO 3 · Backup do banco no formato custom
--   pg_dump -U postgres -d bd2 -Fc -f backup/bd2.backup
--     -d bd2 = qual banco | -Fc = formato custom | -f = arquivo de saída
--     custom: compactado e permite restaurar só uma parte (ex.: uma tabela).
--     É uma "foto" consistente: o pg_dump lê tudo dentro de uma transação,
--     então quem estiver usando o banco ao mesmo tempo não atrapalha.
--
-- PASSO 4 · Simular o desastre
--   psql -U postgres -c "DROP DATABASE bd2 WITH (FORCE)"
--     WITH (FORCE) derruba as conexões abertas antes de apagar
--     (sem isso, o DROP falha se alguém estiver conectado, ex.: o pgAdmin).
--
-- PASSO 5 · Restaurar
--   psql -U postgres -f backup/globais.sql          (erros "role already exists" são normais)
--   pg_restore -U postgres --create -d postgres backup/bd2.backup
--     --create: recria o próprio banco bd2 antes de restaurar;
--     -d postgres: é só o banco onde ele se conecta para dar o CREATE DATABASE.
--
-- PASSO 6 · Inventário DEPOIS e comparação
--   psql -U postgres -d bd2 -c "SELECT * FROM academico.fn_inventario()" > evidencias/inventario_depois.txt
--   fc evidencias\inventario_antes.txt evidencias\inventario_depois.txt     (Windows)
--   diff evidencias/inventario_antes.txt evidencias/inventario_depois.txt   (Linux/Mac)
--     Nenhuma diferença = mesmas linhas e mesmos hashes = banco restaurado igual.
--
-- EXTRA · Restaurar uma tabela só (ex.: alguém apagou notas por engano)
--   pg_restore -U postgres -d bd2 --data-only -t historico backup/bd2.backup
--     --data-only: só os dados, sem recriar a tabela | -t: qual tabela
--     (antes, esvazie a tabela; se outras tabelas dependem dela, cuidado com as FKs)
--
-- EXTRA · Ver o que tem dentro do arquivo de backup
--   pg_restore -l backup/bd2.backup        (-l = lista o conteúdo)
-- =====================================================================
--
-- POLÍTICA DE BACKUP (o que seria feito em produção)
--   * pg_dump diário às 03:00 (depois do REFRESH da MV das 02:00),
--     guardado por 30 dias; um semanal guardado por 6 meses.
--   * cópia FORA do servidor (outro disco/nuvem): backup no mesmo disco
--     some junto com ele.
--   * backup extra antes e depois de cada janela de lançamento de notas.
--   * RPO (quanto dado se aceita perder): com dump diário, até 24 h.
--     Para reduzir, a evolução é backup FÍSICO contínuo:
--     pg_basebackup + arquivamento do WAL (o "diário" de alterações do
--     PostgreSQL), que permite PITR: restaurar até um instante exato,
--     ex.: 1 minuto antes do erro.
--   * teste de restauração periódico: backup que nunca foi restaurado
--     não é backup confiável.
--
-- LÓGICO x FÍSICO
--   lógico (pg_dump):        gera comandos/dados; restaura em outra versão
--                            do PostgreSQL; mais lento em bancos grandes.
--   físico (pg_basebackup):  copia os arquivos do servidor; rápido; permite
--                            PITR com WAL; exige a mesma versão principal.
-- ==============================================