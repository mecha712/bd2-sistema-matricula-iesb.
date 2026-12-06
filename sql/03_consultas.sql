-- CONSULTAS

SET search_path TO academico, public;


-- ---------------------------------------------------------------------
-- C1 · ORDER BY + LIMIT
-- Pergunta: quais são as 5 disciplinas com maior carga horária?
-- Sem ORDER BY, "as 5 primeiras" não significa nada: o banco devolve as
-- linhas em qualquer ordem.
-- ---------------------------------------------------------------------
SELECT sigla, nome, ch_teorica, ch_pratica, ch_total   -- colunas mostradas
FROM disciplina                                        -- de onde vêm
ORDER BY ch_total DESC, sigla      -- DESC = maior primeiro; empate desfeito
LIMIT 5;                           -- só as 5 primeiras linhas


-- Pergunta: o que está sendo oferecido no período atual (turma,
-- disciplina, professor e todos os horários numa célula só)?
-- Cada JOIN segue uma FK: turma -> disciplina, turma -> professor,
-- turma <- horario, horario -> sala.
SELECT t.sigla                                   AS turma,
       d.nome                                    AS disciplina,
       pr.nome                                   AS professor,
       t.turno,
       -- string_agg(texto, separador ORDER BY ...): junta os textos de
       -- várias linhas do grupo numa só (no MySQL: GROUP_CONCAT)
       string_agg(
           -- (ARRAY[...])[n]: pega o nome do dia na posição dia_semana
           (ARRAY['dom','seg','ter','qua','qui','sex','sab'])[h.dia_semana]
           -- lower()/upper(): início e fim do intervalo (timerange)
           -- to_char(..., 'HH24:MI'): formata a hora como 19:00
           || ' ' || to_char(lower(h.horario), 'HH24:MI')
           || '-' || to_char(upper(h.horario), 'HH24:MI')
           || ' (' || s.sigla || ')',
           ', ' ORDER BY h.dia_semana)           AS horarios
FROM turma t                                     -- t, d, pr, h, s = apelidos das tabelas
JOIN disciplina d ON d.id  = t.disciplina_id     -- JOIN = INNER JOIN: só linhas com par
JOIN professor pr ON pr.id = t.professor_id
JOIN horario h    ON h.turma_id = t.id
JOIN sala s       ON s.id  = h.sala_id
-- subconsulta escalar (devolve 1 valor): o id do semestre mais recente
WHERE t.periodo_letivo_id = (SELECT id FROM periodo_letivo
                             ORDER BY ano DESC, semestre DESC LIMIT 1)
-- GROUP BY: uma linha por turma; toda coluna do SELECT que não está
-- dentro de função agregada (string_agg) precisa estar aqui
GROUP BY t.id, t.sigla, d.nome, pr.nome, t.turno
ORDER BY t.sigla
LIMIT 10;


-- Pergunta: como foi o desempenho de cada curso (aprovados, reprovados
-- e taxa de aprovação), só para cursos com pelo menos 100 resultados?
-- WHERE filtra LINHAS antes de agrupar; HAVING filtra GRUPOS depois.

SELECT c.sigla                                                    AS curso,
       count(*)                                                   AS resultados,
       -- FILTER (WHERE ...): o count só conta as linhas que atendem
       count(*) FILTER (WHERE h.situacao = 'APROVADO')            AS aprovados,
       count(*) FILTER (WHERE h.situacao = 'REPROVADO_NOTA')      AS reprov_nota,
       count(*) FILTER (WHERE h.situacao = 'REPROVADO_FALTA')     AS reprov_falta,
       -- 100.0 (com ponto) força divisão decimal; 100 * inteiro / inteiro
       -- faria divisão inteira e cortaria as casas
       round(100.0 * count(*) FILTER (WHERE h.situacao = 'APROVADO') / count(*), 1)
                                                                  AS taxa_aprovacao
FROM historico h
JOIN matricula m ON m.id = h.matricula_id        -- histórico -> matrícula
JOIN aluno a     ON a.id = m.aluno_id            -- matrícula -> aluno
JOIN curso c     ON c.id = a.curso_id            -- aluno -> curso
WHERE h.situacao <> 'CURSANDO'                   -- só resultados finais (<> = diferente)
GROUP BY c.sigla                                 -- um grupo por curso
HAVING count(*) >= 100                           -- filtro sobre o GRUPO
ORDER BY taxa_aprovacao DESC;                    -- ORDER BY pode usar o apelido


