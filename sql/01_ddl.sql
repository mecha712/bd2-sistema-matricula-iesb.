-- =====================================================================
-- MODELO FÍSICO (DDL) — Sistema de Matrícula Acadêmica
-- Gerado a partir do modelo lógico (15 tabelas)
-- PostgreSQL 15+
-- =====================================================================
-- COMO O LÓGICO VIRA CÓDIGO
--   tabela do lógico        -> CREATE TABLE
--   PK                      -> PRIMARY KEY (id ... GENERATED ALWAYS AS IDENTITY)
--   PK composta             -> PRIMARY KEY (col1, col2)
--   FK NOT NULL / NULL      -> REFERENCES ... + NOT NULL (ou sem NOT NULL)
--   UK                      -> UNIQUE (coluna)
--   UK1 + UK1               -> UNIQUE (col1, col2)   (único em conjunto)
--   "gerado"                -> GENERATED ALWAYS AS (...) STORED
--   regra de valor          -> CHECK / DOMAIN / ENUM
-- ORDEM: primeiro as tabelas "pai" (sem FK), depois as que apontam para elas.
-- =====================================================================

DROP SCHEMA IF EXISTS academico CASCADE;
CREATE SCHEMA academico;
SET search_path TO academico, public;


-- ---------------------------------------------------------------------
-- 1. TIPOS: ENUMs (listas fechadas) e DOMAINs (tipo + regra com nome)
--    Os valores dos ENUMs são exemplos: ajuste às regras do seu projeto.
-- ---------------------------------------------------------------------
CREATE TYPE turno_t      AS ENUM ('MATUTINO', 'VESPERTINO', 'NOTURNO');
CREATE TYPE tipo_sala_t  AS ENUM ('TEORICA', 'LABORATORIO', 'AUDITORIO');
CREATE TYPE tipo_disc_t  AS ENUM ('OBRIGATORIA', 'OPTATIVA', 'ELETIVA');
CREATE TYPE vinculo_t    AS ENUM ('OBRIGATORIO', 'RECOMENDADO');
CREATE TYPE status_mat_t AS ENUM ('MATRICULADO', 'TRANCADO', 'CANCELADO', 'CONCLUIDO');
CREATE TYPE situacao_t   AS ENUM ('CURSANDO', 'APROVADO', 'REPROVADO_NOTA', 'REPROVADO_FALTA');

-- faixa de horário (início-fim) como um tipo só; permite testar sobreposição com &&
CREATE TYPE timerange AS RANGE (subtype = time);

-- nota de 0 a 10 com duas casas; NUMERIC (exato), nunca FLOAT
CREATE DOMAIN nota_t AS NUMERIC(4,2) CHECK (VALUE BETWEEN 0 AND 10);
-- percentual de 0 a 100
CREATE DOMAIN pct_t  AS NUMERIC(5,2) CHECK (VALUE BETWEEN 0 AND 100);


-- ---------------------------------------------------------------------
-- 2. TABELAS SEM FK (pais)
-- ---------------------------------------------------------------------
CREATE TABLE campus (
    id      SMALLINT    GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome    VARCHAR(60) NOT NULL UNIQUE,                 -- UK
    cidade  VARCHAR(60) NOT NULL
);

CREATE TABLE periodo_letivo (
    id          SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ano         SMALLINT NOT NULL CHECK (ano BETWEEN 2000 AND 2100),
    semestre    SMALLINT NOT NULL CHECK (semestre IN (1, 2)),
    data_inicio DATE     NOT NULL,
    data_fim    DATE     NOT NULL,
    CONSTRAINT uq_periodo_ano_semestre UNIQUE (ano, semestre),   -- UK1 + UK1
    CONSTRAINT ck_periodo_datas CHECK (data_fim > data_inicio)
);

CREATE TABLE professor (
    id         INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    matricula  VARCHAR(12)  NOT NULL UNIQUE,              -- UK
    nome       VARCHAR(120) NOT NULL,
    email      VARCHAR(120) NOT NULL UNIQUE,              -- UK
    titulacao  VARCHAR(20)
);

CREATE TABLE disciplina (
    id          INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sigla       VARCHAR(10)  NOT NULL UNIQUE,             -- UK
    nome        VARCHAR(120) NOT NULL,
    ch_teorica  SMALLINT     NOT NULL DEFAULT 0 CHECK (ch_teorica >= 0),
    ch_pratica  SMALLINT     NOT NULL DEFAULT 0 CHECK (ch_pratica >= 0),
    -- atributo derivado: o banco calcula e ninguém consegue gravar valor errado
    ch_total    SMALLINT     GENERATED ALWAYS AS (ch_teorica + ch_pratica) STORED,
    ementa      TEXT,
    CONSTRAINT ck_disciplina_ch CHECK (ch_teorica + ch_pratica > 0)
);


