
SET search_path TO academico, public;
SELECT setseed(0.42);


INSERT INTO campus (nome, cidade) VALUES
('Asa Sul', 'Brasília'),
('Asa Norte', 'Brasília');



INSERT INTO curso(nome, sigla, ch_total, grau, campus_id) VALUES
 ('Ciência da computação', 'CCO' , 3200, 'Bacharelado', 1),
 ('Engenharia de software',  'ESW', 3200, 'Bacharelado', 1),
 ('Análise e Desenvolvimento de Sistemas', 'ADS', 2400, 'Tecnólogo', 2);

INSERT INTO periodo_letivo (ano, semestre, data_inicio, data_fim)
SELECT a, s,

make_date(a, CASE s WHEN 1 THEN 2 ELSE 8 END, 1),

make_date(a, CASE s WHEN 1 THEN 6 ELSE 12 END, CASE s WHEN 1 THEN 30 ELSE 15 END)
FROM generate_series(2024, 2026) a 
CROSS JOIN generate_series (1, 2) s
ORDER BY a, s;



INSERT INTO disciplina (sigla, nome, ch_teorica, ch_pratica, ementa) VALUES
('INT101', 'Introdução à Programação', 40, 40, 'Algoritmos,variáveis, estrutura de controle.'),
('MDC118', 'Matemática Discreta', 80,  0, 'Lógica, conjuntos, relações, grafos.'),
    ('CAL101', 'Cálculo I', 80,  0, 'Limites, derivadas e integrais.'),
    ('ARQ101', 'Arquitetura de Computadores', 60, 20, 'Organização de processadores e memória.'),
    ('ALG102', 'Algoritmos e Estruturas de Dados I', 40, 40, 'Listas, pilhas, filas e recursão.'),
    ('POO201', 'Programação Orientada a Objetos',  40, 40, 'Classes, herança e polimorfismo.'),
    ('CAL202', 'Cálculo II',80,  0, 'Integrais múltiplas e séries.'),
    ('EST201', 'Probabilidade e Estatística', 60, 20, 'Distribuições, inferência e testes.'),
    ('CCO061', 'Banco de Dados I', 40, 40, 'Modelagem ER e SQL básico.'),
    ('ALG203', 'Estruturas de Dados II', 40, 40, 'Árvores, heaps e grafos.'),
    ('WEB201', 'Desenvolvimento Web', 20, 60, 'HTML, CSS, JavaScript e APIs.'),
    ('SO301',  'Sistemas Operacionais', 60, 20, 'Processos, threads e memória.'),
    ('CCO072', 'Banco de Dados II', 40, 40, 'SQL avançado, transações e desempenho.'),
    ('ESW301', 'Engenharia de Software', 60, 20, 'Processos, requisitos e testes.'),
    ('LFA301', 'Linguagens Formais e Autômatos', 80,  0, 'Gramáticas, autômatos e Turing.'),
    ('RED201', 'Redes de Computadores', 60, 20, 'Modelo TCP/IP, roteamento e sub-redes.'),
    ('IA401',  'Inteligência Artificial', 40, 40, 'Busca, aprendizado de máquina e redes neurais.');



INSERT INTO pre_requisito (disciplina_id, requisito_id, vinculo)
SELECT d.id, r.id, v.vinculo::vinculo_t

FROM (VALUES
('ALG102','INT101','OBRIGATORIO'),
('POO201','INT101','OBRIGATORIO'),
('CAL202','CAL101','OBRIGATORIO'),
('EST201','CAL101','OBRIGATORIO'),
('CCO061','ALG102','OBRIGATORIO'),
('CCO061','MDC118','OBRIGATORIO'),
('ALG203','ALG102','OBRIGATORIO'),
('WEB201','POO201','OBRIGATORIO'),
('SO301', 'ARQ101','OBRIGATORIO'),
('CCO072','CCO061','OBRIGATORIO'),
('CCO072','MDC118','OBRIGATORIO'),
('ESW301','POO201','OBRIGATORIO'),
('LFA301','MDC118','OBRIGATORIO'),
('RED201','ARQ101','RECOMENDADO'),
('IA401', 'ALG203','OBRIGATORIO'),
('IA401', 'EST201','OBRIGATORIO')
) AS v(disc, req, vinculo)

