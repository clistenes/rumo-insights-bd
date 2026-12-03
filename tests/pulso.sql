BEGIN;
DO $$
DECLARE
    alfa uuid := '10000000-0000-4000-8000-000000000002';
    beta uuid := '10000000-0000-4000-8000-000000000003';
    author uuid := '30000000-0000-4000-8000-000000000002';
    reviewer uuid := '30000000-0000-4000-8000-000000000006';
    design uuid := gen_random_uuid();
    question uuid := gen_random_uuid();
BEGIN
    INSERT INTO rumo.pulse_designs(id,organization_id,revision,title,scope_type,scope_snapshot,frequency,interval_days,author_id)
        VALUES(design,alfa,1,'Planejamento fictício','company','{}','recurring',30,author);
    INSERT INTO rumo.pulse_question_versions(question_id,revision,owner_id,source,prompt,options,reference,author_id,reviewed_by)
        VALUES(question,1,beta,'company','Pergunta fictícia','["Sim","Não"]','Fonte fictícia',author,reviewer),
              (question,2,alfa,'company','Outra redação fictícia','["Sim","Não"]','Fonte fictícia',author,NULL),
              (question,3,alfa,'company','Redação revisada','["Sim","Não"]','Fonte fictícia',author,reviewer);
    FOR rev IN 1..2 LOOP
        BEGIN
            INSERT INTO rumo.pulse_design_questions VALUES(alfa,design,1,1,question,rev);
            RAISE EXCEPTION 'Uma pergunta indisponível foi admitida.';
        EXCEPTION WHEN check_violation THEN NULL;
        END;
    END LOOP;
    INSERT INTO rumo.pulse_design_questions VALUES(alfa,design,1,1,question,3);
END $$;
ROLLBACK;
