-- SEGURANÇA: PAPÉIS, PRIVILÉGIOS E ROW LEVEL SECURITY

SET search_path TO academico, public;


DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN SELECT * FROM (VALUES
            ('g_aluno',       false, NULL,           NULL),
            ('g_secretaria',  false, NULL,           NULL),
            ('g_coordenacao', false, NULL,           NULL),
            ('secretaria1',   true,  'secretaria123','g_secretaria'),
            ('coord1',        true,  'coord123',     'g_coordenacao'),
            ('a2412180015',   true,  'aluno123',     'g_aluno'),
            ('a2522180003',   true,  'aluno123',     'g_aluno')
        ) AS v(nome, login, senha, grupo)
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r.nome) THEN
            IF r.login THEN
                EXECUTE format('CREATE ROLE %I LOGIN PASSWORD %L', r.nome, r.senha);
            ELSE
                EXECUTE format('CREATE ROLE %I NOLOGIN', r.nome);
            END IF;
        END IF;
        IF r.grupo IS NOT NULL THEN
            EXECUTE format('GRANT %I TO %I', r.grupo, r.nome);
        END IF;
    END LOOP;
END $$;

REVOKE ALL     ON SCHEMA academico                   FROM PUBLIC;
REVOKE ALL     ON ALL TABLES    IN SCHEMA academico  FROM PUBLIC;
REVOKE ALL     ON ALL SEQUENCES IN SCHEMA academico  FROM PUBLIC;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA academico  FROM PUBLIC;

GRANT USAGE ON SCHEMA academico TO g_aluno, g_secretaria, g_coordenacao;

GRANT SELECT ON vw_periodo_atual, vw_oferta, vw_vagas TO g_aluno;
GRANT SELECT ON vw_historico, vw_risco_frequencia,
                historico, matricula, aluno, curso, turma, disciplina, periodo_letivo
             TO g_aluno;

GRANT SELECT ON ALL TABLES IN SCHEMA academico          TO g_secretaria;
GRANT INSERT, UPDATE ON aluno, matricula, historico     TO g_secretaria;

GRANT UPDATE (vagas) ON turma                           TO g_secretaria;
GRANT EXECUTE ON FUNCTION fn_matricular(INT, INT, NUMERIC) TO g_secretaria;

GRANT SELECT ON ALL TABLES IN SCHEMA academico          TO g_coordenacao;
GRANT INSERT, UPDATE ON turma, horario, disciplina,
                        curriculo, curriculo_disciplina, pre_requisito
                                                        TO g_coordenacao;
ALTER TABLE aluno     ENABLE ROW LEVEL SECURITY;
ALTER TABLE matricula ENABLE ROW LEVEL SECURITY;
ALTER TABLE historico ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS p_aluno_proprio     ON aluno;
DROP POLICY IF EXISTS p_matricula_propria ON matricula;
DROP POLICY IF EXISTS p_historico_proprio ON historico;
DROP POLICY IF EXISTS p_staff             ON aluno;
DROP POLICY IF EXISTS p_staff             ON matricula;
DROP POLICY IF EXISTS p_staff             ON historico;

CREATE POLICY p_aluno_proprio ON aluno
    FOR SELECT TO g_aluno
    USING ('a' || matricula = current_user);


CREATE POLICY p_matricula_propria ON matricula
    FOR SELECT TO g_aluno
    USING (EXISTS (SELECT 1 FROM aluno a
                   WHERE a.id = matricula.aluno_id
                     AND 'a' || a.matricula = current_user));

CREATE POLICY p_historico_proprio ON historico
    FOR SELECT TO g_aluno
    USING (EXISTS (SELECT 1 FROM matricula m
                   JOIN aluno a ON a.id = m.aluno_id
                   WHERE m.id = historico.matricula_id
                     AND 'a' || a.matricula = current_user));

CREATE POLICY p_staff ON aluno     FOR ALL TO g_secretaria, g_coordenacao USING (true) WITH CHECK (true);
CREATE POLICY p_staff ON matricula FOR ALL TO g_secretaria, g_coordenacao USING (true) WITH CHECK (true);
CREATE POLICY p_staff ON historico FOR ALL TO g_secretaria, g_coordenacao USING (true) WITH CHECK (true);

-- TESTES
--    SET ROLE papel: a sessão passa a agir COMO aquele papel
--    RESET ROLE:     volta a ser quem fez login (postgres)
--    (na apresentação também dá para entrar direto como aluno:
--     psql -U a2412180015 -d bd2   senha: aluno123)

SET ROLE a2412180015;
SELECT current_user                    AS quem_sou,
       (SELECT count(*) FROM aluno)     AS alunos_visiveis,
       (SELECT count(*) FROM historico) AS historicos_visiveis;
SELECT periodo, disciplina_sigla, media_final, situacao
FROM vw_historico ORDER BY periodo, disciplina_sigla;

DO $$ BEGIN
    PERFORM count(*) FROM professor;
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'Aluno lendo professor -> %', SQLERRM;
END $$;
DO $$ BEGIN
    UPDATE historico SET nota_a1 = 10;
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'Aluno alterando a própria nota -> %', SQLERRM;
END $$;
RESET ROLE;

SET ROLE a2522180003;
SELECT current_user AS quem_sou, count(*) AS historicos_visiveis FROM vw_historico;
RESET ROLE;

SET ROLE secretaria1;
SELECT current_user AS quem_sou, count(*) AS historicos_visiveis FROM vw_historico;
RESET ROLE;

SET ROLE coord1;
SELECT curso, periodo, taxa_aprovacao FROM mv_indicadores_curso ORDER BY curso, periodo LIMIT 3;
DO $$ BEGIN
    UPDATE historico SET nota_a1 = 10 WHERE id = 1;
EXCEPTION WHEN insufficient_privilege THEN
    RAISE NOTICE 'Coordenação alterando nota -> %', SQLERRM;
END $$;
RESET ROLE;

SELECT grantee, table_name, string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privilegios
FROM information_schema.role_table_grants
WHERE table_schema = 'academico'
  AND grantee IN ('g_aluno', 'g_secretaria', 'g_coordenacao')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;