-- ---------------------------------------------------------------------
-- 3. TABELAS QUE DEPENDEM DE CAMPUS
-- ---------------------------------------------------------------------
CREATE TABLE curso (
    id         SMALLINT     GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nome       VARCHAR(120) NOT NULL,
    sigla      VARCHAR(10)  NOT NULL UNIQUE,              -- UK
    ch_total   INTEGER      NOT NULL CHECK (ch_total > 0),
    grau       VARCHAR(20)  NOT NULL,
    campus_id  SMALLINT     NOT NULL REFERENCES campus (id) ON DELETE RESTRICT
);

CREATE TABLE sala (
    id          INT         GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sigla       VARCHAR(10) NOT NULL,
    capacidade  SMALLINT    NOT NULL CHECK (capacidade > 0),
    tipo        tipo_sala_t NOT NULL,
    campus_id   SMALLINT    NOT NULL REFERENCES campus (id) ON DELETE RESTRICT,
    CONSTRAINT uq_sala_campus UNIQUE (campus_id, sigla)  -- sigla não repete no mesmo campus
);

CREATE TABLE feriado (
    id         INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    data       DATE         NOT NULL,
    descricao  VARCHAR(120) NOT NULL,
    -- FK que ACEITA NULO: nulo = feriado vale para todos os campi  (0,1)
    campus_id  SMALLINT     REFERENCES campus (id) ON DELETE CASCADE,
    -- NULLS NOT DISTINCT: dois feriados nacionais (campus nulo) na mesma data também são barrados
    CONSTRAINT uq_feriado UNIQUE NULLS NOT DISTINCT (data, campus_id)
);


-- ---------------------------------------------------------------------
-- 4. CURRÍCULO E AS ASSOCIATIVAS N:N
-- ---------------------------------------------------------------------
CREATE TABLE curriculo (
    id            INT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ano_vigencia  SMALLINT NOT NULL,
    ativo         BOOLEAN  NOT NULL DEFAULT true,
    curso_id      SMALLINT NOT NULL REFERENCES curso (id) ON DELETE RESTRICT,
    CONSTRAINT uq_curriculo_curso_ano UNIQUE (curso_id, ano_vigencia)
);

-- só UM currículo ativo por curso (índice único PARCIAL: vale só para ativo = true)
CREATE UNIQUE INDEX uq_curriculo_um_ativo ON curriculo (curso_id) WHERE ativo;

-- N:N "compõe" (currículo x disciplina) com os atributos do par
CREATE TABLE curriculo_disciplina (
    curriculo_id   INT         NOT NULL REFERENCES curriculo  (id) ON DELETE CASCADE,
    disciplina_id  INT         NOT NULL REFERENCES disciplina (id) ON DELETE RESTRICT,
    tipo           tipo_disc_t NOT NULL,
    periodo        SMALLINT    NOT NULL CHECK (periodo BETWEEN 1 AND 12),
    PRIMARY KEY (curriculo_id, disciplina_id)            -- PK composta
);

-- N:N "exige" (auto-relacionamento: disciplina x disciplina)
CREATE TABLE pre_requisito (
    disciplina_id  INT       NOT NULL REFERENCES disciplina (id) ON DELETE CASCADE,
    requisito_id   INT       NOT NULL REFERENCES disciplina (id) ON DELETE RESTRICT,
    vinculo        vinculo_t NOT NULL DEFAULT 'OBRIGATORIO',
    PRIMARY KEY (disciplina_id, requisito_id),
    CONSTRAINT ck_prereq_nao_ela_mesma CHECK (disciplina_id <> requisito_id)
    -- ciclos maiores (A exige B, B exige A) precisam de trigger com consulta recursiva
);


-- ---------------------------------------------------------------------
-- 5. TURMA E HORÁRIO
-- ---------------------------------------------------------------------
CREATE TABLE turma (
    id                 INT         GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sigla              VARCHAR(15) NOT NULL,
    turno              turno_t     NOT NULL,
    vagas              SMALLINT    NOT NULL CHECK (vagas > 0),
    disciplina_id      INT         NOT NULL REFERENCES disciplina     (id) ON DELETE RESTRICT,
    professor_id       INT         NOT NULL REFERENCES professor      (id) ON DELETE RESTRICT,
    periodo_letivo_id  SMALLINT    NOT NULL REFERENCES periodo_letivo (id) ON DELETE RESTRICT,
    CONSTRAINT uq_turma UNIQUE (periodo_letivo_id, disciplina_id, sigla)
);

