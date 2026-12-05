# Documentação do modelo

## Tabelas

| Tabela | Papel | Forma normal |
|---|---|---|
| campus | entidade | |
| curso | entidade (1:N com campus) | |
| curriculo | entidade (1:N com curso) | |
| disciplina | entidade; `ch_total` gerada | |
| curriculo_disciplina | associativa N:N (compõe) | |
| pre_requisito | associativa N:N (auto-relacionamento "exige") | |
| periodo_letivo | entidade; UNIQUE (ano, semestre) | |
| professor | entidade | |
| sala | entidade (1:N com campus) | |
| feriado | entidade; `campus_id` nulo = todos os campi | |
| turma | entidade | |
| horario | entidade fraca da turma | |
| aluno | entidade; `curso_id` nulo = aluno especial | |
| matricula | associativa aluno × turma; UNIQUE (aluno_id, turma_id) | |
| historico | 1:1 com matrícula; `media_final` gerada | |

## Alterações em relação ao modelo do professor

<!-- Para cada mudança: o que o modelo permitia, o que foi alterado e o que isso garante. -->

1.

## Decisões de modelagem

<!-- Ex.: por que matricula tem id próprio; por que log_matricula.matricula_id não é FK. -->

-
