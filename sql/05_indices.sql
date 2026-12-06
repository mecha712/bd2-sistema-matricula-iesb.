-- 05 · ÍNDICES


SET search_path TO academico, public;
CREATE EXTENSION IF NOT EXISTS pg_trgm;

BEGIN;
DROP INDEX ix_matricula_turma;
DROP INDEX IF EXISTS ix_matricula_turma_ativa;
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) FROM matricula
WHERE turma_id = (SELECT max(id) FROM turma) AND status = 'MATRICULADO';
ROLLBACK;


BEGIN;
DROP INDEX IF EXISTS ix_matricula_turma_ativa;
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) FROM matricula
WHERE turma_id = (SELECT max(id) FROM turma) AND status = 'MATRICULADO';
ROLLBACK;

CREATE INDEX IF NOT EXISTS ix_matricula_turma_ativa
    ON matricula (turma_id)
    WHERE status = 'MATRICULADO';
ANALYZE matricula;

EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*) FROM matricula
WHERE turma_id = (SELECT max(id) FROM turma) AND status = 'MATRICULADO';


SELECT indexrelname                                AS indice,
       pg_size_pretty(pg_relation_size(indexrelid)) AS tamanho
FROM pg_stat_user_indexes
WHERE relname = 'matricula'
ORDER BY pg_relation_size(indexrelid);

BEGIN;
DROP INDEX IF EXISTS ix_historico_risco;
EXPLAIN (ANALYZE, BUFFERS)
SELECT matricula_id, frequencia FROM historico WHERE frequencia < 75;
ROLLBACK;

CREATE INDEX IF NOT EXISTS ix_historico_risco
    ON historico (frequencia)
    WHERE frequencia < 75;
ANALYZE historico;

EXPLAIN (ANALYZE, BUFFERS)
SELECT matricula_id, frequencia FROM historico WHERE frequencia < 75;


BEGIN;                                     -- ANTES
DROP INDEX IF EXISTS ix_aluno_nome_trgm;
EXPLAIN (ANALYZE, BUFFERS)
SELECT matricula, nome FROM aluno WHERE nome ILIKE '%silva%';
ROLLBACK;


CREATE INDEX IF NOT EXISTS ix_aluno_nome_trgm
    ON aluno USING gin (nome gin_trgm_ops);
ANALYZE aluno;

EXPLAIN (ANALYZE, BUFFERS)
SELECT matricula, nome FROM aluno WHERE nome ILIKE '%silva%';



EXPLAIN (ANALYZE, BUFFERS)
SELECT m.id, m.turma_id
FROM matricula m
WHERE m.aluno_id = (SELECT id FROM aluno WHERE matricula = '2412180015');

SELECT relname                                      AS tabela,
       indexrelname                                 AS indice,
       pg_size_pretty(pg_relation_size(indexrelid)) AS tamanho
FROM pg_stat_user_indexes
WHERE schemaname = 'academico'
ORDER BY relname, indexrelname;