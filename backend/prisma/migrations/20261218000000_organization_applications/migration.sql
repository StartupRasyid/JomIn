CREATE TABLE "organization_applications" (
  "application_id" UUID NOT NULL DEFAULT uuid_generate_v4(),
  "user_id" UUID NOT NULL,
  "organiser_name" VARCHAR(150) NOT NULL,
  "organisation_type" VARCHAR(50) NOT NULL,
  "description" TEXT NOT NULL,
  "contact_email" VARCHAR(255) NOT NULL,
  "affiliation" VARCHAR(150) NOT NULL,
  "representative_role" VARCHAR(100) NOT NULL,
  "proof_url" TEXT,
  "proof_path" TEXT,
  "status" VARCHAR(30) NOT NULL DEFAULT 'pending',
  "review_reason" TEXT,
  "submitted_at" TIMESTAMPTZ(6) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "organization_applications_pkey" PRIMARY KEY ("application_id")
);
CREATE UNIQUE INDEX "organization_applications_user_id_key" ON "organization_applications"("user_id");
ALTER TABLE "organization_applications" ADD CONSTRAINT "organization_applications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("user_id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "organization_applications" ENABLE ROW LEVEL SECURITY;
