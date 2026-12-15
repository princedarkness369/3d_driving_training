-- Copied from section 3.3 of the Master Specification.
-- Run it yourself in pgAdmin 4. The application never executes this file.

-- ============================================================================
-- DRIVING TRACK 3D - PRODUCTION POSTGRESQL 16 SCHEMA
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- 1. USERS TABLE (Base Identity & Authentication)
CREATE TABLE users (
    user_id        SERIAL PRIMARY KEY,
    full_name      VARCHAR(120) NOT NULL,
    email          VARCHAR(150) UNIQUE NOT NULL,
    password_hash  TEXT NOT NULL,
    phone          VARCHAR(25),
    role           VARCHAR(20) NOT NULL CHECK (role IN ('Trainee', 'Instructor', 'Admin')),
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_users_email_lower ON users (LOWER(email));

-- 2. TRAINEES TABLE (1:1 Specialization)
CREATE TABLE trainees (
    trainee_id         INTEGER PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    national_id        VARCHAR(20) UNIQUE,
    license_type       VARCHAR(40) NOT NULL CHECK (license_type IN ('Private', 'Public', 'Heavy Truck', 'Motorcycle')),
    current_readiness  NUMERIC(5,2) NOT NULL DEFAULT 0.00 CHECK (current_readiness BETWEEN 0 AND 100)
);

-- 3. INSTRUCTORS TABLE (1:1 Specialization)
CREATE TABLE instructors (
    instructor_id     INTEGER PRIMARY KEY REFERENCES users(user_id) ON DELETE CASCADE,
    license_number    VARCHAR(40) UNIQUE NOT NULL,
    experience_years  INTEGER CHECK (experience_years >= 0),
    vehicle_plate     VARCHAR(25)
);

-- 4. TRAINING SESSIONS TABLE (Practical Driving Lessons)
CREATE TABLE training_sessions (
    session_id     SERIAL PRIMARY KEY,
    session_date   DATE NOT NULL,
    start_time     TIME NOT NULL,
    end_time       TIME NOT NULL,
    status         VARCHAR(20) NOT NULL DEFAULT 'Scheduled'
                   CHECK (status IN ('Scheduled', 'Completed', 'Cancelled')),
    trainee_id     INTEGER NOT NULL REFERENCES trainees(trainee_id) ON DELETE CASCADE,
    instructor_id  INTEGER NOT NULL REFERENCES instructors(instructor_id) ON DELETE CASCADE,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT chk_session_time_order CHECK (end_time > start_time)
);

CREATE INDEX idx_sessions_instructor_schedule ON training_sessions (instructor_id, session_date, status);
CREATE INDEX idx_sessions_trainee_schedule ON training_sessions (trainee_id, session_date);

-- 5. SIMULATOR SCENARIOS CATALOG (Aqaba 3D Scenarios)
CREATE TABLE sim_scenarios (
    scenario_id     SERIAL PRIMARY KEY,
    code            VARCHAR(60) UNIQUE NOT NULL,
    title_en        VARCHAR(150) NOT NULL,
    title_ar        VARCHAR(150) NOT NULL,
    description_en  TEXT NOT NULL,
    description_ar  TEXT NOT NULL,
    area_name       VARCHAR(100) NOT NULL,
    difficulty      VARCHAR(20) NOT NULL CHECK (difficulty IN ('Beginner', 'Intermediate', 'Advanced')),
    speed_limit_kmh INTEGER NOT NULL DEFAULT 40,
    world_file      VARCHAR(120) NOT NULL DEFAULT 'aqaba_ayla_world.json'
);

-- 6. SIMULATOR SESSIONS TABLE (3D Simulation Telemetry Runs)
CREATE TABLE simulator_sessions (
    sim_id               SERIAL PRIMARY KEY,
    trainee_id           INTEGER NOT NULL REFERENCES trainees(trainee_id) ON DELETE CASCADE,
    training_session_id  INTEGER REFERENCES training_sessions(session_id) ON DELETE SET NULL,
    scenario_id          INTEGER NOT NULL REFERENCES sim_scenarios(scenario_id) ON DELETE RESTRICT,
    collisions_count     INTEGER NOT NULL DEFAULT 0 CHECK (collisions_count >= 0),
    rules_violated       INTEGER NOT NULL DEFAULT 0 CHECK (rules_violated >= 0),
    score                INTEGER NOT NULL CHECK (score BETWEEN 0 AND 100),
    duration_seconds     INTEGER NOT NULL CHECK (duration_seconds > 0),
    violations_detail    JSONB NOT NULL DEFAULT '[]'::jsonb,
    played_at            TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_sim_trainee_recent ON simulator_sessions (trainee_id, played_at DESC);
CREATE INDEX idx_sim_linked_session ON simulator_sessions (training_session_id);

-- 7. SKILL EVALUATIONS TABLE (Mandatory Post-Session Instructor Grading)
CREATE TABLE skill_evaluations (
    eval_id             SERIAL PRIMARY KEY,
    session_id          INTEGER UNIQUE NOT NULL REFERENCES training_sessions(session_id) ON DELETE CASCADE,
    parking_score       INTEGER NOT NULL CHECK (parking_score BETWEEN 0 AND 100),
    priority_score      INTEGER NOT NULL CHECK (priority_score BETWEEN 0 AND 100),
    steering_control    INTEGER NOT NULL CHECK (steering_control BETWEEN 0 AND 100),
    traffic_compliance  INTEGER NOT NULL CHECK (traffic_compliance BETWEEN 0 AND 100),
    instructor_notes    TEXT,
    evaluated_at        TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 8. GPS TELEMETRY LOGS TABLE (Real-World On-Road Lesson Tracking)
CREATE TABLE gps_telemetry_logs (
    log_id                  SERIAL PRIMARY KEY,
    session_id              INTEGER NOT NULL REFERENCES training_sessions(session_id) ON DELETE CASCADE,
    max_recorded_speed      NUMERIC(5,2) NOT NULL DEFAULT 0.00,
    overspeed_alerts_count  INTEGER NOT NULL DEFAULT 0 CHECK (overspeed_alerts_count >= 0),
    sudden_brakes_count     INTEGER NOT NULL DEFAULT 0 CHECK (sudden_brakes_count >= 0),
    route_geojson           JSONB NOT NULL DEFAULT '{}'::jsonb,
    recorded_at             TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 9. AI READINESS REPORTS TABLE (Multi-Modal Exam Readiness Analytics)
CREATE TABLE ai_readiness_reports (
    report_id                  SERIAL PRIMARY KEY,
    trainee_id                 INTEGER NOT NULL REFERENCES trainees(trainee_id) ON DELETE CASCADE,
    predicted_pass_probability NUMERIC(5,2) NOT NULL CHECK (predicted_pass_probability BETWEEN 0 AND 100),
    sim_component              NUMERIC(5,2) NOT NULL,
    eval_component             NUMERIC(5,2) NOT NULL,
    gps_component              NUMERIC(5,2) NOT NULL,
    progress_component         NUMERIC(5,2) NOT NULL,
    weakness_recommendation    TEXT NOT NULL,
    recommended_scenario_code  VARCHAR(60) REFERENCES sim_scenarios(code),
    generated_at               TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- SEED DATA: AQABA 3D SCENARIOS
INSERT INTO sim_scenarios (code, title_en, title_ar, description_en, description_ar, area_name, difficulty, speed_limit_kmh) VALUES
('aqaba_hammamat_ayla',
 'Tunisian Hammamat St. & Ayla Roundabout',
 'شارع الحمامات التونسية ودوار أيلة',
 'Navigate a one-way avenue, obey the Yield sign at Ayla Roundabout entrance, and circulate counter-clockwise.',
 'القيادة في شارع باتجاه واحد، الالتزام بإشارة أفضلية المرور، والدوران عكس عقارب الساعة في دوار أيلة.',
 'Aqaba - Tourist District', 'Beginner', 40),
('aqaba_king_hussein_rush',
 'King Hussein Street (Peak Traffic)',
 'شارع الملك حسين (ساعة الذروة)',
 'Manage dense urban traffic, execute lane changes with turn signals, and respect dynamic speed limits.',
 'التعامل مع حركة المرور الكثيفة وتغيير المسارب باستخدام الغماز والالتزام بالسرعة الحضرية.',
 'Aqaba - City Center', 'Intermediate', 40),
('aqaba_corniche_coastal',
 'Aqaba Corniche & Multi-Roundabout Corridor',
 'طريق الكورنيش الساحلي والدوارات المتتابعة',
 'Drive along the Red Sea waterfront linking consecutive roundabouts while maintaining strict lane discipline.',
 'القيادة على الواجهة البحرية للخليج وربط أكثر من دوار مع الحفاظ على المسرب.',
 'Aqaba - Waterfront Corniche', 'Advanced', 50);
