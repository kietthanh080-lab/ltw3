-- Database part 2 of 2: questions, exams, analytics, and notifications
-- MySQL 8.0+ / MariaDB 10.4+
-- Run this file on the second team member's MySQL server.

CREATE DATABASE IF NOT EXISTS question_bank_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS exam_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE DATABASE IF NOT EXISTS analytics_db CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
-- Question bank and mock exam service (MySQL instead of MongoDB)
USE question_bank_db;

CREATE TABLE IF NOT EXISTS questions (
    id CHAR(36) PRIMARY KEY,
    subject_id BIGINT NOT NULL COMMENT 'References subjects.id',
    section_tag VARCHAR(150),
    type ENUM('SINGLE_CHOICE', 'MULTIPLE_CHOICE', 'FILL_BLANK') NOT NULL,
    difficulty ENUM('EASY', 'MEDIUM', 'HARD', 'VERY_HARD') NOT NULL DEFAULT 'MEDIUM',
    content_html LONGTEXT NOT NULL,
    image_url VARCHAR(500),
    options_json JSON NULL COMMENT 'Array of options; may include correctness for authoring/review',
    explanation_html LONGTEXT,
    source_file VARCHAR(255),
    created_by BIGINT NULL COMMENT 'References users.id',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_questions_subject_section (subject_id, section_tag),
    INDEX idx_questions_subject_difficulty (subject_id, difficulty)
);

CREATE TABLE IF NOT EXISTS mock_exams (
    id CHAR(36) PRIMARY KEY,
    title VARCHAR(255) NOT NULL,
    subject_id BIGINT NOT NULL COMMENT 'References subjects.id',
    exam_type ENUM('PRACTICE', 'SIMULATION') NOT NULL DEFAULT 'PRACTICE',
    duration_minutes INT NOT NULL,
    total_questions INT NOT NULL,
    pass_score DECIMAL(5,2) NOT NULL DEFAULT 5.00,
    is_public BOOLEAN NOT NULL DEFAULT TRUE,
    question_ids JSON NOT NULL COMMENT 'Ordered array of questions.id values',
    created_by BIGINT NULL COMMENT 'References users.id',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    INDEX idx_mock_exams_subject (subject_id),
    INDEX idx_mock_exams_type_public (exam_type, is_public)
);

-- Exam service
USE exam_db;

CREATE TABLE IF NOT EXISTS exam_schedules (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    mock_exam_id VARCHAR(50) NOT NULL COMMENT 'References mock_exams.id',
    classroom_id BIGINT NULL COMMENT 'References classrooms.id; NULL for public exams',
    subject_id BIGINT NOT NULL COMMENT 'References subjects.id',
    title VARCHAR(255) NOT NULL,
    start_at DATETIME NOT NULL,
    end_at DATETIME NOT NULL,
    late_entry_minutes INT NOT NULL DEFAULT 15,
    max_attempts INT NOT NULL DEFAULT 1,
    status ENUM('SCHEDULED', 'ONGOING', 'CLOSED') NOT NULL DEFAULT 'SCHEDULED',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS exam_attempts (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT NOT NULL COMMENT 'References users.id',
    mock_exam_id VARCHAR(50) NOT NULL COMMENT 'References mock_exams.id',
    schedule_id BIGINT NULL,
    assignment_id BIGINT NULL COMMENT 'References classroom_assignments.id',
    subject_id BIGINT NOT NULL COMMENT 'References subjects.id',
    mode ENUM('PRACTICE', 'SIMULATION') NOT NULL,
    status ENUM('IN_PROGRESS', 'SUBMITTED', 'EXPIRED') NOT NULL DEFAULT 'IN_PROGRESS',
    score DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    total_correct INT NOT NULL DEFAULT 0,
    total_questions INT NOT NULL,
    started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    submitted_at TIMESTAMP NULL,
    duration_seconds INT NOT NULL DEFAULT 0,
    CONSTRAINT fk_exam_attempts_schedule FOREIGN KEY (schedule_id) REFERENCES exam_schedules(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS attempt_answers (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    attempt_id BIGINT NOT NULL,
    question_id VARCHAR(50) NOT NULL COMMENT 'References questions.id',
    section_tag VARCHAR(150),
    selected_option VARCHAR(50),
    is_correct BOOLEAN NOT NULL DEFAULT FALSE,
    is_flagged BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT fk_attempt_answers_attempt FOREIGN KEY (attempt_id) REFERENCES exam_attempts(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS user_wrong_questions (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT NOT NULL COMMENT 'References users.id',
    subject_id BIGINT NOT NULL COMMENT 'References subjects.id',
    section_tag VARCHAR(150),
    question_id VARCHAR(50) NOT NULL COMMENT 'References questions.id',
    wrong_count INT NOT NULL DEFAULT 1,
    consecutive_correct INT NOT NULL DEFAULT 0,
    last_wrong_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uk_student_wrong_q (student_id, question_id)
);

CREATE TABLE IF NOT EXISTS bookmarked_questions (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT NOT NULL COMMENT 'References users.id',
    subject_id BIGINT NOT NULL COMMENT 'References subjects.id',
    question_id VARCHAR(50) NOT NULL COMMENT 'References questions.id',
    personal_note TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY uk_student_bookmark (student_id, question_id)
);

-- MySQL replacements for Redis exam session state and leaderboard
CREATE TABLE IF NOT EXISTS exam_sessions (
    attempt_id BIGINT PRIMARY KEY,
    student_id BIGINT NOT NULL COMMENT 'References users.id',
    end_time DATETIME NOT NULL,
    answers_json JSON NOT NULL,
    expires_at DATETIME NOT NULL,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_exam_sessions_expiry (expires_at),
    CONSTRAINT fk_exam_sessions_attempt FOREIGN KEY (attempt_id) REFERENCES exam_attempts(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS exam_leaderboard (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    mock_exam_id CHAR(36) NOT NULL COMMENT 'References mock_exams.id',
    student_id BIGINT NOT NULL COMMENT 'References users.id',
    best_score DECIMAL(5,2) NOT NULL,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uk_leaderboard_exam_student (mock_exam_id, student_id),
    INDEX idx_leaderboard_exam_score (mock_exam_id, best_score DESC)
);

-- Analytics and notification service
USE analytics_db;

CREATE TABLE IF NOT EXISTS user_topic_stats (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    student_id BIGINT NOT NULL COMMENT 'References users.id',
    subject_id BIGINT NOT NULL COMMENT 'References subjects.id',
    section_tag VARCHAR(150) NOT NULL,
    total_attempted INT NOT NULL DEFAULT 0,
    total_correct INT NOT NULL DEFAULT 0,
    accuracy_rate DECIMAL(5,2) NOT NULL DEFAULT 0.00,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uk_student_topic (student_id, subject_id, section_tag)
);

CREATE TABLE IF NOT EXISTS notifications (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id BIGINT NOT NULL COMMENT 'References users.id',
    title VARCHAR(255) NOT NULL,
    message TEXT NOT NULL,
    type ENUM('SCHEDULE', 'ASSIGNMENT', 'EXAM_RESULT', 'SYSTEM') NOT NULL DEFAULT 'SYSTEM',
    reference_id VARCHAR(50) NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);
