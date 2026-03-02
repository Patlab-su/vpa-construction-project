--
-- PostgreSQL database dump
--

\restrict h9p1VYceMkAc60vl0gNWEMx0FiGlM5k1a4kDN8MctP3D0R9GGdsnxMHfZtvtzLQ

-- Dumped from database version 16.10
-- Dumped by pg_dump version 16.10

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: pgcrypto; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;


--
-- Name: EXTENSION pgcrypto; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION pgcrypto IS 'cryptographic functions';


--
-- Name: uuid-ossp; Type: EXTENSION; Schema: -; Owner: -
--

CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA public;


--
-- Name: EXTENSION "uuid-ossp"; Type: COMMENT; Schema: -; Owner: 
--

COMMENT ON EXTENSION "uuid-ossp" IS 'generate universally unique identifiers (UUIDs)';


--
-- Name: expense_status_enum; Type: TYPE; Schema: public; Owner: admin
--

CREATE TYPE public.expense_status_enum AS ENUM (
    'Pending',
    'Approved',
    'Rejected',
    'Paid'
);


ALTER TYPE public.expense_status_enum OWNER TO admin;

--
-- Name: expense_type_enum; Type: TYPE; Schema: public; Owner: admin
--

CREATE TYPE public.expense_type_enum AS ENUM (
    'Materials',
    'Labor',
    'Equipment',
    'Transportation',
    'Utilities',
    'Other'
);


ALTER TYPE public.expense_type_enum OWNER TO admin;

--
-- Name: photo_category_enum; Type: TYPE; Schema: public; Owner: admin
--

CREATE TYPE public.photo_category_enum AS ENUM (
    'Progress',
    'Before',
    'After',
    'Issue',
    'Equipment',
    'Workers'
);


ALTER TYPE public.photo_category_enum OWNER TO admin;

--
-- Name: site_status_enum; Type: TYPE; Schema: public; Owner: admin
--

CREATE TYPE public.site_status_enum AS ENUM (
    'Planning',
    'In Progress',
    'Completed',
    'On Hold',
    'Cancelled',
    'Deleted'
);


ALTER TYPE public.site_status_enum OWNER TO admin;

--
-- Name: user_role_enum; Type: TYPE; Schema: public; Owner: admin
--

CREATE TYPE public.user_role_enum AS ENUM (
    'CEO',
    'Secretary',
    'Foreman',
    'admin',
    'audit'
);


ALTER TYPE public.user_role_enum OWNER TO admin;

--
-- Name: worker_status_enum; Type: TYPE; Schema: public; Owner: admin
--

CREATE TYPE public.worker_status_enum AS ENUM (
    'Active',
    'Inactive',
    'On Leave',
    'Terminated'
);


ALTER TYPE public.worker_status_enum OWNER TO admin;

--
-- Name: update_modified_column(); Type: FUNCTION; Schema: public; Owner: admin
--

CREATE FUNCTION public.update_modified_column() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$;


ALTER FUNCTION public.update_modified_column() OWNER TO admin;

SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: audit_logs; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.audit_logs (
    log_id bigint NOT NULL,
    user_id bigint,
    username text,
    display_name text,
    action text NOT NULL,
    subject text,
    detail text,
    metadata jsonb DEFAULT '{}'::jsonb,
    ip text,
    user_agent text,
    browser text,
    created_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.audit_logs OWNER TO admin;

--
-- Name: audit_logs_log_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.audit_logs_log_id_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.audit_logs_log_id_seq OWNER TO admin;

--
-- Name: audit_logs_log_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.audit_logs_log_id_seq OWNED BY public.audit_logs.log_id;


--
-- Name: daily_reports; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.daily_reports (
    report_id integer NOT NULL,
    site_id integer NOT NULL,
    report_date date NOT NULL,
    weather character varying(100),
    workers_present integer DEFAULT 0,
    work_description text,
    progress_percentage numeric(5,2),
    issues text,
    materials_used text,
    equipment_used text,
    safety_incidents text,
    created_by integer NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT daily_reports_progress_percentage_check CHECK (((progress_percentage >= (0)::numeric) AND (progress_percentage <= (100)::numeric))),
    CONSTRAINT daily_reports_workers_present_check CHECK ((workers_present >= 0))
);


ALTER TABLE public.daily_reports OWNER TO admin;

--
-- Name: daily_reports_report_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.daily_reports_report_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.daily_reports_report_id_seq OWNER TO admin;

--
-- Name: daily_reports_report_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.daily_reports_report_id_seq OWNED BY public.daily_reports.report_id;


--
-- Name: expenses; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.expenses (
    expense_id integer NOT NULL,
    site_id integer NOT NULL,
    expense_type public.expense_type_enum NOT NULL,
    description text NOT NULL,
    amount numeric(12,2) NOT NULL,
    expense_date date NOT NULL,
    receipt_number character varying(50),
    vendor_name character varying(200),
    status public.expense_status_enum DEFAULT 'Pending'::public.expense_status_enum,
    requested_by integer NOT NULL,
    approved_by integer,
    approved_at timestamp with time zone,
    rejection_reason text,
    payment_date date,
    notes text,
    receipt_image character varying(255),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT expenses_amount_check CHECK ((amount > (0)::numeric)),
    CONSTRAINT expenses_approval_logic CHECK ((((status = 'Approved'::public.expense_status_enum) AND (approved_by IS NOT NULL) AND (approved_at IS NOT NULL)) OR (status <> 'Approved'::public.expense_status_enum)))
);


ALTER TABLE public.expenses OWNER TO admin;

--
-- Name: expenses_expense_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.expenses_expense_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.expenses_expense_id_seq OWNER TO admin;

--
-- Name: expenses_expense_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.expenses_expense_id_seq OWNED BY public.expenses.expense_id;


--
-- Name: incomes; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.incomes (
    income_id integer NOT NULL,
    site_id integer,
    custom_company_name character varying(255),
    amount numeric(15,2) NOT NULL,
    check_date date,
    transfer_date date,
    slip_image_url character varying(500),
    recorded_by integer,
    created_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP
);


ALTER TABLE public.incomes OWNER TO admin;

--
-- Name: incomes_income_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.incomes_income_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.incomes_income_id_seq OWNER TO admin;

--
-- Name: incomes_income_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.incomes_income_id_seq OWNED BY public.incomes.income_id;


--
-- Name: photos; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.photos (
    photo_id integer NOT NULL,
    site_id integer NOT NULL,
    daily_report_id integer,
    expense_id integer,
    filename character varying(255) NOT NULL,
    original_filename character varying(255),
    file_path character varying(500) NOT NULL,
    file_size integer,
    mime_type character varying(100),
    category public.photo_category_enum DEFAULT 'Progress'::public.photo_category_enum,
    description text,
    taken_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    uploaded_by integer NOT NULL,
    latitude numeric(10,8),
    longitude numeric(11,8),
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT photos_file_size_check CHECK ((file_size > 0))
);


ALTER TABLE public.photos OWNER TO admin;

--
-- Name: photos_photo_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.photos_photo_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.photos_photo_id_seq OWNER TO admin;

--
-- Name: photos_photo_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.photos_photo_id_seq OWNED BY public.photos.photo_id;


--
-- Name: site_progress_updates; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.site_progress_updates (
    progress_id integer NOT NULL,
    site_id integer NOT NULL,
    overall numeric(5,2) NOT NULL,
    structure numeric(5,2),
    electrical numeric(5,2),
    plumbing numeric(5,2),
    image_url text,
    updated_by integer,
    created_at timestamp with time zone DEFAULT now()
);


ALTER TABLE public.site_progress_updates OWNER TO admin;

--
-- Name: site_progress_updates_progress_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.site_progress_updates_progress_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.site_progress_updates_progress_id_seq OWNER TO admin;

--
-- Name: site_progress_updates_progress_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.site_progress_updates_progress_id_seq OWNED BY public.site_progress_updates.progress_id;


--
-- Name: site_workers; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.site_workers (
    site_worker_id integer NOT NULL,
    site_id integer NOT NULL,
    worker_id integer NOT NULL,
    end_date date,
    role_on_site character varying(100),
    daily_wage_override numeric(10,2),
    is_active boolean DEFAULT true,
    notes text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    assigned_at timestamp with time zone
);


ALTER TABLE public.site_workers OWNER TO admin;

--
-- Name: site_workers_site_worker_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.site_workers_site_worker_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.site_workers_site_worker_id_seq OWNER TO admin;

--
-- Name: site_workers_site_worker_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.site_workers_site_worker_id_seq OWNED BY public.site_workers.site_worker_id;


--
-- Name: sites; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.sites (
    site_id integer NOT NULL,
    site_name character varying(200) NOT NULL,
    site_address text NOT NULL,
    start_date date NOT NULL,
    end_date date NOT NULL,
    description text,
    status public.site_status_enum DEFAULT 'Planning'::public.site_status_enum,
    budget numeric(15,2) DEFAULT 0,
    latitude numeric(10,8),
    longitude numeric(11,8),
    created_by integer NOT NULL,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    image_url text,
    map_link text,
    CONSTRAINT sites_budget_positive CHECK ((budget >= (0)::numeric)),
    CONSTRAINT sites_date_check CHECK ((end_date >= start_date))
);


ALTER TABLE public.sites OWNER TO admin;

--
-- Name: sites_site_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.sites_site_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.sites_site_id_seq OWNER TO admin;

--
-- Name: sites_site_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.sites_site_id_seq OWNED BY public.sites.site_id;


--
-- Name: users; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.users (
    user_id integer NOT NULL,
    username character varying(50) NOT NULL,
    password_hash character varying(255) NOT NULL,
    email character varying(100) NOT NULL,
    phone character varying(20),
    role public.user_role_enum NOT NULL,
    display_name character varying(100),
    first_name character varying(100),
    last_name character varying(100),
    nickname character varying(50),
    profile_picture character varying(255),
    is_active boolean DEFAULT true,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    last_login timestamp with time zone,
    last_login_ip inet
);


ALTER TABLE public.users OWNER TO admin;

--
-- Name: users_user_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.users_user_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.users_user_id_seq OWNER TO admin;

--
-- Name: users_user_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.users_user_id_seq OWNED BY public.users.user_id;


--
-- Name: workers; Type: TABLE; Schema: public; Owner: admin
--

CREATE TABLE public.workers (
    worker_id integer NOT NULL,
    employee_code character varying(20) NOT NULL,
    first_name character varying(100) NOT NULL,
    last_name character varying(100) NOT NULL,
    nickname character varying(50),
    phone character varying(20),
    emergency_contact character varying(20),
    national_id character varying(13),
    address text,
    "position" character varying(100),
    daily_wage numeric(10,2),
    skill_level integer DEFAULT 1,
    status public.worker_status_enum DEFAULT 'Active'::public.worker_status_enum,
    hire_date date DEFAULT CURRENT_DATE,
    termination_date date,
    notes text,
    created_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    updated_at timestamp with time zone DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT workers_skill_level_range CHECK (((skill_level >= 1) AND (skill_level <= 5))),
    CONSTRAINT workers_termination_after_hire CHECK (((termination_date IS NULL) OR (termination_date >= hire_date))),
    CONSTRAINT workers_wage_positive CHECK ((daily_wage >= (0)::numeric))
);


ALTER TABLE public.workers OWNER TO admin;

--
-- Name: workers_worker_id_seq; Type: SEQUENCE; Schema: public; Owner: admin
--

CREATE SEQUENCE public.workers_worker_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


ALTER SEQUENCE public.workers_worker_id_seq OWNER TO admin;

--
-- Name: workers_worker_id_seq; Type: SEQUENCE OWNED BY; Schema: public; Owner: admin
--

ALTER SEQUENCE public.workers_worker_id_seq OWNED BY public.workers.worker_id;


--
-- Name: audit_logs log_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.audit_logs ALTER COLUMN log_id SET DEFAULT nextval('public.audit_logs_log_id_seq'::regclass);


--
-- Name: daily_reports report_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.daily_reports ALTER COLUMN report_id SET DEFAULT nextval('public.daily_reports_report_id_seq'::regclass);


--
-- Name: expenses expense_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.expenses ALTER COLUMN expense_id SET DEFAULT nextval('public.expenses_expense_id_seq'::regclass);


--
-- Name: incomes income_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.incomes ALTER COLUMN income_id SET DEFAULT nextval('public.incomes_income_id_seq'::regclass);


--
-- Name: photos photo_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.photos ALTER COLUMN photo_id SET DEFAULT nextval('public.photos_photo_id_seq'::regclass);


--
-- Name: site_progress_updates progress_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_progress_updates ALTER COLUMN progress_id SET DEFAULT nextval('public.site_progress_updates_progress_id_seq'::regclass);


--
-- Name: site_workers site_worker_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_workers ALTER COLUMN site_worker_id SET DEFAULT nextval('public.site_workers_site_worker_id_seq'::regclass);


--
-- Name: sites site_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.sites ALTER COLUMN site_id SET DEFAULT nextval('public.sites_site_id_seq'::regclass);


--
-- Name: users user_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.users ALTER COLUMN user_id SET DEFAULT nextval('public.users_user_id_seq'::regclass);


--
-- Name: workers worker_id; Type: DEFAULT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.workers ALTER COLUMN worker_id SET DEFAULT nextval('public.workers_worker_id_seq'::regclass);


--
-- Data for Name: audit_logs; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.audit_logs (log_id, user_id, username, display_name, action, subject, detail, metadata, ip, user_agent, browser, created_at) FROM stdin;
635	1	admin	\N	CREATE	เพิ่มผู้ใช้งาน: เลขา ตูน	\N	{"targetUserId": 5}	\N	\N	\N	2025-12-15 08:52:36.884097+00
636	1	admin	\N	CREATE	เพิ่มผู้ใช้งาน: Toon	\N	{"targetUserId": 6}	\N	\N	\N	2025-12-15 08:57:32.98666+00
637	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "1553181.62", "site_id": "1", "expenseId": 7, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:00:27.462709+00
639	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "266240", "site_id": "1", "expenseId": 8, "expense_type": "Labor"}	\N	\N	\N	2025-12-15 09:11:22.258327+00
641	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "1804954.10", "site_id": "1", "expenseId": 9, "expense_type": "Equipment"}	\N	\N	\N	2025-12-15 09:12:42.01511+00
643	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "80980", "site_id": "1", "expenseId": 10, "expense_type": "Utilities"}	\N	\N	\N	2025-12-15 09:14:00.288766+00
645	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "67534", "site_id": "1", "expenseId": 11, "expense_type": "Transportation"}	\N	\N	\N	2025-12-15 09:15:05.776547+00
647	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "166114.46", "site_id": "1", "expenseId": 12, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:17:18.729775+00
649	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "93778.00", "site_id": "1", "expenseId": 13, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:17:43.542953+00
651	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "31187.00", "site_id": "1", "expenseId": 14, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:18:50.551197+00
653	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "1201675.73", "site_id": "1", "expenseId": 15, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:19:21.213201+00
655	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "1582889.05", "site_id": "1", "expenseId": 16, "expense_type": "Other"}	\N	\N	\N	2025-12-15 09:20:02.911837+00
657	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "2126874.75", "site_id": "1", "expenseId": 17, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:20:39.807278+00
659	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "3908377.91", "site_id": "1", "expenseId": 18, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:21:14.076943+00
661	5	yaytoon	\N	UPDATE	PUT /api/expenses/10/approve	\N	{"status": "Approved", "expenseId": "10"}	\N	\N	\N	2025-12-15 09:26:12.77199+00
663	5	yaytoon	\N	UPDATE	PUT /api/expenses/11/approve	\N	{"status": "Approved", "expenseId": "11"}	\N	\N	\N	2025-12-15 09:26:13.847522+00
665	5	yaytoon	\N	UPDATE	PUT /api/expenses/9/approve	\N	{"status": "Approved", "expenseId": "9"}	\N	\N	\N	2025-12-15 09:26:14.369955+00
667	5	yaytoon	\N	UPDATE	PUT /api/expenses/18/approve	\N	{"status": "Approved", "expenseId": "18"}	\N	\N	\N	2025-12-15 09:26:14.825367+00
669	5	yaytoon	\N	UPDATE	PUT /api/expenses/7/approve	\N	{"status": "Approved", "expenseId": "7"}	\N	\N	\N	2025-12-15 09:26:15.244813+00
671	5	yaytoon	\N	UPDATE	PUT /api/expenses/17/approve	\N	{"status": "Approved", "expenseId": "17"}	\N	\N	\N	2025-12-15 09:26:15.70963+00
673	5	yaytoon	\N	UPDATE	PUT /api/expenses/16/approve	\N	{"status": "Approved", "expenseId": "16"}	\N	\N	\N	2025-12-15 09:26:16.094332+00
675	5	yaytoon	\N	UPDATE	PUT /api/expenses/15/approve	\N	{"status": "Approved", "expenseId": "15"}	\N	\N	\N	2025-12-15 09:26:16.540608+00
677	5	yaytoon	\N	UPDATE	PUT /api/expenses/14/approve	\N	{"status": "Approved", "expenseId": "14"}	\N	\N	\N	2025-12-15 09:26:17.749705+00
679	5	yaytoon	\N	UPDATE	PUT /api/expenses/13/approve	\N	{"status": "Approved", "expenseId": "13"}	\N	\N	\N	2025-12-15 09:26:18.271958+00
680	5	yaytoon	\N	API_CUD	PUT /api/expenses/13/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:26:18.274431+00
681	5	yaytoon	\N	UPDATE	PUT /api/expenses/12/approve	\N	{"status": "Approved", "expenseId": "12"}	\N	\N	\N	2025-12-15 09:26:18.714501+00
682	5	yaytoon	\N	API_CUD	PUT /api/expenses/12/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:26:18.716864+00
683	5	yaytoon	\N	UPDATE	PUT /api/expenses/8/approve	\N	{"status": "Approved", "expenseId": "8"}	\N	\N	\N	2025-12-15 09:26:19.22197+00
684	5	yaytoon	\N	API_CUD	PUT /api/expenses/8/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:26:19.223914+00
685	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "894372", "site_id": "2", "expenseId": 19, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:29:24.375463+00
686	6	toon	\N	API_CUD	POST /api/expenses	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:29:24.479663+00
687	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "141765", "site_id": "2", "expenseId": 20, "expense_type": "Labor"}	\N	\N	\N	2025-12-15 09:29:56.851769+00
688	6	toon	\N	API_CUD	POST /api/expenses	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:29:56.854328+00
689	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "36574", "site_id": "2", "expenseId": 21, "expense_type": "Transportation"}	\N	\N	\N	2025-12-15 09:30:35.206363+00
690	6	toon	\N	API_CUD	POST /api/expenses	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:30:35.208785+00
691	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "22734", "site_id": "2", "expenseId": 22, "expense_type": "Utilities"}	\N	\N	\N	2025-12-15 09:31:21.321557+00
692	6	toon	\N	API_CUD	POST /api/expenses	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:31:21.325015+00
693	5	yaytoon	\N	UPDATE	PUT /api/expenses/19/approve	\N	{"status": "Approved", "expenseId": "19"}	\N	\N	\N	2025-12-15 09:35:33.989638+00
694	5	yaytoon	\N	API_CUD	PUT /api/expenses/19/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:35:33.992552+00
695	5	yaytoon	\N	UPDATE	PUT /api/expenses/22/approve	\N	{"status": "Approved", "expenseId": "22"}	\N	\N	\N	2025-12-15 09:35:34.659238+00
696	5	yaytoon	\N	API_CUD	PUT /api/expenses/22/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:35:34.661211+00
697	5	yaytoon	\N	UPDATE	PUT /api/expenses/21/approve	\N	{"status": "Approved", "expenseId": "21"}	\N	\N	\N	2025-12-15 09:35:34.882222+00
698	5	yaytoon	\N	API_CUD	PUT /api/expenses/21/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:35:34.884236+00
699	5	yaytoon	\N	UPDATE	PUT /api/expenses/20/approve	\N	{"status": "Approved", "expenseId": "20"}	\N	\N	\N	2025-12-15 09:35:35.19413+00
700	5	yaytoon	\N	API_CUD	PUT /api/expenses/20/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:35:35.196112+00
701	5	yaytoon	\N	UPDATE	PUT /api/expenses/19/approve	\N	{"status": "Approved", "expenseId": "19"}	\N	\N	\N	2025-12-15 09:41:35.382018+00
702	5	yaytoon	\N	API_CUD	PUT /api/expenses/19/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1"}	\N	\N	\N	2025-12-15 09:41:35.389751+00
703	5	yaytoon	\N	UPDATE	PUT /api/expenses/22/approve	\N	{"status": "Approved", "expenseId": "22"}	\N	\N	\N	2025-12-15 09:41:35.85297+00
704	5	yaytoon	\N	API_CUD	PUT /api/expenses/22/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1"}	\N	\N	\N	2025-12-15 09:41:35.855102+00
705	5	yaytoon	\N	UPDATE	PUT /api/expenses/21/approve	\N	{"status": "Approved", "expenseId": "21"}	\N	\N	\N	2025-12-15 09:41:36.309551+00
706	5	yaytoon	\N	API_CUD	PUT /api/expenses/21/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1"}	\N	\N	\N	2025-12-15 09:41:36.312279+00
707	5	yaytoon	\N	UPDATE	PUT /api/expenses/20/approve	\N	{"status": "Approved", "expenseId": "20"}	\N	\N	\N	2025-12-15 09:41:37.408447+00
708	5	yaytoon	\N	API_CUD	PUT /api/expenses/20/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1"}	\N	\N	\N	2025-12-15 09:41:37.410107+00
709	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1765792182998-IMG_3612.webp	\N	{"file": "IMG_3612.jpeg", "savedUrl": "/uploads/sites/1765792182998-IMG_3612.webp"}	\N	\N	\N	2025-12-15 09:49:43.273779+00
710	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: บริษัทดีลิคัพ (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 0%)	\N	{"siteId": "1", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 0%"}	\N	\N	\N	2025-12-15 09:49:43.41854+00
711	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: บริษัทดีลิคัพ (ความคืบหน้ารวม 100%)	\N	{"siteId": "1", "updateDetails": "ความคืบหน้ารวม 100%"}	\N	\N	\N	2025-12-15 09:50:04.826532+00
712	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1765792257946-1000005479.webp	\N	{"file": "1000005479.jpeg", "savedUrl": "/uploads/sites/1765792257946-1000005479.webp"}	\N	\N	\N	2025-12-15 09:50:58.259545+00
713	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: ร้าน THARN (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%)	\N	{"siteId": "2", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%"}	\N	\N	\N	2025-12-15 09:50:58.332408+00
714	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1765792300684-1000005493.webp	\N	{"file": "1000005493.jpeg", "savedUrl": "/uploads/sites/1765792300684-1000005493.webp"}	\N	\N	\N	2025-12-15 09:51:40.937742+00
715	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: โกดังพันท้ายนรสิงห์ (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%)	\N	{"siteId": "6", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%"}	\N	\N	\N	2025-12-15 09:51:41.048972+00
716	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "9725797.71", "site_id": "6", "expenseId": 23, "expense_type": "Materials"}	\N	\N	\N	2025-12-15 09:54:01.597486+00
717	6	toon	\N	API_CUD	POST /api/expenses	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:54:01.601482+00
718	6	toon	\N	CREATE	POST /api/expenses	\N	{"amount": "699320", "site_id": "6", "expenseId": 24, "expense_type": "Labor"}	\N	\N	\N	2025-12-15 09:54:58.37515+00
719	6	toon	\N	API_CUD	POST /api/expenses	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/142.0.0.0 Safari/537.36"}	\N	\N	\N	2025-12-15 09:54:58.377897+00
720	5	yaytoon	\N	UPDATE	PUT /api/expenses/24/approve	\N	{"status": "Approved", "expenseId": "24"}	\N	\N	\N	2025-12-15 09:55:53.24161+00
721	5	yaytoon	\N	API_CUD	PUT /api/expenses/24/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1"}	\N	\N	\N	2025-12-15 09:55:53.245084+00
722	5	yaytoon	\N	UPDATE	PUT /api/expenses/23/approve	\N	{"status": "Approved", "expenseId": "23"}	\N	\N	\N	2025-12-15 09:55:53.772048+00
723	5	yaytoon	\N	API_CUD	PUT /api/expenses/23/approve	\N	{"ip": "171.97.123.28", "status": 200, "user_agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Mobile/15E148 Safari/604.1"}	\N	\N	\N	2025-12-15 09:55:53.773769+00
724	6	toon	\N	CREATE	ส่งบิล: Other 37,660 บาท	\N	{"amount": "37660", "site_id": "2", "expenseId": 25, "expense_type": "Other"}	\N	\N	\N	2025-12-16 07:21:32.28927+00
725	5	yaytoon	\N	UPDATE	อนุมัติบิล ID: 25	\N	{"status": "Approved", "expenseId": "25"}	\N	\N	\N	2025-12-16 07:22:13.573397+00
726	1	admin	\N	CREATE	เพิ่มผู้ใช้งาน: Ceo Kong	\N	{"targetUserId": 7}	\N	\N	\N	2025-12-23 02:39:45.351951+00
727	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1766470869897-IMG_0409.webp	API: POST /api/upload/site-image (ไฟล์เดิม: IMG_0409.jpeg)	{"file": "IMG_0409.jpeg", "savedUrl": "/uploads/sites/1766470869897-IMG_0409.webp"}	\N	\N	\N	2025-12-23 06:21:10.225051+00
728	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: บริษัทดีลิคัพ (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%)	API: POST /api/sites/1/progress	{"siteId": "1", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%"}	\N	\N	\N	2025-12-23 06:21:10.318167+00
729	1	admin	\N	UPDATE	แก้ไขข้อมูลผู้ใช้งาน: admin	API: PUT /api/users/1	{"targetUserId": "1"}	\N	\N	\N	2025-12-26 07:46:20.518003+00
730	1	admin	\N	UPDATE	แก้ไขข้อมูลผู้ใช้งาน: admin	API: PUT /api/users/1	{"targetUserId": "1"}	\N	\N	\N	2025-12-26 07:46:32.453034+00
731	6	toon	\N	CREATE	ส่งบิล: Transportation 12,000 บาท	API: POST /api/expenses (ID: 26)	{"amount": "12000", "site_id": "1", "expenseId": 26, "expense_type": "Transportation"}	\N	\N	\N	2025-12-26 07:57:28.624419+00
732	1	admin	\N	UPDATE	อนุมัติบิล ID: 26	API: PUT /api/expenses/26/approve (รายการ: Transportation)	{"status": "Approved", "expenseId": "26"}	\N	\N	\N	2025-12-26 07:58:18.815952+00
733	1	admin	\N	CREATE	เพิ่มพนักงาน: พร้อมเพชร อัมพันจันทร์	API: POST /api/workers (EMP008)	{"workerId": 9, "employeeCode": "EMP008"}	\N	\N	\N	2026-01-05 15:27:32.443609+00
734	1	admin	\N	CREATE	เพิ่มพนักงาน: Vantanee Santad (EMP010)	Position: เลขา, Phone: 0811399255	{"workerId": 10, "employeeCode": "EMP010"}	\N	\N	\N	2026-01-05 15:42:15.776107+00
735	1	admin	\N	CREATE	เพิ่มพนักงาน: เนตรอนงค์ เสกสิทธิ์กาญจน์ (EMP011)	Position: Foreman, Phone: 	{"workerId": 11, "employeeCode": "EMP011"}	\N	\N	\N	2026-01-05 15:43:30.862229+00
736	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1767628904157-IMG_3612.webp	API: POST /api/upload/site-image (ไฟล์เดิม: IMG_3612.jpeg)	{"file": "IMG_3612.jpeg", "savedUrl": "/uploads/sites/1767628904157-IMG_3612.webp"}	\N	\N	\N	2026-01-05 16:01:44.390261+00
737	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: บริษัทดีลิคัพ (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%)	API: POST /api/sites/1/progress	{"siteId": "1", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%"}	\N	\N	\N	2026-01-05 16:01:44.427143+00
738	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1767628964258-1000005478.webp	API: POST /api/upload/site-image (ไฟล์เดิม: 1000005478.jpeg)	{"file": "1000005478.jpeg", "savedUrl": "/uploads/sites/1767628964258-1000005478.webp"}	\N	\N	\N	2026-01-05 16:02:44.542946+00
739	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: ร้าน THARN (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%)	API: POST /api/sites/2/progress	{"siteId": "2", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 100%"}	\N	\N	\N	2026-01-05 16:02:44.619061+00
740	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1767629013018-1000005493.webp	API: POST /api/upload/site-image (ไฟล์เดิม: 1000005493.jpeg)	{"file": "1000005493.jpeg", "savedUrl": "/uploads/sites/1767629013018-1000005493.webp"}	\N	\N	\N	2026-01-05 16:03:33.264476+00
741	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: โกดังพันท้ายนรสิงห์ (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 93%)	API: POST /api/sites/6/progress	{"siteId": "6", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 93%"}	\N	\N	\N	2026-01-05 16:03:33.363383+00
742	1	admin	\N	CREATE	เพิ่มพนักงาน: พล พล	รหัสพนักงาน: EMP012, ตำแหน่ง: Foreman	{"workerId": 12, "employeeCode": "EMP012"}	\N	\N	\N	2026-01-05 16:09:49.90749+00
743	1	admin	\N	DELETE	ปิดใช้งานพนักงาน: พล พล	สถานะเปลี่ยนเป็น Inactive (รหัส: EMP012)	{"status": "Inactive", "workerId": "12"}	\N	\N	\N	2026-01-05 16:09:58.268124+00
744	1	admin	\N	CREATE	เพิ่มพนักงาน: พล 	รหัสพนักงาน: EMP013, ตำแหน่ง: Foreman	{"workerId": 13, "employeeCode": "EMP013"}	\N	\N	\N	2026-01-05 16:11:08.286213+00
745	1	admin	\N	DELETE	ลบพนักงาน: พล 	สถานะเปลี่ยนเป็น Inactive (รหัส: EMP013)	{"status": "Inactive", "workerId": "13"}	\N	\N	\N	2026-01-05 16:11:21.330473+00
746	4	pantaree	\N	EXPORT	ดาวน์โหลดรายงานสรุปค่าใช้จ่าย (Excel)	Filter: Site=All, Date=- to -	{"resultCount": 20}	\N	\N	\N	2026-01-05 16:34:28.826863+00
747	1	admin	\N	EXPORT	ดาวน์โหลดรายงานสรุปค่าใช้จ่าย (Excel)	Filter: Site=All, Date=- to -	{"resultCount": 20}	\N	\N	\N	2026-01-14 17:22:57.568416+00
748	1	admin	\N	UPDATE	แก้ไขข้อมูลผู้ใช้งาน: admin	API: PUT /api/users/1	{"targetUserId": "1"}	\N	\N	\N	2026-01-29 07:37:27.769874+00
749	1	admin	\N	UPDATE	แก้ไขข้อมูลผู้ใช้งาน: admin	API: PUT /api/users/1	{"targetUserId": "1"}	\N	\N	\N	2026-01-29 07:37:35.729158+00
750	1	admin	\N	UPDATE	แก้ไขข้อมูลผู้ใช้งาน: Petchchy	API: PUT /api/users/1	{"targetUserId": "1"}	\N	\N	\N	2026-01-29 07:43:46.19091+00
751	1	admin	\N	EXPORT	ดาวน์โหลดรายงานสรุปค่าใช้จ่าย (Excel)	Filter: Site=All, Date=- to -	{"resultCount": 20}	\N	\N	\N	2026-01-29 07:51:47.732475+00
752	1	admin	\N	UPDATE	แก้ไขข้อมูลผู้ใช้งาน: Petchchy	API: PUT /api/users/1	{"targetUserId": "1"}	\N	\N	\N	2026-01-29 08:10:08.945951+00
753	1	admin	\N	EXPORT	ดาวน์โหลดรายงานสรุปค่าใช้จ่าย (Excel)	Filter: Site=All, Date=- to -	{"resultCount": 20}	\N	\N	\N	2026-01-29 08:16:03.515615+00
754	1	admin	\N	UPDATE	แก้ไขพนักงาน: พร้อมเพชร อัมพันจันทร์	API: PUT /api/workers/9 (อัปเดต: employee_code, first_name, last_name)	{"workerId": "9", "fieldsUpdated": ["employee_code", "first_name", "last_name", "nickname", "phone", "emergency_contact", "national_id", "address", "position", "daily_wage", "skill_level", "status", "hire_date", "termination_date", "notes"]}	\N	\N	\N	2026-01-29 08:16:59.527385+00
755	1	admin	\N	CREATE	เพิ่มรายละเอียดไซต์งานใหม่: บ้านคุณจี๋	API: POST /api/sites	{"siteId": 7, "siteName": "บ้านคุณจี๋"}	\N	\N	\N	2026-01-29 10:24:14.399418+00
756	1	admin	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1769682571218-Screenshot_2569-01-29_at_17.23.04.webp	API: POST /api/upload/site-image (ไฟล์เดิม: Screenshot 2569-01-29 at 17.23.04.png)	{"file": "Screenshot 2569-01-29 at 17.23.04.png", "savedUrl": "/uploads/sites/1769682571218-Screenshot_2569-01-29_at_17.23.04.webp"}	\N	\N	\N	2026-01-29 10:29:31.593405+00
757	1	admin	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: บ้านคุณจี๋ (อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 0%)	API: POST /api/sites/7/progress	{"siteId": "7", "updateDetails": "อัปโหลดรูปภาพไซต์งาน, ความคืบหน้ารวม 0%"}	\N	\N	\N	2026-01-29 10:29:31.898304+00
758	1	admin	\N	UPDATE	แก้ไขรายละเอียดไซต์งาน: บริษัทดีลิคัพ	สถานะปัจจุบัน: Completed	{"siteId": "1", "siteName": "บริษัทดีลิคัพ"}	\N	\N	\N	2026-01-29 14:02:07.165461+00
759	1	admin	\N	UPDATE	แก้ไขรายละเอียดไซต์งาน: บริษัทดีลิคัพ	สถานะปัจจุบัน: In Progress	{"siteId": "1", "siteName": "บริษัทดีลิคัพ"}	\N	\N	\N	2026-01-29 14:03:22.341263+00
760	1	admin	\N	API_CUD	POST /api/incomes	\N	{"ip": "172.19.0.5", "status": 201, "user_agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/145.0.0.0 Safari/537.36"}	\N	\N	\N	2026-02-22 05:33:56.602776+00
761	1	admin	\N	UPDATE	แก้ไขรายละเอียดไซต์งาน: บ้านคุณจี๋	สถานะปัจจุบัน: In Progress	{"siteId": "7", "siteName": "บ้านคุณจี๋"}	\N	\N	\N	2026-02-23 04:06:58.714896+00
762	1	admin	\N	UPDATE	แก้ไขรายละเอียดไซต์งาน: บริษัทดีลิคัพ	สถานะปัจจุบัน: Completed	{"siteId": "1", "siteName": "บริษัทดีลิคัพ"}	\N	\N	\N	2026-02-24 02:57:59.691843+00
763	6	toon	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1771915047787-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp	API: POST /api/upload/site-image (ไฟล์เดิม: att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG)	{"file": "att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG", "savedUrl": "/uploads/sites/1771915047787-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp"}	\N	\N	\N	2026-02-24 06:37:28.330836+00
764	6	toon	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1771915062675-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp	API: POST /api/upload/site-image (ไฟล์เดิม: att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG)	{"file": "att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG", "savedUrl": "/uploads/sites/1771915062675-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp"}	\N	\N	\N	2026-02-24 06:37:43.158754+00
765	6	toon	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1771915223985-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp	API: POST /api/upload/site-image (ไฟล์เดิม: att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG)	{"file": "att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG", "savedUrl": "/uploads/sites/1771915223985-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp"}	\N	\N	\N	2026-02-24 06:40:24.531906+00
766	6	toon	\N	UPLOAD	อัปโหลดรูปภาพไซต์งาน: 1771915224201-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp	API: POST /api/upload/site-image (ไฟล์เดิม: att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG)	{"file": "att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.JPG", "savedUrl": "/uploads/sites/1771915224201-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp"}	\N	\N	\N	2026-02-24 06:40:24.634941+00
767	6	toon	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: โกดังพันท้ายนรสิงห์	รายละเอียด: อัปโหลดรูปภาพความคืบหน้า, ความคืบหน้ารวม 83%	{"siteId": "6", "updateDetails": "อัปโหลดรูปภาพความคืบหน้า, ความคืบหน้ารวม 83%"}	\N	\N	\N	2026-02-24 06:40:24.676439+00
768	6	toon	\N	UPDATE	อัปเดตความคืบหน้าไซต์งาน: โกดังพันท้ายนรสิงห์	รายละเอียด: อัปโหลดรูปภาพความคืบหน้า, ความคืบหน้ารวม 83%	{"siteId": "6", "updateDetails": "อัปโหลดรูปภาพความคืบหน้า, ความคืบหน้ารวม 83%"}	\N	\N	\N	2026-02-24 06:40:24.69847+00
769	1	admin	\N	UPDATE	แก้ไขรายละเอียดไซต์งาน: ร้าน THARN	สถานะปัจจุบัน: Completed	{"siteId": "2", "siteName": "ร้าน THARN"}	\N	\N	\N	2026-02-24 06:41:50.461116+00
770	1	admin	\N	CREATE	บันทึกรายรับ: จากไซต์งาน 993,243.63 บาท	API: POST /api/incomes (ID: 2)	{"amount": "993243.63", "site_id": "6", "income_id": 2}	\N	\N	\N	2026-02-24 06:57:06.875724+00
771	1	admin	\N	UPDATE	แก้ไขรายละเอียดไซต์งาน: โกดังพันท้ายนรสิงห์	สถานะปัจจุบัน: In Progress	{"siteId": "6", "siteName": "โกดังพันท้ายนรสิงห์"}	\N	\N	\N	2026-02-24 06:58:15.779993+00
\.


--
-- Data for Name: daily_reports; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.daily_reports (report_id, site_id, report_date, weather, workers_present, work_description, progress_percentage, issues, materials_used, equipment_used, safety_incidents, created_by, created_at, updated_at) FROM stdin;
\.


--
-- Data for Name: expenses; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.expenses (expense_id, site_id, expense_type, description, amount, expense_date, receipt_number, vendor_name, status, requested_by, approved_by, approved_at, rejection_reason, payment_date, notes, receipt_image, created_at, updated_at) FROM stdin;
10	1	Utilities	ตั้งแต่เริ่มไซต์งาน	80980.00	2025-12-13		ค่าน้ำ ไฟฟ้า	Approved	6	5	2025-12-15 09:26:12.677436+00	\N	\N	\N	\N	2025-12-15 09:14:00.180967+00	2025-12-15 09:26:12.677436+00
11	1	Transportation	ค่าน้ำมันรูดบัตรเครดิต	67534.00	2025-11-30	1101		Approved	6	5	2025-12-15 09:26:13.844969+00	\N	\N	\N	\N	2025-12-15 09:15:05.770747+00	2025-12-15 09:26:13.844969+00
9	1	Equipment		1804954.10	2025-10-17	1810	วี.พี.เอ	Approved	6	5	2025-12-15 09:26:14.301541+00	\N	\N	\N	\N	2025-12-15 09:12:42.009173+00	2025-12-15 09:26:14.301541+00
18	1	Materials		3908377.91	2025-09-17	0968		Approved	6	5	2025-12-15 09:26:14.821811+00	\N	\N	\N	\N	2025-12-15 09:21:14.06769+00	2025-12-15 09:26:14.821811+00
7	1	Materials	รวมบิลเดือนสิงหาคม	1553181.62	2025-08-14	19774		Approved	6	5	2025-12-15 09:26:15.226803+00	\N	\N	\N	\N	2025-12-15 09:00:27.120435+00	2025-12-15 09:26:15.226803+00
17	1	Materials		2126874.75	2025-08-08	0868		Approved	6	5	2025-12-15 09:26:15.660266+00	\N	\N	\N	\N	2025-12-15 09:20:39.800089+00	2025-12-15 09:26:15.660266+00
16	1	Other	จ้าง outsource	1582889.05	2025-07-16	0768		Approved	6	5	2025-12-15 09:26:16.068238+00	\N	\N	\N	\N	2025-12-15 09:20:02.816083+00	2025-12-15 09:26:16.068238+00
15	1	Materials		1201675.73	2025-06-24			Approved	6	5	2025-12-15 09:26:16.446367+00	\N	\N	\N	\N	2025-12-15 09:19:20.946134+00	2025-12-15 09:26:16.446367+00
14	1	Materials		31187.00	2025-05-28	0468		Approved	6	5	2025-12-15 09:26:17.726116+00	\N	\N	\N	\N	2025-12-15 09:18:50.546039+00	2025-12-15 09:26:17.726116+00
13	1	Materials		93778.00	2025-03-06			Approved	6	5	2025-12-15 09:26:18.212421+00	\N	\N	\N	\N	2025-12-15 09:17:43.537313+00	2025-12-15 09:26:18.212421+00
12	1	Materials		166114.46	2025-01-07	0168		Approved	6	5	2025-12-15 09:26:18.619492+00	\N	\N	\N	\N	2025-12-15 09:17:18.72289+00	2025-12-15 09:26:18.619492+00
8	1	Labor	ค่าแรงคนงานตั้งแต่เริ่มทำไซต์	266240.00	2024-01-29		วี.พี.เอ	Approved	6	5	2025-12-15 09:26:19.177894+00	\N	\N	\N	\N	2025-12-15 09:11:22.25178+00	2025-12-15 09:26:19.177894+00
19	2	Materials		894372.00	2025-07-10			Approved	6	5	2025-12-15 09:41:35.351103+00	\N	\N	\N	\N	2025-12-15 09:29:24.3668+00	2025-12-15 09:41:35.351103+00
22	2	Utilities		22734.00	2025-05-31			Approved	6	5	2025-12-15 09:41:35.850754+00	\N	\N	\N	\N	2025-12-15 09:31:21.314122+00	2025-12-15 09:41:35.850754+00
21	2	Transportation		36574.00	2025-05-31			Approved	6	5	2025-12-15 09:41:36.30714+00	\N	\N	\N	\N	2025-12-15 09:30:35.200498+00	2025-12-15 09:41:36.30714+00
20	2	Labor		141765.00	2025-03-04			Approved	6	5	2025-12-15 09:41:37.40648+00	\N	\N	\N	\N	2025-12-15 09:29:56.846203+00	2025-12-15 09:41:37.40648+00
24	6	Labor	ค่าแรงคนงานทั้งหมด	699320.00	2025-12-01			Approved	6	5	2025-12-15 09:55:53.14753+00	\N	\N	\N	\N	2025-12-15 09:54:58.369393+00	2025-12-15 09:55:53.14753+00
23	6	Materials	ค่าวัสดุก่อสร้างทั้งหมด	9725797.71	2025-10-31			Approved	6	5	2025-12-15 09:55:53.770235+00	\N	\N	\N	\N	2025-12-15 09:54:01.561069+00	2025-12-15 09:55:53.770235+00
25	2	Other	ค่าเดินไฟภายใน จ้าง	37660.00	2025-05-06			Approved	6	5	2025-12-16 07:22:13.569174+00	\N	\N	\N	\N	2025-12-16 07:21:32.205493+00	2025-12-16 07:22:13.569174+00
26	1	Transportation	ค่าน้ำมันรถ NISSAN NAVARA	12000.00	2025-12-04		caltex	Approved	6	1	2025-12-26 07:58:18.813667+00	\N	\N	\N	\N	2025-12-26 07:57:28.539976+00	2025-12-26 07:58:18.813667+00
\.


--
-- Data for Name: incomes; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.incomes (income_id, site_id, custom_company_name, amount, check_date, transfer_date, slip_image_url, recorded_by, created_at, updated_at) FROM stdin;
1	6	\N	971227.53	2026-02-13	2026-02-13	/uploads/slips/slip_image-1771738436569-477882831.JPG	1	2026-02-22 05:33:56.591279	2026-02-22 05:33:56.591279
2	6	\N	993243.63	2026-01-07	2026-02-07	\N	1	2026-02-24 06:57:06.794566	2026-02-24 06:57:06.794566
\.


--
-- Data for Name: photos; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.photos (photo_id, site_id, daily_report_id, expense_id, filename, original_filename, file_path, file_size, mime_type, category, description, taken_at, uploaded_by, latitude, longitude, created_at) FROM stdin;
\.


--
-- Data for Name: site_progress_updates; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.site_progress_updates (progress_id, site_id, overall, structure, electrical, plumbing, image_url, updated_by, created_at) FROM stdin;
1	1	63.00	80.00	40.00	70.00	\N	1	2025-08-11 17:17:56.052436+00
2	2	70.00	10.00	100.00	100.00	\N	1	2025-08-15 16:36:40.856367+00
3	1	100.00	100.00	100.00	100.00	\N	1	2025-08-25 09:41:06.378598+00
4	2	0.00	\N	\N	\N	\N	1	2025-09-30 04:26:10.50982+00
5	2	0.00	\N	\N	\N	/uploads/sites/1759207587056-27686.webp	1	2025-09-30 04:46:27.422065+00
6	1	0.00	\N	\N	\N	/uploads/sites/1759234919686-460111.webp	1	2025-09-30 12:22:00.437291+00
7	1	100.00	100.00	100.00	100.00	\N	1	2025-10-03 08:27:25.636724+00
8	6	0.00	\N	\N	\N	/uploads/sites/1763310794045-17515.webp	1	2025-11-16 16:33:14.338711+00
9	6	100.00	100.00	100.00	100.00	/uploads/sites/1763311283215-17515.webp	1	2025-11-16 16:41:23.553768+00
10	1	100.00	100.00	100.00	100.00	/uploads/sites/1763311331028-LINE_ALBUM_à¸à¸µà¸¥à¸´à¸à¸±à¸_251116_1.webp	1	2025-11-16 16:42:11.237004+00
11	2	0.00	0.00	0.00	0.00	/uploads/sites/1763311369302-878397.webp	1	2025-11-16 16:42:49.582478+00
12	1	0.00	0.00	0.00	0.00	/uploads/sites/1765710362215-IMG_3612.webp	1	2025-12-14 11:06:02.436031+00
13	1	97.00	100.00	100.00	90.00	\N	1	2025-12-14 11:06:48.652047+00
14	6	100.00	100.00	100.00	100.00	/uploads/sites/1765711868226-1000005488.webp	1	2025-12-14 11:31:08.545232+00
15	1	100.00	100.00	100.00	100.00	/uploads/sites/1765712085650-IMG_3612.webp	1	2025-12-14 11:34:45.882173+00
16	6	100.00	100.00	100.00	100.00	/uploads/sites/1765712369149-1000005488.webp	1	2025-12-14 11:39:29.529735+00
17	2	100.00	100.00	100.00	100.00	/uploads/sites/1765712678670-1000005478.webp	1	2025-12-14 11:44:39.034091+00
18	1	100.00	100.00	100.00	100.00	/uploads/sites/1765712971075-IMG_3612.webp	1	2025-12-14 11:49:31.300997+00
19	1	0.00	0.00	0.00	0.00	/uploads/sites/1765713102937-IMG_3612.webp	1	2025-12-14 11:51:43.16038+00
20	1	100.00	100.00	100.00	100.00	/uploads/sites/1765713966642-IMG_3612.webp	1	2025-12-14 12:06:06.93668+00
21	2	100.00	100.00	100.00	100.00	/uploads/sites/1765731984720-1000005482.webp	1	2025-12-14 17:06:25.061189+00
22	6	100.00	100.00	100.00	100.00	/uploads/sites/1765732101766-1000005493.webp	1	2025-12-14 17:08:22.093431+00
23	1	0.00	0.00	0.00	0.00	/uploads/sites/1765792182998-IMG_3612.webp	1	2025-12-15 09:49:43.380745+00
24	1	100.00	100.00	100.00	100.00	\N	1	2025-12-15 09:50:04.82281+00
25	2	100.00	100.00	100.00	100.00	/uploads/sites/1765792257946-1000005479.webp	1	2025-12-15 09:50:58.329762+00
26	6	100.00	100.00	100.00	100.00	/uploads/sites/1765792300684-1000005493.webp	1	2025-12-15 09:51:41.025444+00
27	1	100.00	100.00	100.00	100.00	/uploads/sites/1766470869897-IMG_0409.webp	1	2025-12-23 06:21:10.31492+00
28	1	100.00	100.00	100.00	100.00	/uploads/sites/1767628904157-IMG_3612.webp	1	2026-01-05 16:01:44.423488+00
29	2	100.00	100.00	100.00	100.00	/uploads/sites/1767628964258-1000005478.webp	1	2026-01-05 16:02:44.615972+00
30	6	93.00	80.00	100.00	100.00	/uploads/sites/1767629013018-1000005493.webp	1	2026-01-05 16:03:33.355989+00
31	7	0.00	0.00	0.00	0.00	/uploads/sites/1769682571218-Screenshot_2569-01-29_at_17.23.04.webp	1	2026-01-29 10:29:31.8899+00
32	6	83.00	50.00	100.00	100.00	/uploads/sites/1771915223985-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp	6	2026-02-24 06:40:24.67067+00
33	6	83.00	50.00	100.00	100.00	/uploads/sites/1771915224201-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp	6	2026-02-24 06:40:24.693598+00
\.


--
-- Data for Name: site_workers; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.site_workers (site_worker_id, site_id, worker_id, end_date, role_on_site, daily_wage_override, is_active, notes, created_at, assigned_at) FROM stdin;
9	1	4	\N	\N	\N	t	\N	2025-12-26 07:23:14.427755+00	2025-12-26 07:23:14.41+00
\.


--
-- Data for Name: sites; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.sites (site_id, site_name, site_address, start_date, end_date, description, status, budget, latitude, longitude, created_by, created_at, updated_at, image_url, map_link) FROM stdin;
7	บ้านคุณจี๋	วงเวียนใหญ่	2026-01-31	2026-05-29	รื้อถอน ทุบกำแพงรอบรั้วบ้าน	In Progress	3000000.00	\N	\N	1	2026-01-29 10:24:14.371651+00	2026-02-23 04:06:58.706726+00	/uploads/sites/1769682571218-Screenshot_2569-01-29_at_17.23.04.webp	https://maps.app.goo.gl/ovm3uDhFz48WPadU9
1	บริษัทดีลิคัพ	หมู่ที่ 5 88/8 et Asa Phatthana Rd, Bang Khu Rat, Bang Bua Thong District, Nonthaburi 11110	2025-08-13	2025-08-13	โรงงานผลิตเยลลี่	Completed	24000000.00	\N	\N	1	2025-08-07 17:45:47+00	2026-02-24 02:57:59.688509+00	/uploads/sites/1767628904157-IMG_3612.webp	https://www.google.com/maps/place/%E0%B8%9A%E0%B8%A3%E0%B8%B4%E0%B8%A9%E0%B8%B1%E0%B8%97+%E0%B8%94%E0%B8%B5%E0%B8%A5%E0%B8%B4%E0%B8%84%E0%B8%B1%E0%B8%9E+%E0%B8%88%E0%B8%B3%E0%B8%81%E0%B8%B1%E0%B8%94/@13.9248699,100.3438698,18z/data=!4m6!3m5!1s0x30e28dd6baf2ca49:0x6c86ff3b8e59e43c!8m2!3d13.9241262!4d100.3449293!16s%2Fg%2F1tdlr31m?entry=tts&g_ep=EgoyMDI1MDgwNi4wIPu8ASoASAFQAw%3D%3D&skid=27d113bc-d3bd-4fc2-8a7f-56e85749f6cf
2	ร้าน THARN	วงเวียนใหญ่	2025-05-30	2025-09-08	ร้านอาหาร	Completed	10000000.00	\N	\N	1	2025-08-11 09:01:15.953917+00	2026-02-24 06:41:50.452671+00	/uploads/sites/1767628964258-1000005478.webp	https://maps.app.goo.gl/rqTo735WsPrT4LEGA
6	โกดังพันท้ายนรสิงห์	https://maps.app.goo.gl/3vNLxcRXWqaLriZXA	2024-01-29	2025-09-28	โกดังเก็บเครื่องจักรในการทำสื่อสิ่งพิมพ์	In Progress	70000000.00	\N	\N	1	2025-09-30 12:24:43.858954+00	2026-02-24 06:58:15.775991+00	/uploads/sites/1771915224201-att.mvY-LJzELXuwK81aGivOwU6VMXIA9aeRYHlo70PM6lQ.webp	https://maps.app.goo.gl/3vNLxcRXWqaLriZXA
\.


--
-- Data for Name: users; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.users (user_id, username, password_hash, email, phone, role, display_name, first_name, last_name, nickname, profile_picture, is_active, created_at, updated_at, last_login, last_login_ip) FROM stdin;
3	admin2	$2b$10$d9ELjpL33wD7MdRePCia5OS0YtWpXM7V2jJhRRjOGwd3OTcUiUlzW	admin@vpa1.com	\N	admin	PND	System	Admin	\N	\N	t	2025-08-18 12:37:36.951223+00	2025-08-18 12:37:36.951223+00	\N	\N
4	pantaree	$2b$10$qqdSJ/bX.yn9XT1SjMsnEe2rlPA2mGjkg47xJxggQ4ahqBreuKkDm	pantaree.pt@gmail.com	0123456789	audit	Teab	Pantaree	Pornhansavijit	Teab	\N	t	2025-12-06 11:20:35.672616+00	2025-12-06 11:20:35.672616+00	\N	\N
5	yaytoon	$2b$10$AictifVaHYac87RM6c3bzu.mWF1GmNgDVSy6IIAAZXqeztRzr4bdK	yaytoon@gmail.com	0642131887	Secretary	เลขา ตูน	วันทนีย์	สันทัด	ตูน	\N	t	2025-12-15 08:52:36.878971+00	2025-12-15 08:52:36.878971+00	\N	\N
6	toon	$2b$10$7XcJlffzKO.2SjqB/Do9lORMsbuy43yt3NMToI3XQvS7peC2BCVb.	toonbodylove555@gmail.com	0928301024	Foreman	Toon	เนตรอนงค์	เสกสิทธิ์กาญจน์	ตูน โฟร์แมน	\N	t	2025-12-15 08:57:32.954658+00	2025-12-15 08:57:32.954658+00	\N	\N
7	virote	$2b$10$HzQdc3K3Q8Oy8mg0bjnX3eJdpypsz4MZqEbY2EMSlbyCLOiil/z6G	virote@gmail.com	0900000000	CEO	Ceo Kong	Virote	Pornhansavijit 	Kong	\N	t	2025-12-23 02:39:45.344386+00	2025-12-23 02:39:45.344386+00	\N	\N
1	admin	$2b$10$LQUutxeomUMufK3SR9hLJ.TAQomI9Gi6gbYcQ98D8ZsTQ/t9uIUjW		0986677032	admin	Petchchy	Prompetch	Umpanjun	เพชร	/uploads/profiles/1766735180248-135930884.jpeg	\N	2025-08-07 10:30:40.542973+00	2026-01-29 08:10:08.943089+00	\N	\N
\.


--
-- Data for Name: workers; Type: TABLE DATA; Schema: public; Owner: admin
--

COPY public.workers (worker_id, employee_code, first_name, last_name, nickname, phone, emergency_contact, national_id, address, "position", daily_wage, skill_level, status, hire_date, termination_date, notes, created_at, updated_at) FROM stdin;
3	EMP002	พรพรรณ	วันอาทิตย์	\N	0986677123	\N	\N	\N	General	\N	1	Inactive	2025-08-18	\N	\N	2025-08-18 12:58:57.768016+00	2025-09-30 06:21:37.205672+00
4	EMP004	Panatree	Pornhasavijit	\N	0922712886	\N	\N	\N	AUDIT	\N	1	Active	2025-12-14	\N	\N	2025-12-14 08:23:32.235112+00	2025-12-14 08:23:32.235112+00
5	EMP005	Virote	Pornhansavijit	\N	081-170-6977	\N	\N	\N	CEO	\N	1	Active	2025-12-14	\N	\N	2025-12-14 17:26:09.511095+00	2025-12-14 17:26:09.511095+00
1	0001	พร้อมเพขร	อัมพันจันทร์	เพชร	0986677032	0837591627		12 ซอยเพชรเกษม 20 ถนนเพชรเกษม	IT Support	\N	1	Inactive	2020-08-11	\N	\N	2025-08-11 10:43:04.173232+00	2025-12-14 17:46:09.81922+00
6	EMP006	Vantanee	Santad	\N		\N	\N	\N	Secretary(เลขา) พี่ตูน	\N	1	Inactive	2025-12-14	\N	\N	2025-12-14 17:33:26.364816+00	2025-12-14 17:49:10.998127+00
7	EMP007	พร้อมเพชร	อัมพันจันทร์	\N	0986677032	\N	\N	\N	IT support	\N	1	Inactive	2025-12-14	\N	\N	2025-12-14 17:52:38.633913+00	2025-12-14 17:56:05.821089+00
10	EMP010	Vantanee	Santad	\N	0811399255	\N	\N	\N	เลขา	\N	1	Active	2026-01-05	\N	\N	2026-01-05 15:42:15.748521+00	2026-01-05 15:42:15.748521+00
11	EMP011	เนตรอนงค์	เสกสิทธิ์กาญจน์	\N		\N	\N	\N	Foreman	\N	1	Active	2026-01-05	\N	\N	2026-01-05 15:43:30.85574+00	2026-01-05 15:43:30.85574+00
12	EMP012	พล	พล	\N	0900008765	\N	\N	\N	Foreman	\N	1	Inactive	2026-01-05	\N	\N	2026-01-05 16:09:49.899971+00	2026-01-05 16:09:58.265834+00
13	EMP013	พล		\N		\N	\N	\N	Foreman	\N	1	Inactive	2026-01-05	\N	\N	2026-01-05 16:11:08.276846+00	2026-01-05 16:11:21.327573+00
9	EMP008	พร้อมเพชร	อัมพันจันทร์	\N	0986677032	\N	\N	\N	it support	\N	1	Active	2026-01-04	\N	\N	2026-01-05 15:27:32.431151+00	2026-01-29 08:16:59.519082+00
\.


--
-- Name: audit_logs_log_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.audit_logs_log_id_seq', 771, true);


--
-- Name: daily_reports_report_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.daily_reports_report_id_seq', 1, false);


--
-- Name: expenses_expense_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.expenses_expense_id_seq', 26, true);


--
-- Name: incomes_income_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.incomes_income_id_seq', 2, true);


--
-- Name: photos_photo_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.photos_photo_id_seq', 1, false);


--
-- Name: site_progress_updates_progress_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.site_progress_updates_progress_id_seq', 33, true);


--
-- Name: site_workers_site_worker_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.site_workers_site_worker_id_seq', 9, true);


--
-- Name: sites_site_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.sites_site_id_seq', 7, true);


--
-- Name: users_user_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.users_user_id_seq', 7, true);


--
-- Name: workers_worker_id_seq; Type: SEQUENCE SET; Schema: public; Owner: admin
--

SELECT pg_catalog.setval('public.workers_worker_id_seq', 13, true);


--
-- Name: audit_logs audit_logs_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.audit_logs
    ADD CONSTRAINT audit_logs_pkey PRIMARY KEY (log_id);


--
-- Name: daily_reports daily_reports_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.daily_reports
    ADD CONSTRAINT daily_reports_pkey PRIMARY KEY (report_id);


--
-- Name: daily_reports daily_reports_unique_site_date; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.daily_reports
    ADD CONSTRAINT daily_reports_unique_site_date UNIQUE (site_id, report_date);


--
-- Name: expenses expenses_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.expenses
    ADD CONSTRAINT expenses_pkey PRIMARY KEY (expense_id);


--
-- Name: incomes incomes_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.incomes
    ADD CONSTRAINT incomes_pkey PRIMARY KEY (income_id);


--
-- Name: photos photos_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.photos
    ADD CONSTRAINT photos_pkey PRIMARY KEY (photo_id);


--
-- Name: site_progress_updates site_progress_updates_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_progress_updates
    ADD CONSTRAINT site_progress_updates_pkey PRIMARY KEY (progress_id);


--
-- Name: site_workers site_workers_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_workers
    ADD CONSTRAINT site_workers_pkey PRIMARY KEY (site_worker_id);


--
-- Name: site_workers site_workers_unique_active; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_workers
    ADD CONSTRAINT site_workers_unique_active UNIQUE (site_id, worker_id, is_active);


--
-- Name: sites sites_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.sites
    ADD CONSTRAINT sites_pkey PRIMARY KEY (site_id);


--
-- Name: users users_email_key; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_email_key UNIQUE (email);


--
-- Name: users users_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_pkey PRIMARY KEY (user_id);


--
-- Name: users users_username_key; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.users
    ADD CONSTRAINT users_username_key UNIQUE (username);


--
-- Name: workers workers_employee_code_key; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.workers
    ADD CONSTRAINT workers_employee_code_key UNIQUE (employee_code);


--
-- Name: workers workers_national_id_key; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.workers
    ADD CONSTRAINT workers_national_id_key UNIQUE (national_id);


--
-- Name: workers workers_pkey; Type: CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.workers
    ADD CONSTRAINT workers_pkey PRIMARY KEY (worker_id);


--
-- Name: idx_audit_action; Type: INDEX; Schema: public; Owner: admin
--

CREATE INDEX idx_audit_action ON public.audit_logs USING btree (action);


--
-- Name: idx_audit_created_at; Type: INDEX; Schema: public; Owner: admin
--

CREATE INDEX idx_audit_created_at ON public.audit_logs USING btree (created_at DESC);


--
-- Name: idx_audit_subject; Type: INDEX; Schema: public; Owner: admin
--

CREATE INDEX idx_audit_subject ON public.audit_logs USING btree (subject text_pattern_ops);


--
-- Name: idx_audit_user_id; Type: INDEX; Schema: public; Owner: admin
--

CREATE INDEX idx_audit_user_id ON public.audit_logs USING btree (user_id);


--
-- Name: incomes update_incomes_modtime; Type: TRIGGER; Schema: public; Owner: admin
--

CREATE TRIGGER update_incomes_modtime BEFORE UPDATE ON public.incomes FOR EACH ROW EXECUTE FUNCTION public.update_modified_column();


--
-- Name: daily_reports daily_reports_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.daily_reports
    ADD CONSTRAINT daily_reports_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(user_id);


--
-- Name: daily_reports daily_reports_site_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.daily_reports
    ADD CONSTRAINT daily_reports_site_id_fkey FOREIGN KEY (site_id) REFERENCES public.sites(site_id) ON DELETE CASCADE;


--
-- Name: expenses expenses_approved_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.expenses
    ADD CONSTRAINT expenses_approved_by_fkey FOREIGN KEY (approved_by) REFERENCES public.users(user_id);


--
-- Name: expenses expenses_requested_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.expenses
    ADD CONSTRAINT expenses_requested_by_fkey FOREIGN KEY (requested_by) REFERENCES public.users(user_id);


--
-- Name: expenses expenses_site_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.expenses
    ADD CONSTRAINT expenses_site_id_fkey FOREIGN KEY (site_id) REFERENCES public.sites(site_id) ON DELETE CASCADE;


--
-- Name: incomes incomes_recorded_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.incomes
    ADD CONSTRAINT incomes_recorded_by_fkey FOREIGN KEY (recorded_by) REFERENCES public.users(user_id) ON DELETE SET NULL;


--
-- Name: incomes incomes_site_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.incomes
    ADD CONSTRAINT incomes_site_id_fkey FOREIGN KEY (site_id) REFERENCES public.sites(site_id) ON DELETE SET NULL;


--
-- Name: photos photos_daily_report_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.photos
    ADD CONSTRAINT photos_daily_report_id_fkey FOREIGN KEY (daily_report_id) REFERENCES public.daily_reports(report_id) ON DELETE CASCADE;


--
-- Name: photos photos_expense_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.photos
    ADD CONSTRAINT photos_expense_id_fkey FOREIGN KEY (expense_id) REFERENCES public.expenses(expense_id) ON DELETE CASCADE;


--
-- Name: photos photos_site_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.photos
    ADD CONSTRAINT photos_site_id_fkey FOREIGN KEY (site_id) REFERENCES public.sites(site_id) ON DELETE CASCADE;


--
-- Name: photos photos_uploaded_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.photos
    ADD CONSTRAINT photos_uploaded_by_fkey FOREIGN KEY (uploaded_by) REFERENCES public.users(user_id);


--
-- Name: site_progress_updates site_progress_updates_site_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_progress_updates
    ADD CONSTRAINT site_progress_updates_site_id_fkey FOREIGN KEY (site_id) REFERENCES public.sites(site_id) ON DELETE CASCADE;


--
-- Name: site_progress_updates site_progress_updates_updated_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_progress_updates
    ADD CONSTRAINT site_progress_updates_updated_by_fkey FOREIGN KEY (updated_by) REFERENCES public.users(user_id);


--
-- Name: site_workers site_workers_site_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_workers
    ADD CONSTRAINT site_workers_site_id_fkey FOREIGN KEY (site_id) REFERENCES public.sites(site_id) ON DELETE CASCADE;


--
-- Name: site_workers site_workers_worker_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.site_workers
    ADD CONSTRAINT site_workers_worker_id_fkey FOREIGN KEY (worker_id) REFERENCES public.workers(worker_id) ON DELETE CASCADE;


--
-- Name: sites sites_created_by_fkey; Type: FK CONSTRAINT; Schema: public; Owner: admin
--

ALTER TABLE ONLY public.sites
    ADD CONSTRAINT sites_created_by_fkey FOREIGN KEY (created_by) REFERENCES public.users(user_id);


--
-- PostgreSQL database dump complete
--

\unrestrict h9p1VYceMkAc60vl0gNWEMx0FiGlM5k1a4kDN8MctP3D0R9GGdsnxMHfZtvtzLQ

