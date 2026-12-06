-- VIEWS 

SET search_path TO academico, public;

CREATE OR REPLACE VIEW vw_periodo_atual AS
SELECT id, ano, semestre, data_inicio, data_fim
FROM periodo_letivo
ORDER BY ano DESC, semestre DESC
LIMIT 1;


CREATE OR REPLACE VIEW vw_oferta AS
SELECT t.id          AS turma_id,
       t.sigla       AS turma,
       d.sigla       AS disciplina_sigla,
       d.nome        AS disciplina,
       d.ch_total,
       pr.nome       AS professor,
       t.turno,
       string_agg(
           (ARRAY['dom','seg','ter','qua','qui','sex','sab'])[h.dia_semana]
           || ' ' || to_char(lower(h.horario), 'HH24:MI')
           || '-' || to_char(upper(h.horario), 'HH24:MI')
           || ' (' || s.sigla || ')',
           ', ' ORDER BY h.dia_semana) AS horarios
FROM turma t
JOIN vw_periodo_atual pa ON pa.id = t.periodo_letivo_id
JOIN disciplina d        ON d.id  = t.disciplina_id
JOIN professor pr        ON pr.id = t.professor_id

LEFT JOIN horario h      ON h.turma_id = t.id
LEFT JOIN sala s         ON s.id  = h.sala_id
GROUP BY t.id, t.sigla, d.sigla, d.nome, d.ch_total, pr.nome, t.turno;


CREATE OR REPLACE VIEW vw_vagas AS
SELECT o.turma_id, o.turma, o.disciplina, o.turno,
       t.vagas,
       count(m.id)              AS ocupadas,
       t.vagas - count(m.id)    AS restantes
FROM vw_oferta o  
JOIN turma t          ON t.id = o.turma_id
LEFT JOIN matricula m ON m.turma_id = o.turma_id
                     AND m.status = 'MATRICULADO'
GROUP BY o.turma_id, o.turma, o.disciplina, o.turno, t.vagas;


CREATE OR REPLACE VIEW vw_historico
WITH (security_invoker = true) AS
SELECT a.matricula,
       a.nome                       AS aluno,
       c.sigla                      AS curso,
       p.ano || '/' || p.semestre   AS periodo,
       d.sigla                      AS disciplina_sigla,
       d.nome                       AS disciplina,
       d.ch_total,
       h.nota_a1, h.nota_a2, h.nota_p3,
       h.media_final, h.frequencia, h.situacao
FROM historico h
JOIN matricula m       ON m.id = h.matricula_id
JOIN aluno a           ON a.id = m.aluno_id
LEFT JOIN curso c      ON c.id = a.curso_id
JOIN turma t           ON t.id = m.turma_id
JOIN disciplina d      ON d.id = t.disciplina_id
JOIN periodo_letivo p  ON p.id = t.periodo_letivo_id;

CREATE OR REPLACE VIEW vw_risco_frequencia
WITH (security_invoker = true) AS
SELECT matricula, aluno, curso, periodo, disciplina_sigla, frequencia, situacao
FROM vw_historico
WHERE frequencia < 75;

DROP MATERIALIZED VIEW IF EXISTS mv_indicadores_curso;
CREATE MATERIALIZED VIEW mv_indicadores_curso AS
SELECT c.id                         AS curso_id,
       c.sigla                      AS curso,
       p.id                         AS periodo_id,
       p.ano || '/' || p.semestre   AS periodo,
       count(*)                                         AS resultados,
       count(DISTINCT m.aluno_id)                       AS alunos,
       count(*) FILTER (WHERE h.situacao = 'APROVADO')  AS aprovados,
       round(100.0 * count(*) FILTER (WHERE h.situacao = 'APROVADO')
             / count(*), 1)                             AS taxa_aprovacao,
       round(avg(h.media_final), 2)                     AS media_geral,
       round(avg(h.frequencia), 1)                      AS frequencia_media
FROM historico h
JOIN matricula m       ON m.id = h.matricula_id
JOIN aluno a           ON a.id = m.aluno_id
JOIN curso c           ON c.id = a.curso_id
JOIN turma t           ON t.id = m.turma_id
JOIN periodo_letivo p  ON p.id = t.periodo_letivo_id
WHERE h.situacao <> 'CURSANDO'
GROUP BY c.id, c.sigla, p.id, p.ano, p.semestre;

CREATE UNIQUE INDEX uq_mv_indicadores ON mv_indicadores_curso (curso_id, periodo_id);

SELECT * FROM vw_periodo_atual;

SELECT turma, disciplina, turno, horarios FROM vw_oferta ORDER BY turma LIMIT 5;

SELECT turma, disciplina, vagas, ocupadas, restantes
FROM vw_vagas ORDER BY restantes, turma LIMIT 5;

SELECT * FROM vw_historico WHERE matricula = '2412180015' ORDER BY periodo, disciplina_sigla;

SELECT * FROM mv_indicadores_curso ORDER BY curso, periodo;

BEGIN;
UPDATE historico SET nota_a1 = 0, nota_a2 = 0, nota_p3 = NULL, situacao = 'REPROVADO_NOTA'
WHERE id = (SELECT min(id) FROM historico WHERE situacao = 'APROVADO');

SELECT (SELECT count(*) FROM historico h JOIN matricula m ON m.id = h.matricula_id
          JOIN aluno a ON a.id = m.aluno_id
         WHERE h.situacao = 'APROVADO' AND a.curso_id IS NOT NULL)    AS aprovados_na_tabela,
       (SELECT sum(aprovados) FROM mv_indicadores_curso)              AS aprovados_na_mv;

REFRESH MATERIALIZED VIEW mv_indicadores_curso;
SELECT (SELECT count(*) FROM historico h JOIN matricula m ON m.id = h.matricula_id
          JOIN aluno a ON a.id = m.aluno_id
         WHERE h.situacao = 'APROVADO' AND a.curso_id IS NOT NULL)    AS aprovados_na_tabela,
       (SELECT sum(aprovados) FROM mv_indicadores_curso)              AS aprovados_na_mv;
ROLLBACK;                                  -- desfaz TUDO desde o BEGIN (o UPDATE e o REFRESH)