CREATE TABLE horario (
    id          INT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    dia_semana  SMALLINT  NOT NULL CHECK (dia_semana BETWEEN 1 AND 7),
    horario     timerange NOT NULL CHECK (NOT isempty(horario)),
    -- entidade fraca: o horário não existe sem a turma -> CASCADE
    turma_id    INT       NOT NULL REFERENCES turma (id) ON DELETE CASCADE,
    sala_id     INT       NOT NULL REFERENCES sala  (id) ON DELETE RESTRICT,
    CONSTRAINT uq_horario UNIQUE (turma_id, dia_semana, horario)
    -- impedir choque de sala exigiria EXCLUDE USING gist com o período letivo na linha
);


-- ---------------------------------------------------------------------
-- 6. ALUNO, MATRÍCULA E HISTÓRICO
-- ---------------------------------------------------------------------
CREATE TABLE aluno (
    id            INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    matricula     VARCHAR(12)  NOT NULL UNIQUE CHECK (matricula ~ '^[0-9]{10}$'),  -- UK, só formato
    nome          VARCHAR(120) NOT NULL,
    cpf           CHAR(11)     NOT NULL UNIQUE CHECK (cpf ~ '^[0-9]{11}$'),        -- UK
    email         VARCHAR(120) NOT NULL UNIQUE,                                    -- UK
    nascimento    DATE         NOT NULL,
    ingresso      DATE         NOT NULL,
    ativo         BOOLEAN      NOT NULL DEFAULT true,
    -- FKs que ACEITAM NULO: aluno especial, sem curso e sem currículo  (0,1)
    curso_id      SMALLINT     REFERENCES curso     (id) ON DELETE RESTRICT,
    curriculo_id  INT          REFERENCES curriculo (id) ON DELETE RESTRICT,
    CONSTRAINT ck_aluno_datas CHECK (ingresso > nascimento)
);

-- associativa aluno x turma, com id próprio (o histórico aponta para ela)
CREATE TABLE matricula (
    id              INT          GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    data_matricula  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    status          status_mat_t NOT NULL DEFAULT 'MATRICULADO',
    aluno_id        INT          NOT NULL REFERENCES aluno (id) ON DELETE RESTRICT,
    turma_id        INT          NOT NULL REFERENCES turma (id) ON DELETE RESTRICT,
    CONSTRAINT uq_matricula_aluno_turma UNIQUE (aluno_id, turma_id)   -- UK1 + UK1
);

-- 1:1 com a matrícula: FK + UNIQUE
CREATE TABLE historico (
    id            INT        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nota_a1       nota_t,
    nota_a2       nota_t,
    nota_p3       nota_t,
    frequencia    pct_t,
    -- média = 0,4 x A1 + 0,6 x A2; a P3 substitui a nota que deixar a média maior
    media_final   NUMERIC(4,2) GENERATED ALWAYS AS (
                    round(greatest(
                        0.4 * nota_a1 + 0.6 * nota_a2,
                        0.4 * coalesce(nota_p3, nota_a1) + 0.6 * nota_a2,
                        0.4 * nota_a1 + 0.6 * coalesce(nota_p3, nota_a2)
                    ), 2)
                  ) STORED,
    situacao      situacao_t NOT NULL DEFAULT 'CURSANDO',
    matricula_id  INT        NOT NULL UNIQUE                -- FK + UK = 1:1
                  REFERENCES matricula (id) ON DELETE CASCADE,
    -- coerência mínima: não dá para estar aprovado sem média e frequência registradas
    CONSTRAINT ck_historico_situacao CHECK (
        situacao <> 'APROVADO'
        OR (nota_a1 IS NOT NULL AND nota_a2 IS NOT NULL AND frequencia >= 75)
    )
);


-- ---------------------------------------------------------------------
-- 7. ÍNDICES NAS FKs
--    PK e UNIQUE já criam índice; FK NÃO cria (no MySQL cria).
--    Só entram as FKs que não são a 1ª coluna de uma PK/UNIQUE já existente.
-- ---------------------------------------------------------------------
CREATE INDEX ix_curso_campus           ON curso (campus_id);
CREATE INDEX ix_feriado_campus         ON feriado (campus_id);
CREATE INDEX ix_curr_disc_disciplina   ON curriculo_disciplina (disciplina_id);
CREATE INDEX ix_prereq_requisito       ON pre_requisito (requisito_id);
CREATE INDEX ix_turma_disciplina       ON turma (disciplina_id);
CREATE INDEX ix_turma_professor        ON turma (professor_id);
CREATE INDEX ix_horario_sala           ON horario (sala_id);
CREATE INDEX ix_aluno_curso            ON aluno (curso_id);
CREATE INDEX ix_aluno_curriculo        ON aluno (curriculo_id);
CREATE INDEX ix_matricula_turma        ON matricula (turma_id);
-- (curriculo.curso_id, sala.campus_id, turma.periodo_letivo_id, horario.turma_id,
--  matricula.aluno_id e historico.matricula_id já são a 1ª coluna de um UNIQUE)
