-- Initial application schema for a NEW empty PostgreSQL schema only.
-- This snapshot includes the commute invitation table and stamps its existing Alembic revision.
-- Never run against an existing application database. Review before production use.
BEGIN;
DO $$ BEGIN IF EXISTS (SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname=current_schema() AND c.relname IN ('answers','assessments','carbon_neutrality_plan','commute_invitations','companies','company_branches','emission_factor','forms','notifications','questions','reports','users','alembic_version')) OR EXISTS (SELECT 1 FROM pg_type t JOIN pg_namespace n ON n.oid=t.typnamespace WHERE n.nspname=current_schema() AND t.typname IN ('role','plantype','question_type_enum','question_category_enum','question_of_enum')) THEN RAISE EXCEPTION 'Application schema is not empty; baseline refused'; END IF; END $$;
CREATE TYPE role AS ENUM ('ADMIN', 'USER', 'SUB_USER');
CREATE TYPE plantype AS ENUM ('FREE', 'SUBSCRIBED');
CREATE TYPE question_type_enum AS ENUM ('ENVIRONMENT', 'SOCIAL', 'GOVERNANCE');
CREATE TYPE question_category_enum AS ENUM ('SCOPE_1', 'SCOPE_2', 'SCOPE_3', 'CNP_SCOPE_1', 'CNP_SCOPE_2', 'CNP_SCOPE_3', 'CNP_OFFSET', 'ENERGY', 'WATER', 'WASTE', 'MATERIALS', 'ENVIROMENTAL_SUPPLY_CHAIN', 'WATER_DISCHARGE', 'MANAGEMENT', 'EMISSIONS', 'OTHER_ENVIRONMENTAL_FACTORS', 'ENVIRONMENTAL_INNOVATION', 'HUMAN_RESOURCE_DEVELOPMENT', 'DIVERSITY_AND_EQUAL_OPPORTUNITY', 'OCCUPATIONAL_HEALTH_AND_SAFETY', 'HUMAN_RIGHTS', 'COMMUNITIES', 'PRODUCT_SERVICE_ACCOUNTABILITY', 'SOCIAL_SUPPLY_CHAIN_MANAGEMENT', 'BOARD_AND_COMMITTEE', 'SHAREHOLDER_RIGHTS', 'GENERAL_QUESTIONS', 'HR_DEPARTMENT', 'COMMUNITIES_OR_SUPPLIERS_OR_CUSTOMERS', 'REGULATORY_OR_LEGAL_COMPLIANCE');
CREATE TYPE question_of_enum AS ENUM ('SELF_ASSESSMENT', 'ASSESSMENT', 'CARBON_NEUTRALITY_PLAN');

CREATE TABLE questions (
	type question_type_enum,
	category question_category_enum NOT NULL,
	sub_category VARCHAR,
	question_title VARCHAR NOT NULL,
	"of" question_of_enum NOT NULL,
	answer_field JSONB NOT NULL,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id)
)
;
CREATE INDEX ix_questions_type ON questions (type);
CREATE INDEX ix_questions_of ON questions ("of");
CREATE INDEX ix_questions_category ON questions (category);

CREATE TABLE companies (
	company_name VARCHAR NOT NULL,
	logo VARCHAR,
	number_of_employees INTEGER NOT NULL,
	industry_vertical VARCHAR NOT NULL,
	sub_industry_vertical VARCHAR NOT NULL,
	location_country VARCHAR NOT NULL,
	location_state VARCHAR NOT NULL,
	co2_accounted BOOLEAN NOT NULL,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id)
)
;
CREATE INDEX ix_companies_sub_industry_vertical ON companies (sub_industry_vertical);
CREATE INDEX ix_companies_location_country ON companies (location_country);
CREATE INDEX ix_companies_industry_vertical ON companies (industry_vertical);
CREATE INDEX ix_companies_location_state ON companies (location_state);
CREATE INDEX ix_companies_company_name ON companies (company_name);