-- Pergunta: qual a ocupação de TODAS as turmas do período atual,
-- inclusive as que não têm nenhum aluno?
--   * LEFT JOIN mantém TODAS as turmas (tabela da esquerda); onde não há
--     matrícula, as colunas de m vêm NULL.
--   * count(m.id), e não count(*): na turma vazia a única linha tem
--     m.id = NULL; count(*) contaria essa linha "fantasma" como 1,
--     count(m.id) ignora NULL e dá 0.
--   * o filtro sobre matrícula (status) fica no ON: no WHERE ele
--     descartaria as linhas com NULL e o LEFT JOIN viraria INNER na prática.
-- ---------------------------------------------------------------------
SELECT t.sigla                         AS turma,
       d.nome                          AS disciplina,
       t.vagas,
       count(m.id)                     AS ocupadas,
       t.vagas - count(m.id)           AS restantes,
       round(100.0 * count(m.id) / t.vagas, 1) AS pct_ocupacao
FROM turma t
JOIN disciplina d     ON d.id = t.disciplina_id
LEFT JOIN matricula m ON m.turma_id = t.id
                     AND m.status = 'MATRICULADO'      -- filtro NO ON (ver acima)
WHERE t.periodo_letivo_id = (SELECT id FROM periodo_letivo
                             ORDER BY ano DESC, semestre DESC LIMIT 1)
GROUP BY t.id, t.sigla, d.nome, t.vagas
ORDER BY ocupadas, t.sigla;                            -- as vazias aparecem primeiro


-- Pergunta: quais alunos ativos NÃO têm nenhuma matrícula no período
-- atual (possível evasão ou quem já terminou a matriz)?
-- EXISTS pergunta só "existe alguma linha?"; o SELECT 1 lá dentro é
-- simbólico. NOT EXISTS é seguro com NULL; NOT IN com uma lista que
-- contenha NULL devolveria zero linhas, sem dar erro.

SELECT a.matricula, a.nome, c.sigla AS curso, a.ingresso
FROM aluno a
LEFT JOIN curso c ON c.id = a.curso_id          -- LEFT: aluno especial não tem curso
WHERE a.ativo                                   -- o mesmo que a.ativo = true
  AND NOT EXISTS (
        -- subconsulta CORRELACIONADA: usa a.id da linha de fora,
        -- então roda (logicamente) uma vez para cada aluno
        SELECT 1
        FROM matricula m
        JOIN turma t ON t.id = m.turma_id
        WHERE m.aluno_id = a.id
          AND t.periodo_letivo_id = (SELECT id FROM periodo_letivo
                                     ORDER BY ano DESC, semestre DESC LIMIT 1)
      )
ORDER BY a.ingresso, a.matricula
LIMIT 15;


-- Pergunta: quais alunos têm média geral acima da média do próprio curso?
-- A CTE (WITH) calcula a média de cada aluno uma vez e dá um nome ao
-- resultado; a consulta de baixo usa esse nome como se fosse uma tabela.

WITH media_aluno AS (                            -- etapa 1: média de cada aluno
    SELECT a.id, a.matricula, a.nome, c.sigla AS curso,
           round(avg(h.media_final), 2) AS media -- avg = média; round = 2 casas
    FROM aluno a
    JOIN curso c     ON c.id = a.curso_id
    JOIN matricula m ON m.aluno_id = a.id
    JOIN historico h ON h.matricula_id = m.id
    WHERE h.media_final IS NOT NULL              -- ignora quem ainda não tem média
    GROUP BY a.id, a.matricula, a.nome, c.sigla
)
SELECT ma.matricula, ma.nome, ma.curso, ma.media,
       -- subconsulta correlacionada no SELECT: média do curso DESTA linha
       (SELECT round(avg(m2.media), 2)
        FROM media_aluno m2
        WHERE m2.curso = ma.curso)           AS media_do_curso
FROM media_aluno ma
-- a mesma ideia no WHERE: compara o aluno com a média do curso dele
WHERE ma.media > (SELECT avg(m2.media)
                  FROM media_aluno m2
                  WHERE m2.curso = ma.curso)
ORDER BY ma.curso, ma.media DESC
LIMIT 15;


-- Pergunta: tudo o que CCO072 (Banco de Dados II) exige, direta ou
-- indiretamente, com o caminho de cada exigência.
-- Estrutura obrigatória de uma CTE recursiva:
--   (1) ÂNCORA: o ponto de partida (roda uma vez)
--   (2) UNION ALL
--   (3) TERMO RECURSIVO: usa a própria CTE; repete até não achar nada novo
-- Um SELF JOIN comum só alcançaria UM nível; a recursão desce todos.
-- MDC118 aparece duas vezes: CCO072 exige MDC118 direto e via CCO061.
-- Isso é um LOSANGO (dois caminhos), não um ciclo.

