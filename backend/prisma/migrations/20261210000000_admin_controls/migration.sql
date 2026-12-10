ALTER TABLE "users" ADD COLUMN "is_banned" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "users" ADD COLUMN "organization_approved" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "users" ADD COLUMN "organization_suspended" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "users" ADD COLUMN "warning_count" INTEGER NOT NULL DEFAULT 0;
CREATE TABLE "reports" (
    "report_id" UUID NOT NULL DEFAULT uuid_generate_v4(),
    "reporter_id" UUID NOT NULL,
    "event_id" UUID,
    "reason" TEXT NOT NULL,
    "status" VARCHAR(20) NOT NULL DEFAULT 'open',
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "reviewed_at" TIMESTAMPTZ(6),
    "reviewer_id" UUID,
    CONSTRAINT "reports_pkey" PRIMARY KEY ("report_id")
);
CREATE INDEX "reports_status_created_at_idx" ON "reports"("status", "created_at");
ALTER TABLE "reports" ADD CONSTRAINT "reports_reporter_id_fkey" FOREIGN KEY ("reporter_id") REFERENCES "users"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "reports" ADD CONSTRAINT "reports_reviewer_id_fkey" FOREIGN KEY ("reviewer_id") REFERENCES "users"("user_id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "reports" ADD CONSTRAINT "reports_event_id_fkey" FOREIGN KEY ("event_id") REFERENCES "events"("event_id") ON DELETE SET NULL ON UPDATE CASCADE;
CREATE TABLE "admin_warnings" (
    "warning_id" UUID NOT NULL DEFAULT uuid_generate_v4(),
    "target_id" UUID NOT NULL,
    "issuer_id" UUID NOT NULL,
    "reason" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "admin_warnings_pkey" PRIMARY KEY ("warning_id")
);
CREATE INDEX "admin_warnings_target_id_created_at_idx" ON "admin_warnings"("target_id", "created_at");
ALTER TABLE "admin_warnings" ADD CONSTRAINT "admin_warnings_target_id_fkey" FOREIGN KEY ("target_id") REFERENCES "users"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "admin_warnings" ADD CONSTRAINT "admin_warnings_issuer_id_fkey" FOREIGN KEY ("issuer_id") REFERENCES "users"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;
