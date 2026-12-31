-- AlterTable
ALTER TABLE "reports" ADD COLUMN     "comment_id" UUID;

-- CreateIndex
CREATE INDEX "reports_comment_id_idx" ON "reports"("comment_id");

-- AddForeignKey
ALTER TABLE "reports" ADD CONSTRAINT "reports_comment_id_fkey" FOREIGN KEY ("comment_id") REFERENCES "event_comments"("comment_id") ON DELETE SET NULL ON UPDATE CASCADE;