WITH RECURSIVE arvore AS (
    -- (1) âncora: a própria CCO072, no nível 0
    SELECT d.id, d.sigla, d.nome, 0 AS nivel,
           ARRAY[d.id]        AS visitados,    -- lista dos ids já percorridos
           d.sigla::text      AS caminho       -- texto do caminho até aqui
    FROM disciplina d
    WHERE d.sigla = 'CCO072'

    UNION ALL                                  -- (2) cola a âncora com a recursão

    -- (3) termo recursivo: os requisitos das disciplinas já encontradas
    SELECT r.id, r.sigla, r.nome, a.nivel + 1, -- desce um nível
           a.visitados || r.id,                -- acrescenta o id ao array
           a.caminho || ' -> ' || r.sigla      -- acrescenta a sigla ao caminho
    FROM arvore a                              -- <- a CTE usando ela mesma
    JOIN pre_requisito pr ON pr.disciplina_id = a.id     -- requisitos de "a"
    JOIN disciplina r     ON r.id = pr.requisito_id      -- dados do requisito
    -- PROTEÇÕES contra recursão infinita (se os dados tivessem um ciclo):
    WHERE NOT r.id = ANY (a.visitados)       -- = ANY(array): está no array? corta
      AND a.nivel < 10                       -- corta na profundidade 10
)
SELECT nivel,
       repeat('    ', nivel) || sigla AS hierarquia,   -- repete 4 espaços por nível: indenta
       nome,
       caminho
FROM arvore
ORDER BY caminho;                                       -- deixa cada ramo agrupado


-- Pergunta: para o aluno 2522180003, quais disciplinas da matriz dele
--   (a) ele ainda não aprovou nem está cursando, e
--   (b) NÃO EXISTE requisito (direto ou indireto) que ele não tenha aprovado?
-- A recursão monta o FECHO TRANSITIVO dos pré-requisitos:
-- se IA401 exige ALG203 e ALG203 exige ALG102, então IA401 exige ALG102.
-- (b) é uma "dupla negação": não existe requisito que não tenha sido aprovado.

WITH RECURSIVE                                  -- RECURSIVE vale para todas as CTEs do WITH
aluno_alvo AS (                                 -- o aluno da pergunta (troque a matrícula)
    SELECT id, curriculo_id FROM aluno WHERE matricula = '2522180003'
),
fecho (disciplina_id, requisito_id) AS (        -- todos os requisitos, em qualquer nível
    -- âncora: os requisitos diretos (só os obrigatórios)
    SELECT disciplina_id, requisito_id
    FROM pre_requisito
    WHERE vinculo = 'OBRIGATORIO'
    UNION                                       -- UNION (sem ALL) descarta pares repetidos;
                                                -- quando não sobra par novo, a recursão para
    -- recursivo: o requisito do meu requisito também é meu requisito
    SELECT f.disciplina_id, pr.requisito_id
    FROM fecho f
    JOIN pre_requisito pr ON pr.disciplina_id = f.requisito_id
    WHERE pr.vinculo = 'OBRIGATORIO'
),
aprovadas AS (                                  -- disciplinas que o aluno já aprovou
    SELECT t.disciplina_id
    FROM matricula m
    JOIN turma t     ON t.id = m.turma_id
    JOIN historico h ON h.matricula_id = m.id
    WHERE m.aluno_id = (SELECT id FROM aluno_alvo)
      AND h.situacao = 'APROVADO'
),
cursando AS (                                   -- disciplinas em andamento
    SELECT t.disciplina_id
    FROM matricula m
    JOIN turma t ON t.id = m.turma_id
    WHERE m.aluno_id = (SELECT id FROM aluno_alvo)
      AND m.status = 'MATRICULADO'
)
SELECT cd.periodo AS semestre_ideal, d.sigla, d.nome
FROM curriculo_disciplina cd                    -- parte da MATRIZ do aluno
JOIN disciplina d ON d.id = cd.disciplina_id
WHERE cd.curriculo_id = (SELECT curriculo_id FROM aluno_alvo)
  -- (a) não aprovada e não em andamento
  -- (NOT IN é seguro aqui: as listas vêm de colunas NOT NULL)
  AND cd.disciplina_id NOT IN (SELECT disciplina_id FROM aprovadas)
  AND cd.disciplina_id NOT IN (SELECT disciplina_id FROM cursando)
  -- (b) não existe requisito...
  AND NOT EXISTS (
        SELECT 1 FROM fecho f
        WHERE f.disciplina_id = cd.disciplina_id
          -- ...que não esteja entre as aprovadas
          AND f.requisito_id NOT IN (SELECT disciplina_id FROM aprovadas)
      )
ORDER BY cd.periodo, d.sigla;                   -- as mais "atrasadas" primeiro