JOIN disciplina d ON d.sigla = v.disc
JOIN disciplina r ON r.sigla = v.req;

INSERT INTO curriculo (ano_vigencia, ativo, curso_id)
SELECT 2024, true, id FROM curso ORDER BY id;

INSERT INTO curriculo (ano_vigencia, ativo, curso_id)
SELECT 2020, false, id FROM curso WHERE sigla = 'CCO';

INSERT INTO curriculo_disciplina (curriculo_id, disciplina_id, tipo, periodo)
SELECT cr.id, d.id, v.tipo::tipo_disc_t, v.periodo
FROM ( VALUES
    ('CCO','INT101','OBRIGATORIA',1), ('CCO','MDC118','OBRIGATORIA',1),
    ('CCO','CAL101','OBRIGATORIA',1), ('CCO','ARQ101','OBRIGATORIA',1),
    ('CCO','ALG102','OBRIGATORIA',2), ('CCO','POO201','OBRIGATORIA',2),
    ('CCO','CAL202','OBRIGATORIA',2), ('CCO','EST201','OBRIGATORIA',2),
    ('CCO','CCO061','OBRIGATORIA',3), ('CCO','ALG203','OBRIGATORIA',3),
    ('CCO','SO301', 'OBRIGATORIA',3), ('CCO','RED201','OBRIGATORIA',3),
    ('CCO','CCO072','OBRIGATORIA',4), ('CCO','LFA301','OBRIGATORIA',4),
    ('CCO','ESW301','OBRIGATORIA',4), ('CCO','IA401', 'OPTATIVA',   5),

    ('ESW','INT101','OBRIGATORIA',1), ('ESW','MDC118','OBRIGATORIA',1),
    ('ESW','CAL101','OBRIGATORIA',1), ('ESW','ARQ101','OBRIGATORIA',1),
    ('ESW','ALG102','OBRIGATORIA',2), ('ESW','POO201','OBRIGATORIA',2),
    ('ESW','EST201','OBRIGATORIA',2), ('ESW','WEB201','OBRIGATORIA',2),
    ('ESW','CCO061','OBRIGATORIA',3), ('ESW','ESW301','OBRIGATORIA',3),
    ('ESW','RED201','OBRIGATORIA',3), ('ESW','SO301', 'OPTATIVA',   3),
    ('ESW','CCO072','OBRIGATORIA',4), ('ESW','ALG203','OBRIGATORIA',4),

    ('ADS','INT101','OBRIGATORIA',1), ('ADS','MDC118','OBRIGATORIA',1),
    ('ADS','ARQ101','OBRIGATORIA',1), ('ADS','ALG102','OBRIGATORIA',2),
    ('ADS','POO201','OBRIGATORIA',2), ('ADS','WEB201','OBRIGATORIA',2),
    ('ADS','CCO061','OBRIGATORIA',3), ('ADS','RED201','OBRIGATORIA',3),
    ('ADS','ESW301','OBRIGATORIA',3), ('ADS','CCO072','OBRIGATORIA',4)

) AS v(curso, disc, tipo, periodo)


JOIN curso c ON c.sigla = v.curso
JOIN curriculo cr ON cr.curso_id = c.id AND cr.ativo
JOIN disciplina d ON d.sigla = v.disc;

INSERT INTO professor (matricula, nome, email, titulacao)
SELECT 'P' || lpad(n::text, 4, '0'),
(ARRAY['Rodrigo Pinto', 'Ana Souza', 'Bruno Lima', 'Carla Mendes', 'Diego Rocha', 'Elisa Prado','Fábio Nunes','Gisele Torres','Henrique Alves','Isabela Reis'])[n],
       'prof' || n || '@iesb.edu.br', (ARRAY['Mestre','Doutor','Especialista'])[1 + n % 3]