CREATE TABLE emission_factor (
	country VARCHAR NOT NULL,
	state VARCHAR,
	category VARCHAR,
	name VARCHAR NOT NULL,
	emission_factor_activity_based VARCHAR NOT NULL,
	emission_factor_spend_based VARCHAR NOT NULL,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id)
)
;
CREATE INDEX ix_emission_factor_emission_factor_activity_based ON emission_factor (emission_factor_activity_based);
CREATE INDEX ix_emission_factor_state ON emission_factor (state);
CREATE INDEX ix_emission_factor_country ON emission_factor (country);
CREATE INDEX ix_emission_factor_emission_factor_spend_based ON emission_factor (emission_factor_spend_based);
CREATE INDEX ix_emission_factor_category ON emission_factor (category);
CREATE INDEX ix_emission_factor_name ON emission_factor (name);

CREATE TABLE company_branches (
	branch_name VARCHAR NOT NULL,
	state VARCHAR,
	country VARCHAR NOT NULL,
	company_id UUID NOT NULL,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(company_id) REFERENCES companies (id)
)
;
CREATE INDEX ix_company_branches_branch_name ON company_branches (branch_name);
CREATE INDEX ix_company_branches_company_id ON company_branches (company_id);

CREATE TABLE users (
	username VARCHAR NOT NULL,
	password_hash VARCHAR NOT NULL,
	email VARCHAR NOT NULL,
	first_name VARCHAR NOT NULL,
	last_name VARCHAR NOT NULL,
	phone_number VARCHAR NOT NULL,
	role role NOT NULL,
	email_verified BOOLEAN NOT NULL,
	profile_picture VARCHAR,
	company_role VARCHAR NOT NULL,
	plan_type plantype NOT NULL,
	company_id UUID,
	branch_id UUID,
	last_password_change TIMESTAMP WITHOUT TIME ZONE,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(company_id) REFERENCES companies (id),
	FOREIGN KEY(branch_id) REFERENCES company_branches (id)
)
;
CREATE INDEX ix_users_first_name ON users (first_name);
CREATE INDEX ix_users_password_hash ON users (password_hash);
CREATE INDEX ix_users_username ON users (username);
CREATE INDEX ix_users_email_verified ON users (email_verified);
CREATE INDEX ix_users_plan_type ON users (plan_type);
CREATE INDEX ix_users_role ON users (role);
CREATE INDEX ix_users_email ON users (email);
CREATE INDEX ix_users_company_role ON users (company_role);
CREATE INDEX ix_users_last_name ON users (last_name);
CREATE INDEX ix_users_profile_picture ON users (profile_picture);
CREATE INDEX ix_users_phone_number ON users (phone_number);

CREATE TABLE assessments (
	created_by UUID NOT NULL,
	assessment_status VARCHAR NOT NULL,
	title VARCHAR NOT NULL,
	description VARCHAR,
	branch_id UUID,
	assessment_type VARCHAR NOT NULL,
	assessment_month INTEGER,
	assessment_year INTEGER,
	end_datetime TIMESTAMP WITH TIME ZONE,
	status_history JSON,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(created_by) REFERENCES users (id),
	FOREIGN KEY(branch_id) REFERENCES company_branches (id)
)
;
CREATE INDEX ix_assessments_created_by ON assessments (created_by);

CREATE TABLE carbon_neutrality_plan (
	created_by UUID NOT NULL,
	year INTEGER,
	company_id UUID NOT NULL,
	carbon_offset VARCHAR(10),
	avoidance_offset VARCHAR(10),
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(created_by) REFERENCES users (id),
	FOREIGN KEY(company_id) REFERENCES companies (id)
)
;
CREATE INDEX ix_carbon_neutrality_plan_company_id ON carbon_neutrality_plan (company_id);
CREATE INDEX ix_carbon_neutrality_plan_created_by ON carbon_neutrality_plan (created_by);

CREATE TABLE notifications (
	id UUID NOT NULL,
	type VARCHAR NOT NULL,
	title VARCHAR NOT NULL,
	message TEXT NOT NULL,
	is_read BOOLEAN NOT NULL,
	data TEXT,
	user_id UUID,
	company_id UUID,
	created_by UUID,
	created_at TIMESTAMP WITHOUT TIME ZONE NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(user_id) REFERENCES users (id),
	FOREIGN KEY(company_id) REFERENCES companies (id),
	FOREIGN KEY(created_by) REFERENCES users (id)
)
;
CREATE INDEX ix_notifications_company_id ON notifications (company_id);
CREATE INDEX ix_notifications_created_by ON notifications (created_by);
CREATE INDEX ix_notifications_is_read ON notifications (is_read);
CREATE INDEX ix_notifications_user_id ON notifications (user_id);

