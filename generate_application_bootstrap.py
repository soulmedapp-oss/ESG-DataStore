"""Generate reviewed-from-source PostgreSQL staging bootstrap snapshots."""
import enum
import importlib
import json
import os
import sys
import uuid
from collections import defaultdict
from pathlib import Path

ROOT = Path(os.getenv('ESG_BACKEND_ROOT', r'D:\Biru\backend\backend_v2\esg-backend-main\esg-backend-main'))
sys.path.insert(0, str(ROOT / 'src'))

from sqlalchemy import create_mock_engine
from models.models import Base
from models.user_model import User

MODELS = ('answer_model', 'assessment_model', 'cnp_model', 'company_branch_model',
          'company_model', 'commute_invitation', 'emission_factor_model', 'form_model',
          'notification_model', 'question_model', 'report_model', 'user_model')
DATA = ('self_assessment.environment_self_assessment_questions',
        'self_assessment.governance_self_assessment_questions',
        'self_assessment.social_self_assessment_questions',
        'assessment.environment.scope_1', 'assessment.environment.scope_2',
        'assessment.environment.scope_3', 'assessment.social.general_question',
        'assessment.social.hr_department', 'assessment.social.communities_supplies_customers',
        'assessment.governance.general_questions',
        'assessment.governance.regulatory_legal_compliance_question',
        'carbon_neutrality_plan.questions')
NAMESPACE = uuid.UUID('a46ea2a2-10f5-4e3c-bfc9-b9b22af13016')
BATCH = 'initial_questions_v1'


def literal(value):
    if value is None:
        return 'NULL'
    if isinstance(value, enum.Enum):
        value = value.name
    return "'" + str(value).replace("'", "''") + "'"


def baseline():
    for model in MODELS:
        importlib.import_module('models.' + model)
    statements = []
    engine = create_mock_engine('postgresql+psycopg2://', lambda ddl, *a, **kw: statements.append(str(ddl.compile(dialect=engine.dialect))))
    User.__table__.c.role.type.create(engine, checkfirst=False)
    User.__table__.c.plan_type.type.create(engine, checkfirst=False)
    Base.metadata.create_all(engine, checkfirst=False)
    if set(Base.metadata.tables) != {'answers', 'assessments', 'carbon_neutrality_plan', 'commute_invitations', 'companies', 'company_branches', 'emission_factor', 'forms', 'notifications', 'questions', 'reports', 'users'}:
        raise ValueError('Unexpected model tables; review the baseline generator')
    return '\n'.join([
        '-- Initial application schema for a NEW empty PostgreSQL schema only.',
        '-- This snapshot includes the commute invitation table and stamps its existing Alembic revision.',
        '-- Never run against an existing application database. Review before production use.',
        'BEGIN;',
        "DO $$ BEGIN IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname=current_schema() AND c.relname IN ('answers','assessments','carbon_neutrality_plan','commute_invitations','companies','company_branches','emission_factor','forms','notifications','questions','reports','users','alembic_version')) OR EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid=t.typnamespace WHERE n.nspname=current_schema() AND t.typname IN ('role','plantype','question_type_enum','question_category_enum','question_of_enum')) THEN RAISE EXCEPTION 'Application schema is not empty; baseline refused'; END IF; END $$;",
        *('\n'.join(line.rstrip() for line in statement.splitlines()).rstrip(';') + ';' for statement in statements),
        'CREATE TABLE alembic_version (version_num varchar(32) NOT NULL PRIMARY KEY);',
        "INSERT INTO alembic_version (version_num) VALUES ('001_commute_invitations');",
        'COMMIT;', ''])


def json_default(value):
    if isinstance(value, enum.Enum):
        return value.value
    raise TypeError(f'Unsupported seed value: {type(value).__name__}')


def questions():
    lines = [
        '-- Initial question seed for a NEW application database; does not overwrite existing questions.',
        '-- A recorded batch is a no-op on rerun. Requires PostgreSQL and application tables.',
        'BEGIN;',
        'SET LOCAL standard_conforming_strings = on;',
        "SELECT pg_advisory_xact_lock(hashtext('esg_initial_questions_v1'));",
        'CREATE TABLE IF NOT EXISTS seed_history (seed_key text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now());',
        "DO $$ BEGIN IF EXISTS (SELECT 1 FROM questions) AND NOT EXISTS (SELECT 1 FROM seed_history WHERE seed_key='initial_questions_v1') THEN RAISE EXCEPTION 'Questions already exist without the seed marker; review before loading'; END IF; END $$;",
    ]
    occurrences = defaultdict(int)
    count = 0
    for module_name in DATA:
        module = importlib.import_module('seeders.data.' + module_name)
        for question in module.question_list:
            normalized = json.dumps(question, default=json_default, ensure_ascii=False, sort_keys=True, separators=(',', ':'))
            key = module_name + ':' + normalized
            occurrences[key] += 1
            question_id = uuid.uuid5(NAMESPACE, key + ':' + str(occurrences[key]))
            payload = json.dumps(question['answer_field'], default=json_default, ensure_ascii=False, separators=(',', ':'))
            values = [literal(question_id), literal(question.get('type')), literal(question['category']),
                      literal(question.get('sub_category')), literal(question['question_title']),
                      literal(question['of']), literal(payload) + '::jsonb']
            lines.append('INSERT INTO questions (id, type, category, sub_category, question_title, "of", answer_field) SELECT '
                         + ', '.join(values) + " WHERE NOT EXISTS (SELECT 1 FROM seed_history WHERE seed_key='initial_questions_v1') ON CONFLICT (id) DO NOTHING;")
            count += 1
    lines.extend([f'-- Seeded question definitions: {count}',
                  "INSERT INTO seed_history (seed_key) VALUES ('initial_questions_v1') ON CONFLICT (seed_key) DO NOTHING;",
                  'COMMIT;', ''])
    return '\n'.join(lines), count


if __name__ == '__main__':
    destination = Path(__file__).resolve().parent
    (destination / '00_application_schema.sql').write_text(baseline(), encoding='utf-8', newline='\n')
    contents, count = questions()
    (destination / '07_initial_questions.sql').write_text(contents, encoding='utf-8', newline='\n')
    print(f'Generated application schema and {count} question definitions in {destination}')