FROM generate_series(1, 10) n;

INSERT INTO sala (sigla, capacidade, tipo, campus_id)
SELECT CASE WHEN n <= 6 THEN 'S' ELSE 'N' END || '-' || (100 + n),
       CASE WHEN n % 3 = 0 THEN 40 ELSE 90 END,
       CASE WHEN n % 3 = 0 THEN 'LABORATORIO'::tipo_sala_t ELSE 'TEORICA'::tipo_sala_t END,
       CASE WHEN n <= 6 THEN 1 ELSE 2 END
FROM generate_series(1, 10) n;

INSERT INTO feriado (data, descricao, campus_id) VALUES
    ('2026-09-07', 'Independência do Brasil',   NULL),
    ('2026-10-12', 'Nossa Senhora Aparecida',   NULL),
    ('2026-11-02', 'Finados',                   NULL),
    ('2026-11-15', 'Proclamação da República',  NULL),
    ('2026-11-30', 'Dia do Evangélico (DF)',    NULL),
    ('2026-10-15', 'Dia do Professor (sem aula no campus Asa Sul)', 1);


INSERT INTO turma (sigla, turno, vagas, disciplina_id, professor_id, periodo_letivo_id)
SELECT d.sigla || t.letra,
       t.turno::turno_t,
       60 + (d.id % 3) * 15,
       d.id,
       1 + (d.id + t.n) % 10,
       p.id
FROM periodo_letivo p
CROSS JOIN disciplina d

CROSS JOIN (VALUES (0, 'A', 'MATUTINO'), (1, 'N', 'NOTURNO')) AS t(n, letra, turno)
ORDER BY p.id, d.id, t.n;

INSERT INTO horario (dia_semana, horario, turma_id, sala_id)
SELECT dia,
       CASE t.turno WHEN 'MATUTINO' THEN timerange('08:00', '09:40')
                    ELSE                 timerange('19:00', '20:40') END,
       t.id,
       1 + t.id % 6
FROM turma t

CROSS JOIN LATERAL (VALUES (2 + t.id % 2), (4 + t.id % 2)) AS h(dia);

INSERT INTO aluno (matricula, nome, cpf, email, nascimento, ingresso, ativo, curso_id, curriculo_id)
SELECT to_char(p.ano % 100, 'FM00') || p.semestre
         || CASE WHEN x.especial THEN '00' ELSE (20 + x.curso_id)::text END
         || CASE WHEN n % 2 = 0 THEN '3' ELSE '8' END
         || lpad(n::text, 4, '0'),
       (ARRAY['Ana','Bruno','Carla','Diego','Enzo','Fernanda','Gabriel','Helena','Igor','Júlia',
              'Kauã','Larissa','Leonardo','Mariana','Nicolas','Olívia','Pedro','Rafaela','Samuel','Valentina'])[1 + n % 20]
         || ' ' ||
       (ARRAY['Silva','Santos','Oliveira','Souza','Lima','Pereira','Costa','Rodrigues','Almeida','Nascimento',
              'Carvalho','Araújo','Ribeiro','Martins','Gomes'])[1 + (n / 20) % 15],
       lpad((10000000000 + n * 7919)::text, 11, '0'),
       'aluno' || n || '@iesb.edu.br',
       DATE '1996-01-01' + (random() * 3650)::int,
       p.data_inicio,
       random() > 0.03,
       CASE WHEN x.especial THEN NULL ELSE x.curso_id END,
       CASE WHEN x.especial THEN NULL
            ELSE (SELECT cr.id FROM curriculo cr WHERE cr.curso_id = x.curso_id AND cr.ativo) END
FROM generate_series(1, 800) n

CROSS JOIN LATERAL (SELECT n % 100 = 0 AS especial, 1 + n % 3 AS curso_id) x
JOIN periodo_letivo p ON p.id = 1 + n % 5
ORDER BY n;


