ALTER TABLE "users"
  ADD COLUMN "ban_reason" TEXT,
  ADD COLUMN "organization_review_status" VARCHAR(30) NOT NULL DEFAULT 'pending',
  ADD COLUMN "organization_review_reason" TEXT,
  ADD COLUMN "organization_suspension_reason" TEXT;

UPDATE "users"
SET "organization_review_status" = 'approved'
WHERE "role" = 'organizer' AND "organization_approved" = true;
