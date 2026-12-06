-- AUDITORIA DE MATRÍCULAS



SET search_path TO academico, public;

-- recria a tabela do zero (o script pode rodar de novo)
DROP TABLE IF EXISTS log_matricula;
CREATE TABLE log_matricula (
    id            BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    matricula_id  INTEGER      NOT NULL,
    acao          VARCHAR(20)  NOT NULL CHECK (acao IN ('INSERT', 'UPDATE', 'DELETE')),
    ocorrido_em   TIMESTAMPTZ  NOT NULL DEFAULT now(),
    usuario       NAME         NOT NULL,
    detalhe       JSONB        NOT NULL
);

CREATE INDEX ix_log_matricula_id ON log_matricula (matricula_id);
CREATE INDEX ix_log_detalhe_gin ON log_matricula USING gin (detalhe jsonb_path_ops);


--    SECURITY DEFINER: a função roda com as permissões do DONO (postgres),
--      então quem altera matrícula não precisa (nem deve) ter permissão de
--      escrever no log.
--    SET search_path = ...: fixa onde a função procura as tabelas (boa
--      prática obrigatória em SECURITY DEFINER, para ninguém "trocar" a
--      tabela por outra de mesmo nome em outro schema).
--    Dentro dela, current_user seria o dono; por isso o usuário registrado
--    é session_user (quem fez login).

CREATE OR REPLACE FUNCTION fn_log_matricula()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = academico, public
AS $$
BEGIN
    --   NEW   = a linha DEPOIS da operação (existe em INSERT e UPDATE)
    --   OLD   = a linha ANTES da operação  (existe em UPDATE e DELETE)
    --   TG_OP = o nome da operação: 'INSERT', 'UPDATE' ou 'DELETE'

    INSERT INTO log_matricula (matricula_id, acao, usuario, detalhe)
    VALUES (
        -- coalesce: o primeiro valor não nulo. No DELETE não existe NEW,
        -- então usa o id de OLD.
        coalesce(NEW.id, OLD.id),
        TG_OP,
        session_user,
        -- CASE sem ELSE devolve NULL: no INSERT não há "antes", no DELETE não há "depois"
        jsonb_build_object(
            'antes',  CASE WHEN TG_OP IN ('UPDATE', 'DELETE') THEN to_jsonb(OLD) END,
            'depois', CASE WHEN TG_OP IN ('INSERT', 'UPDATE') THEN to_jsonb(NEW) END)
    );
    RETURN NULL;              -- em gatilho AFTER o retorno é ignorado
END;
$$;

--    AFTER INSERT OR UPDATE OR DELETE -> dispara depois de cada uma das 3
--      operações (se a operação falhar, o gatilho não grava nada)
--    FOR EACH ROW -> uma vez para CADA linha afetada
--      (um UPDATE em 10 matrículas gera 10 linhas de log)

DROP TRIGGER IF EXISTS tg_log_matricula ON matricula;
CREATE TRIGGER tg_log_matricula
    AFTER INSERT OR UPDATE OR DELETE ON matricula
    FOR EACH ROW EXECUTE FUNCTION fn_log_matricula();

-- permissões: ninguém escreve no log diretamente; a coordenação pode ler
REVOKE ALL ON log_matricula FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION fn_log_matricula() FROM PUBLIC;
GRANT SELECT ON log_matricula TO g_coordenacao;


-- TESTES
-- gera os 3 tipos de evento numa matrícula de teste (turma INT101D do 06):
SELECT * FROM fn_preparar_demo();                                     -- prepara a turma
SELECT fn_matricular(d.aluno_a, d.turma_id) FROM fn_preparar_demo() d; -- INSERT

UPDATE matricula SET status = 'TRANCADO'                              -- UPDATE
WHERE turma_id = (SELECT id FROM turma WHERE sigla = 'INT101D');

SELECT * FROM fn_preparar_demo();          -- apaga a matrícula de teste (DELETE)

-- o rastro completo, inclusive da matrícula que já não existe mais
--    detalhe -> 'antes'   : pega a chave "antes" e devolve JSON
--    ... ->> 'status'     : pega a chave "status" e devolve TEXTO

SELECT id, matricula_id, acao, usuario, ocorrido_em,
       detalhe -> 'antes'  ->> 'status' AS status_antes,
       detalhe -> 'depois' ->> 'status' AS status_depois
FROM log_matricula
ORDER BY id;

-- busca DENTRO do JSONB com @> ("contém"): matrículas que foram trancadas.
--    Lê-se: o detalhe CONTÉM {"depois": {"status": "TRANCADO"}}?
--    Com só 3 linhas no log o otimizador usa Seq Scan (ler tudo é mais barato).
--    Para VER o índice GIN em ação, desligue o Seq Scan só nesta sessão:
SET enable_seqscan = off;                  -- truque de demonstração, nunca em produção
EXPLAIN (ANALYZE, BUFFERS)                 -- esperado: Bitmap Index Scan on ix_log_detalhe_gin
SELECT matricula_id, ocorrido_em
FROM log_matricula
WHERE detalhe @> '{"depois": {"status": "TRANCADO"}}';
RESET enable_seqscan;                      -- volta ao normal