-- MATRÍCULAS

WITH ordem AS (
    SELECT a.id AS aluno_id,
           cd.disciplina_id,
           row_number() OVER (PARTITION BY a.id ORDER BY cd.periodo, random()) - 1 AS pos,
           CASE WHEN substr(a.matricula, 6, 1) = '3' THEN 'A' ELSE 'N' END AS letra,
           a.ingresso
    FROM aluno a
    JOIN curriculo_disciplina cd ON cd.curriculo_id = a.curriculo_id
),
semestres AS (
    SELECT a.id AS aluno_id, p.id AS periodo_id,
           row_number() OVER (PARTITION BY a.id ORDER BY p.ano, p.semestre) - 1 AS k
    FROM aluno a
    JOIN periodo_letivo p ON p.data_inicio >= a.ingresso
)
INSERT INTO matricula (aluno_id, turma_id, status, data_matricula)
SELECT o.aluno_id, t.id,
       CASE WHEN p.id = (SELECT max(id) FROM periodo_letivo) THEN 'MATRICULADO'
            WHEN random() < 0.03                             THEN 'TRANCADO'
            ELSE 'CONCLUIDO' END::status_mat_t,
       p.data_inicio - (random() * 20)::int
FROM ordem o
JOIN semestres s       ON s.aluno_id = o.aluno_id AND s.k = o.pos / 4
JOIN periodo_letivo p  ON p.id = s.periodo_id
JOIN disciplina d      ON d.id = o.disciplina_id
JOIN turma t           ON t.periodo_letivo_id = p.id
                      AND t.disciplina_id = o.disciplina_id
                      AND t.sigla = d.sigla || o.letra
ORDER BY o.aluno_id, p.id, o.pos;

INSERT INTO matricula (aluno_id, turma_id, status)
SELECT a.id, t.id, 'MATRICULADO'
FROM aluno a
JOIN turma t ON t.periodo_letivo_id = (SELECT max(id) FROM periodo_letivo)
            AND t.sigla IN ('CAL101N', 'EST201N')
WHERE a.curso_id IS NULL;

UPDATE turma t SET vagas = x.ocupadas
FROM (SELECT turma_id, count(*) AS ocupadas
      FROM matricula WHERE status IN ('MATRICULADO', 'CONCLUIDO')
      GROUP BY turma_id) x
WHERE x.turma_id = t.id AND x.ocupadas > t.vagas;


-- HISTÓRICO

INSERT INTO historico (matricula_id, nota_a1, nota_a2, frequencia, situacao)
SELECT m.id,
       round((2 + random() * 8)::numeric, 1),
       round((2 + random() * 8)::numeric, 1),
       round(CASE WHEN random() < 0.12 THEN 50 + random() * 24
                  ELSE 75 + random() * 25 END::numeric, 0),
       'CURSANDO'
FROM matricula m
WHERE m.status = 'CONCLUIDO'
ORDER BY m.id;

UPDATE historico SET nota_p3 = round((3 + random() * 7)::numeric, 1)
WHERE media_final < 6;

UPDATE historico SET situacao = CASE
        WHEN frequencia < 75   THEN 'REPROVADO_FALTA'
        WHEN media_final >= 6  THEN 'APROVADO'
        ELSE                        'REPROVADO_NOTA' END::situacao_t
WHERE nota_a1 IS NOT NULL;

INSERT INTO historico (matricula_id, nota_a1, situacao)
SELECT m.id, round((2 + random() * 8)::numeric, 1), 'CURSANDO'
FROM matricula m
WHERE m.status = 'MATRICULADO'
ORDER BY m.id;
ANALYZE;
SELECT 'alunos' AS tabela, count(*) FROM aluno
UNION ALL SELECT 'turmas',     count(*) FROM turma
UNION ALL SELECT 'matriculas', count(*) FROM matricula
UNION ALL SELECT 'historicos', count(*) FROM historico;

       

























































