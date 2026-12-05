# Sistema de Matrícula Acadêmica — Banco de Dados II

Projeto acadêmico da disciplina Banco de Dados II (CCO072) · IESB · 2026/2
Autor: Gabriel Marques Saraiva

Banco de dados PostgreSQL para um sistema de matrícula: campi, cursos, currículos,
disciplinas e pré-requisitos, turmas e horários, alunos, matrículas e histórico.

## Modelo conceitual

![Modelo conceitual](docs/DER_conceitual.drawio.png)

## Modelo lógico

![Modelo lógico](docs/DER_logico.drawio.png)

Os dois PNGs têm o diagrama embutido: abra no draw.io (ou na extensão
Draw.io Integration do VS Code) para editar.

## Estrutura

```
docs/        diagramas e documentação do modelo (MODELO.md)
sql/         scripts, executados em ordem (01 a 09)
evidencias/  planos EXPLAIN ANALYZE e testes de concorrência
demo/        scripts usados na apresentação ao vivo
```

## Como executar

Rode os scripts em ordem, num banco PostgreSQL 15 ou superior:

```bash
psql -U postgres -d postgres -f sql/01_ddl.sql
psql -U postgres -d postgres -f sql/02_carga.sql
# ... até o 09
```