-- Pergunta: quem são os 5 melhores alunos de cada curso pelo CR, e em que
-- posição percentual estão?
-- CR (coeficiente de rendimento) = média das médias finais PONDERADA pela
-- carga horária: disciplina de 80 h pesa o dobro de uma de 40 h.
-- FUNÇÃO DE JANELA (OVER): calcula sobre um grupo de linhas SEM juntá-las
-- numa só (o GROUP BY junta; a janela mantém cada linha e acrescenta uma
-- coluna). PARTITION BY curso = o ranking reinicia a cada curso.
--   rank()         empate divide a posição e pula a seguinte (1,2,2,4)
--   dense_rank()   empate não pula (1,2,2,3)
--   percent_rank() 0 = primeiro do curso ... 1 = último
--   ntile(4)       divide em 4 faixas: quartil (1 = 25% melhores)
-- A mediana vem de percentile_cont(0.5) WITHIN GROUP, que é uma função
-- AGREGADA (não de janela): por isso é calculada numa CTE à parte.
-- Função de janela não pode ir no WHERE (é calculada depois dele):
-- o filtro "top 5" fica na consulta de fora.

WITH cr AS (                                    -- etapa 1: CR de cada aluno
    SELECT a.id, a.matricula, a.nome, c.sigla AS curso,
           -- média ponderada: soma(média x carga) / soma(carga)
           round(sum(h.media_final * d.ch_total) / sum(d.ch_total), 2) AS cr
    FROM aluno a
    JOIN curso c      ON c.id = a.curso_id
    JOIN matricula m  ON m.aluno_id = a.id
    JOIN historico h  ON h.matricula_id = m.id
    JOIN turma t      ON t.id = m.turma_id
    JOIN disciplina d ON d.id = t.disciplina_id
    WHERE h.media_final IS NOT NULL
    GROUP BY a.id, a.matricula, a.nome, c.sigla
),
mediana AS (                                    -- etapa 2: mediana do CR por curso
    SELECT curso,
           -- percentile_cont(0.5): o valor do meio (50%) da lista ordenada
           percentile_cont(0.5) WITHIN GROUP (ORDER BY cr) AS mediana_curso
    FROM cr
    GROUP BY curso
),
ranking AS (                                    -- etapa 3: as funções de janela
    SELECT cr.*,                                -- todas as colunas da CTE cr
           rank()         OVER w AS posicao,
           dense_rank()   OVER w AS posicao_densa,
           -- percent_rank devolve 0 a 1; x 100 vira porcentagem;
           -- ::numeric para o round aceitar casas decimais
           round((percent_rank() OVER w * 100)::numeric, 1) AS percentil,
           ntile(4)       OVER w AS quartil
    FROM cr
    -- WINDOW w: define a janela UMA vez e todas as funções usam "OVER w"
    -- (maior CR primeiro, reiniciando a cada curso)
    WINDOW w AS (PARTITION BY curso ORDER BY cr DESC)
)
SELECT r.curso, r.posicao, r.posicao_densa, r.matricula, r.nome, r.cr,
       r.percentil, r.quartil,
       round(m.mediana_curso::numeric, 2) AS mediana_curso
FROM ranking r
JOIN mediana m ON m.curso = r.curso             -- cola a mediana do curso em cada linha
WHERE r.posicao <= 5                            -- agora pode filtrar: a janela já foi calculada
ORDER BY r.curso, r.posicao;


-- Pergunta: como a média da aluna 2412180015 evoluiu a cada semestre?
--   lag()  = valor da linha ANTERIOR na ordem da janela
--   lead() = valor da linha SEGUINTE
-- Na primeira linha, LAG devolve NULL: não existe semestre anterior
-- (não é zero, é "não se aplica"). Na última, LEAD devolve NULL.

WITH por_semestre AS (                          -- etapa 1: média de cada semestre
    SELECT p.ano, p.semestre,
           p.ano || '/' || p.semestre                  AS periodo,  -- texto '2024/1'
           count(*)                                     AS disciplinas,
           round(avg(h.media_final), 2)                 AS media_semestre
    FROM aluno a
    JOIN matricula m       ON m.aluno_id = a.id
    JOIN historico h       ON h.matricula_id = m.id
    JOIN turma t           ON t.id = m.turma_id
    JOIN periodo_letivo p  ON p.id = t.periodo_letivo_id
    WHERE a.matricula = '2412180015'
      AND h.media_final IS NOT NULL
    GROUP BY p.ano, p.semestre
)
SELECT periodo, disciplinas, media_semestre,
       lag(media_semestre)  OVER w                    AS media_anterior,
       media_semestre - lag(media_semestre) OVER w    AS variacao,       -- subiu ou caiu
       lead(media_semestre) OVER w                    AS media_seguinte,
       -- MOLDURA (frame): ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       -- = da primeira linha até a atual -> média ACUMULADA
       round(avg(media_semestre) OVER (w ROWS BETWEEN UNBOUNDED PRECEDING
                                         AND CURRENT ROW), 2) AS media_acumulada
FROM por_semestre
WINDOW w AS (ORDER BY ano, semestre)            -- janela em ordem cronológica
ORDER BY ano, semestre;