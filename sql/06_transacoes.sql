SET search_path TO academico, public;


CREATE OR REPLACE FUNCTION fn_matricular_sem_controle(
    p_aluno_id INT, p_turma_id INT, p_pausa NUMERIC DEFAULT 0)
RETURNS TEXT
LANGUAGE plpgsql AS $$
DECLARE
    v_vagas    INT;
    v_ocupadas INT;
BEGIN
    SELECT vagas INTO v_vagas FROM turma WHERE id = p_turma_id;
    

    SELECT count(*) INTO v_ocupadas
    FROM matricula
    WHERE turma_id = p_turma_id AND status = 'MATRICULADO';

    IF v_ocupadas >= v_vagas THEN
        RAISE EXCEPTION 'Turma lotada (% de % vagas)', v_ocupadas, v_vagas;
    END IF;

    PERFORM pg_sleep(p_pausa);

    INSERT INTO matricula (aluno_id, turma_id) VALUES (p_aluno_id, p_turma_id);
    RETURN format('Matriculado: aluno %s na turma %s (%s de %s vagas)',
                  p_aluno_id, p_turma_id, v_ocupadas + 1, v_vagas);
END;
$$;


CREATE OR REPLACE FUNCTION fn_matricular(
    p_aluno_id INT, p_turma_id INT, p_pausa NUMERIC DEFAULT 0)
RETURNS TEXT
LANGUAGE plpgsql AS $$
DECLARE
    v_vagas    INT;
    v_ocupadas INT;
    v_pendente TEXT;
BEGIN

    SELECT vagas INTO v_vagas
    FROM turma
    WHERE id = p_turma_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Turma % não existe', p_turma_id;
    END IF;

    SELECT count(*) INTO v_ocupadas
    FROM matricula
    WHERE turma_id = p_turma_id AND status = 'MATRICULADO';

    IF v_ocupadas >= v_vagas THEN
        RAISE EXCEPTION 'Turma lotada (% de % vagas)', v_ocupadas, v_vagas;
    END IF;

    SELECT string_agg(r.sigla, ', ') INTO v_pendente
    FROM turma t
    JOIN pre_requisito pr ON pr.disciplina_id = t.disciplina_id
                         AND pr.vinculo = 'OBRIGATORIO'
    JOIN disciplina r     ON r.id = pr.requisito_id
    WHERE t.id = p_turma_id
      AND NOT EXISTS (
            SELECT 1
            FROM matricula m
            JOIN turma t2    ON t2.id = m.turma_id
            JOIN historico h ON h.matricula_id = m.id
            WHERE m.aluno_id = p_aluno_id
              AND t2.disciplina_id = pr.requisito_id
              AND h.situacao = 'APROVADO');

    IF v_pendente IS NOT NULL THEN
        RAISE EXCEPTION 'Pré-requisito pendente: %', v_pendente;
    END IF;

    PERFORM pg_sleep(p_pausa);

    INSERT INTO matricula (aluno_id, turma_id) VALUES (p_aluno_id, p_turma_id);
    RETURN format('Matriculado: aluno %s na turma %s (%s de %s vagas)',
                  p_aluno_id, p_turma_id, v_ocupadas + 1, v_vagas);
END;                                  -- a trava é liberada no fim da TRANSAÇÃO
$$;

CREATE OR REPLACE FUNCTION fn_preparar_demo()
RETURNS TABLE (turma_id INT, aluno_a INT, aluno_b INT)
LANGUAGE plpgsql AS $$
DECLARE
    v_turma INT;
BEGIN
    SELECT t.id INTO v_turma
    FROM turma t
    WHERE t.sigla = 'INT101D'
      AND t.periodo_letivo_id = (SELECT id FROM vw_periodo_atual);

    IF v_turma IS NULL THEN
        INSERT INTO turma (sigla, turno, vagas, disciplina_id, professor_id, periodo_letivo_id)
        SELECT 'INT101D', 'NOTURNO', 1, d.id, 1, (SELECT id FROM vw_periodo_atual)
        FROM disciplina d WHERE d.sigla = 'INT101'
        RETURNING id INTO v_turma;
    ELSE
        DELETE FROM matricula m WHERE m.turma_id = v_turma;
        UPDATE turma SET vagas = 1 WHERE id = v_turma;
    END IF;

    RETURN QUERY
    SELECT v_turma,
           (SELECT min(id) FROM aluno WHERE ativo),
           (SELECT max(id) FROM aluno WHERE ativo);
END;
$$;


SELECT * FROM fn_preparar_demo();

SELECT fn_matricular(d.aluno_a, d.turma_id) FROM fn_preparar_demo() d;

DO $$
DECLARE d RECORD;
BEGIN
    SELECT t.id AS turma_id, (SELECT max(id) FROM aluno WHERE ativo) AS aluno_b
      INTO d
      FROM turma t WHERE t.sigla = 'INT101D';
    PERFORM fn_matricular(d.aluno_b, d.turma_id);
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Recusado como esperado: %', SQLERRM;
END $$;

DO $$
BEGIN
    PERFORM fn_matricular(
        (SELECT min(id) FROM aluno WHERE curso_id IS NULL),
        (SELECT t.id FROM turma t JOIN vw_periodo_atual p ON p.id = t.periodo_letivo_id
          WHERE t.sigla = 'CAL202A'));
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Recusado como esperado: %', SQLERRM;
END $$;

SELECT * FROM fn_preparar_demo();