CREATE TABLE reports (
	id UUID NOT NULL,
	type VARCHAR NOT NULL,
	starting_year_month VARCHAR NOT NULL,
	ending_year_month VARCHAR NOT NULL,
	legal_company_name VARCHAR NOT NULL,
	cin_number VARCHAR NOT NULL,
	report_person_name VARCHAR NOT NULL,
	status JSON,
	file VARCHAR,
	remarks TEXT,
	created_by UUID NOT NULL,
	company_id UUID NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(created_by) REFERENCES users (id),
	FOREIGN KEY(company_id) REFERENCES companies (id)
)
;
CREATE INDEX ix_reports_company_id ON reports (company_id);
CREATE INDEX ix_reports_created_by ON reports (created_by);

CREATE TABLE answers (
	assessment_id UUID,
	cnp_id UUID,
	question_id UUID NOT NULL,
	values JSONB,
	admin_values JSONB,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(assessment_id) REFERENCES assessments (id),
	FOREIGN KEY(cnp_id) REFERENCES carbon_neutrality_plan (id),
	FOREIGN KEY(question_id) REFERENCES questions (id)
)
;
CREATE INDEX ix_answers_values ON answers (values);
CREATE INDEX ix_answers_cnp_id ON answers (cnp_id);
CREATE INDEX ix_answers_admin_values ON answers (admin_values);
CREATE INDEX ix_answers_question_id ON answers (question_id);
CREATE INDEX ix_answers_assessment_id ON answers (assessment_id);

CREATE TABLE commute_invitations (
	assessment_id UUID NOT NULL,
	created_by UUID NOT NULL,
	token_hash VARCHAR(64) NOT NULL,
	expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
	used_at TIMESTAMP WITH TIME ZONE,
	revoked_at TIMESTAMP WITH TIME ZONE,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(assessment_id) REFERENCES assessments (id),
	FOREIGN KEY(created_by) REFERENCES users (id),
	UNIQUE (token_hash)
)
;
CREATE INDEX ix_commute_invitations_assessment_id ON commute_invitations (assessment_id);

CREATE TABLE forms (
	assessment_id UUID NOT NULL,
	employee_name VARCHAR NOT NULL,
	department VARCHAR NOT NULL,
	commute_days_per_week INTEGER NOT NULL,
	primary_mode_of_transport VARCHAR NOT NULL,
	fuel_type VARCHAR NOT NULL,
	one_way_distance INTEGER NOT NULL,
	carpool_passengers INTEGER NOT NULL,
	work_from_home_days INTEGER NOT NULL,
	id UUID DEFAULT gen_random_uuid() NOT NULL,
	created_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	updated_at TIMESTAMP WITHOUT TIME ZONE DEFAULT now() NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(assessment_id) REFERENCES assessments (id)
)
;
CREATE INDEX ix_forms_fuel_type ON forms (fuel_type);
CREATE INDEX ix_forms_one_way_distance ON forms (one_way_distance);
CREATE INDEX ix_forms_work_from_home_days ON forms (work_from_home_days);
CREATE INDEX ix_forms_primary_mode_of_transport ON forms (primary_mode_of_transport);
CREATE INDEX ix_forms_assessment_id ON forms (assessment_id);
CREATE INDEX ix_forms_carpool_passengers ON forms (carpool_passengers);
CREATE INDEX ix_forms_employee_name ON forms (employee_name);
CREATE INDEX ix_forms_department ON forms (department);
CREATE INDEX ix_forms_commute_days_per_week ON forms (commute_days_per_week);
CREATE TABLE alembic_version (version_num varchar(32) NOT NULL PRIMARY KEY);
INSERT INTO alembic_version (version_num) VALUES ('001_commute_invitations');
COMMIT;
